import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { compareLeagueEntries } from './finalizeSeason';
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
  GameMode,
  LIMITS,
  LeagueEntryDoc,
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
  readonly updatedBest: boolean;
  readonly mode: 'classic' | 'daily_scored';
  readonly entryId: string;
  readonly seasonId?: string;
  readonly cohortId?: string;
  readonly date?: string;
  readonly bestScore: number;
  readonly rank: number | null;
  readonly replayHash: string;
  readonly replayStatus: ReplayStatus;
  readonly flagged: boolean;
  readonly validationReason?: string;
}

export interface SubmitRunOptions {
  /** Force immediate replay validation even outside top 10 (useful for suspicious runs/testing). */
  alwaysValidateReplay?: boolean;
}

function defaultDisplayName(uid: string): string {
  const hashNum = Math.abs(
    uid.split('').reduce((acc, ch) => (acc * 31 + ch.charCodeAt(0)) | 0, 17),
  );
  return `Player-${String(hashNum % 10000).padStart(4, '0')}`;
}

function validateSubmitRequestShape(raw: unknown): SubmitRunRequest {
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
  const rescuesIdx = data.rescueAfterPlacementIndices ?? [];
  if (!Array.isArray(rescuesIdx)) {
    throw new HttpsError('invalid-argument', 'rescueAfterPlacementIndices must be an array.');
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

  return {
    mode: data.mode,
    seedHex: BitMask64.fromHex(data.seedHex).toHex(),
    placements: data.placements,
    rescueAfterPlacementIndices: rescuesIdx,
    score: data.score,
    lines: data.lines,
    rescues: data.rescues,
    durationMs: Math.trunc(data.durationMs),
    seasonId: data.seasonId,
    date: data.date,
  };
}

async function ensureNotBanned(
  store: LeaderboardStore,
  uid: string,
  nowMs: number,
): Promise<PlayerPrivateDoc> {
  const [priv, ban] = await Promise.all([
    store.getPlayerPrivate(uid),
    store.getBan(uid),
  ]);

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

async function resolveOrCreateCohort(
  store: LeaderboardStore,
  seasonId: string,
  tier: PlayerPublicDoc['tier'],
  nowMs: number,
): Promise<CohortDoc> {
  const open = await store.findOpenCohort(seasonId, tier, LIMITS.cohortCapacity);
  if (open) {
    const updated: CohortDoc = { ...open, memberCount: open.memberCount + 1 };
    await store.setCohort(updated);
    return updated;
  }

  const allCohorts = await store.listCohortsBySeason(seasonId);
  const tierCount = allCohorts.filter((c) => c.tier === tier).length;
  const cohortId = `${seasonId}_${tier}_${tierCount + 1}`;
  const created: CohortDoc = {
    cohortId,
    seasonId,
    tier,
    memberCount: 1,
    createdAt: nowMs,
  };
  await store.setCohort(created);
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
 * Pure, testable implementation of `submitRun`.
 * Enforces auth, ban check, mode gate, theoretical max score bound, 1/30s & 60/day rate limits,
 * UTC+7 active season / daily window, idempotent best-score transaction, private replay storage,
 * and top-10 replay validation.
 */
export async function handleSubmitRun(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  rawData: unknown,
  nowMs: number = Date.now(),
  options?: SubmitRunOptions,
): Promise<SubmitRunResponse> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const req = validateSubmitRequestShape(rawData);
  const priv = await ensureNotBanned(store, authUid, nowMs);

  // Theoretical maximum score sanity check (anti-cheat layer 2)
  const maxAllowedScore = theoreticalMaxScore(req.placements.length);
  if (req.score > maxAllowedScore) {
    throw new HttpsError(
      'invalid-argument',
      `Score ${req.score} exceeds theoretical maximum ${maxAllowedScore} for ${req.placements.length} placements.`,
    );
  }

  const todayUtc7 = getUtcPlus7DateString(nowMs);
  const { nextDailyCount } = checkRateLimits(priv, nowMs, todayUtc7);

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
    await ensurePlayerPublic(store, authUid, req.score, nowMs);

    const txOutcome = await store.runTransaction(async (txStore) => {
      const existing = await txStore.getDailyEntry(date, authUid);
      if (existing) {
        if (existing.replayHash === replayHash) {
          return { existing, isDuplicate: true };
        }
        throw new HttpsError(
          'already-exists',
          'Daily Challenge scored attempt has already been submitted for this date.',
        );
      }

      const entry: DailyEntryDoc = {
        date,
        uid: authUid,
        score: req.score,
        lines: req.lines,
        rescues: req.rescues,
        submittedAt: nowMs,
        replayHash,
        replayStatus: 'pending',
        replayValidated: false,
        isBot: false,
        flagged: false,
      };
      await txStore.setDailyEntry(entry);
      await txStore.savePrivateReplay({
        ...replayPayload,
        entryId,
        uid: authUid,
        submittedAt: nowMs,
      });
      await txStore.setPlayerPrivate({
        ...priv,
        lastSubmitAt: nowMs,
        dailySubmitDate: todayUtc7,
        dailySubmitCount: nextDailyCount,
      });
      return { existing: entry, isDuplicate: false };
    });

    const allDaily = (await store.listDailyEntries(date)).filter(
      (e) => !e.flagged && e.replayStatus !== 'rejected',
    );
    allDaily.sort(compareLeagueEntries);
    const rankIdx = allDaily.findIndex((e) => e.uid === authUid);
    const rank = rankIdx >= 0 ? rankIdx + 1 : null;

    if (txOutcome.isDuplicate) {
      return {
        accepted: true,
        updatedBest: false,
        mode: 'daily_scored',
        entryId,
        date,
        bestScore: txOutcome.existing.score,
        rank,
        replayHash: txOutcome.existing.replayHash,
        replayStatus: txOutcome.existing.replayStatus,
        flagged: Boolean(txOutcome.existing.flagged),
      };
    }

    const shouldAudit =
      options?.alwaysValidateReplay === true ||
      (rank !== null && rank <= LIMITS.topNReplayValidation);

    let replayStatus: ReplayStatus = 'pending';
    let flagged = false;
    let validationReason: string | undefined;

    if (shouldAudit) {
      const check = validateReplay(replayPayload);
      if (check.valid) {
        replayStatus = 'verified';
        await store.setDailyEntry({
          ...txOutcome.existing,
          replayStatus: 'verified',
          replayValidated: true,
          flagged: false,
        });
      } else {
        replayStatus = 'rejected';
        flagged = true;
        validationReason = check.reason;
        await store.setDailyEntry({
          ...txOutcome.existing,
          replayStatus: 'rejected',
          replayValidated: false,
          flagged: true,
        });
      }
    }

    return {
      accepted: !flagged,
      updatedBest: !flagged,
      mode: 'daily_scored',
      entryId,
      date,
      bestScore: txOutcome.existing.score,
      rank: flagged ? null : rank,
      replayHash,
      replayStatus,
      flagged,
      validationReason,
    };
  }

  // Classic Weekly League submission
  const season = await resolveActiveSeason(store, req.seasonId, nowMs);
  const playerPub = await ensurePlayerPublic(store, authUid, req.score, nowMs);
  const entryId = `${season.seasonId}_${authUid}`;

  const txResult = await store.runTransaction(async (txStore) => {
    const existing = await txStore.getLeagueEntry(entryId);

    // Idempotent best-score rule: NEVER lower an existing valid best score.
    if (
      existing &&
      !existing.flagged &&
      existing.replayStatus !== 'rejected' &&
      req.score <= existing.score
    ) {
      await txStore.setPlayerPrivate({
        ...priv,
        lastSubmitAt: nowMs,
        dailySubmitDate: todayUtc7,
        dailySubmitCount: nextDailyCount,
      });
      return {
        updatedBest: false,
        entry: existing,
        previousValidEntry: existing,
      };
    }

    const cohortId =
      existing?.cohortId ??
      (await resolveOrCreateCohort(txStore, season.seasonId, playerPub.tier, nowMs)).cohortId;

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
      replayStatus: 'pending',
      replayValidated: false,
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
      ...priv,
      lastSubmitAt: nowMs,
      dailySubmitDate: todayUtc7,
      dailySubmitCount: nextDailyCount,
    });

    return {
      updatedBest: true,
      entry: newEntry,
      previousValidEntry:
        existing && !existing.flagged && existing.replayStatus !== 'rejected'
          ? existing
          : null,
    };
  });

  const cohortEntries = (
    await store.listLeagueEntriesByCohort(season.seasonId, txResult.entry.cohortId)
  ).filter((e) => !e.flagged && e.replayStatus !== 'rejected');
  cohortEntries.sort(compareLeagueEntries);
  const rankIdx = cohortEntries.findIndex((e) => e.uid === authUid);
  const rank = rankIdx >= 0 ? rankIdx + 1 : null;

  if (!txResult.updatedBest) {
    return {
      accepted: true,
      updatedBest: false,
      mode: 'classic',
      entryId,
      seasonId: season.seasonId,
      cohortId: txResult.entry.cohortId,
      bestScore: txResult.entry.score,
      rank,
      replayHash: txResult.entry.replayHash,
      replayStatus: txResult.entry.replayStatus,
      flagged: txResult.entry.flagged,
    };
  }

  // Async/post-write replay audit for top-10 entries or anomalous scoring speed.
  const suspiciousSpeed =
    req.durationMs > 0 && req.score / (req.durationMs / 1000) > 500;
  const shouldAudit =
    options?.alwaysValidateReplay === true ||
    suspiciousSpeed ||
    (rank !== null && rank <= LIMITS.topNReplayValidation);

  let replayStatus: ReplayStatus = 'pending';
  let flagged = false;
  let validationReason: string | undefined;

  if (shouldAudit) {
    const check = validateReplay(replayPayload);
    if (check.valid) {
      replayStatus = 'verified';
      await store.setLeagueEntry({
        ...txResult.entry,
        replayStatus: 'verified',
        replayValidated: true,
        flagged: false,
      });
    } else {
      replayStatus = 'rejected';
      flagged = true;
      validationReason = check.reason;
      await store.setLeagueEntry({
        ...txResult.entry,
        replayStatus: 'rejected',
        replayValidated: false,
        flagged: true,
      });
    }
  }

  return {
    accepted: !flagged,
    updatedBest: !flagged,
    mode: 'classic',
    entryId,
    seasonId: season.seasonId,
    cohortId: txResult.entry.cohortId,
    bestScore: txResult.entry.score,
    rank: flagged ? null : rank,
    replayHash,
    replayStatus,
    flagged,
    validationReason,
  };
}

export const submitRun = onCall({ enforceAppCheck: true }, async (request) => {
  const store = new FirestoreLeaderboardStore(getFirestore());
  return handleSubmitRun(store, request.auth?.uid, request.data);
});
