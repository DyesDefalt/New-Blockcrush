import { createHash } from 'node:crypto';
import {
  LIMITS,
  PACER_LABEL,
  PacerLifecyclePhase,
  PlayerPublicDoc,
  LeagueEntryDoc,
  LeagueTier,
} from './types';

export const PACER_BASELINE_PERCENTILES = {
  p10: 2_000,
  p25: 5_000,
  p50: 10_000,
  p75: 20_000,
  p90: 35_000,
} as const;

export const PACER_RULES = {
  coldStartMaxRealPlayers: 19,
  coldStartTargetTotal: 35,
  hybridMinRealPlayers: 20,
  hybridMaxRealPlayers: 44,
  hybridMaxPacers: 5,
  organicMinRealPlayers: 45,
  offMinGlobalDau: 1_000,
  maxPacersTop3: 1,
  maxPacersTop10: 3,
} as const;

export interface PacerConfig {
  modeOverride?: PacerLifecyclePhase;
  globalDau?: number;
  majorityCohortsAtLeast30?: boolean;
  coldStartTargetTotal?: number;
  pacerMaxRatio?: number;
}

export interface GeneratedPacer {
  readonly uid: string;
  readonly displayName: string;
  readonly isBot: true;
  readonly pacerLabel: typeof PACER_LABEL;
  readonly targetPercentile: number;
  readonly score: number;
  readonly lines: number;
  readonly rescues: number;
  readonly avatarId: string;
  readonly playerDoc: PlayerPublicDoc;
  readonly entryDoc: LeagueEntryDoc;
}

/**
 * Determines the active Pacer lifecycle phase per docs/10 §9.4:
 * - off: explicit override OR (globalDau >= 1000 && majorityCohortsAtLeast30)
 * - organic: realPlayerCount >= 45
 * - hybrid: 20..44 real players
 * - cold_start: < 20 real players
 */
export function determinePacerPhase(params: {
  realPlayerCount: number;
  config?: PacerConfig;
}): PacerLifecyclePhase {
  const { realPlayerCount, config } = params;

  if (config?.modeOverride === 'off') {
    return 'off';
  }
  if (
    (config?.globalDau ?? 0) >= PACER_RULES.offMinGlobalDau &&
    (config?.majorityCohortsAtLeast30 ?? true)
  ) {
    return 'off';
  }

  if (realPlayerCount >= PACER_RULES.organicMinRealPlayers) {
    return 'organic';
  }
  if (realPlayerCount >= PACER_RULES.hybridMinRealPlayers) {
    return 'hybrid';
  }
  return 'cold_start';
}

/** Computes how many Pacers should populate a cohort for the given phase and real player count. */
export function computeTargetPacerCount(params: {
  realPlayerCount: number;
  config?: PacerConfig;
}): { phase: PacerLifecyclePhase; count: number } {
  const { realPlayerCount, config } = params;
  const phase = determinePacerPhase({ realPlayerCount, config });

  if (phase === 'off' || phase === 'organic') {
    return { phase, count: 0 };
  }

  const availableSlots = Math.max(0, LIMITS.cohortCapacity - realPlayerCount);
  if (phase === 'hybrid') {
    return {
      phase,
      count: Math.min(PACER_RULES.hybridMaxPacers, availableSlots),
    };
  }

  // cold_start: fill up to 35 total (configurable within 30..40)
  const targetTotal = Math.min(
    LIMITS.cohortCapacity,
    Math.max(30, Math.min(40, config?.coldStartTargetTotal ?? PACER_RULES.coldStartTargetTotal)),
  );
  const rawNeeded = Math.max(0, targetTotal - realPlayerCount);
  const ratioCap = Math.floor(LIMITS.cohortCapacity * (config?.pacerMaxRatio ?? 0.8));
  return {
    phase,
    count: Math.min(rawNeeded, availableSlots, ratioCap),
  };
}

/** Deterministic piecewise linear interpolation over baseline percentiles [2000..35000]. */
export function interpolateBaselineScore(percentile: number): number {
  const p = Math.max(0, Math.min(100, percentile));
  const points: readonly [number, number][] = [
    [0, PACER_BASELINE_PERCENTILES.p10],
    [10, PACER_BASELINE_PERCENTILES.p10],
    [25, PACER_BASELINE_PERCENTILES.p25],
    [50, PACER_BASELINE_PERCENTILES.p50],
    [75, PACER_BASELINE_PERCENTILES.p75],
    [90, PACER_BASELINE_PERCENTILES.p90],
    [100, PACER_BASELINE_PERCENTILES.p90],
  ];

  for (let i = 0; i < points.length - 1; i++) {
    const [p0, s0] = points[i];
    const [p1, s1] = points[i + 1];
    if (p >= p0 && p <= p1) {
      if (p1 === p0) return s0;
      const ratio = (p - p0) / (p1 - p0);
      return Math.round(s0 + (s1 - s0) * ratio);
    }
  }
  return PACER_BASELINE_PERCENTILES.p90;
}

function deterministicJitter(key: string, maxAbs: number): number {
  const hash = createHash('sha256').update(key, 'utf8').digest();
  const u16 = hash.readUInt16BE(0);
  const normalized = (u16 / 65535) * 2 - 1; // [-1, 1]
  return Math.round(normalized * maxAbs);
}

/**
 * Generates static, strictly labeled Pacers for a season cohort while guaranteeing:
 * - Names strictly follow `Pacer-01`, `Pacer-02`, ...
 * - `isBot: true` and hard-coded `label: "Pacer"` (cannot be toggled off)
 * - Static scores per season in baseline distribution (2,000..35,000)
 * - Max 1 Pacer in top 3 and Max 3 Pacers in top 10 whenever real players exist
 */
export function generatePacersForCohort(params: {
  seasonId: string;
  cohortId: string;
  tier: LeagueTier;
  realPlayerScores: readonly number[];
  seasonStartMs: number;
  config?: PacerConfig;
}): { phase: PacerLifecyclePhase; pacers: GeneratedPacer[] } {
  const { seasonId, cohortId, tier, realPlayerScores, seasonStartMs, config } = params;
  const { phase, count } = computeTargetPacerCount({
    realPlayerCount: realPlayerScores.length,
    config,
  });

  if (count <= 0) {
    return { phase, pacers: [] };
  }

  const sortedReal = [...realPlayerScores].sort((a, b) => b - a);
  const realCount = sortedReal.length;

  // Thresholds enforcing max 1 Pacer in top 3 and max 3 Pacers in top 10:
  // - At most 1 pacer may score >= 2nd highest real score (so >= 2 real players outrank pacers #2..N).
  // - At most 3 pacers may score >= 7th highest real score (so >= 7 real players outrank pacers #4..N).
  const top3RealCutoff = realCount >= 2 ? sortedReal[1] : realCount === 1 ? sortedReal[0] : null;
  const top10RealCutoff =
    realCount >= 7 ? sortedReal[6] : realCount > 0 ? sortedReal[realCount - 1] : null;

  // Assign descending percentiles across the count of pacers.
  const rawPacers: { index: number; percentile: number; score: number }[] = [];
  for (let i = 0; i < count; i++) {
    const pacerNum = i + 1;
    // Spread percentiles from 90 down to 10 (descending rank order)
    const percentile =
      count === 1 ? 75 : Math.round(90 - (i * 80) / (count - 1));
    const baseScore = interpolateBaselineScore(percentile);
    const jitter = deterministicJitter(`${seasonId}|${cohortId}|pacer-${pacerNum}`, 250);
    let score = Math.max(
      PACER_BASELINE_PERCENTILES.p10,
      Math.min(PACER_BASELINE_PERCENTILES.p90, baseScore + jitter),
    );

    // Enforce max 1 Pacer in top 3: pacers #2..N must score strictly below 2nd real player.
    if (i >= PACER_RULES.maxPacersTop3 && top3RealCutoff !== null) {
      const maxAllowed = Math.max(100, top3RealCutoff - 10 * (i + 1));
      if (score >= top3RealCutoff) {
        score = Math.min(maxAllowed, Math.max(0, top3RealCutoff - 1));
      }
    }

    // Enforce max 3 Pacers in top 10: pacers #4..N must score strictly below 7th real player.
    if (i >= PACER_RULES.maxPacersTop10 && top10RealCutoff !== null) {
      const maxAllowed = Math.max(50, top10RealCutoff - 10 * (i + 1));
      if (score >= top10RealCutoff) {
        score = Math.min(maxAllowed, Math.max(0, top10RealCutoff - 1));
      }
    }

    rawPacers.push({ index: pacerNum, percentile, score });
  }

  // Ensure strictly non-increasing score ordering across Pacer-01..Pacer-NN for clean presentation
  rawPacers.sort((a, b) => b.score - a.score || a.index - b.index);

  const pacers: GeneratedPacer[] = rawPacers.map((rp, idx) => {
    const num = idx + 1;
    const padded = String(num).padStart(2, '0');
    const uid = `pacer_${cohortId}_${padded}`;
    const displayName = `Pacer-${padded}`;
    const avatarId = `bot_geometric_0${(idx % 4) + 1}`;
    const lines = Math.max(1, Math.round(rp.score / 180));
    const submittedAt = seasonStartMs + num * 1000;
    const replayHash = createHash('sha256')
      .update(`pacer|${seasonId}|${cohortId}|${uid}|${rp.score}`, 'utf8')
      .digest('hex');

    const playerDoc: PlayerPublicDoc = {
      uid,
      displayName,
      createdAt: seasonStartMs,
      isBot: true,
      botProfile: {
        targetPercentile: rp.percentile,
        label: PACER_LABEL,
      },
      leaderboardOptOut: false,
      tier,
      avatarId,
    };

    const entryDoc: LeagueEntryDoc = {
      entryId: `${seasonId}_${uid}`,
      seasonId,
      cohortId,
      uid,
      mode: 'classic',
      score: rp.score,
      lines,
      rescues: 0,
      durationMs: 0,
      submittedAt,
      replayHash,
      replayStatus: 'verified',
      replayValidated: true,
      isBot: true,
      flagged: false,
    };

    return {
      uid,
      displayName,
      isBot: true as const,
      pacerLabel: PACER_LABEL,
      targetPercentile: rp.percentile,
      score: rp.score,
      lines,
      rescues: 0,
      avatarId,
      playerDoc,
      entryDoc,
    };
  });

  return { phase, pacers };
}

/**
 * Runtime safety guard ensuring a ranked leaderboard slice NEVER violates
 * max 1 Pacer in top 3 or max 3 Pacers in top 10 whenever human entries are available.
 */
export function enforcePacerTopCaps<T extends { isBot: boolean }>(sortedEntries: readonly T[]): T[] {
  const result = [...sortedEntries];

  // Ensure <= 1 bot in indices 0..2 if non-bot entries exist below index 2
  let botsInTop3 = 0;
  for (let i = 0; i < Math.min(3, result.length); i++) {
    if (result[i].isBot) {
      botsInTop3 += 1;
      if (botsInTop3 > PACER_RULES.maxPacersTop3) {
        const swapIdx = result.findIndex((e, idx) => idx >= 3 && !e.isBot);
        if (swapIdx !== -1) {
          const [bot] = result.splice(i, 1);
          // Insert demoted bot right after the promoted human's former position
          result.splice(swapIdx, 0, bot);
          i -= 1;
          botsInTop3 -= 1;
        }
      }
    }
  }

  // Ensure <= 3 bots in indices 0..9 if non-bot entries exist below index 9
  let botsInTop10 = 0;
  for (let i = 0; i < Math.min(10, result.length); i++) {
    if (result[i].isBot) {
      botsInTop10 += 1;
      if (botsInTop10 > PACER_RULES.maxPacersTop10) {
        const swapIdx = result.findIndex((e, idx) => idx >= 10 && !e.isBot);
        if (swapIdx !== -1) {
          const [bot] = result.splice(i, 1);
          result.splice(swapIdx, 0, bot);
          i -= 1;
          botsInTop10 -= 1;
        }
      }
    }
  }

  return result;
}
