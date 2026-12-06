import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteApp, getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { handleGetLeaderboard } from '../src/getLeaderboard';
import { FirestoreIapReceiptStore, handleVerifyPlayPurchase } from '../src/iap';
import { handleReportPlayer } from '../src/moderation';
import { FirestoreLeaderboardStore } from '../src/store';

const PROJECT_ID = 'kubosnap-rules-test';
const RULES_PATH = resolve(__dirname, '../../../firestore.rules');

describe('Firestore Security Rules (No-Mixed-Content & Zero Client Writes)', () => {
  let testEnv: RulesTestEnvironment;

  beforeAll(async () => {
    const rules = readFileSync(RULES_PATH, 'utf8');
    testEnv = await initializeTestEnvironment({
      projectId: PROJECT_ID,
      firestore: {
        rules,
        host: process.env.FIRESTORE_EMULATOR_HOST?.split(':')[0] ?? '127.0.0.1',
        port: Number(process.env.FIRESTORE_EMULATOR_HOST?.split(':')[1] ?? 8080),
      },
    });
  });

  beforeEach(async () => {
    await testEnv.clearFirestore();
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.doc('players/u1').set({
        displayName: 'Player-0001',
        isBot: false,
        leaderboardOptOut: false,
        tier: 'bronze',
        avatarId: 'avatar_01',
      });
      await db.doc('entries/2026-W50_u1').set({
        seasonId: '2026-W50',
        cohortId: '2026-W50_bronze_1',
        uid: 'u1',
        score: 1200,
      });
      await db.doc('seasons/2026-W50').set({ status: 'active' });
      await db.doc('cohorts/2026-W50_bronze_1').set({ seasonId: '2026-W50', tier: 'bronze' });
      await db.doc('daily/2026-12-09/entries/u1').set({ date: '2026-12-09', uid: 'u1', score: 900 });
      await db.doc('bans/u2').set({ reason: 'cheat', permanent: true });
      await db.doc('reports/rep1').set({ reporterUid: 'u1', targetUid: 'u2', reason: 'cheating' });
      await db.doc('players_private/u1').set({ banned: false, consentState: 'accepted' });
      await db.doc('replays_private/2026-W50_u1').set({ seedHex: '0000000000000001' });
      await db.doc('season_locks/2026-W50').set({ status: 'completed' });
      await db.doc('rate_limits/u1').set({ count: 1 });
    });
  });

  afterAll(async () => {
    if (testEnv) {
      await testEnv.cleanup();
    }
    for (const app of getApps()) {
      await deleteApp(app);
    }
  });

  it('denies unauthenticated reads on every collection', async () => {
    const unauthDb = testEnv.unauthenticatedContext().firestore();
    await assertFails(unauthDb.doc('players/u1').get());
    await assertFails(unauthDb.doc('entries/2026-W50_u1').get());
    await assertFails(unauthDb.doc('seasons/2026-W50').get());
    await assertFails(unauthDb.doc('cohorts/2026-W50_bronze_1').get());
    await assertFails(unauthDb.doc('daily/2026-12-09/entries/u1').get());
  });

  it('allows authenticated reads on public leaderboard collections', async () => {
    const authDb = testEnv.authenticatedContext('u1').firestore();
    await assertSucceeds(authDb.doc('players/u1').get());
    await assertSucceeds(authDb.doc('entries/2026-W50_u1').get());
    await assertSucceeds(authDb.doc('seasons/2026-W50').get());
    await assertSucceeds(authDb.doc('cohorts/2026-W50_bronze_1').get());
    await assertSucceeds(authDb.doc('daily/2026-12-09/entries/u1').get());
  });

  it('denies ALL client writes on every collection (authenticated & unauthenticated)', async () => {
    const authDb = testEnv.authenticatedContext('u1').firestore();
    const unauthDb = testEnv.unauthenticatedContext().firestore();

    const targets = [
      'players/u1',
      'entries/2026-W50_u1',
      'seasons/2026-W50',
      'cohorts/2026-W50_bronze_1',
      'daily/2026-12-09/entries/u1',
      'bans/u1',
      'reports/rep2',
      'players_private/u1',
      'replays_private/2026-W50_u1',
      'season_locks/2026-W50',
      'rate_limits/u1',
    ];

    for (const path of targets) {
      await assertFails(authDb.doc(path).set({ tampered: true }));
      await assertFails(unauthDb.doc(path).set({ tampered: true }));
    }
  });

  it('denies all reads and writes on admin-only collections', async () => {
    const authDb = testEnv.authenticatedContext('u1').firestore();
    const adminPaths = [
      'bans/u2',
      'reports/rep1',
      'players_private/u1',
      'replays_private/2026-W50_u1',
      'season_locks/2026-W50',
      'rate_limits/u1',
    ];

    for (const path of adminPaths) {
      await assertFails(authDb.doc(path).get());
      await assertFails(authDb.doc(path).set({ spoof: true }));
      await assertFails(authDb.doc(path).delete());
    }
  });

  it('runs reportPlayer (no details/notes), IAP cross-UID restore/consumable replay, and Daily #101+ count() cleanly on live Firestore Admin SDK + Emulator', async () => {
    const adminApp = initializeApp({ projectId: PROJECT_ID }, 'emulator-admin-test');
    const adminDb = getFirestore(adminApp);
    const store = new FirestoreLeaderboardStore(adminDb);
    const nowMs = Date.UTC(2026, 11, 9, 5, 0, 0);

    // 1. Critical #2: reportPlayer with omitted details/notes MUST succeed on real Admin SDK (default ignoreUndefinedProperties=false!)
    const rep = await handleReportPlayer(
      store,
      'u1',
      { targetUid: 'u2', reason: 'inappropriate_name', notes: null },
      nowMs,
    );
    expect(rep.reported).toBe(true);
    const repSnap = await adminDb.collection('reports').doc(rep.reportId).get();
    expect(repSnap.exists).toBe(true);
    expect(Object.prototype.hasOwnProperty.call(repSnap.data(), 'details')).toBe(false);

    // 2. Critical #3b,d: FirestoreIapReceiptStore non-consumable reinstall restore + consumable replay rejection on real Emulator
    const receiptStore = new FirestoreIapReceiptStore(adminDb);
    const verifier = {
      verifyProductPurchase: async () => ({
        valid: true,
        purchaseState: 0,
        consumptionState: 0,
        orderId: 'GPA.EMU-0001',
      }),
    };
    const buy = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-anon-1',
      rawData: { productId: 'remove_ads', purchaseToken: 'emu-tok-remove-ads' },
      nowMs,
    });
    expect(buy).toEqual({
      verified: true,
      alreadyClaimed: false,
      productId: 'remove_ads',
      orderId: 'GPA.EMU-0001',
    });
    const restore = await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-anon-2-reinstall',
      rawData: { productId: 'remove_ads', purchaseToken: 'emu-tok-remove-ads' },
      nowMs: nowMs + 5_000,
    });
    expect(restore).toEqual({
      verified: true,
      alreadyClaimed: true,
      restored: true,
      productId: 'remove_ads',
      orderId: 'GPA.EMU-0001',
    });

    await handleVerifyPlayPurchase({
      receiptStore,
      verifier,
      authUid: 'u-anon-1',
      rawData: { productId: 'coins_500', purchaseToken: 'emu-tok-coins-500' },
      nowMs,
    });
    await expect(
      handleVerifyPlayPurchase({
        receiptStore,
        verifier,
        authUid: 'u-anon-1',
        rawData: { productId: 'coins_500', purchaseToken: 'emu-tok-coins-500' },
        nowMs: nowMs + 5_000,
      }),
    ).rejects.toMatchObject({ code: 'already-exists' });

    // 3. Important #7: Daily #101+ me row + count() query works on real Emulator without composite index error
    const date = '2026-12-10';
    const batch = adminDb.batch();
    for (let i = 1; i <= 105; i++) {
      const uid = `emu-d-${i}`;
      batch.set(adminDb.collection('players').doc(uid), {
        uid,
        displayName: `Emu${i}`,
        createdAt: nowMs,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'bronze',
        avatarId: 'avatar_01',
      });
      batch.set(adminDb.collection('daily').doc(date).collection('entries').doc(uid), {
        date,
        uid,
        score: 10_000 - i * 10,
        lines: 10,
        rescues: 0,
        submittedAt: nowMs + i,
        replayHash: `eh-${i}`,
        replayStatus: 'verified',
        replayValidated: true,
        isBot: false,
        flagged: false,
      });
    }
    batch.set(adminDb.collection('daily').doc(date), {
      date,
      entryCount: 105,
      updatedAt: nowMs,
    });
    await batch.commit();

    const lb103 = await handleGetLeaderboard(store, 'emu-d-103', { type: 'daily', date }, nowMs);
    expect(lb103.rows).toHaveLength(100);
    expect(lb103.me).toMatchObject({
      uid: 'emu-d-103',
      displayName: 'Emu103',
      score: 10_000 - 103 * 10,
      rank: 103,
      isMe: true,
    });
    expect(lb103.totalEntries).toBe(105);
    expect(lb103.percentile).toBe(Math.ceil((103 / 105) * 100));
  });
});
