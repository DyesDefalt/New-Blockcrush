import { createHash, createSign } from 'node:crypto';
import { Firestore, getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { COLLECTIONS, FUNCTIONS_REGION } from './types';

export const EXPECTED_PACKAGE_NAME = 'com.kubosnap.app' as const;

/** Exact allowlist of the 9 KuboSnap Google Play SKUs. */
export const ALLOWED_PLAY_PRODUCT_IDS: ReadonlySet<string> = new Set([
  'remove_ads',
  'remove_ads_bundle',
  'coins_500',
  'coins_1500',
  'coins_4000',
  'theme_sunset',
  'theme_neon',
  'theme_bundle',
  'starter_pack',
]);

export interface VerifyPlayPurchaseRequest {
  productId: string;
  purchaseToken: string;
  packageName?: string;
}

export interface VerifyPlayPurchaseResponse {
  readonly verified: boolean;
  readonly alreadyClaimed: boolean;
  readonly productId: string;
  readonly orderId?: string;
  readonly reason?: string;
}

export interface PlayPurchaseVerificationResult {
  readonly valid: boolean;
  /** Google Play purchaseState: 0 = Purchased, 1 = Canceled, 2 = Pending. */
  readonly purchaseState?: number;
  /** Google Play consumptionState: 0 = Yet to be consumed, 1 = Consumed. */
  readonly consumptionState?: number;
  readonly orderId?: string;
  readonly reason?: string;
}

export interface PlayPurchaseVerifier {
  verifyProductPurchase(params: {
    packageName: string;
    productId: string;
    purchaseToken: string;
  }): Promise<PlayPurchaseVerificationResult>;
}

export interface IapReceiptDoc {
  tokenHash: string;
  uid: string;
  productId: string;
  packageName: string;
  orderId?: string;
  verifiedAt: number;
}

export type ClaimReceiptOutcome =
  | { readonly status: 'claimed' }
  | { readonly status: 'already_claimed_same_user'; readonly existing: IapReceiptDoc }
  | { readonly status: 'claimed_by_other_user' };

export interface IapReceiptStore {
  claimReceiptTransaction(params: {
    tokenHash: string;
    uid: string;
    productId: string;
    packageName: string;
    orderId?: string;
    nowMs: number;
  }): Promise<ClaimReceiptOutcome>;
}

export class FirestoreIapReceiptStore implements IapReceiptStore {
  constructor(private readonly db: Firestore) {}

  async claimReceiptTransaction(params: {
    tokenHash: string;
    uid: string;
    productId: string;
    packageName: string;
    orderId?: string;
    nowMs: number;
  }): Promise<ClaimReceiptOutcome> {
    const ref = this.db.collection(COLLECTIONS.iapReceipts).doc(params.tokenHash);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (snap.exists) {
        const existing = snap.data() as IapReceiptDoc;
        if (existing.uid === params.uid) {
          return { status: 'already_claimed_same_user', existing };
        }
        return { status: 'claimed_by_other_user' };
      }

      const doc: IapReceiptDoc = {
        tokenHash: params.tokenHash,
        uid: params.uid,
        productId: params.productId,
        packageName: params.packageName,
        ...(params.orderId ? { orderId: params.orderId } : {}),
        verifiedAt: params.nowMs,
      };
      tx.create(ref, doc);
      return { status: 'claimed' };
    });
  }
}

/** Deterministic in-memory receipt store for unit tests. */
export class InMemoryIapReceiptStore implements IapReceiptStore {
  public readonly receipts = new Map<string, IapReceiptDoc>();

  async claimReceiptTransaction(params: {
    tokenHash: string;
    uid: string;
    productId: string;
    packageName: string;
    orderId?: string;
    nowMs: number;
  }): Promise<ClaimReceiptOutcome> {
    const existing = this.receipts.get(params.tokenHash);
    if (existing) {
      if (existing.uid === params.uid) {
        return { status: 'already_claimed_same_user', existing: { ...existing } };
      }
      return { status: 'claimed_by_other_user' };
    }

    const doc: IapReceiptDoc = {
      tokenHash: params.tokenHash,
      uid: params.uid,
      productId: params.productId,
      packageName: params.packageName,
      ...(params.orderId ? { orderId: params.orderId } : {}),
      verifiedAt: params.nowMs,
    };
    this.receipts.set(params.tokenHash, doc);
    return { status: 'claimed' };
  }
}

interface GoogleServiceAccountCredentials {
  client_email: string;
  private_key: string;
  token_uri?: string;
}

const DEFAULT_GOOGLE_TOKEN_URI = 'https://oauth2.googleapis.com/token';
const ANDROID_PUBLISHER_SCOPE = 'https://www.googleapis.com/auth/androidpublisher';

function base64UrlEncode(input: string | Buffer): string {
  return Buffer.from(input)
    .toString('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/g, '');
}

/**
 * Production Google Play Developer API v3 (`androidpublisher.purchases.products.get`) verifier.
 * Uses native Node 22 crypto + fetch with OAuth2 service account JWT exchange.
 */
export class GooglePlayDeveloperApiVerifier implements PlayPurchaseVerifier {
  private cachedAccessToken: { token: string; expiresAtMs: number } | null = null;

  constructor(private readonly credentials: GoogleServiceAccountCredentials) {}

  private async getAccessToken(nowMs: number): Promise<string> {
    if (this.cachedAccessToken && nowMs < this.cachedAccessToken.expiresAtMs - 60_000) {
      return this.cachedAccessToken.token;
    }

    const tokenUri = this.credentials.token_uri || DEFAULT_GOOGLE_TOKEN_URI;
    const iat = Math.floor(nowMs / 1000);
    const exp = iat + 3600;

    const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
    const claims = base64UrlEncode(
      JSON.stringify({
        iss: this.credentials.client_email,
        scope: ANDROID_PUBLISHER_SCOPE,
        aud: tokenUri,
        iat,
        exp,
      }),
    );

    const unsignedJwt = `${header}.${claims}`;
    const signer = createSign('RSA-SHA256');
    signer.update(unsignedJwt);
    signer.end();
    const signature = base64UrlEncode(signer.sign(this.credentials.private_key));
    const assertion = `${unsignedJwt}.${signature}`;

    const tokenResp = await fetch(tokenUri, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion,
      }),
    });

    if (!tokenResp.ok) {
      throw new Error(`Google OAuth token exchange failed with status ${tokenResp.status}`);
    }

    const tokenJson = (await tokenResp.json()) as {
      access_token?: string;
      expires_in?: number;
    };
    if (!tokenJson.access_token) {
      throw new Error('Google OAuth response missing access_token');
    }

    const expiresInSec = typeof tokenJson.expires_in === 'number' ? tokenJson.expires_in : 3600;
    this.cachedAccessToken = {
      token: tokenJson.access_token,
      expiresAtMs: nowMs + expiresInSec * 1000,
    };
    return tokenJson.access_token;
  }

  async verifyProductPurchase(params: {
    packageName: string;
    productId: string;
    purchaseToken: string;
  }): Promise<PlayPurchaseVerificationResult> {
    const accessToken = await this.getAccessToken(Date.now());
    const url =
      `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/` +
      `${encodeURIComponent(params.packageName)}/purchases/products/` +
      `${encodeURIComponent(params.productId)}/tokens/${encodeURIComponent(params.purchaseToken)}`;

    const resp = await fetch(url, {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        Accept: 'application/json',
      },
    });

    if (resp.status === 404 || resp.status === 400 || resp.status === 410) {
      return { valid: false, reason: `play_api_rejected_${resp.status}` };
    }
    if (!resp.ok) {
      throw new Error(`Google Play Developer API error: HTTP ${resp.status}`);
    }

    const body = (await resp.json()) as {
      purchaseState?: number;
      consumptionState?: number;
      orderId?: string;
    };

    const purchaseState = typeof body.purchaseState === 'number' ? body.purchaseState : -1;
    const valid = purchaseState === 0;
    return {
      valid,
      purchaseState,
      consumptionState: body.consumptionState,
      orderId: body.orderId,
      reason: valid ? undefined : `purchase_state_${purchaseState}`,
    };
  }
}

/**
 * Parses `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` and returns a configured verifier,
 * or `null` when unconfigured/invalid (strict fail-closed).
 */
export function createProductionPlayVerifier(
  rawJson: string | undefined = process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON,
): PlayPurchaseVerifier | null {
  if (!rawJson || rawJson.trim().length === 0) {
    return null;
  }
  try {
    const parsed = JSON.parse(rawJson) as Partial<GoogleServiceAccountCredentials>;
    if (
      typeof parsed.client_email !== 'string' ||
      parsed.client_email.trim().length === 0 ||
      typeof parsed.private_key !== 'string' ||
      parsed.private_key.trim().length === 0
    ) {
      return null;
    }
    return new GooglePlayDeveloperApiVerifier({
      client_email: parsed.client_email,
      private_key: parsed.private_key,
      token_uri: typeof parsed.token_uri === 'string' ? parsed.token_uri : undefined,
    });
  } catch {
    return null;
  }
}

export function hashPurchaseToken(purchaseToken: string): string {
  return createHash('sha256').update(purchaseToken, 'utf8').digest('hex');
}

/**
 * Pure, testable implementation of `verifyPlayPurchase` (`RT-02`).
 * - Strictly requires Firebase Authentication.
 * - Strictly validates SKU allowlist, non-empty purchaseToken, and `com.kubosnap.app` packageName.
 * - Strictly FAILS CLOSED when Play Billing verifier is not configured.
 * - Uses SHA-256(purchaseToken) inside a transaction on `iap_receipts/{tokenHash}` for idempotency & cross-account anti-replay.
 */
export async function handleVerifyPlayPurchase(params: {
  receiptStore: IapReceiptStore;
  verifier: PlayPurchaseVerifier | null | undefined;
  authUid: string | null | undefined;
  rawData: unknown;
  nowMs?: number;
}): Promise<VerifyPlayPurchaseResponse> {
  const { receiptStore, verifier, authUid, rawData } = params;
  const nowMs = params.nowMs ?? Date.now();

  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }
  if (!rawData || typeof rawData !== 'object') {
    throw new HttpsError('invalid-argument', 'Invalid purchase verification payload.');
  }

  const req = rawData as Partial<VerifyPlayPurchaseRequest>;
  if (typeof req.productId !== 'string' || !ALLOWED_PLAY_PRODUCT_IDS.has(req.productId)) {
    throw new HttpsError('invalid-argument', 'Unknown or disallowed productId.');
  }
  if (
    typeof req.purchaseToken !== 'string' ||
    req.purchaseToken.trim().length === 0 ||
    req.purchaseToken.length > 4096
  ) {
    throw new HttpsError('invalid-argument', 'purchaseToken must be a non-empty string.');
  }

  const packageName = req.packageName ?? EXPECTED_PACKAGE_NAME;
  if (typeof packageName !== 'string' || packageName !== EXPECTED_PACKAGE_NAME) {
    throw new HttpsError('invalid-argument', `packageName must equal ${EXPECTED_PACKAGE_NAME}.`);
  }

  // FAIL CLOSED: never return verified: true without real Play Billing verification configured.
  if (!verifier) {
    throw new HttpsError(
      'failed-precondition',
      'Play Billing verification is not configured.',
    );
  }

  const purchaseToken = req.purchaseToken.trim();
  let verification: PlayPurchaseVerificationResult;
  try {
    verification = await verifier.verifyProductPurchase({
      packageName,
      productId: req.productId,
      purchaseToken,
    });
  } catch (err) {
    if (err instanceof HttpsError) throw err;
    throw new HttpsError(
      'unavailable',
      'Play Billing verification service is temporarily unavailable.',
    );
  }

  if (
    !verification.valid ||
    (verification.purchaseState !== undefined && verification.purchaseState !== 0)
  ) {
    return {
      verified: false,
      alreadyClaimed: false,
      productId: req.productId,
      reason: verification.reason ?? 'purchase_not_verified',
    };
  }

  const tokenHash = hashPurchaseToken(purchaseToken);
  const claim = await receiptStore.claimReceiptTransaction({
    tokenHash,
    uid: authUid,
    productId: req.productId,
    packageName,
    orderId: verification.orderId,
    nowMs,
  });

  if (claim.status === 'claimed_by_other_user') {
    throw new HttpsError(
      'already-exists',
      'Receipt already used by another account.',
    );
  }

  if (claim.status === 'already_claimed_same_user') {
    return {
      verified: true,
      alreadyClaimed: true,
      productId: req.productId,
      ...(claim.existing.orderId ? { orderId: claim.existing.orderId } : {}),
    };
  }

  return {
    verified: true,
    alreadyClaimed: false,
    productId: req.productId,
    ...(verification.orderId ? { orderId: verification.orderId } : {}),
  };
}

export const verifyPlayPurchase = onCall(
  {
    region: FUNCTIONS_REGION,
    enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true',
  },
  async (request) => {
    const receiptStore = new FirestoreIapReceiptStore(getFirestore());
    const verifier = createProductionPlayVerifier();
    return handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: request.auth?.uid,
      rawData: request.data,
    });
  },
);
