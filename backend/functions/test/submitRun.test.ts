import { describe, expect, it } from 'vitest';
import {
  BoardModel,
  DeterministicRng,
  PieceGenerator,
  ScoreCalculator,
  BitMask64,
  computeDailySeed,
} from '../src/replayValidator';
import { InMemoryLeaderboardStore } from '../src/store';
import { handleSubmitRun } from '../src/submitRun';
import { handleGetLeaderboard } from '../src/getLeaderboard';
import { GameMode, ReplayPlacement, getSeasonBoundsUtcMs, getUtcPlus7SeasonId } from '../src/types';

/** Helper that simulates a real deterministic run using the exact core engine. */
function simulateValidRun(seedHex: string, mode: GameMode, maxPlacements = 18) {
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
    durationMs: Math.max(5_000, placements.length * 1_500),
  };
}

describe('submitRun', () => {
  // Wednesday 2026-12-09 12:00:00 UTC+7
  const BASE_NOW_MS = Date.UTC(2026, 11, 9, 5, 0, 0);

  it('rejects unauthenticated requests', async () => {
    const store = new InMemoryLeaderboardStore();
    const run = simulateValidRun('000000000000002a', 'classic', 15);
    await expect(handleSubmitRun(store, undefined, run, BASE_NOW_MS)).rejects.toMatchObject({
      code: 'unauthenticated',
    });
  });

  it('rejects banned users without leaking ban details', async () => {
    const store = new InMemoryLeaderboardStore();
    await store.setPlayerPrivate({
      uid: 'u-banned',
      consentState: 'accepted',
      banned: true,
      banReason: 'Internal cheat investigation #99',
    });
    const run = simulateValidRun('000000000000002a', 'classic', 15);
    await expect(handleSubmitRun(store, 'u-banned', run, BASE_NOW_MS)).rejects.toThrow(
      'Entry does not meet fair-play rules.',
    );
  });

  it('rejects practice and ftue modes', async () => {
    const store = new InMemoryLeaderboardStore();
    const practiceRun = simulateValidRun('000000000000002a', 'daily_practice', 6);
    await expect(handleSubmitRun(store, 'u1', practiceRun, BASE_NOW_MS)).rejects.toMatchObject({
      code: 'invalid-argument',
    });
    const ftueRun = { ...practiceRun, mode: 'ftue' as const };
    await expect(handleSubmitRun(store, 'u1', ftueRun, BASE_NOW_MS)).rejects.toMatchObject({
      code: 'invalid-argument',
    });
  });

  it('enforces 30s cooldown and 60/day rate limits', async () => {
    const store = new InMemoryLeaderboardStore();
    const run = simulateValidRun('0000000000000007', 'classic', 12);

    await handleSubmitRun(store, 'u-rate', run, BASE_NOW_MS);

    // 10s later -> blocked by 30s cooldown
    await expect(
      handleSubmitRun(store, 'u-rate', run, BASE_NOW_MS + 10_000),
    ).rejects.toMatchObject({ code: 'resource-exhausted' });

    // 31s later -> allowed
    const res2 = await handleSubmitRun(store, 'u-rate', run, BASE_NOW_MS + 31_000);
    expect(res2.accepted).toBe(true);

    // Simulate 60 submissions already done today
    const priv = await store.getPlayerPrivate('u-rate');
    await store.setPlayerPrivate({
      ...priv!,
      dailySubmitCount: 60,
      lastSubmitAt: BASE_NOW_MS,
    });
    await expect(
      handleSubmitRun(store, 'u-rate', run, BASE_NOW_MS + 120_000),
    ).rejects.toMatchObject({ code: 'resource-exhausted' });
  });

  it('rejects submissions to closed or expired UTC+7 seasons', async () => {
    const store = new InMemoryLeaderboardStore();
    const seasonId = getUtcPlus7SeasonId(BASE_NOW_MS);
    const bounds = getSeasonBoundsUtcMs(seasonId);
    await store.setSeason({
      seasonId,
      startsAt: bounds.startsAt,
      endsAt: bounds.endsAt,
      status: 'closed',
    });

    const run = simulateValidRun('0000000000000009', 'classic', 12);
    await expect(
      handleSubmitRun(store, 'u-closed', { ...run, seasonId }, BASE_NOW_MS),
    ).rejects.toMatchObject({ code: 'failed-precondition' });
  });

  it('rejects scores exceeding theoretical maximum for placement count', async () => {
    const store = new InMemoryLeaderboardStore();
    const run = simulateValidRun('0000000000000011', 'classic', 3);
    const impossible = { ...run, score: 999_999 };
    await expect(
      handleSubmitRun(store, 'u-cheat', impossible, BASE_NOW_MS),
    ).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('is idempotent and NEVER lowers existing best score', async () => {
    const store = new InMemoryLeaderboardStore();
    const highRun = simulateValidRun('0000000000000123', 'classic', 40);
    const lowRun = simulateValidRun('0000000000000123', 'classic', 3);
    expect(highRun.score).toBeGreaterThan(lowRun.score);

    const first = await handleSubmitRun(store, 'u-best', highRun, BASE_NOW_MS);
    expect(first.accepted).toBe(true);
    expect(first.updatedBest).toBe(true);
    expect(first.bestScore).toBe(highRun.score);
    expect(first.replayStatus).toBe('verified');

    const second = await handleSubmitRun(store, 'u-best', lowRun, BASE_NOW_MS + 40_000);
    expect(second.accepted).toBe(true);
    expect(second.updatedBest).toBe(false);
    expect(second.bestScore).toBe(highRun.score);

    const saved = await store.getLeagueEntry(first.entryId);
    expect(saved?.score).toBe(highRun.score);

    // Full replay stored privately, not leaked in entry
    const privReplay = await store.getPrivateReplay(first.entryId);
    expect(privReplay?.placements.length).toBe(highRun.placements.length);
  });

  it('flags and rejects forged top-10 replay and excludes it from leaderboard', async () => {
    const store = new InMemoryLeaderboardStore();
    const baseRun = simulateValidRun('0000000000000456', 'classic', 20);
    // Tamper score within theoretical max but incompatible with actual replay simulation
    const forged = { ...baseRun, score: baseRun.score + 500 };

    const res = await handleSubmitRun(store, 'u-forger', forged, BASE_NOW_MS);
    expect(res.accepted).toBe(false);
    expect(res.replayStatus).toBe('rejected');
    expect(res.flagged).toBe(true);

    const lb = await handleGetLeaderboard(
      store,
      'u-forger',
      { type: 'league', seasonId: res.seasonId, cohortId: res.cohortId },
      BASE_NOW_MS,
    );
    expect(lb.rows.find((r) => r.uid === 'u-forger')).toBeUndefined();
  });

  it('validates daily_scored seed and enforces 1 scored attempt per day', async () => {
    const store = new InMemoryLeaderboardStore();
    const date = '2026-12-09';
    const seedHex = computeDailySeed(date).toHex();
    const dailyRun = simulateValidRun(seedHex, 'daily_scored', 20);

    const first = await handleSubmitRun(store, 'u-daily', { ...dailyRun, date }, BASE_NOW_MS);
    expect(first.accepted).toBe(true);
    expect(first.mode).toBe('daily_scored');
    expect(first.replayStatus).toBe('verified');

    // Exact same replay retry is idempotent
    const retry = await handleSubmitRun(
      store,
      'u-daily',
      { ...dailyRun, date },
      BASE_NOW_MS + 35_000,
    );
    expect(retry.accepted).toBe(true);
    expect(retry.updatedBest).toBe(false);

    // Distinct second attempt on same day is rejected
    const secondRun = simulateValidRun(seedHex, 'daily_scored', 5);
    await expect(
      handleSubmitRun(store, 'u-daily', { ...secondRun, date }, BASE_NOW_MS + 70_000),
    ).rejects.toMatchObject({ code: 'already-exists' });
  });

  it('always validates #11+ replays and rejects forged runs with rejected_cheat while preserving prior valid personal best (RT-08)', async () => {
    const store = new InMemoryLeaderboardStore();
    const seasonId = getUtcPlus7SeasonId(BASE_NOW_MS);
    const bounds = getSeasonBoundsUtcMs(seasonId);
    const cohortId = `${seasonId}_bronze_1`;

    await store.setSeason({
      seasonId,
      startsAt: bounds.startsAt,
      endsAt: bounds.endsAt,
      status: 'active',
    });
    await store.setCohort({
      cohortId,
      seasonId,
      tier: 'bronze',
      memberCount: 12,
      createdAt: bounds.startsAt,
    });

    // Seed 12 real players with high scores so our test user places #13 (strictly outside top 10!)
    for (let i = 1; i <= 12; i++) {
      const uid = `top-player-${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Top${i}`,
        createdAt: bounds.startsAt,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'bronze',
        avatarId: 'avatar_01',
      });
      await store.setLeagueEntry({
        entryId: `${seasonId}_${uid}`,
        seasonId,
        cohortId,
        uid,
        mode: 'classic',
        score: 50_000 - i * 1_000,
        lines: 100,
        rescues: 0,
        durationMs: 120_000,
        submittedAt: bounds.startsAt + i * 100,
        replayHash: `hash-${i}`,
        replayStatus: 'verified',
        replayValidated: true,
        isBot: false,
        flagged: false,
      });
    }

    // 1. Legitimate initial submission placing #13
    const validRun = simulateValidRun('0000000000000777', 'classic', 18);
    const first = await handleSubmitRun(store, 'u-rank13', validRun, BASE_NOW_MS);
    expect(first.accepted).toBe(true);
    expect(first.status).toBe('accepted');
    expect(first.replayStatus).toBe('verified');
    expect(first.rank).toBe(13);
    expect(first.bestScore).toBe(validRun.score);

    // 2. Submit a forged higher score that STILL places #13 (below all 12 top players) with slow speed
    const forgedRank13 = {
      ...validRun,
      score: validRun.score + 400,
      durationMs: 600_000, // slow speed to prove we never rely on speed heuristic
    };
    const cheatRes = await handleSubmitRun(
      store,
      'u-rank13',
      forgedRank13,
      BASE_NOW_MS + 40_000,
    );
    expect(cheatRes.accepted).toBe(false);
    expect(cheatRes.status).toBe('rejected_cheat');
    expect(cheatRes.reason).toBe('rejected_cheat');
    expect(cheatRes.replayStatus).toBe('rejected');
    expect(cheatRes.flagged).toBe(true);
    expect(cheatRes.bestScore).toBe(validRun.score);

    // 3. Prior valid personal best MUST remain completely intact and verified!
    const preserved = await store.getLeagueEntry(first.entryId);
    expect(preserved).not.toBeNull();
    expect(preserved?.score).toBe(validRun.score);
    expect(preserved?.replayStatus).toBe('verified');
    expect(preserved?.replayValidated).toBe(true);
    expect(preserved?.flagged).toBe(false);

    const lb = await handleGetLeaderboard(
      store,
      'u-rank13',
      { type: 'league', seasonId, cohortId },
      BASE_NOW_MS + 40_000,
    );
    const meRow = lb.rows.find((r) => r.uid === 'u-rank13');
    expect(meRow?.score).toBe(validRun.score);
    expect(meRow?.rank).toBe(13);
  });

  it('bounds daily leaderboard queries to 100 and uses atomic daily/{date} entryCount for totals/percentiles (RT-06)', async () => {
    const store = new InMemoryLeaderboardStore();
    const date = '2026-12-09';
    const seedHex = computeDailySeed(date).toHex();

    // Seed 140 daily entries + set atomic entryCount = 140
    for (let i = 1; i <= 140; i++) {
      const uid = `daily-u-${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `D${i}`,
        createdAt: BASE_NOW_MS,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'bronze',
        avatarId: 'avatar_01',
      });
      await store.setDailyEntry({
        date,
        uid,
        score: 20_000 - i * 10,
        lines: 10,
        rescues: 0,
        submittedAt: BASE_NOW_MS + i,
        replayHash: `dh-${i}`,
        replayStatus: 'verified',
        replayValidated: true,
        isBot: false,
        flagged: false,
      });
    }
    await store.incrementDailyEntryCount(date, 140, BASE_NOW_MS);

    // Submit one more valid daily run -> atomic counter increments to 141
    const run = simulateValidRun(seedHex, 'daily_scored', 12);
    const sub = await handleSubmitRun(store, 'daily-new', { ...run, date }, BASE_NOW_MS + 5_000);
    expect(sub.accepted).toBe(true);
    expect(await store.getDailyEntryCount(date)).toBe(141);

    // listDailyEntries is strictly bounded to 100
    const listed = await store.listDailyEntries(date);
    expect(listed).toHaveLength(100);

    // getLeaderboard(daily) returns at most 100 rows, while totalEntries reports 141 from atomic counter
    const lb = await handleGetLeaderboard(store, 'daily-u-1', { type: 'daily', date }, BASE_NOW_MS + 6_000);
    expect(lb.rows).toHaveLength(100);
    expect(lb.totalEntries).toBe(141);
    expect(lb.me?.rank).toBe(1);
    expect(lb.percentile).toBe(1);
  });

  it('rejects oversized (>5000) and malformed placement payloads with invalid-argument BEFORE replay execution (Important #7)', async () => {
    const store = new InMemoryLeaderboardStore();
    const baseRun = simulateValidRun('00000000000000aa', 'classic', 3);

    // 1. Over 5000 placements -> rejected immediately with invalid-argument
    const hugePlacements: ReplayPlacement[] = Array.from({ length: 5001 }, () => ({
      trayIndex: 0,
      pieceId: 'O1',
      variantIndex: 0,
      x: 0,
      y: 0,
    }));
    await expect(
      handleSubmitRun(store, 'u-dos', { ...baseRun, placements: hugePlacements }, BASE_NOW_MS),
    ).rejects.toMatchObject({ code: 'invalid-argument' });

    // 2. Malformed element variants -> all rejected with invalid-argument (never HTTP 500 TypeError!)
    const malformedCases: unknown[] = [
      [null],
      ['not-an-object'],
      [{ trayIndex: -1, pieceId: 'O1', variantIndex: 0, x: 0, y: 0 }],
      [{ trayIndex: 3, pieceId: 'O1', variantIndex: 0, x: 0, y: 0 }],
      [{ trayIndex: 1.5, pieceId: 'O1', variantIndex: 0, x: 0, y: 0 }],
      [{ trayIndex: 0, pieceId: '', variantIndex: 0, x: 0, y: 0 }],
      [{ trayIndex: 0, pieceId: '   ', variantIndex: 0, x: 0, y: 0 }],
      [{ trayIndex: 0, pieceId: 123, variantIndex: 0, x: 0, y: 0 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: -1, x: 0, y: 0 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: 0.5, x: 0, y: 0 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: 0, x: -1, y: 0 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: 0, x: 8, y: 0 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: 0, x: 0, y: -1 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: 0, x: 0, y: 8 }],
      [{ trayIndex: 0, pieceId: 'O1', variantIndex: 0, x: 1.2, y: 0 }],
    ];

    for (const badPlacements of malformedCases) {
      await expect(
        handleSubmitRun(
          store,
          'u-bad-shape',
          { ...baseRun, placements: badPlacements },
          BASE_NOW_MS,
        ),
      ).rejects.toMatchObject({ code: 'invalid-argument' });
    }

    // 3. Malformed rescueAfterPlacementIndices -> rejected with invalid-argument
    await expect(
      handleSubmitRun(
        store,
        'u-bad-rescue',
        { ...baseRun, rescueAfterPlacementIndices: [-1] },
        BASE_NOW_MS,
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(
      handleSubmitRun(
        store,
        'u-bad-rescue',
        { ...baseRun, rescueAfterPlacementIndices: ['0'] },
        BASE_NOW_MS,
      ),
    ).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('re-reads players_private inside runTransaction so concurrent ban, 30s rate limit, and awardedSeasons cannot be bypassed or clobbered (Important #7)', async () => {
    const run = simulateValidRun('00000000000000bb', 'classic', 10);

    // Helper store that injects a concurrent mutation to players_private right when runTransaction starts
    // (simulating a concurrent write arriving between precheckBanAndRateLimits and the transaction).
    class RacingStore extends InMemoryLeaderboardStore {
      constructor(private readonly onEnterTx: (base: InMemoryLeaderboardStore) => Promise<void>) {
        super();
      }
      override async runTransaction<T>(fn: (txStore: InMemoryLeaderboardStore) => Promise<T>): Promise<T> {
        await this.onEnterTx(this);
        return super.runTransaction(fn);
      }
    }

    // Case 1: Concurrent ban lands right before tx -> MUST reject with permission-denied and preserve banned: true
    const bannedRaceStore = new RacingStore(async (s) => {
      await s.setPlayerPrivate({
        uid: 'u-race-ban',
        consentState: 'accepted',
        banned: true,
        banReason: 'Concurrent moderator ban',
      });
    });
    await expect(
      handleSubmitRun(bannedRaceStore, 'u-race-ban', run, BASE_NOW_MS),
    ).rejects.toMatchObject({ code: 'permission-denied' });
    expect((await bannedRaceStore.getPlayerPrivate('u-race-ban'))?.banned).toBe(true);

    // Case 2: Concurrent submission sets lastSubmitAt 5s ago right before tx -> MUST reject with resource-exhausted (30s rate limit enforced!)
    const rateRaceStore = new RacingStore(async (s) => {
      await s.setPlayerPrivate({
        uid: 'u-race-rate',
        consentState: 'accepted',
        banned: false,
        lastSubmitAt: BASE_NOW_MS - 5_000,
        dailySubmitDate: '2026-12-09',
        dailySubmitCount: 1,
      });
    });
    await expect(
      handleSubmitRun(rateRaceStore, 'u-race-rate', run, BASE_NOW_MS),
    ).rejects.toMatchObject({ code: 'resource-exhausted' });
    expect((await rateRaceStore.getPlayerPrivate('u-race-rate'))?.dailySubmitCount).toBe(1);

    // Case 3: Concurrent finalizeSeason writes awardedSeasons/coinsAwardedTotal right before tx -> MUST be preserved!
    const awardRaceStore = new RacingStore(async (s) => {
      await s.setPlayerPrivate({
        uid: 'u-race-award',
        consentState: 'accepted',
        banned: false,
        coinsAwardedTotal: 250,
        awardedSeasons: ['2026-W49'],
      });
    });
    const res = await handleSubmitRun(awardRaceStore, 'u-race-award', run, BASE_NOW_MS);
    expect(res.accepted).toBe(true);
    const afterPriv = await awardRaceStore.getPlayerPrivate('u-race-award');
    expect(afterPriv?.coinsAwardedTotal).toBe(250);
    expect(afterPriv?.awardedSeasons).toEqual(['2026-W49']);
    expect(afterPriv?.lastSubmitAt).toBe(BASE_NOW_MS);
    expect(afterPriv?.dailySubmitCount).toBe(1);
  });
});
