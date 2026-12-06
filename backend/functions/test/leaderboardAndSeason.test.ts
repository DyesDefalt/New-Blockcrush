import { createHash } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import {
  FINALIZE_SEASON_SCHEDULE,
  FINALIZE_SEASON_TIMEZONE,
  compareLeagueEntries,
  finalizeSeason,
  finalizeSeasonCohort,
  handleFinalizeSeason,
  resolveScheduledFinalizationSeasonId,
} from '../src/finalizeSeason';
import { handleGetLeaderboard } from '../src/getLeaderboard';
import { InMemoryLeaderboardStore } from '../src/store';
import {
  LeagueEntryDoc,
  PACER_LABEL,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  getSeasonBoundsUtcMs,
} from '../src/types';

function makeEntry(overrides: Partial<LeagueEntryDoc> & { uid: string; score: number }): LeagueEntryDoc {
  const seasonId = overrides.seasonId ?? '2026-W50';
  return {
    entryId: `${seasonId}_${overrides.uid}`,
    seasonId,
    cohortId: overrides.cohortId ?? `${seasonId}_silver_1`,
    uid: overrides.uid,
    mode: 'classic',
    score: overrides.score,
    lines: overrides.lines ?? 20,
    rescues: overrides.rescues ?? 0,
    durationMs: overrides.durationMs ?? 120_000,
    submittedAt: overrides.submittedAt ?? 1_700_000_000_000,
    replayHash: overrides.replayHash ?? 'abc123',
    replayStatus: overrides.replayStatus ?? 'verified',
    replayValidated: overrides.replayValidated ?? true,
    isBot: overrides.isBot ?? false,
    flagged: overrides.flagged ?? false,
  };
}

describe('compareLeagueEntries (5-step tie-breaker)', () => {
  it('breaks ties by score DESC, submittedAt ASC, rescues ASC, lines DESC, sha256(uid) ASC', () => {
    const uidA = 'user-alpha';
    const uidB = 'user-beta';
    const hashA = createHash('sha256').update(uidA).digest('hex');
    const hashB = createHash('sha256').update(uidB).digest('hex');
    const expectedHashWinner = hashA < hashB ? uidA : uidB;

    const entries = [
      // Score winner
      makeEntry({ uid: 'u-score', score: 5000, submittedAt: 500, rescues: 1, lines: 10 }),
      // Tied at 4000, earlier submittedAt wins
      makeEntry({ uid: 'u-early', score: 4000, submittedAt: 100, rescues: 1, lines: 10 }),
      // Tied at 4000 & time 200, fewer rescues wins
      makeEntry({ uid: 'u-no-rescue', score: 4000, submittedAt: 200, rescues: 0, lines: 10 }),
      // Tied at 4000, time 200, rescues 1, more lines wins
      makeEntry({ uid: 'u-lines', score: 4000, submittedAt: 200, rescues: 1, lines: 50 }),
      // Tied on everything -> sha256(uid) ASC
      makeEntry({ uid: uidA, score: 4000, submittedAt: 200, rescues: 1, lines: 20 }),
      makeEntry({ uid: uidB, score: 4000, submittedAt: 200, rescues: 1, lines: 20 }),
    ];

    const sorted = [...entries].sort(compareLeagueEntries).map((e) => e.uid);
    expect(sorted.slice(0, 4)).toEqual(['u-score', 'u-early', 'u-no-rescue', 'u-lines']);
    expect(sorted[4]).toBe(expectedHashWinner);
  });
});

describe('getLeaderboard', () => {
  it('supports pagination, separate me row, cacheControlSeconds=30, filtering, and hard-coded Pacer label', async () => {
    const store = new InMemoryLeaderboardStore();
    const seasonId = '2026-W50';
    const cohortId = `${seasonId}_gold_1`;
    await store.setCohort({
      cohortId,
      seasonId,
      tier: 'gold',
      memberCount: 15,
      createdAt: 1000,
    });

    // Add 10 human players, 1 pacer, 1 banned player, 1 opted-out player
    for (let i = 1; i <= 10; i++) {
      const uid = `human-${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Human${i}`,
        createdAt: 1000,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'gold',
        avatarId: 'avatar_01',
      });
      await store.setLeagueEntry(
        makeEntry({ uid, seasonId, cohortId, score: 20_000 - i * 1000, submittedAt: 1000 + i }),
      );
    }

    // Pacer in top 3
    await store.setPlayerPublic({
      uid: 'pacer_1',
      displayName: 'Pacer-01',
      createdAt: 1000,
      isBot: true,
      botProfile: { targetPercentile: 90, label: PACER_LABEL },
      leaderboardOptOut: false,
      tier: 'gold',
      avatarId: 'bot_geometric_01',
    });
    await store.setLeagueEntry(
      makeEntry({ uid: 'pacer_1', seasonId, cohortId, score: 25_000, isBot: true }),
    );

    // Banned player (should be filtered)
    await store.setPlayerPublic({
      uid: 'banned-1',
      displayName: 'Cheater',
      createdAt: 1000,
      isBot: false,
      leaderboardOptOut: false,
      tier: 'gold',
      avatarId: 'avatar_01',
    });
    await store.setPlayerPrivate({
      uid: 'banned-1',
      consentState: 'accepted',
      banned: true,
    });
    await store.setLeagueEntry(makeEntry({ uid: 'banned-1', seasonId, cohortId, score: 99_000 }));

    // Opted-out player (should be filtered from public list)
    await store.setPlayerPublic({
      uid: 'optout-1',
      displayName: 'PrivateGuy',
      createdAt: 1000,
      isBot: false,
      leaderboardOptOut: true,
      tier: 'gold',
      avatarId: 'avatar_01',
    });
    await store.setLeagueEntry(makeEntry({ uid: 'optout-1', seasonId, cohortId, score: 88_000 }));

    // Request page 1 (limit 5) as human-10 (rank 11)
    const page1 = await handleGetLeaderboard(store, 'human-10', {
      type: 'league',
      seasonId,
      cohortId,
      limit: 5,
    });

    expect(page1.cacheControlSeconds).toBe(30);
    expect(page1.rows).toHaveLength(5);
    expect(page1.totalEntries).toBe(11); // 10 humans + 1 pacer
    expect(page1.rows[0].uid).toBe('pacer_1');
    expect(page1.rows[0].isBot).toBe(true);
    expect(page1.rows[0].pacerLabel).toBe('Pacer');
    expect(page1.rows[1].isBot).toBe(false);
    expect(page1.rows[1].pacerLabel).toBeNull();
    // Separate me row returned even though human-10 is on page 3!
    expect(page1.me?.uid).toBe('human-10');
    expect(page1.me?.rank).toBe(11);
    expect(page1.nextCursor).not.toBeNull();

    // Verify banned and opted-out excluded
    const allRows = [...page1.rows];
    let cursor = page1.nextCursor;
    while (cursor) {
      const next = await handleGetLeaderboard(store, 'human-10', {
        type: 'league',
        seasonId,
        cohortId,
        limit: 5,
        cursor,
      });
      allRows.push(...next.rows);
      cursor = next.nextCursor;
    }
    expect(allRows).toHaveLength(11);
    expect(allRows.find((r) => r.uid === 'banned-1')).toBeUndefined();
    expect(allRows.find((r) => r.uid === 'optout-1')).toBeUndefined();
  });

  it('populates daily me row and percentile for #101+ players while still excluding opted-out/banned/non-participants', async () => {
    const store = new InMemoryLeaderboardStore();
    const date = '2026-12-09';
    const nowMs = Date.UTC(2026, 11, 9, 5, 0, 0);

    for (let i = 1; i <= 140; i++) {
      const uid = `daily-u-${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Player${i}`,
        createdAt: nowMs,
        isBot: false,
        leaderboardOptOut: i === 125,
        tier: 'bronze',
        avatarId: 'avatar_01',
      });
      if (i === 130) {
        await store.setPlayerPrivate({
          uid,
          consentState: 'accepted',
          banned: true,
        });
      }
      await store.setDailyEntry({
        date,
        uid,
        score: 20_000 - i * 10,
        lines: 10,
        rescues: 0,
        submittedAt: nowMs + i,
        replayHash: `dh-${i}`,
        replayStatus: i === 135 ? 'rejected' : 'verified',
        replayValidated: i !== 135,
        isBot: false,
        flagged: i === 135,
      });
    }
    await store.incrementDailyEntryCount(date, 140, nowMs);

    // 1. Player #120 (outside top-100 slice) MUST see their own me row, score, rank, and percentile!
    const lb120 = await handleGetLeaderboard(store, 'daily-u-120', { type: 'daily', date }, nowMs);
    expect(lb120.rows).toHaveLength(100);
    expect(lb120.rows.find((r) => r.uid === 'daily-u-120')).toBeUndefined();
    expect(lb120.me).toMatchObject({
      uid: 'daily-u-120',
      displayName: 'Player120',
      score: 20_000 - 120 * 10,
      rank: 120,
      isMe: true,
      isBot: false,
      pacerLabel: null,
    });
    expect(lb120.totalEntries).toBe(140);
    expect(lb120.percentile).toBe(Math.ceil((120 / 140) * 100));

    // 2. Opted-out player #125 MUST get me: null and percentile: null
    const lbOptOut = await handleGetLeaderboard(store, 'daily-u-125', { type: 'daily', date }, nowMs);
    expect(lbOptOut.me).toBeNull();
    expect(lbOptOut.percentile).toBeNull();

    // 3. Banned player #130 MUST get me: null
    const lbBanned = await handleGetLeaderboard(store, 'daily-u-130', { type: 'daily', date }, nowMs);
    expect(lbBanned.me).toBeNull();

    // 4. Flagged/rejected player #135 MUST get me: null
    const lbRejected = await handleGetLeaderboard(store, 'daily-u-135', { type: 'daily', date }, nowMs);
    expect(lbRejected.me).toBeNull();

    // 5. Authenticated user who has not played today MUST get me: null
    const lbNone = await handleGetLeaderboard(store, 'daily-no-entry', { type: 'daily', date }, nowMs);
    expect(lbNone.me).toBeNull();
    expect(lbNone.percentile).toBeNull();
  });
});

describe('finalizeSeason', () => {
  it('excludes opted-out players BEFORE ranking, promotes top 10 (Diamond stays), demotes 41-50 (Bronze stays), awards exact coins, and gives Pacers 0 rewards', () => {
    const entries: LeagueEntryDoc[] = [];
    const pub = new Map<string, PlayerPublicDoc>();
    const priv = new Map<string, PlayerPrivateDoc>();

    // Rank 1 is a Pacer (MUST receive 0 coins!)
    entries.push(makeEntry({ uid: 'pacer-top', score: 100_000, isBot: true }));
    pub.set('pacer-top', {
      uid: 'pacer-top',
      displayName: 'Pacer-01',
      createdAt: 1000,
      isBot: true,
      botProfile: { targetPercentile: 90, label: PACER_LABEL },
      leaderboardOptOut: false,
      tier: 'silver',
      avatarId: 'bot_geometric_01',
    });

    // Ranks 2..50 are human players (player-5 opted-out -> MUST be excluded BEFORE ranking!)
    for (let rank = 2; rank <= 50; rank++) {
      const uid = `player-${rank}`;
      entries.push(makeEntry({ uid, score: 100_000 - rank * 1000, isBot: false }));
      pub.set(uid, {
        uid,
        displayName: `P${rank}`,
        createdAt: 1000,
        isBot: false,
        leaderboardOptOut: rank === 5,
        tier: 'silver',
        avatarId: 'avatar_01',
      });
      priv.set(uid, { uid, consentState: 'accepted', banned: false });
    }

    const standings = finalizeSeasonCohort({
      entries,
      playersPublic: pub,
      playersPrivate: priv,
      tier: 'silver',
    });

    // Opted-out player-5 is filtered BEFORE ranking -> 49 ranked participants, not 50!
    expect(standings).toHaveLength(49);
    expect(standings.find((s) => s.uid === 'player-5')).toBeUndefined();

    // Pacer at rank 1 receives 0 rewards
    expect(standings[0].uid).toBe('pacer-top');
    expect(standings[0].isBot).toBe(true);
    expect(standings[0].coinsAwarded).toBe(0);
    expect(standings[0].seasonTop3Badge).toBe(false);
    expect(standings[0].tierOutcome).toBe('none');

    // Rank 2 human in Silver -> promoted to Gold, 175 coins, top3 badge
    expect(standings[1].rank).toBe(2);
    expect(standings[1].newTier).toBe('gold');
    expect(standings[1].tierOutcome).toBe('promoted');
    expect(standings[1].coinsAwarded).toBe(175);
    expect(standings[1].seasonTop3Badge).toBe(true);

    // player-6 shifted into rank 5 because opted-out player-5 was excluded before ranking
    expect(standings[4].uid).toBe('player-6');
    expect(standings[4].rank).toBe(5);
    expect(standings[4].newTier).toBe('gold');
    expect(standings[4].coinsAwarded).toBe(125);
    expect(standings[4].seasonTop10Particles).toBe(true);

    // Rank 10 human (player-11) -> promoted to Gold, 125 coins (opted-out user did NOT consume a Top-10 slot!)
    expect(standings[9].uid).toBe('player-11');
    expect(standings[9].rank).toBe(10);
    expect(standings[9].newTier).toBe('gold');
    expect(standings[9].coinsAwarded).toBe(125);

    // Rank 11 human (player-12) -> stays Silver, 75 coins
    expect(standings[10].uid).toBe('player-12');
    expect(standings[10].newTier).toBe('silver');
    expect(standings[10].tierOutcome).toBe('stayed');
    expect(standings[10].coinsAwarded).toBe(75);

    // Rank 41 human (player-42) -> demoted to Bronze, 40 coins
    expect(standings[40].uid).toBe('player-42');
    expect(standings[40].newTier).toBe('bronze');
    expect(standings[40].tierOutcome).toBe('demoted');
    expect(standings[40].coinsAwarded).toBe(40);

    // Diamond stays Diamond at rank 1, Bronze stays Bronze at rank 50
    const diamondTop = finalizeSeasonCohort({
      entries: [makeEntry({ uid: 'd1', score: 50_000 })],
      playersPublic: new Map([
        [
          'd1',
          {
            uid: 'd1',
            displayName: 'D1',
            createdAt: 1,
            isBot: false,
            leaderboardOptOut: false,
            tier: 'diamond',
            avatarId: 'a',
          },
        ],
      ]),
      playersPrivate: new Map(),
      tier: 'diamond',
    });
    expect(diamondTop[0].newTier).toBe('diamond');
    expect(diamondTop[0].coinsAwarded).toBe(900);

    const bronzeEntries = Array.from({ length: 45 }, (_, i) =>
      makeEntry({ uid: `b${i}`, score: 5000 - i * 10 }),
    );
    const bronzePub = new Map<string, PlayerPublicDoc>(
      bronzeEntries.map((e) => [
        e.uid,
        {
          uid: e.uid,
          displayName: e.uid,
          createdAt: 1,
          isBot: false,
          leaderboardOptOut: false,
          tier: 'bronze',
          avatarId: 'a',
        },
      ]),
    );
    const bronzeRes = finalizeSeasonCohort({
      entries: bronzeEntries,
      playersPublic: bronzePub,
      playersPrivate: new Map(),
      tier: 'bronze',
    });
    expect(bronzeRes[44].newTier).toBe('bronze');
    expect(bronzeRes[44].tierOutcome).toBe('stayed');
    expect(bronzeRes[44].coinsAwarded).toBe(25);
  });

  it('uses transactional season_locks/{seasonId} so repeated runs never double-pay', async () => {
    const store = new InMemoryLeaderboardStore();
    const seasonId = '2026-W50';
    const bounds = getSeasonBoundsUtcMs(seasonId);
    await store.setSeason({
      seasonId,
      startsAt: bounds.startsAt,
      endsAt: bounds.endsAt,
      status: 'active',
    });
    await store.setCohort({
      cohortId: `${seasonId}_bronze_1`,
      seasonId,
      tier: 'bronze',
      memberCount: 2,
      createdAt: bounds.startsAt,
    });
    await store.setPlayerPublic({
      uid: 'u1',
      displayName: 'RealOne',
      createdAt: bounds.startsAt,
      isBot: false,
      leaderboardOptOut: false,
      tier: 'bronze',
      avatarId: 'avatar_01',
    });
    await store.setPlayerPublic({
      uid: 'pacer_1',
      displayName: 'Pacer-01',
      createdAt: bounds.startsAt,
      isBot: true,
      botProfile: { targetPercentile: 80, label: PACER_LABEL },
      leaderboardOptOut: false,
      tier: 'bronze',
      avatarId: 'bot_geometric_01',
    });
    await store.setLeagueEntry(
      makeEntry({ uid: 'u1', seasonId, cohortId: `${seasonId}_bronze_1`, score: 12_000 }),
    );
    await store.setLeagueEntry(
      makeEntry({
        uid: 'pacer_1',
        seasonId,
        cohortId: `${seasonId}_bronze_1`,
        score: 20_000,
        isBot: true,
      }),
    );

    const first = await handleFinalizeSeason(store, seasonId, bounds.endsAt);
    expect(first.alreadyFinalized).toBe(false);
    expect(first.playersRewarded).toBe(1);
    expect(first.totalCoinsAwarded).toBe(100); // Rank 2 in Bronze = 100 coins (Pacer at rank 1 gets 0!)

    const u1PrivAfter1 = await store.getPlayerPrivate('u1');
    expect(u1PrivAfter1?.coinsAwardedTotal).toBe(100);
    const pacerPriv = await store.getPlayerPrivate('pacer_1');
    expect(pacerPriv).toBeNull();
    const u1Pub = await store.getPlayerPublic('u1');
    expect(u1Pub?.tier).toBe('silver');

    // Second invocation MUST be idempotent no-op!
    const second = await handleFinalizeSeason(store, seasonId, bounds.endsAt + 1000);
    expect(second.alreadyFinalized).toBe(true);
    expect(second.playersRewarded).toBe(0);
    expect(second.totalCoinsAwarded).toBe(0);

    const u1PrivAfter2 = await store.getPlayerPrivate('u1');
    expect(u1PrivAfter2?.coinsAwardedTotal).toBe(100);
    const season = await store.getSeason(seasonId);
    expect(season?.status).toBe('closed');
    const lock = await store.getSeasonLock(seasonId);
    expect(lock?.status).toBe('completed');

    // Verify claimable pending_rewards persisted ONLY for real human u1 (NOT for pacer_1!)
    const u1Pending = await store.listUnclaimedPendingSeasonRewards('u1');
    expect(u1Pending).toHaveLength(1);
    expect(u1Pending[0]).toMatchObject({
      seasonId,
      uid: 'u1',
      tier: 'bronze',
      newTier: 'silver',
      rank: 2,
      coins: 100,
      seasonTop3Badge: true,
      seasonTop10Particles: true,
      claimed: false,
    });
    expect(await store.listUnclaimedPendingSeasonRewards('pacer_1')).toHaveLength(0);
  });

  it('applies enforcePacerTopCaps identically to getLeaderboard so humans keep top-3 and top-10 rewards (RT-08)', async () => {
    const store = new InMemoryLeaderboardStore();
    const seasonId = '2026-W50';
    const cohortId = `${seasonId}_gold_1`;
    const bounds = getSeasonBoundsUtcMs(seasonId);

    await store.setSeason({
      seasonId,
      startsAt: bounds.startsAt,
      endsAt: bounds.endsAt,
      status: 'active',
    });
    await store.setCohort({
      cohortId,
      seasonId,
      tier: 'gold',
      memberCount: 14,
      createdAt: bounds.startsAt,
    });

    // 4 Pacers with higher scores than all 10 humans
    for (let i = 1; i <= 4; i++) {
      const uid = `pacer_${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Pacer-0${i}`,
        createdAt: bounds.startsAt,
        isBot: true,
        botProfile: { targetPercentile: 90 - i, label: PACER_LABEL },
        leaderboardOptOut: false,
        tier: 'gold',
        avatarId: 'bot_geometric_01',
      });
      await store.setLeagueEntry(
        makeEntry({ uid, seasonId, cohortId, score: 50_000 - i * 500, isBot: true }),
      );
    }

    for (let i = 1; i <= 10; i++) {
      const uid = `human_${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Human${i}`,
        createdAt: bounds.startsAt,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'gold',
        avatarId: 'avatar_01',
      });
      await store.setLeagueEntry(
        makeEntry({ uid, seasonId, cohortId, score: 30_000 - i * 1_000, isBot: false }),
      );
    }

    // Compare live leaderboard ranking with finalized standings — MUST match 1:1!
    const lb = await handleGetLeaderboard(
      store,
      'human_1',
      { type: 'league', seasonId, cohortId },
      bounds.endsAt - 1000,
    );
    const fin = await handleFinalizeSeason(store, seasonId, bounds.endsAt);
    const standings = fin.standingsByCohort[cohortId];

    expect(standings.map((s) => s.uid)).toEqual(lb.rows.map((r) => r.uid));
    // Max 1 Pacer in top 3 and max 3 Pacers in top 10
    expect(standings.slice(0, 3).filter((s) => s.isBot)).toHaveLength(1);
    expect(standings.slice(0, 10).filter((s) => s.isBot)).toHaveLength(3);
    // human_1 and human_2 are guaranteed ranks #2 and #3 (Top 3 badge + 300 Gold coins!)
    expect(standings[1].uid).toBe('human_1');
    expect(standings[1].coinsAwarded).toBe(300);
    expect(standings[1].seasonTop3Badge).toBe(true);
    expect(standings[2].uid).toBe('human_2');
    expect(standings[2].coinsAwarded).toBe(300);
    expect(standings[2].seasonTop3Badge).toBe(true);

    // None of the 4 Pacers received any pending reward
    for (let i = 1; i <= 4; i++) {
      expect(await store.listUnclaimedPendingSeasonRewards(`pacer_${i}`)).toHaveLength(0);
    }
  });

  it('claims pending season rewards transactionally and idempotently via claimPendingSeasonRewards (RT-08)', async () => {
    const store = new InMemoryLeaderboardStore();
    const { handleClaimPendingSeasonRewards } = await import('../src/finalizeSeason');

    // Unauthenticated rejected
    await expect(handleClaimPendingSeasonRewards(store, undefined, 1_000)).rejects.toMatchObject({
      code: 'unauthenticated',
    });

    // Seed two unclaimed seasons for u-claimer
    await store.setPendingSeasonReward({
      seasonId: '2026-W49',
      uid: 'u-claimer',
      tier: 'bronze',
      newTier: 'silver',
      tierOutcome: 'promoted',
      rank: 1,
      coins: 150,
      seasonTop3Badge: true,
      seasonTop10Particles: true,
      claimed: false,
      awardedAt: 1_000,
    });
    await store.setPendingSeasonReward({
      seasonId: '2026-W50',
      uid: 'u-claimer',
      tier: 'silver',
      newTier: 'gold',
      tierOutcome: 'promoted',
      rank: 3,
      coins: 175,
      seasonTop3Badge: true,
      seasonTop10Particles: true,
      claimed: false,
      awardedAt: 2_000,
    });

    const firstClaim = await handleClaimPendingSeasonRewards(store, 'u-claimer', 5_000);
    expect(firstClaim.claimedCoins).toBe(325);
    expect(firstClaim.rewards).toHaveLength(2);
    expect(firstClaim.rewards.every((r) => r.claimed && r.claimedAt === 5_000)).toBe(true);

    // Second claim is an idempotent no-op returning 0 coins!
    const secondClaim = await handleClaimPendingSeasonRewards(store, 'u-claimer', 6_000);
    expect(secondClaim.claimedCoins).toBe(0);
    expect(secondClaim.rewards).toEqual([]);

    // Banned account cannot claim rewards
    await store.setPlayerPrivate({
      uid: 'u-banned-claim',
      consentState: 'accepted',
      banned: true,
    });
    await expect(
      handleClaimPendingSeasonRewards(store, 'u-banned-claim', 7_000),
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });

  it('schedules finalizeSeason on Monday 00:05 WIB and defaults target season to the just-ended week across cron jitter and year boundaries (Important #7)', async () => {
    // Verify exported Cloud Function schedule trigger metadata
    const endpoint = (
      finalizeSeason as unknown as {
        __endpoint?: { scheduleTrigger?: { schedule?: string; timeZone?: string } };
      }
    ).__endpoint;
    expect(FINALIZE_SEASON_SCHEDULE).toBe('5 0 * * 1');
    expect(FINALIZE_SEASON_TIMEZONE).toBe('Asia/Jakarta');
    expect(endpoint?.scheduleTrigger?.schedule).toBe('5 0 * * 1');
    expect(endpoint?.scheduleTrigger?.timeZone).toBe('Asia/Jakarta');

    // Monday 2026-12-14 00:05:00 WIB == Sunday 2026-12-13 17:05:00 UTC -> ended week is 2026-W50!
    const monday0005Wib = Date.UTC(2026, 11, 13, 17, 5, 0);
    expect(resolveScheduledFinalizationSeasonId(monday0005Wib)).toBe('2026-W50');
    // Jitter: Monday 00:00:01 WIB or Monday 00:55:00 WIB -> still 2026-W50!
    expect(resolveScheduledFinalizationSeasonId(Date.UTC(2026, 11, 13, 17, 0, 1))).toBe('2026-W50');
    expect(resolveScheduledFinalizationSeasonId(Date.UTC(2026, 11, 13, 17, 55, 0))).toBe('2026-W50');

    // ISO year boundary: Monday 2027-01-04 00:05:00 WIB == Sunday 2027-01-03 17:05:00 UTC -> ended week is 2026-W53!
    const yearRolloverMondayWib = Date.UTC(2027, 0, 3, 17, 5, 0);
    expect(resolveScheduledFinalizationSeasonId(yearRolloverMondayWib)).toBe('2026-W53');

    // Default handleFinalizeSeason(store, undefined, monday0005Wib) finalizes 2026-W50 (NOT 2026-W51!)
    const store = new InMemoryLeaderboardStore();
    const bounds = getSeasonBoundsUtcMs('2026-W50');
    await store.setSeason({
      seasonId: '2026-W50',
      startsAt: bounds.startsAt,
      endsAt: bounds.endsAt,
      status: 'active',
    });
    const res = await handleFinalizeSeason(store, undefined, monday0005Wib);
    expect(res.seasonId).toBe('2026-W50');
    expect(res.alreadyFinalized).toBe(false);
    expect((await store.getSeason('2026-W50'))?.status).toBe('closed');
  });

  it('maintains 100% rank parity between getLeaderboard and finalizeSeason when opted-out players have top scores alongside Pacers', async () => {
    const store = new InMemoryLeaderboardStore();
    const seasonId = '2026-W50';
    const cohortId = `${seasonId}_platinum_1`;
    const bounds = getSeasonBoundsUtcMs(seasonId);

    await store.setSeason({
      seasonId,
      startsAt: bounds.startsAt,
      endsAt: bounds.endsAt,
      status: 'active',
    });
    await store.setCohort({
      cohortId,
      seasonId,
      tier: 'platinum',
      memberCount: 6,
      createdAt: bounds.startsAt,
    });

    // Opted-out player with the highest raw score in the cohort (99_999)
    await store.setPlayerPublic({
      uid: 'u-optout-top',
      displayName: 'GhostTop',
      createdAt: bounds.startsAt,
      isBot: false,
      leaderboardOptOut: true,
      tier: 'platinum',
      avatarId: 'avatar_01',
    });
    await store.setLeagueEntry(
      makeEntry({ uid: 'u-optout-top', seasonId, cohortId, score: 99_999 }),
    );

    // 2 high-scoring Pacers + 3 visible humans
    for (let i = 1; i <= 2; i++) {
      const uid = `pacer_${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Pacer-0${i}`,
        createdAt: bounds.startsAt,
        isBot: true,
        botProfile: { targetPercentile: 90 - i, label: PACER_LABEL },
        leaderboardOptOut: false,
        tier: 'platinum',
        avatarId: 'bot_geometric_01',
      });
      await store.setLeagueEntry(
        makeEntry({ uid, seasonId, cohortId, score: 60_000 - i * 1000, isBot: true }),
      );
    }
    for (let i = 1; i <= 3; i++) {
      const uid = `vis_human_${i}`;
      await store.setPlayerPublic({
        uid,
        displayName: `Visible${i}`,
        createdAt: bounds.startsAt,
        isBot: false,
        leaderboardOptOut: false,
        tier: 'platinum',
        avatarId: 'avatar_01',
      });
      await store.setLeagueEntry(
        makeEntry({ uid, seasonId, cohortId, score: 40_000 - i * 1000, isBot: false }),
      );
    }

    const lb = await handleGetLeaderboard(
      store,
      'vis_human_1',
      { type: 'league', seasonId, cohortId },
      bounds.endsAt - 1000,
    );
    const fin = await handleFinalizeSeason(store, seasonId, bounds.endsAt);
    const standings = fin.standingsByCohort[cohortId];

    // Exact 1:1 UID and rank order parity; opted-out player excluded completely and tier unchanged!
    expect(standings.map((s) => s.uid)).toEqual(lb.rows.map((r) => r.uid));
    expect(standings.find((s) => s.uid === 'u-optout-top')).toBeUndefined();
    expect((await store.getPlayerPublic('u-optout-top'))?.tier).toBe('platinum');
    expect(await store.listUnclaimedPendingSeasonRewards('u-optout-top')).toHaveLength(0);
    // Max 1 Pacer in top 3 enforced on the visible (non-opted-out) cohort!
    expect(standings.slice(0, 3).filter((s) => s.isBot)).toHaveLength(1);
    expect(standings[1].uid).toBe('vis_human_1');
    expect(standings[2].uid).toBe('vis_human_2');
  });
});
