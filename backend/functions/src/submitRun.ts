import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { compareLeagueEntries } from './finalizeSeason';
import { enforcePacerTopCaps } from './pacerEngine';
import {
  BitMask64,
  computeDailySeed,
  computeReplayHash,
  theoreticalMaxScore,
  validateReplay,
} from './replayValidator';
import { FirestoreLeaderboardStore, LeaderboardStore } from './store';
import {
  CohortDoc,
  DailyEntryDoc,
  FUNCTIONS_REGION,
  GameMode,
  LIMITS,
  LeagueEntryDoc,
  LeagueTier,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  ReplayPayload,
  ReplayPlacement,
  ReplayStatus,
  SeasonDoc,
  UTC_PLUS_7_OFFSET_MS,
  getSeasonBoundsUtcMs,
  getUtcPlus7DateString,
  getUtcPlus7SeasonId,
  placementTierForScore,
} from './types';

export interface SubmitRunRequest {
  mode: GameMode;
  seedHex: string;
  placements: ReplayPlacement[];
  rescueAfterPlacementIndices?: number[];
  score: number;
  lines: number;
  rescues: number;
  durationMs: number;
  seasonId?: string;
  date?: string;
}

export interface SubmitRunResponse {
  readonly accepted: boolean;
  readonly status: 'accepted' | 'rejected_cheat';
  readonly updatedBest: boolean;
  readonly mode: 'classic' | 'daily_scored';
  readonly entryId: string;
  readonly seasonId?: string;
  readonly cohortId?: string;
  readonly tier?: LeagueTier;
  readonly date?: string;
  readonly score: number;
  readonly bestScore: number;
  readonly rank: number | null;
  readonly percentile: number | null;
  readonly totalEntries: number;
  readonly submittedAt: number;
  readonly replayHash: string;
  readonly replayStatus: ReplayStatus;
  readonly flagged: boolean;
  readonly reason?: string;
  readonly validationReason?: string;
}

export interface SubmitRunOptions {
  /** Kept for API compatibility; replays are now ALWAYS deterministically validated (`RT-08`). */
  alwaysValidateReplay?: boolean;
}

function defaultDisplayName(uid: string): string {
  const hashNum = Math.abs(
    uid.split('').reduce((acc, ch) => (acc * 31 + ch.charCodeAt(0)) | 0, 17),
  );
  return `Player-${String(hashNum % 10000).padStart(4, '0')}`;
}

export function validateSubmitRequestShape(raw: unknown): SubmitRunRequest {
  if (!raw || typeof raw !== 'object') {
    throw new HttpsError('invalid-argument', 'Submission payload must be an object.');
  }
  const data = raw as Partial<SubmitRunRequest>;

  if (data.mode !== 'classic' && data.mode !== 'daily_scored') {
    throw new HttpsError(
      'invalid-argument',
      'Only classic and daily_scored runs may be submitted to leaderboards.',
    );
  }
  if (typeof data.seedHex !== 'string' || data.seedHex.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'seedHex is required.');
  }
  try {
    BitMask64.fromHex(data.seedHex);
  } catch {
    throw new HttpsError('invalid-argument', 'seedHex must be a valid 64-bit hex string.');
  }
  if (!Array.isArray(data.placements)) {
    throw new HttpsError('invalid-argument', 'placements must be an array.');
  }
  if (data.placements.length > LIMITS.maxPlacementsPerRun) {
    throw new HttpsError(
      'invalid-argument',
      `placements length exceeds maximum allowed (${LIMITS.maxPlacementsPerRun}).`,
    );
  }
  const normalizedPlacements: ReplayPlacement[] = [];
  for (let i = 0; i < data.placements.length; i++) {
    const rawPlacement = data.placements[i] as Partial<ReplayPlacement> | null | undefined;
    if (!rawPlacement || typeof rawPlacement !== 'object' || Array.isArray(rawPlacement)) {
      throw new HttpsError('invalid-argument', `placements[${i}] must be an object.`);
    }
    const { trayIndex, pieceId, variantIndex, x, y } = rawPlacement;
    if (
      typeof trayIndex !== 'number' ||
      !Number.isInteger(trayIndex) ||
      trayIndex < 0 ||
      trayIndex > 2
    ) {
      throw new HttpsError(
        'invalid-argument',
        `placements[${i}].trayIndex must be an integer between 0 and 2.`,
      );
    }
    if (typeof pieceId !== 'string' || pieceId.trim().length === 0 || pieceId.length > 32) {
      throw new HttpsError(
        'invalid-argument',
        `placements[${i}].pieceId must be a non-empty string.`,
      );
    }
    if (
      typeof variantIndex !== 'number' ||
      !Number.isInteger(variantIndex) ||
      variantIndex < 0
    ) {
      throw new HttpsError(
        'invalid-argument',
        `placements[${i}].variantIndex must be a non-negative integer.`,
      );
    }
    if (typeof x !== 'number' || !Number.isInteger(x) || x < 0 || x > 7) {
      throw new HttpsError(
        'invalid-argument',
        `placements[${i}].x must be an integer between 0 and 7.`,
      );
    }
    if (typeof y !== 'number' || !Number.isInteger(y) || y < 0 || y > 7) {
      throw new HttpsError(
        'invalid-argument',
        `placements[${i}].y must be an integer between 0 and 7.`,
      );
    }
    normalizedPlacements.push({
      trayIndex,
      pieceId,
      variantIndex,
      x,
      y,
    });
  }

  const rescuesIdx = data.rescueAfterPlacementIndices ?? [];
  if (!Array.isArray(rescuesIdx) || rescuesIdx.length > 16) {
    throw new HttpsError('invalid-argument', 'rescueAfterPlacementIndices must be an array.');
  }
  const normalizedRescuesIdx: number[] = [];
  for (let i = 0; i < rescuesIdx.length; i++) {
    const idx = rescuesIdx[i];
    if (typeof idx !== 'number' || !Number.isInteger(idx) || idx < 0) {
      throw new HttpsError(
        'invalid-argument',
        `rescueAfterPlacementIndices[${i}] must be a non-negative integer.`,
      );
    }
    normalizedRescuesIdx.push(idx);
  }

  if (
    typeof data.score !== 'number' ||
    !Number.isInteger(data.score) ||
    data.score < 0 ||
    data.score > LIMITS.maxSafeScore
  ) {
    throw new HttpsError('invalid-argument', 'Invalid score value.');
  }
  if (typeof data.lines !== 'number' || !Number.isInteger(data.lines) || data.lines < 0) {
    throw new HttpsError('invalid-argument', 'Invalid lines value.');
  }
  if (
    typeof data.rescues !== 'number' ||
    !Number.isInteger(data.rescues) ||
    data.rescues < 0 ||
    data.rescues > 1
  ) {
    throw new HttpsError('invalid-argument', 'Invalid rescues value.');
  }
  if (
    typeof data.durationMs !== 'number' ||
    !Number.isFinite(data.durationMs) ||
    data.durationMs < 0
  ) {
    throw new HttpsError('invalid-argument', 'Invalid durationMs value.');
  }
  if (data.seasonId !== undefined && typeof data.seasonId !== 'string') {
    throw new HttpsError('invalid-argument', 'seasonId must be a string.');
  }
  if (data.date !== undefined && typeof data.date !== 'string') {
    throw new HttpsError('invalid-argument', 'date must be a string.');
  }

  return {
    mode: data.mode,
    seedHex: BitMask64.fromHex(data.seedHex).toHex(),
    placements: normalizedPlacements,
    rescueAfterPlacementIndices: normalizedRescuesIdx,
    score: data.score,
    lines: data.lines,
    rescues: data.rescues,
    durationMs: Math.trunc(data.durationMs),
    ...(data.seasonId !== undefined ? { seasonId: data.seasonId } : {}),
    ...(data.date !== undefined ? { date: data.date } : {}),
  };
}

function assertNotBanned(
  priv: PlayerPrivateDoc | null,
  ban: { permanent: boolean; expiresAt?: number } | null,
  uid: string,
  nowMs: number,
): PlayerPrivateDoc {
  const activeBan =
    ban !== null && (ban.permanent || (ban.expiresAt !== undefined && ban.expiresAt > nowMs));

  if (priv?.banned || activeBan) {
    // Generic message per docs/10 §8: never leak ban reason details.
    throw new HttpsError('permission-denied', 'Entry does not meet fair-play rules.');
  }

  return (
    priv ?? {
      uid,
      consentState: 'unknown',
      banned: false,
    }
  );
}

function checkRateLimits(priv: PlayerPrivateDoc, nowMs: number, todayUtc7: string): {
  nextDailyCount: number;
} {
  if (priv.lastSubmitAt !== undefined && nowMs - priv.lastSubmitAt < LIMITS.submitCooldownMs) {
    throw new HttpsError(
      'resource-exhausted',
      'Rate limit exceeded: please wait 30 seconds between submissions.',
    );
  }
  const currentDailyCount =
    priv.dailySubmitDate === todayUtc7 ? (priv.dailySubmitCount ?? 0) : 0;
  if (currentDailyCount >= LIMITS.submitDailyCap) {
    throw new HttpsError(
      'resource-exhausted',
      'Daily submission cap reached (60/day).',
    );
  }
  return { nextDailyCount: currentDailyCount + 1 };
}

/**
 * Fast pre-replay gate rejecting already-banned or rate-limited accounts before running replay CPU.
 * Intentionally returns `void`: all state checks and writes MUST re-read `players_private` inside
 * `runTransaction` so stale pre-tx docs can never bypass rate limits or clobber concurrent writes.
 */
async function precheckBanAndRateLimits(
  store: LeaderboardStore,
  uid: string,
  nowMs: number,
  todayUtc7: string,
): Promise<void> {
  const [priv, ban] = await Promise.all([
    store.getPlayerPrivate(uid),
    store.getBan(uid),
  ]);
  const resolved = assertNotBanned(priv, ban, uid, nowMs);
  checkRateLimits(resolved, nowMs, todayUtc7);
}

async function ensurePlayerPublic(
  store: LeaderboardStore,
  uid: string,
  score: number,
  nowMs: number,
): Promise<PlayerPublicDoc> {
  const existing = await store.getPlayerPublic(uid);
  if (existing) return existing;

  const created: PlayerPublicDoc = {
    uid,
    displayName: defaultDisplayName(uid),
    createdAt: nowMs,
    isBot: false,
    leaderboardOptOut: false,
    tier: placementTierForScore(score),
    avatarId: 'avatar_01',
  };
  await store.setPlayerPublic(created);
  return created;
}

async function resolveActiveSeason(
  store: LeaderboardStore,
  requestedSeasonId: string | undefined,
  nowMs: number,
): Promise<SeasonDoc> {
  const currentSeasonId = getUtcPlus7SeasonId(nowMs);
  const seasonId = requestedSeasonId ?? currentSeasonId;
  const existing = await store.getSeason(seasonId);

  if (existing) {
    if (existing.status !== 'active' || nowMs < existing.startsAt || nowMs > existing.endsAt) {
      throw new HttpsError('failed-precondition', 'Season has ended.');
    }
    return existing;
  }

  // Only auto-provision the current active UTC+7 season.
  if (seasonId !== currentSeasonId) {
    throw new HttpsError('failed-precondition', 'Season has ended.');
  }
  const { startsAt, endsAt } = getSeasonBoundsUtcMs(seasonId);
  const created: SeasonDoc = {
    seasonId,
    startsAt,
    endsAt,
    status: 'active',
  };
  await store.setSeason(created);
  return created;
}

function isValidDailySubmissionWindow(requestedDate: string, nowMs: number): boolean {
  const todayUtc7 = getUtcPlus7DateString(nowMs);
  if (requestedDate === todayUtc7) return true;

  // Allow 5-minute grace period after 00:00 UTC+7 for yesterday's Daily Challenge.
  const shiftedNow = nowMs + UTC_PLUS_7_OFFSET_MS;
  const msIntoDay = ((shiftedNow % 86_400_000) + 86_400_000) % 86_400_000;
  if (msIntoDay <= LIMITS.dailyGracePeriodMs) {
    const yesterdayUtc7 = getUtcPlus7DateString(nowMs - 86_400_000);
    return requestedDate === yesterdayUtc7;
  }
  return false;
}

/**
 * Pure, testable implementation of `submitRun` (`RT-01`, `RT-06`, `RT-08`).
 * Enforces:
 * - Auth, ban check, mode gate, bounded & schema-validated placements (`<= 5000`),
 *   theoretical max score bound, and transactional 1/30s & 60/day rate limits.
 * - Unconditional deterministic replay validation for ALL ranks (including `#11+`).
 * - Rejection with `status: 'rejected_cheat'` BEFORE mutating any existing valid entry,
 *   preserving prior legitimate personal bests.
 * - Real Firestore transaction (strict reads-before-writes) re-reading `players_private`
 *   inside the transaction with atomic daily `entryCount` and cohort `memberCount` increments.
 */
export async function handleSubmitRun(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  rawData: unknown,
  nowMs: number = Date.now(),
  _options?: SubmitRunOptions,
): Promise<SubmitRunResponse> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const req = validateSubmitRequestShape(rawData);
  const todayUtc7 = getUtcPlus7DateString(nowMs);

  // Theoretical maximum score sanity check (anti-cheat layer 2)
  const maxAllowedScore = theoreticalMaxScore(req.placements.length);
  if (req.score > maxAllowedScore) {
    throw new HttpsError(
      'invalid-argument',
      `Score ${req.score} exceeds theoretical maximum ${maxAllowedScore} for ${req.placements.length} placements.`,
    );
  }

  // Fast pre-check before running replay CPU (authoritative check re-runs inside runTransaction).
  await precheckBanAndRateLimits(store, authUid, nowMs, todayUtc7);

  const replayPayload: ReplayPayload = {
    seedHex: req.seedHex,
    mode: req.mode,
    placements: req.placements,
    rescueAfterPlacementIndices: req.rescueAfterPlacementIndices ?? [],
    score: req.score,
    lines: req.lines,
    rescues: req.rescues,
  };
  const replayHash = computeReplayHash(replayPayload);

  if (req.mode === 'daily_scored') {
    const date = req.date ?? todayUtc7;
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !isValidDailySubmissionWindow(date, nowMs)) {
      throw new HttpsError('failed-precondition', 'Daily challenge window has closed.');
    }
    const expectedDailySeed = computeDailySeed(date).toHex();
    if (req.seedHex !== expectedDailySeed) {
      throw new HttpsError('invalid-argument', 'Daily challenge seed mismatch.');
    }

    const entryId = `daily_${date}_${authUid}`;

    // Always validate replay deterministically BEFORE touching any persisted entry (`RT-08`).
    const check = validateReplay(replayPayload);
    if (!check.valid) {
      const preservedScore = await store.runTransaction(async (txStore) => {
        const [txPriv, txBan, existing] = await Promise.all([
          txStore.getPlayerPrivate(authUid),
          txStore.getBan(authUid),
          txStore.getDailyEntry(date, authUid),
        ]);
        const resolvedPriv = assertNotBanned(txPriv, txBan, authUid, nowMs);
        const { nextDailyCount } = checkRateLimits(resolvedPriv, nowMs, todayUtc7);
        await txStore.setPlayerPrivate({
          ...resolvedPriv,
          lastSubmitAt: nowMs,
          dailySubmitDate: todayUtc7,
          dailySubmitCount: nextDailyCount,
        });
        return existing && !existing.flagged && existing.replayStatus !== 'rejected'
          ? existing.score
          : 0;
      });
      return {
        accepted: false,
        status: 'rejected_cheat',
        updatedBest: false,
        mode: 'daily_scored',
        entryId,
        date,
        score: req.score,
        bestScore: preservedScore,
        rank: null,
        percentile: null,
        totalEntries: 0,
        submittedAt: nowMs,
        replayHash,
        replayStatus: 'rejected',
        flagged: true,
        reason: 'rejected_cheat',
        validationReason: check.reason,
      };
    }

    await ensurePlayerPublic(store, authUid, req.score, nowMs);

    const txOutcome = await store.runTransaction(async (txStore) => {
      // Reads first (strict Firestore transaction ordering)
      const [txPriv, txBan, existing] = await Promise.all([
        txStore.getPlayerPrivate(authUid),
        txStore.getBan(authUid),
        txStore.getDailyEntry(date, authUid),
      ]);
      const resolvedPriv = assertNotBanned(txPriv, txBan, authUid, nowMs);
      const { nextDailyCount } = checkRateLimits(resolvedPriv, nowMs, todayUtc7);

      if (existing) {
        if (existing.replayHash === replayHash) {
          return { existing, isDuplicate: true };
        }
        throw new HttpsError(
          'already-exists',
          'Daily Challenge scored attempt has already been submitted for this date.',
        );
      }

      // Writes after all reads
      const entry: DailyEntryDoc = {
        date,
        uid: authUid,
        score: req.score,
        lines: req.lines,
        rescues: req.rescues,
        submittedAt: nowMs,
        replayHash,
        replayStatus: 'verified',
        replayValidated: true,
        isBot: false,
        flagged: false,
      };
      await txStore.setDailyEntry(entry);
      await txStore.incrementDailyEntryCount(date, 1, nowMs);
      await txStore.savePrivateReplay({
        ...replayPayload,
        entryId,
        uid: authUid,
        submittedAt: nowMs,
      });
      await txStore.setPlayerPrivate({
        ...resolvedPriv,
        lastSubmitAt: nowMs,
        dailySubmitDate: todayUtc7,
        dailySubmitCount: nextDailyCount,
      });
      return { existing: entry, isDuplicate: false };
    });

    const [topDailyRaw, dailyEntryCount] = await Promise.all([
      store.listDailyEntries(date, LIMITS.dailyLeaderboardLimit),
      store.getDailyEntryCount(date),
    ]);
    const topDaily = topDailyRaw.filter((e) => !e.flagged && e.replayStatus !== 'rejected');
    topDaily.sort(compareLeagueEntries);
    const rankIdx = topDaily.findIndex((e) => e.uid === authUid);
    const rank = rankIdx >= 0 ? rankIdx + 1 : null;
    const totalEntries = Math.max(topDaily.length, dailyEntryCount);
    const percentile =
      rank !== null && totalEntries > 0 ? Math.max(1, Math.ceil((rank / totalEntries) * 100)) : null;

    if (txOutcome.isDuplicate) {
      return {
        accepted: true,
        status: 'accepted',
        updatedBest: false,
        mode: 'daily_scored',
        entryId,
        date,
        score: req.score,
        bestScore: txOutcome.existing.score,
        rank,
        percentile,
        totalEntries,
        submittedAt: txOutcome.existing.submittedAt,
        replayHash: txOutcome.existing.replayHash,
        replayStatus: txOutcome.existing.replayStatus,
        flagged: Boolean(txOutcome.existing.flagged),
      };
    }

    return {
      accepted: true,
      status: 'accepted',
      updatedBest: true,
      mode: 'daily_scored',
      entryId,
      date,
      score: req.score,
      bestScore: txOutcome.existing.score,
      rank,
      percentile,
      totalEntries,
      submittedAt: nowMs,
      replayHash,
      replayStatus: 'verified',
      flagged: false,
    };
  }

  // Classic Weekly League submission
  const season = await resolveActiveSeason(store, req.seasonId, nowMs);
  const entryId = `${season.seasonId}_${authUid}`;

  // Always validate replay deterministically BEFORE mutating or overwriting entries/{seasonId}_{uid} (`RT-08`).
  const check = validateReplay(replayPayload);
  if (!check.valid) {
    const { preservedValid, playerPub } = await store.runTransaction(async (txStore) => {
      const [txPriv, txBan, existing, pub] = await Promise.all([
        txStore.getPlayerPrivate(authUid),
        txStore.getBan(authUid),
        txStore.getLeagueEntry(entryId),
        txStore.getPlayerPublic(authUid),
      ]);
      const resolvedPriv = assertNotBanned(txPriv, txBan, authUid, nowMs);
      const { nextDailyCount } = checkRateLimits(resolvedPriv, nowMs, todayUtc7);
      await txStore.setPlayerPrivate({
        ...resolvedPriv,
        lastSubmitAt: nowMs,
        dailySubmitDate: todayUtc7,
        dailySubmitCount: nextDailyCount,
      });
      const validExisting =
        existing && !existing.flagged && existing.replayStatus !== 'rejected' ? existing : null;
      return { preservedValid: validExisting, playerPub: pub };
    });

    return {
      accepted: false,
      status: 'rejected_cheat',
      updatedBest: false,
      mode: 'classic',
      entryId,
      seasonId: season.seasonId,
      cohortId: preservedValid?.cohortId,
      tier: playerPub?.tier,
      score: req.score,
      bestScore: preservedValid ? preservedValid.score : 0,
      rank: null,
      percentile: null,
      totalEntries: 0,
      submittedAt: nowMs,
      replayHash,
      replayStatus: 'rejected',
      flagged: true,
      reason: 'rejected_cheat',
      validationReason: check.reason,
    };
  }

  const playerPub = await ensurePlayerPublic(store, authUid, req.score, nowMs);

  const txResult = await store.runTransaction(async (txStore) => {
    // Strictly execute ALL reads before ANY writes (`RT-06`).
    const [txPriv, txBan, existing] = await Promise.all([
      txStore.getPlayerPrivate(authUid),
      txStore.getBan(authUid),
      txStore.getLeagueEntry(entryId),
    ]);
    const resolvedPriv = assertNotBanned(txPriv, txBan, authUid, nowMs);
    const { nextDailyCount } = checkRateLimits(resolvedPriv, nowMs, todayUtc7);

    // Idempotent best-score rule: NEVER lower an existing valid best score.
    if (
      existing &&
      !existing.flagged &&
      existing.replayStatus !== 'rejected' &&
      req.score <= existing.score
    ) {
      await txStore.setPlayerPrivate({
        ...resolvedPriv,
        lastSubmitAt: nowMs,
        dailySubmitDate: todayUtc7,
        dailySubmitCount: nextDailyCount,
      });
      return {
        updatedBest: false,
        entry: existing,
      };
    }

    let cohortId = existing?.cohortId;
    let openCohortToIncrement: CohortDoc | null = null;
    let newCohortToCreate: CohortDoc | null = null;

    if (!cohortId) {
      const open = await txStore.findOpenCohort(
        season.seasonId,
        playerPub.tier,
        LIMITS.cohortCapacity,
      );
      if (open) {
        cohortId = open.cohortId;
        openCohortToIncrement = open;
      } else {
        const allCohorts = await txStore.listCohortsBySeason(season.seasonId);
        const tierCount = allCohorts.filter((c) => c.tier === playerPub.tier).length;
        cohortId = `${season.seasonId}_${playerPub.tier}_${tierCount + 1}`;
        newCohortToCreate = {
          cohortId,
          seasonId: season.seasonId,
          tier: playerPub.tier,
          memberCount: 1,
          createdAt: nowMs,
        };
      }
    }

    // All reads complete — execute writes now.
    if (openCohortToIncrement) {
      await txStore.incrementCohortMemberCount(openCohortToIncrement.cohortId, 1);
    } else if (newCohortToCreate) {
      await txStore.setCohort(newCohortToCreate);
    }

    const newEntry: LeagueEntryDoc = {
      entryId,
      seasonId: season.seasonId,
      cohortId,
      uid: authUid,
      mode: 'classic',
      score: req.score,
      lines: req.lines,
      rescues: req.rescues,
      durationMs: req.durationMs,
      submittedAt: nowMs,
      replayHash,
      replayStatus: 'verified',
      replayValidated: true,
      isBot: false,
      flagged: false,
    };

    await txStore.setLeagueEntry(newEntry);
    await txStore.savePrivateReplay({
      ...replayPayload,
      entryId,
      uid: authUid,
      submittedAt: nowMs,
    });
    await txStore.setPlayerPrivate({
      ...resolvedPriv,
      lastSubmitAt: nowMs,
      dailySubmitDate: todayUtc7,
      dailySubmitCount: nextDailyCount,
    });

    return {
      updatedBest: true,
      entry: newEntry,
    };
  });

  const cohortEntries = (
    await store.listLeagueEntriesByCohort(season.seasonId, txResult.entry.cohortId)
  ).filter((e) => !e.flagged && e.replayStatus !== 'rejected');
  cohortEntries.sort(compareLeagueEntries);
  const cappedEntries = enforcePacerTopCaps(cohortEntries);
  const rankIdx = cappedEntries.findIndex((e) => e.uid === authUid);
  const rank = rankIdx >= 0 ? rankIdx + 1 : null;
  const totalEntries = cappedEntries.length;
  const percentile =
    rank !== null && totalEntries > 0 ? Math.max(1, Math.ceil((rank / totalEntries) * 100)) : null;

  return {
    accepted: true,
    status: 'accepted',
    updatedBest: txResult.updatedBest,
    mode: 'classic',
    entryId,
    seasonId: season.seasonId,
    cohortId: txResult.entry.cohortId,
    tier: playerPub.tier,
    score: req.score,
    bestScore: txResult.entry.score,
    rank,
    percentile,
    totalEntries,
    submittedAt: txResult.entry.submittedAt,
    replayHash: txResult.entry.replayHash,
    replayStatus: txResult.entry.replayStatus,
    flagged: txResult.entry.flagged,
  };
}

export const submitRun = onCall(
  {
    region: FUNCTIONS_REGION,
    enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true',
  },
  async (request) => {
    const store = new FirestoreLeaderboardStore(getFirestore());
    return handleSubmitRun(store, request.auth?.uid, request.data);
  },
);
