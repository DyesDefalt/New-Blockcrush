import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { compareLeagueEntries } from './finalizeSeason';
import { enforcePacerTopCaps } from './pacerEngine';
import { FirestoreLeaderboardStore, LeaderboardStore } from './store';
import {
  FUNCTIONS_REGION,
  LIMITS,
  LeagueTier,
  PACER_LABEL,
  ReplayStatus,
  getUtcPlus7DateString,
  getUtcPlus7SeasonId,
} from './types';

export interface GetLeaderboardRequest {
  type?: 'league' | 'daily';
  seasonId?: string;
  cohortId?: string;
  date?: string;
  limit?: number;
  cursor?: string;
}

export interface LeaderboardRow {
  readonly rank: number;
  readonly uid: string;
  readonly displayName: string;
  readonly avatarId: string;
  readonly score: number;
  readonly lines: number;
  readonly rescues: number;
  readonly submittedAt: number;
  readonly replayStatus: ReplayStatus;
  readonly isBot: boolean;
  /** Hard-coded "Pacer" whenever isBot === true; null for humans. Never configurable. */
  readonly pacerLabel: typeof PACER_LABEL | null;
  readonly isMe: boolean;
}

export interface GetLeaderboardResponse {
  readonly type: 'league' | 'daily';
  readonly seasonId?: string;
  readonly cohortId?: string;
  readonly tier?: LeagueTier;
  readonly date?: string;
  readonly rows: LeaderboardRow[];
  readonly me: LeaderboardRow | null;
  readonly totalEntries: number;
  readonly percentile: number | null;
  readonly nextCursor: string | null;
  readonly cacheControlSeconds: number;
}

function encodeCursor(offset: number): string {
  return Buffer.from(JSON.stringify({ offset }), 'utf8').toString('base64url');
}

function decodeCursor(cursor: string | undefined): number {
  if (!cursor) return 0;
  try {
    const parsed = JSON.parse(Buffer.from(cursor, 'base64url').toString('utf8')) as {
      offset?: unknown;
    };
    if (typeof parsed.offset === 'number' && Number.isInteger(parsed.offset) && parsed.offset >= 0) {
      return parsed.offset;
    }
  } catch {
    // Fall through to HttpsError
  }
  throw new HttpsError('invalid-argument', 'Invalid pagination cursor.');
}

export async function handleGetLeaderboard(
  store: LeaderboardStore,
  authUid: string | null | undefined,
  rawRequest: unknown,
  nowMs: number = Date.now(),
): Promise<GetLeaderboardResponse> {
  if (!authUid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const req: GetLeaderboardRequest =
    rawRequest && typeof rawRequest === 'object' ? (rawRequest as GetLeaderboardRequest) : {};
  const type = req.type ?? 'league';
  if (type !== 'league' && type !== 'daily') {
    throw new HttpsError('invalid-argument', 'type must be "league" or "daily".');
  }

  const offset = decodeCursor(req.cursor);

  if (type === 'daily') {
    const date = req.date ?? getUtcPlus7DateString(nowMs);
    const maxLimit = LIMITS.dailyLeaderboardLimit;
    const limit = Math.max(
      1,
      Math.min(maxLimit, typeof req.limit === 'number' ? Math.trunc(req.limit) : maxLimit),
    );

    const [rawEntries, dailyEntryCount] = await Promise.all([
      store.listDailyEntries(date, maxLimit),
      store.getDailyEntryCount(date),
    ]);
    const uids = rawEntries.map((e) => e.uid);
    const [playersPub, playersPriv] = await Promise.all([
      store.getPlayersPublicByIds(uids),
      store.getPlayersPrivateByIds(uids),
    ]);

    const visible = rawEntries.filter((entry) => {
      if (entry.flagged || entry.replayStatus === 'rejected') return false;
      const priv = playersPriv.get(entry.uid);
      if (priv?.banned) return false;
      const pub = playersPub.get(entry.uid);
      if (pub?.leaderboardOptOut) return false;
      return true;
    });

    visible.sort(compareLeagueEntries);

    const ranked: LeaderboardRow[] = visible.map((entry, idx) => {
      const pub = playersPub.get(entry.uid);
      const isBot = entry.isBot || pub?.isBot === true;
      return {
        rank: idx + 1,
        uid: entry.uid,
        displayName: pub?.displayName ?? (isBot ? 'Pacer' : 'Player'),
        avatarId: pub?.avatarId ?? (isBot ? 'bot_geometric_01' : 'avatar_01'),
        score: entry.score,
        lines: entry.lines,
        rescues: entry.rescues,
        submittedAt: entry.submittedAt,
        replayStatus: entry.replayStatus,
        isBot,
        pacerLabel: isBot ? PACER_LABEL : null,
        isMe: entry.uid === authUid,
      };
    });

    const page = ranked.slice(offset, offset + limit);
    const nextCursor = offset + limit < ranked.length ? encodeCursor(offset + limit) : null;
    let me: LeaderboardRow | null = ranked.find((r) => r.uid === authUid) ?? null;

    if (!me) {
      const myDaily = await store.getDailyEntry(date, authUid);
      if (myDaily && !myDaily.flagged && myDaily.replayStatus !== 'rejected') {
        const [myPub, myPriv] = await Promise.all([
          playersPub.has(authUid)
            ? Promise.resolve(playersPub.get(authUid) ?? null)
            : store.getPlayerPublic(authUid),
          playersPriv.has(authUid)
            ? Promise.resolve(playersPriv.get(authUid) ?? null)
            : store.getPlayerPrivate(authUid),
        ]);
        if (!myPriv?.banned && myPub?.leaderboardOptOut !== true) {
          const higherCount = await store.countDailyEntriesAboveScore(date, myDaily.score);
          const estimatedRank = Math.max(ranked.length + 1, higherCount + 1);
          const isBot = myDaily.isBot || myPub?.isBot === true;
          me = {
            rank: estimatedRank,
            uid: myDaily.uid,
            displayName: myPub?.displayName ?? (isBot ? 'Pacer' : 'Player'),
            avatarId: myPub?.avatarId ?? (isBot ? 'bot_geometric_01' : 'avatar_01'),
            score: myDaily.score,
            lines: myDaily.lines,
            rescues: myDaily.rescues,
            submittedAt: myDaily.submittedAt,
            replayStatus: myDaily.replayStatus,
            isBot,
            pacerLabel: isBot ? PACER_LABEL : null,
            isMe: true,
          };
        }
      }
    }

    const totalEntries = Math.max(ranked.length, dailyEntryCount, me?.rank ?? 0);
    const percentile =
      me && totalEntries > 0 ? Math.max(1, Math.ceil((me.rank / totalEntries) * 100)) : null;

    return {
      type: 'daily',
      date,
      rows: page,
      me,
      totalEntries,
      percentile,
      nextCursor,
      cacheControlSeconds: LIMITS.leaderboardCacheSeconds,
    };
  }

  // Weekly League cohort leaderboard
  const seasonId = req.seasonId ?? getUtcPlus7SeasonId(nowMs);
  let cohortId = req.cohortId;
  if (!cohortId) {
    const myEntry = await store.getLeagueEntry(`${seasonId}_${authUid}`);
    cohortId = myEntry?.cohortId;
  }

  if (!cohortId) {
    return {
      type: 'league',
      seasonId,
      rows: [],
      me: null,
      totalEntries: 0,
      percentile: null,
      nextCursor: null,
      cacheControlSeconds: LIMITS.leaderboardCacheSeconds,
    };
  }

  const cohort = await store.getCohort(cohortId);
  const maxLimit = LIMITS.cohortCapacity;
  const limit = Math.max(
    1,
    Math.min(maxLimit, typeof req.limit === 'number' ? Math.trunc(req.limit) : maxLimit),
  );

  const rawEntries = await store.listLeagueEntriesByCohort(seasonId, cohortId);
  const uids = rawEntries.map((e) => e.uid);
  const [playersPub, playersPriv] = await Promise.all([
    store.getPlayersPublicByIds(uids),
    store.getPlayersPrivateByIds(uids),
  ]);

  const visible = rawEntries.filter((entry) => {
    if (entry.flagged || entry.replayStatus === 'rejected') return false;
    const priv = playersPriv.get(entry.uid);
    if (priv?.banned) return false;
    const pub = playersPub.get(entry.uid);
    if (pub?.leaderboardOptOut) return false;
    return true;
  });

  visible.sort(compareLeagueEntries);
  const capped = enforcePacerTopCaps(visible);

  const ranked: LeaderboardRow[] = capped.map((entry, idx) => {
    const pub = playersPub.get(entry.uid);
    const isBot = entry.isBot || pub?.isBot === true;
    return {
      rank: idx + 1,
      uid: entry.uid,
      displayName: pub?.displayName ?? (isBot ? 'Pacer' : 'Player'),
      avatarId: pub?.avatarId ?? (isBot ? 'bot_geometric_01' : 'avatar_01'),
      score: entry.score,
      lines: entry.lines,
      rescues: entry.rescues,
      submittedAt: entry.submittedAt,
      replayStatus: entry.replayStatus,
      isBot,
      // Hard-coded: NEVER disable Pacer label via config.
      pacerLabel: isBot ? PACER_LABEL : null,
      isMe: entry.uid === authUid,
    };
  });

  const page = ranked.slice(offset, offset + limit);
  const nextCursor = offset + limit < ranked.length ? encodeCursor(offset + limit) : null;
  const me = ranked.find((r) => r.uid === authUid) ?? null;
  const percentile =
    me && ranked.length > 0 ? Math.max(1, Math.ceil((me.rank / ranked.length) * 100)) : null;

  return {
    type: 'league',
    seasonId,
    cohortId,
    tier: cohort?.tier,
    rows: page,
    me,
    totalEntries: ranked.length,
    percentile,
    nextCursor,
    cacheControlSeconds: LIMITS.leaderboardCacheSeconds,
  };
}

export const getLeaderboard = onCall(
  {
    region: FUNCTIONS_REGION,
    enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true',
  },
  async (request) => {
    const store = new FirestoreLeaderboardStore(getFirestore());
    return handleGetLeaderboard(store, request.auth?.uid, request.data);
  },
);
