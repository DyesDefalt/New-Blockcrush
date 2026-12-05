import { createHash } from 'node:crypto';
import { getFirestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { FirestoreLeaderboardStore, LeaderboardStore } from './store';
import {
  LeagueEntryDoc,
  LeagueTier,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  coinsForTierAndRank,
  demoteTier,
  getUtcPlus7SeasonId,
  promoteTier,
} from './types';

export interface RankableEntry {
  readonly uid: string;
  readonly score: number;
  readonly submittedAt: number;
  readonly rescues: number;
  readonly lines: number;
}

function uidHash(uid: string): string {
  return createHash('sha256').update(uid, 'utf8').digest('hex');
}

/**
 * Exact 5-step Weekly League comparator (docs/10 §3.2):
 * 1. score DESC
 * 2. submittedAt ASC
 * 3. rescues ASC
 * 4. lines DESC
 * 5. sha256(uid) ASC
 */
export function compareLeagueEntries(a: RankableEntry, b: RankableEntry): number {
  if (a.score !== b.score) return b.score - a.score;
  if (a.submittedAt !== b.submittedAt) return a.submittedAt - b.submittedAt;
  if (a.rescues !== b.rescues) return a.rescues - b.rescues;
  if (a.lines !== b.lines) return b.lines - a.lines;
  const ha = uidHash(a.uid);
  const hb = uidHash(b.uid);
  return ha < hb ? -1 : ha > hb ? 1 : 0;
}

export type TierOutcome = 'promoted' | 'stayed' | 'demoted' | 'none';

export interface CohortFinalizationStanding {
  readonly rank: number;
  readonly uid: string;
  readonly isBot: boolean;
  readonly score: number;
  readonly oldTier: LeagueTier;
  readonly newTier: LeagueTier;
  readonly tierOutcome: TierOutcome;
  readonly coinsAwarded: number;
  readonly seasonTop3Badge: boolean;
  readonly seasonTop10Particles: boolean;
}

/**
 * Pure cohort finalization computation per docs/10 §3.3 & §3.4:
 * - Excludes banned players and rejected/flagged entries.
 * - Top 10 promoted (Diamond stays), 11..40 stay, 41..50 demoted (Bronze stays).
 * - Coins/badges/cosmetics awarded ONLY to non-bot, non-opted-out active human players.
 * - Pacers (`isBot === true`) ALWAYS receive 0 coins and no badges/tier updates.
 */
export function finalizeSeasonCohort(params: {
  entries: readonly LeagueEntryDoc[];
  playersPublic: ReadonlyMap<string, PlayerPublicDoc>;
  playersPrivate: ReadonlyMap<string, PlayerPrivateDoc>;
  tier: LeagueTier;
}): CohortFinalizationStanding[] {
  const { entries, playersPublic, playersPrivate, tier } = params;

  const eligible = entries.filter((entry) => {
    if (entry.flagged || entry.replayStatus === 'rejected') return false;
    const priv = playersPrivate.get(entry.uid);
    if (priv?.banned) return false;
    return true;
  });

  const sorted = [...eligible].sort(compareLeagueEntries);

  return sorted.map((entry, idx) => {
    const rank = idx + 1;
    const pub = playersPublic.get(entry.uid);
    const isBot = entry.isBot || pub?.isBot === true;
    const optedOut = pub?.leaderboardOptOut === true;

    if (isBot) {
      return {
        rank,
        uid: entry.uid,
        isBot: true,
        score: entry.score,
        oldTier: tier,
        newTier: tier,
        tierOutcome: 'none',
        coinsAwarded: 0,
        seasonTop3Badge: false,
        seasonTop10Particles: false,
      };
    }

    let newTier: LeagueTier = tier;
    let tierOutcome: TierOutcome = 'stayed';
    if (rank <= 10) {
      newTier = promoteTier(tier);
      tierOutcome = newTier !== tier ? 'promoted' : 'stayed';
    } else if (rank >= 41) {
      newTier = demoteTier(tier);
      tierOutcome = newTier !== tier ? 'demoted' : 'stayed';
    }

    const coinsAwarded = optedOut ? 0 : coinsForTierAndRank(tier, rank);
    const seasonTop3Badge = !optedOut && rank <= 3;
    const seasonTop10Particles = !optedOut && rank <= 10;

    return {
      rank,
      uid: entry.uid,
      isBot: false,
      score: entry.score,
      oldTier: tier,
      newTier,
      tierOutcome,
      coinsAwarded,
      seasonTop3Badge,
      seasonTop10Particles,
    };
  });
}

export interface FinalizeSeasonResult {
  readonly seasonId: string;
  readonly alreadyFinalized: boolean;
  readonly cohortsProcessed: number;
  readonly playersRewarded: number;
  readonly totalCoinsAwarded: number;
  readonly standingsByCohort: Record<string, CohortFinalizationStanding[]>;
}

/**
 * Transactional, idempotent season finalizer guarded by `season_locks/{seasonId}`.
 * Re-running on an already finalized season is a safe no-op that awards 0 duplicate coins.
 */
export async function handleFinalizeSeason(
  store: LeaderboardStore,
  seasonId: string,
  nowMs: number = Date.now(),
): Promise<FinalizeSeasonResult> {
  const acquired = await store.acquireSeasonLock(seasonId, nowMs);
  if (!acquired) {
    return {
      seasonId,
      alreadyFinalized: true,
      cohortsProcessed: 0,
      playersRewarded: 0,
      totalCoinsAwarded: 0,
      standingsByCohort: {},
    };
  }

  const season = await store.getSeason(seasonId);
  if (season) {
    await store.setSeason({ ...season, status: 'finalizing' });
  }

  const cohorts = await store.listCohortsBySeason(seasonId);
  const standingsByCohort: Record<string, CohortFinalizationStanding[]> = {};
  let playersRewarded = 0;
  let totalCoinsAwarded = 0;

  for (const cohort of cohorts) {
    const entries = await store.listLeagueEntriesByCohort(seasonId, cohort.cohortId);
    const uids = entries.map((e) => e.uid);
    const [playersPublic, playersPrivate] = await Promise.all([
      store.getPlayersPublicByIds(uids),
      store.getPlayersPrivateByIds(uids),
    ]);

    const standings = finalizeSeasonCohort({
      entries,
      playersPublic,
      playersPrivate,
      tier: cohort.tier,
    });
    standingsByCohort[cohort.cohortId] = standings;

    for (const row of standings) {
      if (row.isBot) continue;

      const pub = playersPublic.get(row.uid);
      if (pub && pub.tier !== row.newTier) {
        await store.setPlayerPublic({ ...pub, tier: row.newTier });
      }

      if (row.coinsAwarded > 0) {
        const priv = playersPrivate.get(row.uid) ?? {
          uid: row.uid,
          consentState: 'unknown',
          banned: false,
        };
        const alreadyAwarded = priv.awardedSeasons?.includes(seasonId) ?? false;
        if (!alreadyAwarded) {
          await store.setPlayerPrivate({
            ...priv,
            coinsAwardedTotal: (priv.coinsAwardedTotal ?? 0) + row.coinsAwarded,
            awardedSeasons: [...(priv.awardedSeasons ?? []), seasonId],
          });
          playersRewarded += 1;
          totalCoinsAwarded += row.coinsAwarded;
        }
      }
    }
  }

  if (season) {
    await store.setSeason({
      ...season,
      status: 'closed',
      finalizedAt: nowMs,
    });
  }
  await store.completeSeasonLock(seasonId, nowMs);

  return {
    seasonId,
    alreadyFinalized: false,
    cohortsProcessed: cohorts.length,
    playersRewarded,
    totalCoinsAwarded,
    standingsByCohort,
  };
}

/**
 * Scheduled Weekly League finalization: Sunday 23:59 WIB (Asia/Jakarta, UTC+7).
 */
export const finalizeSeason = onSchedule(
  {
    schedule: '59 23 * * 0',
    timeZone: 'Asia/Jakarta',
  },
  async () => {
    const nowMs = Date.now();
    const seasonId = getUtcPlus7SeasonId(nowMs);
    const store = new FirestoreLeaderboardStore(getFirestore());
    await handleFinalizeSeason(store, seasonId, nowMs);
  },
);
