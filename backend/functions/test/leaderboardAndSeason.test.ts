import { createHash } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import {
  compareLeagueEntries,
  finalizeSeasonCohort,
  handleFinalizeSeason,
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
});

describe('finalizeSeason', () => {
  it('promotes top 10 (Diamond stays), demotes 41-50 (Bronze stays), awards exact coins, and gives Pacers 0 rewards', () => {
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

    // Ranks 2..50 are human players (rank 5 opted-out)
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

    expect(standings).toHaveLength(50);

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

    // Rank 5 opted-out -> promoted in tier if active? Wait: receives 0 coins & no badges
    expect(standings[4].rank).toBe(5);
    expect(standings[4].coinsAwarded).toBe(0);
    expect(standings[4].seasonTop3Badge).toBe(false);
    expect(standings[4].seasonTop10Particles).toBe(false);

    // Rank 10 human -> promoted to Gold, 125 coins
    expect(standings[9].newTier).toBe('gold');
    expect(standings[9].coinsAwarded).toBe(125);

    // Rank 11 human -> stays Silver, 75 coins
    expect(standings[10].newTier).toBe('silver');
    expect(standings[10].tierOutcome).toBe('stayed');
    expect(standings[10].coinsAwarded).toBe(75);

    // Rank 41 human -> demoted to Bronze, 40 coins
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
  });
});
