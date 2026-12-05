import { randomUUID } from 'node:crypto';
import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { FirestoreLeaderboardStore, LeaderboardStore, ReportDoc } from './store';
import {
  LIMITS,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  getUtcPlus7DateString,
} from './types';

const PROFANITY_LIST: readonly string[] = [
  // English & common evasion variants
  'fuck',
  'fack',
  'fck',
  'fuk',
  'fuq',
  'phuck',
  'shit',
  'bitch',
  'asshole',
  'bastard',
  'cunt',
  'dick',
  'porn',
  'nazi',
  'slut',
  'whore',
  'rape',
  // Indonesian
  'anjing',
  'bangsat',
  'kontol',
  'memek',
  'ngentot',
  'jancok',
  'jancuk',
  'bajingan',
  'brengsek',
  'goblok',
  'tolol',
  'kimak',
  'perek',
  'lonte',
];

const IMPERSONATION_PATTERNS: readonly RegExp[] = [
  /^pacer[-_\s]?\d*/i,
  /(admin|moderator|official|kubosnap|support|staff|developer|gamemaster)/i,
  /^(mod|dev|gm)[-_ \d]*$/i,
];

const URL_PATTERN =
  /(https?:\/\/|www\.|\b[a-z0-9-]+\.(com|net|org|io|gg|id|co|xyz|me|ly|app|tv|info|biz)\b)/i;

// Matches phone-like strings containing >= 7 digits with optional separators (+, -, space, parens, dot)
const PHONE_PATTERN = /(?:\+?\d[\d\s\-().]{5,}\d)/;

function normalizeForProfanityCheck(value: string): string {
  return value
    .toLowerCase()
    .replace(/0/g, 'o')
    .replace(/1/g, 'i')
    .replace(/3/g, 'e')
    .replace(/4/g, 'a')
    .replace(/5/g, 's')
    .replace(/7/g, 't')
    .replace(/@/g, 'a')
    .replace(/\$/g, 's')
    .replace(/[^a-z]/g, '');
}

export interface DisplayNameValidationResult {
  readonly valid: boolean;
  readonly sanitized: string;
  readonly reason?:
    | 'empty'
    | 'too_long'
    | 'invalid_characters'
    | 'url_not_allowed'
    | 'phone_not_allowed'
    | 'profanity'
    | 'impersonation';
}

export function validateDisplayName(rawName: string): DisplayNameValidationResult {
  const sanitized = rawName.trim().replace(/\s+/g, ' ');
  if (sanitized.length === 0) {
    return { valid: false, sanitized, reason: 'empty' };
  }
  if (sanitized.length > LIMITS.maxDisplayNameLength) {
    return { valid: false, sanitized, reason: 'too_long' };
  }
  if (URL_PATTERN.test(sanitized)) {
    return { valid: false, sanitized, reason: 'url_not_allowed' };
  }
  const digitCount = (sanitized.match(/\d/g) ?? []).length;
  if (digitCount >= 7 || (digitCount >= 7 && PHONE_PATTERN.test(sanitized))) {
    return { valid: false, sanitized, reason: 'phone_not_allowed' };
  }
  if (!/^[A-Za-z0-9 _-]+$/.test(sanitized)) {
    return { valid: false, sanitized, reason: 'invalid_characters' };
  }
  for (const pattern of IMPERSONATION_PATTERNS) {
    if (pattern.test(sanitized)) {
      return { valid: false, sanitized, reason: 'impersonation' };
    }
  }
  const normalized = normalizeForProfanityCheck(sanitized);
  for (const word of PROFANITY_LIST) {
    if (normalized.includes(word)) {
      return { valid: false, sanitized, reason: 'profanity' };
    }
  }

  return { valid: true, sanitized };
}

function defaultPlayerPublic(uid: string, nowMs: number): PlayerPublicDoc {
  const suffix = String(
    Math.abs(
      uid.split('').reduce((acc, ch) => (acc * 31 + ch.charCodeAt(0)) | 0, 7),
    ) % 10000,
  ).padStart(4, '0');
  return {
    uid,
    displayName: `Player-${suffix}`,
    createdAt: nowMs,
    isBot: false,
    leaderboardOptOut: false,
    tier: 'bronze',
    avatarId: 'avatar_01',
  };
}

function defaultPlayerPrivate(uid: string): PlayerPrivateDoc {
  return {
    uid,
    consentState: 'unknown',
    banned: false,
  };
}

export async function handleSetDisplayName(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  rawDisplayName: unknown,
  nowMs: number = Date.now(),
): Promise<{ displayName: string; remainingToday: number }> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }
  if (typeof rawDisplayName !== 'string') {
    throw new HttpsError('invalid-argument', 'displayName must be a string.');
  }

  const priv = (await store.getPlayerPrivate(authUid)) ?? defaultPlayerPrivate(authUid);
  if (priv.banned) {
    throw new HttpsError('permission-denied', 'Account is restricted.');
  }

  const today = getUtcPlus7DateString(nowMs);
  const usedToday = priv.dailyNameChangeDate === today ? (priv.dailyNameChanges ?? 0) : 0;
  if (usedToday >= LIMITS.nameChangeDailyCap) {
    throw new HttpsError('resource-exhausted', 'Daily display name change limit reached.');
  }

  const validation = validateDisplayName(rawDisplayName);
  if (!validation.valid) {
    throw new HttpsError('invalid-argument', `Invalid display name: ${validation.reason}`);
  }

  const pub = (await store.getPlayerPublic(authUid)) ?? defaultPlayerPublic(authUid, nowMs);
  await store.setPlayerPublic({
    ...pub,
    displayName: validation.sanitized,
  });
  await store.setPlayerPrivate({
    ...priv,
    dailyNameChangeDate: today,
    dailyNameChanges: usedToday + 1,
  });

  return {
    displayName: validation.sanitized,
    remainingToday: LIMITS.nameChangeDailyCap - (usedToday + 1),
  };
}

export async function handleOptOutLeaderboard(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  optOut: unknown,
  nowMs: number = Date.now(),
): Promise<{ leaderboardOptOut: boolean; remainingToday: number }> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }
  if (typeof optOut !== 'boolean') {
    throw new HttpsError('invalid-argument', 'optOut must be a boolean.');
  }

  const priv = (await store.getPlayerPrivate(authUid)) ?? defaultPlayerPrivate(authUid);
  const today = getUtcPlus7DateString(nowMs);
  const usedToday = priv.dailyOptOutDate === today ? (priv.dailyOptOuts ?? 0) : 0;
  if (usedToday >= LIMITS.optOutDailyCap) {
    throw new HttpsError('resource-exhausted', 'Daily opt-out toggle limit reached.');
  }

  const pub = (await store.getPlayerPublic(authUid)) ?? defaultPlayerPublic(authUid, nowMs);
  await store.setPlayerPublic({
    ...pub,
    leaderboardOptOut: optOut,
  });
  await store.setPlayerPrivate({
    ...priv,
    dailyOptOutDate: today,
    dailyOptOuts: usedToday + 1,
  });

  return {
    leaderboardOptOut: optOut,
    remainingToday: LIMITS.optOutDailyCap - (usedToday + 1),
  };
}

export interface ReportPlayerRequest {
  targetUid: string;
  reason: 'inappropriate_name' | 'cheating' | 'other';
  details?: string;
}

const VALID_REPORT_REASONS: ReadonlySet<string> = new Set([
  'inappropriate_name',
  'cheating',
  'other',
]);

export async function handleReportPlayer(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  payload: unknown,
  nowMs: number = Date.now(),
): Promise<{ reportId: string; remainingToday: number }> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }
  if (!payload || typeof payload !== 'object') {
    throw new HttpsError('invalid-argument', 'Invalid report payload.');
  }

  const req = payload as Partial<ReportPlayerRequest>;
  if (typeof req.targetUid !== 'string' || req.targetUid.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'targetUid is required.');
  }
  if (req.targetUid === authUid) {
    throw new HttpsError('invalid-argument', 'Cannot report yourself.');
  }
  if (typeof req.reason !== 'string' || !VALID_REPORT_REASONS.has(req.reason)) {
    throw new HttpsError('invalid-argument', 'Invalid report reason.');
  }

  const priv = (await store.getPlayerPrivate(authUid)) ?? defaultPlayerPrivate(authUid);
  if (priv.banned) {
    throw new HttpsError('permission-denied', 'Account is restricted.');
  }

  const today = getUtcPlus7DateString(nowMs);
  const usedToday = priv.dailyReportDate === today ? (priv.dailyReports ?? 0) : 0;
  if (usedToday >= LIMITS.reportDailyCap) {
    throw new HttpsError('resource-exhausted', 'Daily report limit reached.');
  }

  const reportId = `rep_${nowMs}_${randomUUID().slice(0, 8)}`;
  const reportDoc: ReportDoc = {
    reportId,
    reporterUid: authUid,
    targetUid: req.targetUid.trim(),
    reason: req.reason as ReportDoc['reason'],
    details:
      typeof req.details === 'string' ? req.details.trim().slice(0, 200) : undefined,
    createdAt: nowMs,
    status: 'open',
  };

  await store.createReport(reportDoc);
  await store.setPlayerPrivate({
    ...priv,
    dailyReportDate: today,
    dailyReports: usedToday + 1,
  });

  return {
    reportId,
    remainingToday: LIMITS.reportDailyCap - (usedToday + 1),
  };
}

export const setDisplayName = onCall({ enforceAppCheck: true }, async (request) => {
  const store = new FirestoreLeaderboardStore(getFirestore());
  const data = request.data as { displayName?: unknown } | undefined;
  return handleSetDisplayName(store, request.auth?.uid, data?.displayName);
});

export const optOutLeaderboard = onCall({ enforceAppCheck: true }, async (request) => {
  const store = new FirestoreLeaderboardStore(getFirestore());
  const data = request.data as { optOut?: unknown } | undefined;
  return handleOptOutLeaderboard(store, request.auth?.uid, data?.optOut);
});

export const reportPlayer = onCall({ enforceAppCheck: true }, async (request) => {
  const store = new FirestoreLeaderboardStore(getFirestore());
  return handleReportPlayer(store, request.auth?.uid, request.data);
});
