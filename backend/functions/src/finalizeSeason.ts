import { createHash } from 'node:crypto';
import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { enforcePacerTopCaps } from './pacerEngine';
import { FirestoreLeaderboardStore, LeaderboardStore } from './store';
import {
  FUNCTIONS_REGION,
  LeagueEntryDoc,
  LeagueTier,
  PendingSeasonRewardDoc,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  TierOutcome,
  coinsForTierAndRank,
  demoteTier,
  getUtcPlus7SeasonId,
  promoteTier,
} from './types';

export type { TierOutcome };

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
 * - Excludes banned players, opted-out players (`leaderboardOptOut === true`), and rejected/flagged entries
 *   BEFORE sorting, ranking, and calling `enforcePacerTopCaps` (100% parity with `getLeaderboard.ts`).
 * - Top 10 promoted (Diamond stays), 11..40 stay, 41..50 demoted (Bronze stays).
 * - Coins/badges/cosmetics awarded ONLY to non-bot, non-opted-out active human players.
 * - Pacers (`isBot === true`) ALWAYS receive 0 coins and no badges/tier updates (R3).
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
    const pub = playersPublic.get(entry.uid);
    if (pub?.leaderboardOptOut === true) return false;
    return true;
  });

  const sorted = [...eligible].sort(compareLeagueEntries);
  const capped = enforcePacerTopCaps(
    sorted.map((entry) => {
      const pub = playersPublic.get(entry.uid);
      return {
        entry,
        isBot: entry.isBot || pub?.isBot === true,
      };
    }),
  );

  return capped.map(({ entry, isBot }, idx) => {
    const rank = idx + 1;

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

    const coinsAwarded = coinsForTierAndRank(tier, rank);
    const seasonTop3Badge = rank <= 3;
    const seasonTop10Particles = rank <= 10;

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
 * Persists claimable coin/badge rewards in `players_private/{uid}/pending_rewards/{seasonId}`
 * for qualifying real players only (ignoring Pacers per R3).
 * Re-running on an already finalized season is a safe no-op that awards 0 duplicate coins.
 */
export async function handleFinalizeSeason(
  store: LeaderboardStore,
  requestedSeasonId?: string,
  nowMs: number = Date.now(),
): Promise<FinalizeSeasonResult> {
  const seasonId = requestedSeasonId ?? resolveScheduledFinalizationSeasonId(nowMs);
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

      const qualifiesForReward =
        row.coinsAwarded > 0 || row.seasonTop3Badge || row.seasonTop10Particles;

      if (qualifiesForReward) {
        const priv = playersPrivate.get(row.uid) ?? {
          uid: row.uid,
          consentState: 'unknown',
          banned: false,
        };
        const alreadyAwarded = priv.awardedSeasons?.includes(seasonId) ?? false;
        if (!alreadyAwarded) {
          const pendingReward: PendingSeasonRewardDoc = {
            seasonId,
            uid: row.uid,
            tier: row.oldTier,
            newTier: row.newTier,
            tierOutcome: row.tierOutcome,
            rank: row.rank,
            coins: row.coinsAwarded,
            seasonTop3Badge: row.seasonTop3Badge,
            seasonTop10Particles: row.seasonTop10Particles,
            claimed: false,
            awardedAt: nowMs,
          };
          await store.setPendingSeasonReward(pendingReward);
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

export interface ClaimPendingSeasonRewardsResponse {
  readonly claimedCoins: number;
  readonly rewards: PendingSeasonRewardDoc[];
}

/**
 * Pure, testable implementation of `claimPendingSeasonRewards` (`RT-08`).
 * Transactionally reads unclaimed `players_private/{uid}/pending_rewards/*`,
 * marks each claimed (strict reads-before-writes), and returns `{ claimedCoins, rewards }`.
 */
export async function handleClaimPendingSeasonRewards(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  nowMs: number = Date.now(),
): Promise<ClaimPendingSeasonRewardsResponse> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  return store.runTransaction(async (txStore) => {
    // Reads first (strict Firestore transaction ordering).
    const priv = await txStore.getPlayerPrivate(authUid);
    if (priv?.banned) {
      throw new HttpsError('permission-denied', 'Account is restricted.');
    }
    const unclaimed = await txStore.listUnclaimedPendingSeasonRewards(authUid);
    if (unclaimed.length === 0) {
      return {
        claimedCoins: 0,
        rewards: [],
      };
    }

    // Writes after all reads.
    let claimedCoins = 0;
    const claimedRewards: PendingSeasonRewardDoc[] = [];
    for (const reward of unclaimed) {
      await txStore.markPendingSeasonRewardClaimed(authUid, reward.seasonId, nowMs);
      claimedCoins += reward.coins;
      claimedRewards.push({
        ...reward,
        claimed: true,
        claimedAt: nowMs,
      });
    }

    return {
      claimedCoins,
      rewards: claimedRewards,
    };
  });
}

export const claimPendingSeasonRewards = onCall(
  {
    region: FUNCTIONS_REGION,
    enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true',
  },
  async (request) => {
    const store = new FirestoreLeaderboardStore(getFirestore());
    return handleClaimPendingSeasonRewards(store, request.auth?.uid);
  },
);

export const FINALIZE_SEASON_SCHEDULE = '5 0 * * 1' as const;
export const FINALIZE_SEASON_TIMEZONE = 'Asia/Jakarta' as const;

/**
 * Resolves the just-ended UTC+7 season ID for the Monday 00:05 WIB scheduled finalizer.
 * Subtracting 1 hour (`3_600_000 ms`) makes finalization immune to GCP Cloud Scheduler
 * cron jitter (firing anywhere during Monday 00:00–00:59 WIB always resolves to Sunday 23:xx WIB).
 */
export function resolveScheduledFinalizationSeasonId(nowMs: number = Date.now()): string {
  return getUtcPlus7SeasonId(nowMs - 3_600_000);
}

/**
 * Scheduled Weekly League finalization: Monday 00:05 WIB (Asia/Jakarta, UTC+7),
 * finalizing the just-ended ISO week.
 */
export const finalizeSeason = onSchedule(
  {
    region: FUNCTIONS_REGION,
    schedule: FINALIZE_SEASON_SCHEDULE,
    timeZone: FINALIZE_SEASON_TIMEZONE,
  },
  async () => {
    const nowMs = Date.now();
    const seasonId = resolveScheduledFinalizationSeasonId(nowMs);
    const store = new FirestoreLeaderboardStore(getFirestore());
    await handleFinalizeSeason(store, seasonId, nowMs);
  },
);
