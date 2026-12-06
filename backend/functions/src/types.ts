export type LeagueTier = 'bronze' | 'silver' | 'gold' | 'platinum' | 'diamond';

export const TIER_ORDER: readonly LeagueTier[] = [
  'bronze',
  'silver',
  'gold',
  'platinum',
  'diamond',
] as const;

export type GameMode = 'classic' | 'daily_scored' | 'daily_practice' | 'ftue';

export type ReplayStatus = 'pending' | 'verified' | 'rejected';

export type SeasonStatus = 'active' | 'finalizing' | 'closed';

export type PacerLifecyclePhase = 'cold_start' | 'hybrid' | 'organic' | 'off';

export const PACER_LABEL = 'Pacer' as const;

export const FUNCTIONS_REGION = 'asia-southeast2' as const;

export const COLLECTIONS = {
  players: 'players',
  playersPrivate: 'players_private',
  seasons: 'seasons',
  cohorts: 'cohorts',
  entries: 'entries',
  daily: 'daily',
  replaysPrivate: 'replays_private',
  reports: 'reports',
  bans: 'bans',
  seasonLocks: 'season_locks',
  iapReceipts: 'iap_receipts',
  pendingRewards: 'pending_rewards',
} as const;

export const LIMITS = {
  maxDisplayNameLength: 14,
  submitCooldownMs: 30_000,
  submitDailyCap: 60,
  nameChangeDailyCap: 3,
  optOutDailyCap: 5,
  reportDailyCap: 10,
  cohortCapacity: 50,
  dailyLeaderboardLimit: 100,
  topNReplayValidation: 10,
  leaderboardCacheSeconds: 30,
  maxSafeScore: 9_007_199_254_740_991,
  maxPlacementsPerRun: 5_000,
  dailyGracePeriodMs: 5 * 60 * 1000,
  seasonJoinMinRemainingMs: 48 * 60 * 60 * 1000,
} as const;

export interface LeagueRewardBand {
  readonly rank1: number;
  readonly rank2to3: number;
  readonly rank4to10: number;
  readonly rank11to40: number;
  readonly rank41to50: number;
}

export const LEAGUE_COIN_REWARDS: Readonly<Record<LeagueTier, LeagueRewardBand>> = {
  bronze: { rank1: 150, rank2to3: 100, rank4to10: 75, rank11to40: 50, rank41to50: 25 },
  silver: { rank1: 250, rank2to3: 175, rank4to10: 125, rank11to40: 75, rank41to50: 40 },
  gold: { rank1: 400, rank2to3: 300, rank4to10: 200, rank11to40: 100, rank41to50: 50 },
  platinum: { rank1: 600, rank2to3: 450, rank4to10: 300, rank11to40: 150, rank41to50: 75 },
  diamond: { rank1: 900, rank2to3: 700, rank4to10: 450, rank11to40: 200, rank41to50: 100 },
};

export interface BotProfile {
  targetPercentile: number;
  label: typeof PACER_LABEL;
}

/** Public non-PII player projection in `players/{uid}`. */
export interface PlayerPublicDoc {
  uid: string;
  displayName: string;
  createdAt: number;
  isBot: boolean;
  botProfile?: BotProfile;
  leaderboardOptOut: boolean;
  tier: LeagueTier;
  avatarId: string;
}

/** Admin-only private player record in `players_private/{uid}`. */
export interface PlayerPrivateDoc {
  uid: string;
  consentState: string;
  banned: boolean;
  banReason?: string;
  scrubbed?: boolean;
  deletedAt?: number;
  lastSubmitAt?: number;
  dailySubmitDate?: string;
  dailySubmitCount?: number;
  dailyNameChangeDate?: string;
  dailyNameChanges?: number;
  dailyReportDate?: string;
  dailyReports?: number;
  dailyOptOutDate?: string;
  dailyOptOuts?: number;
  coinsAwardedTotal?: number;
  awardedSeasons?: string[];
}

/** Minimal scrubbed record retained in `players_private/{uid}` ONLY when a banned account requests erasure. */
export interface ScrubbedBannedPlayerPrivateDoc {
  banned: true;
  scrubbed: true;
  deletedAt: number;
}

export type TierOutcome = 'promoted' | 'stayed' | 'demoted' | 'none';

/** Claimable season payout stored in `players_private/{uid}/pending_rewards/{seasonId}`. */
export interface PendingSeasonRewardDoc {
  seasonId: string;
  uid: string;
  tier: LeagueTier;
  newTier: LeagueTier;
  tierOutcome: TierOutcome;
  rank: number;
  coins: number;
  seasonTop3Badge: boolean;
  seasonTop10Particles: boolean;
  claimed: boolean;
  awardedAt: number;
  claimedAt?: number;
}

/** Atomic daily metadata stored at `daily/{date}` for O(1) entry counts & percentiles. */
export interface DailyMetaDoc {
  date: string;
  entryCount: number;
  updatedAt: number;
}

export interface SeasonDoc {
  seasonId: string;
  startsAt: number;
  endsAt: number;
  status: SeasonStatus;
  finalizedAt?: number;
}

export interface CohortDoc {
  cohortId: string;
  seasonId: string;
  tier: LeagueTier;
  memberCount: number;
  createdAt: number;
}

export interface LeagueEntryDoc {
  entryId: string;
  seasonId: string;
  cohortId: string;
  uid: string;
  mode: 'classic';
  score: number;
  lines: number;
  rescues: number;
  durationMs: number;
  submittedAt: number;
  replayHash: string;
  replayStatus: ReplayStatus;
  replayValidated: boolean;
  isBot: boolean;
  flagged: boolean;
}

export interface DailyEntryDoc {
  date: string;
  uid: string;
  score: number;
  lines: number;
  rescues: number;
  submittedAt: number;
  replayHash: string;
  replayStatus: ReplayStatus;
  replayValidated: boolean;
  isBot: boolean;
  flagged?: boolean;
}

export interface ReplayPlacement {
  trayIndex: number;
  pieceId: string;
  variantIndex: number;
  x: number;
  y: number;
}

export interface ReplayPayload {
  seedHex: string;
  mode: GameMode;
  placements: ReplayPlacement[];
  rescueAfterPlacementIndices: number[];
  score: number;
  lines: number;
  rescues: number;
}

export function placementTierForScore(score: number): LeagueTier {
  if (score >= 50_000) return 'diamond';
  if (score >= 30_000) return 'platinum';
  if (score >= 15_000) return 'gold';
  if (score >= 5_000) return 'silver';
  return 'bronze';
}

export function promoteTier(tier: LeagueTier): LeagueTier {
  const idx = TIER_ORDER.indexOf(tier);
  if (idx < 0 || idx >= TIER_ORDER.length - 1) return 'diamond';
  return TIER_ORDER[idx + 1];
}

export function demoteTier(tier: LeagueTier): LeagueTier {
  const idx = TIER_ORDER.indexOf(tier);
  if (idx <= 0) return 'bronze';
  return TIER_ORDER[idx - 1];
}

export function coinsForTierAndRank(tier: LeagueTier, rank: number): number {
  const band = LEAGUE_COIN_REWARDS[tier];
  if (rank === 1) return band.rank1;
  if (rank >= 2 && rank <= 3) return band.rank2to3;
  if (rank >= 4 && rank <= 10) return band.rank4to10;
  if (rank >= 11 && rank <= 40) return band.rank11to40;
  if (rank >= 41 && rank <= 50) return band.rank41to50;
  return 0;
}

export const UTC_PLUS_7_OFFSET_MS = 7 * 60 * 60 * 1000;

/** Format UTC epoch ms into YYYY-MM-DD in UTC+7 (Asia/Jakarta). */
export function getUtcPlus7DateString(nowMs: number): string {
  const shifted = new Date(nowMs + UTC_PLUS_7_OFFSET_MS);
  const y = shifted.getUTCFullYear();
  const m = String(shifted.getUTCMonth() + 1).padStart(2, '0');
  const d = String(shifted.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

/** Compute ISO week season ID ("YYYY-Www") in UTC+7 (Monday 00:00 – Sunday 23:59 WIB). */
export function getUtcPlus7SeasonId(nowMs: number): string {
  const shifted = new Date(nowMs + UTC_PLUS_7_OFFSET_MS);
  const dateUtc = new Date(
    Date.UTC(shifted.getUTCFullYear(), shifted.getUTCMonth(), shifted.getUTCDate()),
  );
  // ISO week: Thursday determines the ISO week-year.
  const dayNum = dateUtc.getUTCDay() || 7; // Mon=1..Sun=7
  dateUtc.setUTCDate(dateUtc.getUTCDate() + 4 - dayNum);
  const isoYear = dateUtc.getUTCFullYear();
  const yearStart = new Date(Date.UTC(isoYear, 0, 1));
  const weekNo = Math.ceil(((dateUtc.getTime() - yearStart.getTime()) / 86_400_000 + 1) / 7);
  return `${isoYear}-W${String(weekNo).padStart(2, '0')}`;
}

/** Return [startsAtMs, endsAtMs] in UTC ms for a "YYYY-Www" season in UTC+7. */
export function getSeasonBoundsUtcMs(seasonId: string): { startsAt: number; endsAt: number } {
  const match = /^(\d{4})-W(\d{2})$/.exec(seasonId);
  if (!match) {
    throw new Error(`Invalid seasonId format: ${seasonId}`);
  }
  const isoYear = Number(match[1]);
  const isoWeek = Number(match[2]);
  if (isoWeek < 1 || isoWeek > 53) {
    throw new Error(`Invalid ISO week in seasonId: ${seasonId}`);
  }

  // Jan 4 is always in ISO week 1. Find Monday of ISO week 1.
  const jan4 = new Date(Date.UTC(isoYear, 0, 4));
  const jan4Day = jan4.getUTCDay() || 7; // Mon=1..Sun=7
  const week1MondayLocalUtcMs = jan4.getTime() - (jan4Day - 1) * 86_400_000;
  const seasonMondayLocalUtcMs = week1MondayLocalUtcMs + (isoWeek - 1) * 7 * 86_400_000;
  const startsAt = seasonMondayLocalUtcMs - UTC_PLUS_7_OFFSET_MS;
  const endsAt = startsAt + 7 * 86_400_000 - 1;
  return { startsAt, endsAt };
}
