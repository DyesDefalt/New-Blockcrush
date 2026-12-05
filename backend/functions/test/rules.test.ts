import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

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
});
