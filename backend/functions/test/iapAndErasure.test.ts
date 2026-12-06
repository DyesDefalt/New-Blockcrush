import { describe, expect, it, vi } from 'vitest';
import type { Firestore, Transaction } from 'firebase-admin/firestore';
import { handleDeleteUserData } from '../src/deleteUserData';
import { handleClaimPendingSeasonRewards } from '../src/finalizeSeason';
import {
  ALLOWED_PLAY_PRODUCT_IDS,
  CONSUMABLE_PLAY_PRODUCT_IDS,
  EXPECTED_PACKAGE_NAME,
  FirestoreIapReceiptStore,
  InMemoryIapReceiptStore,
  NON_CONSUMABLE_PLAY_PRODUCT_IDS,
  PlayPurchaseVerifier,
  createProductionPlayVerifier,
  handleVerifyPlayPurchase,
  hashPurchaseToken,
  isConsumableProductId,
} from '../src/iap';
import * as functionsIndex from '../src/index';
import {
  BitMask64,
  BoardModel,
  DeterministicRng,
  PieceGenerator,
  ScoreCalculator,
  computeDailySeed,
} from '../src/replayValidator';
import {
  FirestoreLeaderboardStore,
  FirestoreTxStore,
  InMemoryLeaderboardStore,
  assertNoUndefinedProperties,
} from '../src/store';
import { handleSubmitRun } from '../src/submitRun';
import { FUNCTIONS_REGION, GameMode, ReplayPlacement } from '../src/types';

function simulateRun(seedHex: string, mode: GameMode, maxPlacements = 10) {
  const board = new BoardModel();
  const rng = new DeterministicRng(BitMask64.fromHex(seedHex));
  let score = 0;
  let lines = 0;
  let streak = 0;
  let noClearStreak = 0;
  let consecutivePityCount = 0;
  const placements: ReplayPlacement[] = [];

  let gen = PieceGenerator.generateTray(board, rng, score, mode, noClearStreak, consecutivePityCount);
  if (gen.appliedSoftPity) consecutivePityCount += 1;
  let tray = gen.slots;

  for (let step = 0; step < maxPlacements; step++) {
    let placed = false;
    for (let t = 0; t < 3; t++) {
      const slot = tray[t];
      if (!slot) continue;
      const variant = slot.piece.variants[slot.variantIndex];
      outer: for (let y = 0; y <= 8 - variant.height; y++) {
        for (let x = 0; x <= 8 - variant.width; x++) {
          if (board.canPlaceVariantAt(variant, x, y)) {
            board.place(variant, x, y, slot.colorId);
            placements.push({
              trayIndex: t,
              pieceId: slot.piece.id,
              variantIndex: slot.variantIndex,
              x,
              y,
            });
            tray[t] = null;
            const clear = board.clearFullLines();
            if (clear.lineCount > 0) {
              const res = ScoreCalculator.compute({
                cellsCleared: clear.cellCount,
                linesCleared: clear.lineCount,
                previousScore: score,
                previousStreak: streak,
                boardEmptyAfter: clear.boardEmptyAfter,
              });
              score = res.newScore;
              streak = res.newStreak;
              lines += clear.lineCount;
              noClearStreak = 0;
              consecutivePityCount = 0;
            } else {
              streak = 0;
              noClearStreak += 1;
            }
            if (tray.every((s) => s === null)) {
              gen = PieceGenerator.generateTray(
                board,
                rng,
                score,
                mode,
                noClearStreak,
                consecutivePityCount,
              );
              if (gen.appliedSoftPity) consecutivePityCount += 1;
              tray = gen.slots;
            }
            placed = true;
            break outer;
          }
        }
      }
      if (placed) break;
    }
    if (!placed) break;
  }

  return {
    mode,
    seedHex: BitMask64.fromHex(seedHex).toHex(),
    placements,
    rescueAfterPlacementIndices: [] as number[],
    score,
    lines,
    rescues: 0,
    durationMs: 30_000,
  };
}

describe('verifyPlayPurchase (RT-02 Fail-Closed Play Billing Verification)', () => {
  const NOW_MS = Date.UTC(2026, 11, 9, 5, 0, 0);

  it('cleanly partitions the 9 Play SKUs into 6 non-consumables and 3 consumables with zero overlap', () => {
    expect(NON_CONSUMABLE_PLAY_PRODUCT_IDS.size).toBe(6);
    expect(CONSUMABLE_PLAY_PRODUCT_IDS.size).toBe(3);
    expect(ALLOWED_PLAY_PRODUCT_IDS.size).toBe(9);

    for (const sku of [
      'remove_ads',
      'remove_ads_bundle',
      'theme_sunset',
      'theme_neon',
      'theme_bundle',
      'starter_pack',
    ]) {
      expect(NON_CONSUMABLE_PLAY_PRODUCT_IDS.has(sku)).toBe(true);
      expect(isConsumableProductId(sku)).toBe(false);
    }
    for (const sku of ['coins_500', 'coins_1500', 'coins_4000']) {
      expect(CONSUMABLE_PLAY_PRODUCT_IDS.has(sku)).toBe(true);
      expect(isConsumableProductId(sku)).toBe(true);
    }
  });

  it('FAILS CLOSED when Play Developer API credentials are not configured', async () => {
    const receiptStore = new InMemoryIapReceiptStore();
    expect(createProductionPlayVerifier(undefined)).toBeNull();
    expect(createProductionPlayVerifier('')).toBeNull();
    expect(createProductionPlayVerifier('{"not":"valid"}')).toBeNull();

    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: null,
        authUid: 'u1',
        rawData: {
          productId: 'coins_500',
          purchaseToken: 'tok_unconfigured_123',
          packageName: EXPECTED_PACKAGE_NAME,
        },
        nowMs: NOW_MS,
      }),
    ).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'Play Billing verification is not configured.',
    });
    expect(receiptStore.receipts.size).toBe(0);
  });

  it('validates auth, SKU allowlist (all 9 SKUs), purchaseToken, and packageName', async () => {
    const receiptStore = new InMemoryIapReceiptStore();
    const okVerifier: PlayPurchaseVerifier = {
      verifyProductPurchase: vi.fn(async () => ({
        valid: true,
        purchaseState: 0,
        consumptionState: 0,
        orderId: 'GPA.1234-5678',
      })),
    };

    expect(ALLOWED_PLAY_PRODUCT_IDS.size).toBe(9);

    // Unauthenticated
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: okVerifier,
        authUid: undefined,
        rawData: { productId: 'coins_500', purchaseToken: 'tok1' },
      }),
    ).rejects.toMatchObject({ code: 'unauthenticated' });

    // Disallowed SKU
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: okVerifier,
        authUid: 'u1',
        rawData: { productId: 'coins_999999', purchaseToken: 'tok1' },
      }),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    // Empty token
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: okVerifier,
        authUid: 'u1',
        rawData: { productId: 'coins_500', purchaseToken: '   ' },
      }),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    // Wrong packageName
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: okVerifier,
        authUid: 'u1',
        rawData: {
          productId: 'coins_500',
          purchaseToken: 'tok1',
          packageName: 'com.spoofed.app',
        },
      }),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    // All 9 allowlisted SKUs succeed with distinct tokens
    let i = 0;
    for (const sku of ALLOWED_PLAY_PRODUCT_IDS) {
      i += 1;
      const res = await handleVerifyPlayPurchase({
        receiptStore,
        verifier: okVerifier,
        authUid: 'u1',
        rawData: {
          productId: sku,
          purchaseToken: `token_sku_${i}`,
          packageName: EXPECTED_PACKAGE_NAME,
        },
        nowMs: NOW_MS,
      });
      expect(res.verified).toBe(true);
      expect(res.alreadyClaimed).toBe(false);
      expect(res.productId).toBe(sku);
    }
  });

  it('allows non-consumable restores across same and different anonymous UIDs (reinstall / new device) and records audit fields', async () => {
    const receiptStore = new InMemoryIapReceiptStore();
    const verifier: PlayPurchaseVerifier = {
      verifyProductPurchase: vi.fn(async () => ({
        valid: true,
        purchaseState: 0,
        orderId: 'GPA.9999-0001',
      })),
    };

    const token = 'play-purchase-token-nonconsumable-xyz';
    const expectedHash = hashPurchaseToken(token);

    // 1. Initial purchase by original anonymous UID
    const first = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-anon-original',
      rawData: { productId: 'remove_ads', purchaseToken: token },
      nowMs: NOW_MS,
    });
    expect(first).toEqual({
      verified: true,
      alreadyClaimed: false,
      productId: 'remove_ads',
      orderId: 'GPA.9999-0001',
    });
    expect(receiptStore.receipts.get(expectedHash)?.uid).toBe('u-anon-original');

    // 2. Same-UID retry / restore -> verified: true, alreadyClaimed: true, restored: true
    const sameUidRestore = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-anon-original',
      rawData: { productId: 'remove_ads', purchaseToken: token },
      nowMs: NOW_MS + 5_000,
    });
    expect(sameUidRestore).toEqual({
      verified: true,
      alreadyClaimed: true,
      restored: true,
      productId: 'remove_ads',
      orderId: 'GPA.9999-0001',
    });
    expect(receiptStore.receipts.get(expectedHash)?.lastRestoredByUid).toBe('u-anon-original');
    expect(receiptStore.receipts.get(expectedHash)?.lastRestoredAt).toBe(NOW_MS + 5_000);

    // 3. Reinstall / new device with a DIFFERENT anonymous UID -> ALLOWED restore when Play confirms purchaseState === 0
    const reinstallRestore = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-anon-reinstalled',
      rawData: { productId: 'remove_ads', purchaseToken: token },
      nowMs: NOW_MS + 10_000,
    });
    expect(reinstallRestore).toEqual({
      verified: true,
      alreadyClaimed: true,
      restored: true,
      productId: 'remove_ads',
      orderId: 'GPA.9999-0001',
    });
    // Preserves original owner uid and records latest restore audit metadata
    expect(receiptStore.receipts.get(expectedHash)?.uid).toBe('u-anon-original');
    expect(receiptStore.receipts.get(expectedHash)?.lastRestoredByUid).toBe('u-anon-reinstalled');
    expect(receiptStore.receipts.get(expectedHash)?.lastRestoredAt).toBe(NOW_MS + 10_000);

    // 4. starter_pack is also treated as a non-consumable restorable across reinstalls (with alreadyClaimed: true)
    const starterFirst = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-starter-1',
      rawData: { productId: 'starter_pack', purchaseToken: 'tok-starter-pack' },
      nowMs: NOW_MS,
    });
    expect(starterFirst.verified).toBe(true);
    expect(starterFirst.alreadyClaimed).toBe(false);

    const starterRestore = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-starter-reinstalled',
      rawData: { productId: 'starter_pack', purchaseToken: 'tok-starter-pack' },
      nowMs: NOW_MS + 20_000,
    });
    expect(starterRestore).toEqual({
      verified: true,
      alreadyClaimed: true,
      restored: true,
      productId: 'starter_pack',
      orderId: 'GPA.9999-0001',
    });
  });

  it('enforces unconsumed state and rejects same-UID AND cross-UID replay for consumables', async () => {
    const receiptStore = new InMemoryIapReceiptStore();
    const unconsumedVerifier: PlayPurchaseVerifier = {
      verifyProductPurchase: vi.fn(async () => ({
        valid: true,
        purchaseState: 0,
        consumptionState: 0,
        orderId: 'GPA.5555-0001',
      })),
    };

    const token = 'play-consumable-token-coins-500';
    // 1. First claim of unconsumed consumable succeeds
    const first = await handleVerifyPlayPurchase({
      receiptStore,
      verifier: unconsumedVerifier,
      authUid: 'u-buyer',
      rawData: { productId: 'coins_500', purchaseToken: token },
      nowMs: NOW_MS,
    });
    expect(first).toEqual({
      verified: true,
      alreadyClaimed: false,
      productId: 'coins_500',
      orderId: 'GPA.5555-0001',
    });

    // 2. Same-UID replay of consumable MUST reject with already-exists
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: unconsumedVerifier,
        authUid: 'u-buyer',
        rawData: { productId: 'coins_500', purchaseToken: token },
        nowMs: NOW_MS + 5_000,
      }),
    ).rejects.toMatchObject({
      code: 'already-exists',
      message: 'Consumable receipt has already been claimed.',
    });

    // 3. Different-UID replay of consumable MUST also reject with already-exists
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier: unconsumedVerifier,
        authUid: 'u-other',
        rawData: { productId: 'coins_500', purchaseToken: token },
        nowMs: NOW_MS + 10_000,
      }),
    ).rejects.toMatchObject({
      code: 'already-exists',
      message: 'Consumable receipt has already been claimed.',
    });

    // 4. Consumable reported by Google Play as already consumed (consumptionState === 1) MUST be rejected before storing
    const consumedVerifier: PlayPurchaseVerifier = {
      verifyProductPurchase: vi.fn(async () => ({
        valid: true,
        purchaseState: 0,
        consumptionState: 1,
        orderId: 'GPA.5555-0002',
      })),
    };
    const consumedRes = await handleVerifyPlayPurchase({
      receiptStore,
      verifier: consumedVerifier,
      authUid: 'u-buyer',
      rawData: { productId: 'coins_1500', purchaseToken: 'tok-already-consumed' },
      nowMs: NOW_MS + 15_000,
    });
    expect(consumedRes).toEqual({
      verified: false,
      alreadyClaimed: true,
      productId: 'coins_1500',
      reason: 'consumable_already_consumed',
    });
    expect(receiptStore.receipts.has(hashPurchaseToken('tok-already-consumed'))).toBe(false);
  });

  it('returns verified: false and stores no receipt when Play API reports pending or canceled', async () => {
    const receiptStore = new InMemoryIapReceiptStore();
    const pendingVerifier: PlayPurchaseVerifier = {
      verifyProductPurchase: vi.fn(async () => ({
        valid: false,
        purchaseState: 2,
        reason: 'purchase_state_2',
      })),
    };

    const res = await handleVerifyPlayPurchase({
      receiptStore,
      verifier: pendingVerifier,
      authUid: 'u1',
      rawData: { productId: 'coins_1500', purchaseToken: 'tok_pending' },
      nowMs: NOW_MS,
    });
    expect(res.verified).toBe(false);
    expect(res.alreadyClaimed).toBe(false);
    expect(res.reason).toBe('purchase_state_2');
    expect(receiptStore.receipts.size).toBe(0);
  });
});

describe('deleteUserData (RT-04 Complete Server & Auth Erasure)', () => {
  const NOW_MS = Date.UTC(2026, 11, 9, 5, 0, 0);

  it('rejects unauthenticated requests', async () => {
    const store = new InMemoryLeaderboardStore();
    const deleteAuthUser = vi.fn(async () => undefined);
    await expect(
      handleDeleteUserData({ store, authUid: null, deleteAuthUser, nowMs: NOW_MS }),
    ).rejects.toMatchObject({ code: 'unauthenticated' });
    expect(deleteAuthUser).not.toHaveBeenCalled();
  });

  it('erases all collections and Firebase Auth for non-banned user without touching other users', async () => {
    const store = new InMemoryLeaderboardStore();
    const deleteAuthUser = vi.fn(async () => undefined);

    // Seed target user u-erase and bystander u-keep
    for (const uid of ['u-erase', 'u-keep']) {
      await store.setPlayerPublic({
        uid,
        displayName: `Name-${uid}`,
        createdAt: NOW_MS,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'gold',
        avatarId: 'avatar_01',
      });
      await store.setPlayerPrivate({
        uid,
        consentState: 'accepted',
        banned: false,
        coinsAwardedTotal: 300,
        awardedSeasons: ['2026-W49'],
      });
      await store.setLeagueEntry({
        entryId: `2026-W50_${uid}`,
        seasonId: '2026-W50',
        cohortId: '2026-W50_gold_1',
        uid,
        mode: 'classic',
        score: 12_000,
        lines: 30,
        rescues: 0,
        durationMs: 60_000,
        submittedAt: NOW_MS,
        replayHash: 'h',
        replayStatus: 'verified',
        replayValidated: true,
        isBot: false,
        flagged: false,
      });
      await store.setDailyEntry({
        date: '2026-12-09',
        uid,
        score: 9_000,
        lines: 20,
        rescues: 0,
        submittedAt: NOW_MS,
        replayHash: 'dh',
        replayStatus: 'verified',
        replayValidated: true,
        isBot: false,
        flagged: false,
      });
      await store.savePrivateReplay({
        entryId: `2026-W50_${uid}`,
        uid,
        submittedAt: NOW_MS,
        seedHex: '0000000000000001',
        mode: 'classic',
        placements: [],
        rescueAfterPlacementIndices: [],
        score: 12_000,
        lines: 30,
        rescues: 0,
      });
      await store.setPendingSeasonReward({
        seasonId: '2026-W49',
        uid,
        tier: 'gold',
        newTier: 'platinum',
        tierOutcome: 'promoted',
        rank: 2,
        coins: 300,
        seasonTop3Badge: true,
        seasonTop10Particles: true,
        claimed: false,
        awardedAt: NOW_MS,
      });
    }

    const res = await handleDeleteUserData({
      store,
      authUid: 'u-erase',
      deleteAuthUser,
      nowMs: NOW_MS + 1000,
    });

    expect(res.deleted).toBe(true);
    expect(res.ok).toBe(true);
    expect(res.authDeleted).toBe(true);
    expect(res.retainedBanRecord).toBe(false);
    expect(res.summary).toEqual({
      deletedPlayerPublic: true,
      deletedLeagueEntries: 1,
      deletedDailyEntries: 1,
      deletedPrivateReplays: 1,
      deletedPendingRewards: 1,
      playerPrivateAction: 'deleted',
    });
    expect(deleteAuthUser).toHaveBeenCalledTimes(1);
    expect(deleteAuthUser).toHaveBeenCalledWith('u-erase');

    // Verify u-erase data completely removed
    expect(await store.getPlayerPublic('u-erase')).toBeNull();
    expect(store.playersPrivate.has('u-erase')).toBe(false);
    expect(await store.getLeagueEntry('2026-W50_u-erase')).toBeNull();
    expect(await store.getDailyEntry('2026-12-09', 'u-erase')).toBeNull();
    expect(await store.getPrivateReplay('2026-W50_u-erase')).toBeNull();
    expect(await store.listUnclaimedPendingSeasonRewards('u-erase')).toHaveLength(0);

    // Verify bystander u-keep data untouched
    expect(await store.getPlayerPublic('u-keep')).not.toBeNull();
    expect(store.playersPrivate.has('u-keep')).toBe(true);
    expect(await store.getLeagueEntry('2026-W50_u-keep')).not.toBeNull();
    expect(await store.getDailyEntry('2026-12-09', 'u-keep')).not.toBeNull();
    expect(await store.getPrivateReplay('2026-W50_u-keep')).not.toBeNull();
    expect(await store.listUnclaimedPendingSeasonRewards('u-keep')).toHaveLength(1);
  });

  it('scrubs players_private/{uid} to ONLY { banned: true, scrubbed: true, deletedAt } for banned users', async () => {
    const store = new InMemoryLeaderboardStore();
    const deleteAuthUser = vi.fn(async () => undefined);

    await store.setPlayerPublic({
      uid: 'u-banned',
      displayName: 'BadActor',
      createdAt: NOW_MS,
      isBot: false,
      leaderboardOptOut: false,
      tier: 'bronze',
      avatarId: 'avatar_01',
    });
    await store.setPlayerPrivate({
      uid: 'u-banned',
      consentState: 'accepted',
      banned: true,
      banReason: 'Repeated tampered replays',
      dailySubmitCount: 5,
    });

    const deleteAt = NOW_MS + 5_000;
    const res = await handleDeleteUserData({
      store,
      authUid: 'u-banned',
      deleteAuthUser,
      nowMs: deleteAt,
    });

    expect(res.deleted).toBe(true);
    expect(res.retainedBanRecord).toBe(true);
    expect(res.summary.playerPrivateAction).toBe('scrubbed_banned');
    expect(deleteAuthUser).toHaveBeenCalledWith('u-banned');

    expect(await store.getPlayerPublic('u-banned')).toBeNull();
    // Exact minimal keys retained — zero PII or banReason!
    const rawPriv = store.playersPrivate.get('u-banned');
    expect(rawPriv).toEqual({
      banned: true,
      scrubbed: true,
      deletedAt: deleteAt,
    });
    expect(Object.keys(rawPriv as Record<string, unknown>).sort()).toEqual([
      'banned',
      'deletedAt',
      'scrubbed',
    ]);
  });
});

describe('FirestoreTxStore transactional reads-before-writes enforcement (RT-06)', () => {
  const BASE_NOW_MS = Date.UTC(2026, 11, 9, 5, 0, 0);

  /**
   * Minimal strict Firestore mock that enforces real Firestore transaction semantics:
   * - Throws if any `tx.get` or `tx.getAll` is called AFTER a write (`tx.set`/`tx.update`/`tx.delete`/`tx.create`)!
   * - Tracks all operations performed via `tx` vs non-transactional `db`.
   */
  function createStrictMockFirestore() {
    const docs = new Map<string, Record<string, unknown>>();
    const txLog: string[] = [];
    let insideTx = false;
    let directWritesDuringTx = 0;

    function applyWrite(path: string, data: Record<string, unknown>, merge: boolean) {
      // Strictly mirror live Firestore Admin SDK rejecting undefined values!
      assertNoUndefinedProperties(data, path);
      const prev = merge ? (docs.get(path) ?? {}) : {};
      const next: Record<string, unknown> = { ...prev };
      for (const [k, v] of Object.entries(data)) {
        if (
          v &&
          typeof v === 'object' &&
          'constructor' in v &&
          v.constructor?.name === 'NumericIncrementTransform'
        ) {
          const operand = (v as { operand?: number }).operand ?? 1;
          next[k] = (typeof next[k] === 'number' ? next[k] : 0) + operand;
        } else {
          next[k] = v;
        }
      }
      docs.set(path, next);
    }

    function makeDocRef(path: string) {
      return {
        id: path.split('/').pop()!,
        path,
        collection(sub: string) {
          return makeCollectionRef(`${path}/${sub}`);
        },
        async get() {
          const d = docs.get(path);
          return { id: path.split('/').pop()!, exists: d !== undefined, data: () => d };
        },
        async set(data: Record<string, unknown>, opts?: { merge?: boolean }) {
          if (insideTx) directWritesDuringTx += 1;
          applyWrite(path, data, Boolean(opts?.merge));
        },
        async update(data: Record<string, unknown>) {
          if (insideTx) directWritesDuringTx += 1;
          applyWrite(path, data, true);
        },
        async delete() {
          if (insideTx) directWritesDuringTx += 1;
          docs.delete(path);
        },
      };
    }

    interface QueryFilter {
      field: string;
      op: string;
      val: unknown;
    }

    function makeQuery(
      prefix: string,
      filters: QueryFilter[] = [],
      limitN?: number,
    ) {
      function runMatch() {
        const matched: Array<{ id: string; data: () => Record<string, unknown> }> = [];
        for (const [k, v] of docs.entries()) {
          if (!k.startsWith(`${prefix}/`)) continue;
          const rest = k.slice(prefix.length + 1);
          if (rest.includes('/')) continue;
          let ok = true;
          for (const f of filters) {
            const fv = v[f.field];
            if (f.op === '==' && fv !== f.val) ok = false;
            if (f.op === '<' && !(typeof fv === 'number' && typeof f.val === 'number' && fv < f.val)) {
              ok = false;
            }
            if (f.op === '>' && !(typeof fv === 'number' && typeof f.val === 'number' && fv > f.val)) {
              ok = false;
            }
          }
          if (ok) {
            matched.push({ id: rest, data: () => v });
          }
        }
        return matched;
      }

      const q = {
        _prefix: prefix,
        _filters: filters,
        _limitN: limitN,
        where(field: string, op: string, val: unknown) {
          return makeQuery(prefix, [...filters, { field, op, val }], limitN);
        },
        orderBy() {
          return makeQuery(prefix, filters, limitN);
        },
        limit(n: number) {
          return makeQuery(prefix, filters, n);
        },
        count() {
          return {
            async get() {
              const matched = runMatch();
              return { data: () => ({ count: matched.length }) };
            },
          };
        },
        async get() {
          const matched = runMatch();
          const sliced = limitN !== undefined ? matched.slice(0, limitN) : matched;
          return { empty: sliced.length === 0, size: sliced.length, docs: sliced };
        },
      };
      return q;
    }

    function makeCollectionRef(prefix: string) {
      const base = makeQuery(prefix);
      return {
        ...base,
        doc(id: string) {
          return makeDocRef(`${prefix}/${id}`);
        },
      };
    }

    const db = {
      collection(name: string) {
        return makeCollectionRef(name);
      },
      async getAll(...refs: Array<{ path: string }>) {
        return refs.map((r) => {
          const d = docs.get(r.path);
          return { id: r.path.split('/').pop()!, exists: d !== undefined, data: () => d };
        });
      },
      async runTransaction<T>(fn: (tx: Transaction) => Promise<T>): Promise<T> {
        let sawWrite = false;
        insideTx = true;
        const tx = {
          async get(target: { path?: string; get: () => Promise<unknown> }) {
            if (sawWrite) {
              throw new Error('FIRESTORE_TX_VIOLATION: read executed after write!');
            }
            txLog.push(`tx.get:${target.path ?? 'query'}`);
            return target.get();
          },
          async getAll(...refs: Array<{ path: string }>) {
            if (sawWrite) {
              throw new Error('FIRESTORE_TX_VIOLATION: getAll executed after write!');
            }
            txLog.push(`tx.getAll:${refs.length}`);
            return refs.map((r) => {
              const d = docs.get(r.path);
              return { id: r.path.split('/').pop()!, exists: d !== undefined, data: () => d };
            });
          },
          set(ref: { path: string }, data: Record<string, unknown>, opts?: { merge?: boolean }) {
            sawWrite = true;
            txLog.push(`tx.set:${ref.path}`);
            applyWrite(ref.path, data, Boolean(opts?.merge));
            return tx;
          },
          create(ref: { path: string }, data: Record<string, unknown>) {
            sawWrite = true;
            txLog.push(`tx.create:${ref.path}`);
            applyWrite(ref.path, data, false);
            return tx;
          },
          update(ref: { path: string }, data: Record<string, unknown>) {
            sawWrite = true;
            txLog.push(`tx.update:${ref.path}`);
            applyWrite(ref.path, data, true);
            return tx;
          },
          delete(ref: { path: string }) {
            sawWrite = true;
            txLog.push(`tx.delete:${ref.path}`);
            docs.delete(ref.path);
            return tx;
          },
        } as unknown as Transaction;

        try {
          return await fn(tx);
        } finally {
          insideTx = false;
        }
      },
    } as unknown as Firestore;

    return { db, docs, txLog, getDirectWritesDuringTx: () => directWritesDuringTx };
  }

  it('passes a real FirestoreTxStore bound to tx and observes strict reads-before-writes and zero-undefined payloads for classic, daily, IAP, and reward claims', async () => {
    const mock = createStrictMockFirestore();
    const store = new FirestoreLeaderboardStore(mock.db);

    // Verify runTransaction passes a FirestoreTxStore (NOT `this`!)
    let receivedTxStore: unknown;
    await store.runTransaction(async (txStore) => {
      receivedTxStore = txStore;
    });
    expect(receivedTxStore).toBeInstanceOf(FirestoreTxStore);
    expect(receivedTxStore).not.toBe(store);

    // 1. Classic submitRun executes cleanly through FirestoreTxStore with strict reads-before-writes
    const classicRun = simulateRun('000000000000002a', 'classic', 12);
    const classicRes = await handleSubmitRun(store, 'u-tx-1', classicRun, BASE_NOW_MS);
    expect(classicRes.accepted).toBe(true);
    expect(classicRes.replayStatus).toBe('verified');
    expect(mock.getDirectWritesDuringTx()).toBe(0);
    expect(mock.txLog.some((op) => op.startsWith('tx.get:players_private/u-tx-1'))).toBe(true);
    expect(mock.txLog.some((op) => op.startsWith('tx.set:entries/'))).toBe(true);

    // 2. Daily submitRun executes cleanly through FirestoreTxStore and atomically increments daily/{date}.entryCount
    const date = '2026-12-09';
    const dailySeed = computeDailySeed(date).toHex();
    const dailyRun = simulateRun(dailySeed, 'daily_scored', 10);
    const dailyRes = await handleSubmitRun(
      store,
      'u-tx-1',
      { ...dailyRun, date },
      BASE_NOW_MS + 40_000,
    );
    expect(dailyRes.accepted).toBe(true);
    expect(mock.getDirectWritesDuringTx()).toBe(0);
    expect(mock.txLog.some((op) => op === `tx.set:daily/${date}`)).toBe(true);
    expect(await store.getDailyEntryCount(date)).toBe(1);

    // 3. claimPendingSeasonRewards executes reads-before-writes transactionally
    await store.setPendingSeasonReward({
      seasonId: '2026-W49',
      uid: 'u-tx-1',
      tier: 'bronze',
      newTier: 'silver',
      tierOutcome: 'promoted',
      rank: 1,
      coins: 150,
      seasonTop3Badge: true,
      seasonTop10Particles: true,
      claimed: false,
      awardedAt: BASE_NOW_MS,
    });
    const claimed = await handleClaimPendingSeasonRewards(store, 'u-tx-1', BASE_NOW_MS + 80_000);
    expect(claimed.claimedCoins).toBe(150);
    expect(claimed.rewards).toHaveLength(1);
    expect(mock.getDirectWritesDuringTx()).toBe(0);
    expect(
      mock.txLog.some((op) => op === 'tx.update:players_private/u-tx-1/pending_rewards/2026-W49'),
    ).toBe(true);

    // 4. FirestoreIapReceiptStore handles non-consumable cross-UID restore and consumable replay cleanly
    const iapStore = new FirestoreIapReceiptStore(mock.db);
    const verifier: PlayPurchaseVerifier = {
      verifyProductPurchase: vi.fn(async () => ({
        valid: true,
        purchaseState: 0,
        consumptionState: 0,
      })),
    };
    const firstNonCons = await handleVerifyPlayPurchase({
      receiptStore: iapStore,
      verifier,
      authUid: 'u-orig',
      rawData: { productId: 'theme_neon', purchaseToken: 'tok-fs-neon' },
      nowMs: BASE_NOW_MS,
    });
    expect(firstNonCons).toEqual({
      verified: true,
      alreadyClaimed: false,
      productId: 'theme_neon',
    });

    const restoredNonCons = await handleVerifyPlayPurchase({
      receiptStore: iapStore,
      verifier,
      authUid: 'u-reinstalled',
      rawData: { productId: 'theme_neon', purchaseToken: 'tok-fs-neon' },
      nowMs: BASE_NOW_MS + 5_000,
    });
    expect(restoredNonCons).toEqual({
      verified: true,
      alreadyClaimed: true,
      restored: true,
      productId: 'theme_neon',
    });
    const storedDoc = mock.docs.get(`iap_receipts/${hashPurchaseToken('tok-fs-neon')}`);
    expect(storedDoc?.uid).toBe('u-orig');
    expect(storedDoc?.lastRestoredByUid).toBe('u-reinstalled');
    expect(storedDoc?.lastRestoredAt).toBe(BASE_NOW_MS + 5_000);

    await handleVerifyPlayPurchase({
      receiptStore: iapStore,
      verifier,
      authUid: 'u-orig',
      rawData: { productId: 'coins_4000', purchaseToken: 'tok-fs-coins' },
      nowMs: BASE_NOW_MS,
    });
    await expect(
      handleVerifyPlayPurchase({
        receiptStore: iapStore,
        verifier,
        authUid: 'u-orig',
        rawData: { productId: 'coins_4000', purchaseToken: 'tok-fs-coins' },
        nowMs: BASE_NOW_MS + 1_000,
      }),
    ).rejects.toMatchObject({ code: 'already-exists' });
  });
});

describe('Cloud Functions explicit region configuration (RT-01)', () => {
  it('exports all v2 callables and scheduled functions pinned explicitly to asia-southeast2', () => {
    const expectedFunctions = [
      'submitRun',
      'getLeaderboard',
      'finalizeSeason',
      'claimPendingSeasonRewards',
      'seedPacers',
      'setDisplayName',
      'optOutLeaderboard',
      'reportPlayer',
      'verifyPlayPurchase',
      'deleteUserData',
    ] as const;

    for (const fnName of expectedFunctions) {
      const fn = (functionsIndex as Record<string, { __endpoint?: { region?: string[] } }>)[
        fnName
      ];
      expect(fn, `Missing export ${fnName}`).toBeDefined();
      expect(fn.__endpoint?.region, `${fnName} missing explicit region`).toEqual([FUNCTIONS_REGION]);
    }
  });
});
