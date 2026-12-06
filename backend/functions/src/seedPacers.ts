import { getFirestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import {
  PacerConfig,
  computeTargetPacerCount,
  generatePacersForCohort,
} from './pacerEngine';
import { FirestoreLeaderboardStore, LeaderboardStore } from './store';
import {
  CohortDoc,
  FUNCTIONS_REGION,
  PacerLifecyclePhase,
  getSeasonBoundsUtcMs,
  getUtcPlus7SeasonId,
} from './types';

export interface SeedPacersCohortResult {
  readonly cohortId: string;
  readonly phase: PacerLifecyclePhase;
  readonly realPlayerCount: number;
  readonly pacersAdded: number;
  readonly pacersRemoved: number;
  readonly totalPacers: number;
}

/**
 * Evaluates Pacer lifecycle for a single cohort and reconciles labeled Pacers:
 * - cold_start (<20 real): fills up to 35 total with labeled Pacers
 * - hybrid (20-44 real): reduces to at most 5 Pacers filling gaps
 * - organic (>=45 real) or off (DAU>=1000): removes all Pacers silently (zero notifications)
 */
export async function seedPacersForCohort(
  store: LeaderboardStore,
  cohort: CohortDoc,
  config?: PacerConfig,
): Promise<SeedPacersCohortResult> {
  const existingEntries = await store.listLeagueEntriesByCohort(cohort.seasonId, cohort.cohortId);
  const realEntries = existingEntries.filter(
    (e) => !e.isBot && !e.flagged && e.replayStatus !== 'rejected',
  );
  const existingPacers = existingEntries.filter((e) => e.isBot);

  const realPlayerCount = realEntries.length;
  const { phase, count: targetCount } = computeTargetPacerCount({
    realPlayerCount,
    config,
  });

  if (targetCount === 0) {
    for (const pacer of existingPacers) {
      await store.deleteLeagueEntry(pacer.entryId);
    }
    await store.setCohort({
      ...cohort,
      memberCount: realPlayerCount,
    });
    return {
      cohortId: cohort.cohortId,
      phase,
      realPlayerCount,
      pacersAdded: 0,
      pacersRemoved: existingPacers.length,
      totalPacers: 0,
    };
  }

  const season = await store.getSeason(cohort.seasonId);
  const seasonStartMs = season?.startsAt ?? getSeasonBoundsUtcMs(cohort.seasonId).startsAt;

  // Generate deterministic static pacers for this season cohort.
  // Existing pacers keep their static scores; if excess pacers exist, remove lowest-ranked ones.
  if (existingPacers.length === targetCount) {
    return {
      cohortId: cohort.cohortId,
      phase,
      realPlayerCount,
      pacersAdded: 0,
      pacersRemoved: 0,
      totalPacers: existingPacers.length,
    };
  }

  if (existingPacers.length > targetCount) {
    const sortedPacers = [...existingPacers].sort((a, b) => b.score - a.score);
    const toRemove = sortedPacers.slice(targetCount);
    for (const p of toRemove) {
      await store.deleteLeagueEntry(p.entryId);
    }
    await store.setCohort({
      ...cohort,
      memberCount: realPlayerCount + targetCount,
    });
    return {
      cohortId: cohort.cohortId,
      phase,
      realPlayerCount,
      pacersAdded: 0,
      pacersRemoved: toRemove.length,
      totalPacers: targetCount,
    };
  }

  // Need to add pacers (or seed fresh cohort). Replace cleanly with deterministic set.
  const existingByUid = new Map(existingPacers.map((p) => [p.uid, p]));
  const { pacers } = generatePacersForCohort({
    seasonId: cohort.seasonId,
    cohortId: cohort.cohortId,
    tier: cohort.tier,
    realPlayerScores: realEntries.map((e) => e.score),
    seasonStartMs,
    config,
  });

  let pacersAdded = 0;
  for (const pacer of pacers) {
    if (!existingByUid.has(pacer.uid)) {
      await store.setPlayerPublic(pacer.playerDoc);
      await store.setLeagueEntry(pacer.entryDoc);
      pacersAdded += 1;
    }
  }

  // Remove any stale pacers outside the desired set
  const desiredUids = new Set(pacers.map((p) => p.uid));
  let pacersRemoved = 0;
  for (const old of existingPacers) {
    if (!desiredUids.has(old.uid)) {
      await store.deleteLeagueEntry(old.entryId);
      pacersRemoved += 1;
    }
  }

  await store.setCohort({
    ...cohort,
    memberCount: realPlayerCount + pacers.length,
  });

  return {
    cohortId: cohort.cohortId,
    phase,
    realPlayerCount,
    pacersAdded,
    pacersRemoved,
    totalPacers: pacers.length,
  };
}

export async function handleSeedPacersForSeason(
  store: LeaderboardStore,
  seasonId: string,
  config?: PacerConfig,
): Promise<SeedPacersCohortResult[]> {
  const cohorts = await store.listCohortsBySeason(seasonId);
  const results: SeedPacersCohortResult[] = [];
  for (const cohort of cohorts) {
    results.push(await seedPacersForCohort(store, cohort, config));
  }
  return results;
}

/**
 * Daily scheduled evaluation of Pacer lifecycle across all active season cohorts (00:05 WIB).
 */
export const seedPacers = onSchedule(
  {
    region: FUNCTIONS_REGION,
    schedule: '5 0 * * *',
    timeZone: 'Asia/Jakarta',
  },
  async () => {
    const nowMs = Date.now();
    const seasonId = getUtcPlus7SeasonId(nowMs);
    const store = new FirestoreLeaderboardStore(getFirestore());
    await handleSeedPacersForSeason(store, seasonId);
  },
);
