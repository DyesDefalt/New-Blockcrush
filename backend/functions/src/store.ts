import {
  DocumentReference,
  FieldValue,
  Firestore,
  Transaction,
} from 'firebase-admin/firestore';
import {
  COLLECTIONS,
  CohortDoc,
  DailyEntryDoc,
  DailyMetaDoc,
  LIMITS,
  LeagueEntryDoc,
  LeagueTier,
  PendingSeasonRewardDoc,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  ReplayPayload,
  ScrubbedBannedPlayerPrivateDoc,
  SeasonDoc,
} from './types';

export interface BanDoc {
  uid: string;
  reason: string;
  createdAt: number;
  expiresAt?: number;
  permanent: boolean;
}

export interface ReportDoc {
  reportId: string;
  reporterUid: string;
  targetUid: string;
  reason: 'inappropriate_name' | 'cheating' | 'other';
  details?: string;
  createdAt: number;
  status: 'open' | 'reviewed' | 'dismissed';
}

export interface SeasonLockDoc {
  seasonId: string;
  status: 'locked' | 'completed';
  lockedAt: number;
  completedAt?: number;
}

export interface PrivateReplayDoc extends ReplayPayload {
  entryId: string;
  uid: string;
  submittedAt: number;
}

export interface UserDataDeletionSummary {
  readonly deletedPlayerPublic: boolean;
  readonly deletedLeagueEntries: number;
  readonly deletedDailyEntries: number;
  readonly deletedPrivateReplays: number;
  readonly deletedPendingRewards: number;
  readonly playerPrivateAction: 'deleted' | 'scrubbed_banned' | 'none';
}

export interface LeaderboardStore {
  getPlayerPublic(uid: string): Promise<PlayerPublicDoc | null>;
  setPlayerPublic(doc: PlayerPublicDoc): Promise<void>;
  getPlayersPublicByIds(uids: readonly string[]): Promise<Map<string, PlayerPublicDoc>>;

  getPlayerPrivate(uid: string): Promise<PlayerPrivateDoc | null>;
  setPlayerPrivate(doc: PlayerPrivateDoc): Promise<void>;
  getPlayersPrivateByIds(uids: readonly string[]): Promise<Map<string, PlayerPrivateDoc>>;

  getBan(uid: string): Promise<BanDoc | null>;
  setBan(doc: BanDoc): Promise<void>;

  getSeason(seasonId: string): Promise<SeasonDoc | null>;
  setSeason(doc: SeasonDoc): Promise<void>;

  getCohort(cohortId: string): Promise<CohortDoc | null>;
  setCohort(doc: CohortDoc): Promise<void>;
  incrementCohortMemberCount(cohortId: string, delta: number): Promise<void>;
  listCohortsBySeason(seasonId: string): Promise<CohortDoc[]>;
  findOpenCohort(seasonId: string, tier: LeagueTier, maxMembers: number): Promise<CohortDoc | null>;

  getLeagueEntry(entryId: string): Promise<LeagueEntryDoc | null>;
  setLeagueEntry(doc: LeagueEntryDoc): Promise<void>;
  deleteLeagueEntry(entryId: string): Promise<void>;
  listLeagueEntriesByCohort(seasonId: string, cohortId: string): Promise<LeagueEntryDoc[]>;

  getDailyEntry(date: string, uid: string): Promise<DailyEntryDoc | null>;
  setDailyEntry(doc: DailyEntryDoc): Promise<void>;
  listDailyEntries(date: string, limit?: number): Promise<DailyEntryDoc[]>;
  getDailyEntryCount(date: string): Promise<number>;
  countDailyEntriesAboveScore(date: string, score: number): Promise<number>;
  incrementDailyEntryCount(date: string, delta: number, nowMs: number): Promise<void>;

  savePrivateReplay(doc: PrivateReplayDoc): Promise<void>;
  getPrivateReplay(entryId: string): Promise<PrivateReplayDoc | null>;

  setPendingSeasonReward(doc: PendingSeasonRewardDoc): Promise<void>;
  listUnclaimedPendingSeasonRewards(uid: string): Promise<PendingSeasonRewardDoc[]>;
  markPendingSeasonRewardClaimed(uid: string, seasonId: string, claimedAt: number): Promise<void>;

  createReport(doc: ReportDoc): Promise<void>;
  listReports(): Promise<ReportDoc[]>;

  deleteUserDataRecords(uid: string, nowMs: number): Promise<UserDataDeletionSummary>;

  /**
   * Atomically acquires a lock for `seasonId`.
   * Returns `true` if newly locked, or `false` if already locked/completed.
   */
  acquireSeasonLock(seasonId: string, nowMs: number): Promise<boolean>;
  completeSeasonLock(seasonId: string, nowMs: number): Promise<void>;
  getSeasonLock(seasonId: string): Promise<SeasonLockDoc | null>;

  /** Executes callback inside a transaction (serialized in-memory or Firestore runTransaction). */
  runTransaction<T>(fn: (txStore: LeaderboardStore) => Promise<T>): Promise<T>;
}

/**
 * Mirrors live Firestore Admin SDK's strict rejection of `undefined` property values
 * (when `ignoreUndefinedProperties` is not enabled). Used by `InMemoryLeaderboardStore`
 * so unit tests catch any accidental `undefined` writes before production.
 */
export function assertNoUndefinedProperties(value: unknown, path = 'doc'): void {
  if (value === undefined) {
    throw new Error(`Firestore value error: Cannot use "undefined" as a Firestore value at ${path}.`);
  }
  if (value === null || typeof value !== 'object') {
    return;
  }
  if (Array.isArray(value)) {
    for (let i = 0; i < value.length; i++) {
      assertNoUndefinedProperties(value[i], `${path}[${i}]`);
    }
    return;
  }
  const proto = Object.getPrototypeOf(value);
  if (proto !== Object.prototype && proto !== null) {
    // Skip non-plain class instances (e.g. FieldValue transforms).
    return;
  }
  for (const [key, val] of Object.entries(value as Record<string, unknown>)) {
    if (val === undefined) {
      throw new Error(
        `Firestore value error: Cannot use "undefined" as a Firestore value (found in field "${path}.${key}").`,
      );
    }
    assertNoUndefinedProperties(val, `${path}.${key}`);
  }
}

function normalizeDailyLimit(limit?: number): number {
  const requested = typeof limit === 'number' && Number.isFinite(limit)
    ? Math.trunc(limit)
    : LIMITS.dailyLeaderboardLimit;
  return Math.max(1, Math.min(LIMITS.dailyLeaderboardLimit, requested));
}

/**
 * Real Firestore Transaction-bound store (`RT-06`).
 * Every read uses `tx.get` / `tx.getAll` and every write uses `tx.set` / `tx.update` / `tx.delete` / `tx.create`.
 * Callers MUST execute all reads before any writes inside `runTransaction`.
 */
export class FirestoreTxStore implements LeaderboardStore {
  constructor(
    private readonly db: Firestore,
    private readonly tx: Transaction,
  ) {}

  async getPlayerPublic(uid: string): Promise<PlayerPublicDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.players).doc(uid));
    return snap.exists
      ? ({ uid: snap.id, ...(snap.data() as Partial<PlayerPublicDoc>) } as PlayerPublicDoc)
      : null;
  }

  async setPlayerPublic(doc: PlayerPublicDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.players).doc(doc.uid), doc, { merge: true });
  }

  async getPlayersPublicByIds(uids: readonly string[]): Promise<Map<string, PlayerPublicDoc>> {
    const map = new Map<string, PlayerPublicDoc>();
    if (uids.length === 0) return map;
    const refs = uids.map((uid) => this.db.collection(COLLECTIONS.players).doc(uid));
    const snaps = await this.tx.getAll(...refs);
    for (const snap of snaps) {
      if (snap.exists) {
        map.set(
          snap.id,
          { uid: snap.id, ...(snap.data() as Partial<PlayerPublicDoc>) } as PlayerPublicDoc,
        );
      }
    }
    return map;
  }

  async getPlayerPrivate(uid: string): Promise<PlayerPrivateDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.playersPrivate).doc(uid));
    return snap.exists
      ? ({ uid: snap.id, ...(snap.data() as Partial<PlayerPrivateDoc>) } as PlayerPrivateDoc)
      : null;
  }

  async setPlayerPrivate(doc: PlayerPrivateDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.playersPrivate).doc(doc.uid), doc, { merge: true });
  }

  async getPlayersPrivateByIds(uids: readonly string[]): Promise<Map<string, PlayerPrivateDoc>> {
    const map = new Map<string, PlayerPrivateDoc>();
    if (uids.length === 0) return map;
    const refs = uids.map((uid) => this.db.collection(COLLECTIONS.playersPrivate).doc(uid));
    const snaps = await this.tx.getAll(...refs);
    for (const snap of snaps) {
      if (snap.exists) {
        map.set(
          snap.id,
          { uid: snap.id, ...(snap.data() as Partial<PlayerPrivateDoc>) } as PlayerPrivateDoc,
        );
      }
    }
    return map;
  }

  async getBan(uid: string): Promise<BanDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.bans).doc(uid));
    return snap.exists ? (snap.data() as BanDoc) : null;
  }

  async setBan(doc: BanDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.bans).doc(doc.uid), doc);
  }

  async getSeason(seasonId: string): Promise<SeasonDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.seasons).doc(seasonId));
    return snap.exists ? (snap.data() as SeasonDoc) : null;
  }

  async setSeason(doc: SeasonDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.seasons).doc(doc.seasonId), doc, { merge: true });
  }

  async getCohort(cohortId: string): Promise<CohortDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.cohorts).doc(cohortId));
    return snap.exists ? (snap.data() as CohortDoc) : null;
  }

  async setCohort(doc: CohortDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.cohorts).doc(doc.cohortId), doc, { merge: true });
  }

  async incrementCohortMemberCount(cohortId: string, delta: number): Promise<void> {
    this.tx.update(this.db.collection(COLLECTIONS.cohorts).doc(cohortId), {
      memberCount: FieldValue.increment(delta),
    });
  }

  async listCohortsBySeason(seasonId: string): Promise<CohortDoc[]> {
    const query = this.db.collection(COLLECTIONS.cohorts).where('seasonId', '==', seasonId);
    const snap = await this.tx.get(query);
    return snap.docs.map((d) => d.data() as CohortDoc);
  }

  async findOpenCohort(
    seasonId: string,
    tier: LeagueTier,
    maxMembers: number,
  ): Promise<CohortDoc | null> {
    const query = this.db
      .collection(COLLECTIONS.cohorts)
      .where('seasonId', '==', seasonId)
      .where('tier', '==', tier)
      .where('memberCount', '<', maxMembers)
      .orderBy('memberCount', 'asc')
      .limit(1);
    const snap = await this.tx.get(query);
    if (snap.empty) return null;
    return snap.docs[0].data() as CohortDoc;
  }

  async getLeagueEntry(entryId: string): Promise<LeagueEntryDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.entries).doc(entryId));
    return snap.exists ? (snap.data() as LeagueEntryDoc) : null;
  }

  async setLeagueEntry(doc: LeagueEntryDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.entries).doc(doc.entryId), doc);
  }

  async deleteLeagueEntry(entryId: string): Promise<void> {
    this.tx.delete(this.db.collection(COLLECTIONS.entries).doc(entryId));
  }

  async listLeagueEntriesByCohort(seasonId: string, cohortId: string): Promise<LeagueEntryDoc[]> {
    const query = this.db
      .collection(COLLECTIONS.entries)
      .where('seasonId', '==', seasonId)
      .where('cohortId', '==', cohortId)
      .orderBy('score', 'desc')
      .orderBy('submittedAt', 'asc');
    const snap = await this.tx.get(query);
    return snap.docs.map((d) => d.data() as LeagueEntryDoc);
  }

  async getDailyEntry(date: string, uid: string): Promise<DailyEntryDoc | null> {
    const ref = this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .doc(uid);
    const snap = await this.tx.get(ref);
    return snap.exists ? (snap.data() as DailyEntryDoc) : null;
  }

  async setDailyEntry(doc: DailyEntryDoc): Promise<void> {
    const ref = this.db
      .collection(COLLECTIONS.daily)
      .doc(doc.date)
      .collection('entries')
      .doc(doc.uid);
    this.tx.set(ref, doc);
  }

  async listDailyEntries(date: string, limit?: number): Promise<DailyEntryDoc[]> {
    const bounded = normalizeDailyLimit(limit);
    const query = this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .orderBy('score', 'desc')
      .orderBy('submittedAt', 'asc')
      .limit(bounded);
    const snap = await this.tx.get(query);
    return snap.docs.map((d) => d.data() as DailyEntryDoc);
  }

  async getDailyEntryCount(date: string): Promise<number> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.daily).doc(date));
    if (!snap.exists) return 0;
    const data = snap.data() as Partial<DailyMetaDoc>;
    return typeof data.entryCount === 'number' && Number.isFinite(data.entryCount)
      ? Math.max(0, Math.trunc(data.entryCount))
      : 0;
  }

  async countDailyEntriesAboveScore(date: string, score: number): Promise<number> {
    const query = this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .where('score', '>', score)
      .count();
    const snap = await this.tx.get(query);
    return snap.data().count;
  }

  async incrementDailyEntryCount(date: string, delta: number, nowMs: number): Promise<void> {
    const ref = this.db.collection(COLLECTIONS.daily).doc(date);
    this.tx.set(
      ref,
      {
        date,
        entryCount: FieldValue.increment(delta),
        updatedAt: nowMs,
      },
      { merge: true },
    );
  }

  async savePrivateReplay(doc: PrivateReplayDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.replaysPrivate).doc(doc.entryId), doc);
  }

  async getPrivateReplay(entryId: string): Promise<PrivateReplayDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.replaysPrivate).doc(entryId));
    return snap.exists ? (snap.data() as PrivateReplayDoc) : null;
  }

  async setPendingSeasonReward(doc: PendingSeasonRewardDoc): Promise<void> {
    const ref = this.db
      .collection(COLLECTIONS.playersPrivate)
      .doc(doc.uid)
      .collection(COLLECTIONS.pendingRewards)
      .doc(doc.seasonId);
    this.tx.set(ref, doc);
  }

  async listUnclaimedPendingSeasonRewards(uid: string): Promise<PendingSeasonRewardDoc[]> {
    const query = this.db
      .collection(COLLECTIONS.playersPrivate)
      .doc(uid)
      .collection(COLLECTIONS.pendingRewards)
      .where('claimed', '==', false);
    const snap = await this.tx.get(query);
    return snap.docs.map((d) => d.data() as PendingSeasonRewardDoc);
  }

  async markPendingSeasonRewardClaimed(
    uid: string,
    seasonId: string,
    claimedAt: number,
  ): Promise<void> {
    const ref = this.db
      .collection(COLLECTIONS.playersPrivate)
      .doc(uid)
      .collection(COLLECTIONS.pendingRewards)
      .doc(seasonId);
    this.tx.update(ref, {
      claimed: true,
      claimedAt,
    });
  }

  async createReport(doc: ReportDoc): Promise<void> {
    this.tx.set(this.db.collection(COLLECTIONS.reports).doc(doc.reportId), doc);
  }

  async listReports(): Promise<ReportDoc[]> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.reports));
    return snap.docs.map((d) => d.data() as ReportDoc);
  }

  async deleteUserDataRecords(): Promise<UserDataDeletionSummary> {
    throw new Error('deleteUserDataRecords must be executed outside a Firestore transaction.');
  }

  async acquireSeasonLock(seasonId: string, nowMs: number): Promise<boolean> {
    const ref = this.db.collection(COLLECTIONS.seasonLocks).doc(seasonId);
    const snap = await this.tx.get(ref);
    if (snap.exists) return false;
    const lock: SeasonLockDoc = {
      seasonId,
      status: 'locked',
      lockedAt: nowMs,
    };
    this.tx.create(ref, lock);
    return true;
  }

  async completeSeasonLock(seasonId: string, nowMs: number): Promise<void> {
    this.tx.set(
      this.db.collection(COLLECTIONS.seasonLocks).doc(seasonId),
      {
        seasonId,
        status: 'completed',
        completedAt: nowMs,
      },
      { merge: true },
    );
  }

  async getSeasonLock(seasonId: string): Promise<SeasonLockDoc | null> {
    const snap = await this.tx.get(this.db.collection(COLLECTIONS.seasonLocks).doc(seasonId));
    return snap.exists ? (snap.data() as SeasonLockDoc) : null;
  }

  async runTransaction<T>(fn: (txStore: LeaderboardStore) => Promise<T>): Promise<T> {
    // Already inside a Firestore transaction; reuse this transaction store.
    return fn(this);
  }
}

export class FirestoreLeaderboardStore implements LeaderboardStore {
  constructor(private readonly db: Firestore) {}

  async getPlayerPublic(uid: string): Promise<PlayerPublicDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.players).doc(uid).get();
    return snap.exists
      ? ({ uid: snap.id, ...(snap.data() as Partial<PlayerPublicDoc>) } as PlayerPublicDoc)
      : null;
  }

  async setPlayerPublic(doc: PlayerPublicDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.players).doc(doc.uid).set(doc, { merge: true });
  }

  async getPlayersPublicByIds(uids: readonly string[]): Promise<Map<string, PlayerPublicDoc>> {
    const map = new Map<string, PlayerPublicDoc>();
    if (uids.length === 0) return map;
    const refs = uids.map((uid) => this.db.collection(COLLECTIONS.players).doc(uid));
    const snaps = await this.db.getAll(...refs);
    for (const snap of snaps) {
      if (snap.exists) {
        map.set(
          snap.id,
          { uid: snap.id, ...(snap.data() as Partial<PlayerPublicDoc>) } as PlayerPublicDoc,
        );
      }
    }
    return map;
  }

  async getPlayerPrivate(uid: string): Promise<PlayerPrivateDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.playersPrivate).doc(uid).get();
    return snap.exists
      ? ({ uid: snap.id, ...(snap.data() as Partial<PlayerPrivateDoc>) } as PlayerPrivateDoc)
      : null;
  }

  async setPlayerPrivate(doc: PlayerPrivateDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.playersPrivate).doc(doc.uid).set(doc, { merge: true });
  }

  async getPlayersPrivateByIds(uids: readonly string[]): Promise<Map<string, PlayerPrivateDoc>> {
    const map = new Map<string, PlayerPrivateDoc>();
    if (uids.length === 0) return map;
    const refs = uids.map((uid) => this.db.collection(COLLECTIONS.playersPrivate).doc(uid));
    const snaps = await this.db.getAll(...refs);
    for (const snap of snaps) {
      if (snap.exists) {
        map.set(
          snap.id,
          { uid: snap.id, ...(snap.data() as Partial<PlayerPrivateDoc>) } as PlayerPrivateDoc,
        );
      }
    }
    return map;
  }

  async getBan(uid: string): Promise<BanDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.bans).doc(uid).get();
    return snap.exists ? (snap.data() as BanDoc) : null;
  }

  async setBan(doc: BanDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.bans).doc(doc.uid).set(doc);
  }

  async getSeason(seasonId: string): Promise<SeasonDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.seasons).doc(seasonId).get();
    return snap.exists ? (snap.data() as SeasonDoc) : null;
  }

  async setSeason(doc: SeasonDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.seasons).doc(doc.seasonId).set(doc, { merge: true });
  }

  async getCohort(cohortId: string): Promise<CohortDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.cohorts).doc(cohortId).get();
    return snap.exists ? (snap.data() as CohortDoc) : null;
  }

  async setCohort(doc: CohortDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.cohorts).doc(doc.cohortId).set(doc, { merge: true });
  }

  async incrementCohortMemberCount(cohortId: string, delta: number): Promise<void> {
    await this.db.collection(COLLECTIONS.cohorts).doc(cohortId).update({
      memberCount: FieldValue.increment(delta),
    });
  }

  async listCohortsBySeason(seasonId: string): Promise<CohortDoc[]> {
    const snap = await this.db
      .collection(COLLECTIONS.cohorts)
      .where('seasonId', '==', seasonId)
      .get();
    return snap.docs.map((d) => d.data() as CohortDoc);
  }

  async findOpenCohort(
    seasonId: string,
    tier: LeagueTier,
    maxMembers: number,
  ): Promise<CohortDoc | null> {
    const snap = await this.db
      .collection(COLLECTIONS.cohorts)
      .where('seasonId', '==', seasonId)
      .where('tier', '==', tier)
      .where('memberCount', '<', maxMembers)
      .orderBy('memberCount', 'asc')
      .limit(1)
      .get();
    if (snap.empty) return null;
    return snap.docs[0].data() as CohortDoc;
  }

  async getLeagueEntry(entryId: string): Promise<LeagueEntryDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.entries).doc(entryId).get();
    return snap.exists ? (snap.data() as LeagueEntryDoc) : null;
  }

  async setLeagueEntry(doc: LeagueEntryDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.entries).doc(doc.entryId).set(doc);
  }

  async deleteLeagueEntry(entryId: string): Promise<void> {
    await this.db.collection(COLLECTIONS.entries).doc(entryId).delete();
  }

  async listLeagueEntriesByCohort(seasonId: string, cohortId: string): Promise<LeagueEntryDoc[]> {
    const snap = await this.db
      .collection(COLLECTIONS.entries)
      .where('seasonId', '==', seasonId)
      .where('cohortId', '==', cohortId)
      .orderBy('score', 'desc')
      .orderBy('submittedAt', 'asc')
      .get();
    return snap.docs.map((d) => d.data() as LeagueEntryDoc);
  }

  async getDailyEntry(date: string, uid: string): Promise<DailyEntryDoc | null> {
    const snap = await this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .doc(uid)
      .get();
    return snap.exists ? (snap.data() as DailyEntryDoc) : null;
  }

  async setDailyEntry(doc: DailyEntryDoc): Promise<void> {
    await this.db
      .collection(COLLECTIONS.daily)
      .doc(doc.date)
      .collection('entries')
      .doc(doc.uid)
      .set(doc);
  }

  async listDailyEntries(date: string, limit?: number): Promise<DailyEntryDoc[]> {
    const bounded = normalizeDailyLimit(limit);
    const snap = await this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .orderBy('score', 'desc')
      .orderBy('submittedAt', 'asc')
      .limit(bounded)
      .get();
    return snap.docs.map((d) => d.data() as DailyEntryDoc);
  }

  async getDailyEntryCount(date: string): Promise<number> {
    const snap = await this.db.collection(COLLECTIONS.daily).doc(date).get();
    if (!snap.exists) return 0;
    const data = snap.data() as Partial<DailyMetaDoc>;
    return typeof data.entryCount === 'number' && Number.isFinite(data.entryCount)
      ? Math.max(0, Math.trunc(data.entryCount))
      : 0;
  }

  async countDailyEntriesAboveScore(date: string, score: number): Promise<number> {
    const snap = await this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .where('score', '>', score)
      .count()
      .get();
    return snap.data().count;
  }

  async incrementDailyEntryCount(date: string, delta: number, nowMs: number): Promise<void> {
    await this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .set(
        {
          date,
          entryCount: FieldValue.increment(delta),
          updatedAt: nowMs,
        },
        { merge: true },
      );
  }

  async savePrivateReplay(doc: PrivateReplayDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.replaysPrivate).doc(doc.entryId).set(doc);
  }

  async getPrivateReplay(entryId: string): Promise<PrivateReplayDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.replaysPrivate).doc(entryId).get();
    return snap.exists ? (snap.data() as PrivateReplayDoc) : null;
  }

  async setPendingSeasonReward(doc: PendingSeasonRewardDoc): Promise<void> {
    await this.db
      .collection(COLLECTIONS.playersPrivate)
      .doc(doc.uid)
      .collection(COLLECTIONS.pendingRewards)
      .doc(doc.seasonId)
      .set(doc);
  }

  async listUnclaimedPendingSeasonRewards(uid: string): Promise<PendingSeasonRewardDoc[]> {
    const snap = await this.db
      .collection(COLLECTIONS.playersPrivate)
      .doc(uid)
      .collection(COLLECTIONS.pendingRewards)
      .where('claimed', '==', false)
      .get();
    return snap.docs.map((d) => d.data() as PendingSeasonRewardDoc);
  }

  async markPendingSeasonRewardClaimed(
    uid: string,
    seasonId: string,
    claimedAt: number,
  ): Promise<void> {
    await this.db
      .collection(COLLECTIONS.playersPrivate)
      .doc(uid)
      .collection(COLLECTIONS.pendingRewards)
      .doc(seasonId)
      .update({
        claimed: true,
        claimedAt,
      });
  }

  async createReport(doc: ReportDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.reports).doc(doc.reportId).set(doc);
  }

  async listReports(): Promise<ReportDoc[]> {
    const snap = await this.db.collection(COLLECTIONS.reports).get();
    return snap.docs.map((d) => d.data() as ReportDoc);
  }

  async deleteUserDataRecords(uid: string, nowMs: number): Promise<UserDataDeletionSummary> {
    const playerPubRef = this.db.collection(COLLECTIONS.players).doc(uid);
    const playerPrivRef = this.db.collection(COLLECTIONS.playersPrivate).doc(uid);

    const [playerPubSnap, playerPrivSnap, leagueEntriesSnap, replaysSnap, pendingRewardsSnap, dailyDocRefs] =
      await Promise.all([
        playerPubRef.get(),
        playerPrivRef.get(),
        this.db.collection(COLLECTIONS.entries).where('uid', '==', uid).get(),
        this.db.collection(COLLECTIONS.replaysPrivate).where('uid', '==', uid).get(),
        playerPrivRef.collection(COLLECTIONS.pendingRewards).get(),
        this.db.collection(COLLECTIONS.daily).listDocuments(),
      ]);

    const dailyEntryRefsToDelete: DocumentReference[] = [];
    if (dailyDocRefs.length > 0) {
      const candidateRefs = dailyDocRefs.map((dailyRef) => dailyRef.collection('entries').doc(uid));
      const CHUNK = 400;
      for (let i = 0; i < candidateRefs.length; i += CHUNK) {
        const chunk = candidateRefs.slice(i, i + CHUNK);
        const snaps = await this.db.getAll(...chunk);
        for (const snap of snaps) {
          if (snap.exists) {
            dailyEntryRefsToDelete.push(snap.ref);
          }
        }
      }
    }

    const refsToDelete: DocumentReference[] = [];
    if (playerPubSnap.exists) {
      refsToDelete.push(playerPubRef);
    }
    for (const d of leagueEntriesSnap.docs) {
      refsToDelete.push(d.ref);
    }
    for (const ref of dailyEntryRefsToDelete) {
      refsToDelete.push(ref);
    }
    for (const d of replaysSnap.docs) {
      refsToDelete.push(d.ref);
    }
    for (const d of pendingRewardsSnap.docs) {
      refsToDelete.push(d.ref);
    }

    let playerPrivateAction: UserDataDeletionSummary['playerPrivateAction'] = 'none';
    let scrubBannedDoc: ScrubbedBannedPlayerPrivateDoc | null = null;
    if (playerPrivSnap.exists) {
      const privData = playerPrivSnap.data() as Partial<PlayerPrivateDoc>;
      if (privData.banned === true) {
        scrubBannedDoc = {
          banned: true,
          scrubbed: true,
          deletedAt: nowMs,
        };
        playerPrivateAction = 'scrubbed_banned';
      } else {
        refsToDelete.push(playerPrivRef);
        playerPrivateAction = 'deleted';
      }
    }

    const BATCH_LIMIT = 400;
    for (let i = 0; i < refsToDelete.length; i += BATCH_LIMIT) {
      const batch = this.db.batch();
      const slice = refsToDelete.slice(i, i + BATCH_LIMIT);
      for (const ref of slice) {
        batch.delete(ref);
      }
      if (scrubBannedDoc !== null && i + BATCH_LIMIT >= refsToDelete.length) {
        // Overwrite without merge so all PII/metadata fields are stripped completely.
        batch.set(playerPrivRef, scrubBannedDoc);
        scrubBannedDoc = null;
      }
      await batch.commit();
    }

    if (scrubBannedDoc !== null) {
      await playerPrivRef.set(scrubBannedDoc);
    }

    return {
      deletedPlayerPublic: playerPubSnap.exists,
      deletedLeagueEntries: leagueEntriesSnap.size,
      deletedDailyEntries: dailyEntryRefsToDelete.length,
      deletedPrivateReplays: replaysSnap.size,
      deletedPendingRewards: pendingRewardsSnap.size,
      playerPrivateAction,
    };
  }

  async acquireSeasonLock(seasonId: string, nowMs: number): Promise<boolean> {
    const ref = this.db.collection(COLLECTIONS.seasonLocks).doc(seasonId);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (snap.exists) {
        return false;
      }
      const lock: SeasonLockDoc = {
        seasonId,
        status: 'locked',
        lockedAt: nowMs,
      };
      tx.create(ref, lock);
      return true;
    });
  }

  async completeSeasonLock(seasonId: string, nowMs: number): Promise<void> {
    await this.db.collection(COLLECTIONS.seasonLocks).doc(seasonId).set(
      {
        seasonId,
        status: 'completed',
        completedAt: nowMs,
      },
      { merge: true },
    );
  }

  async getSeasonLock(seasonId: string): Promise<SeasonLockDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.seasonLocks).doc(seasonId).get();
    return snap.exists ? (snap.data() as SeasonLockDoc) : null;
  }

  async runTransaction<T>(fn: (txStore: LeaderboardStore) => Promise<T>): Promise<T> {
    return this.db.runTransaction(async (tx) => fn(new FirestoreTxStore(this.db, tx)));
  }
}

/** Deterministic in-memory store for fast Vitest unit & integration tests. */
export class InMemoryLeaderboardStore implements LeaderboardStore {
  public readonly players = new Map<string, PlayerPublicDoc>();
  public readonly playersPrivate = new Map<
    string,
    PlayerPrivateDoc | ScrubbedBannedPlayerPrivateDoc
  >();
  public readonly bans = new Map<string, BanDoc>();
  public readonly seasons = new Map<string, SeasonDoc>();
  public readonly cohorts = new Map<string, CohortDoc>();
  public readonly entries = new Map<string, LeagueEntryDoc>();
  public readonly dailyEntries = new Map<string, DailyEntryDoc>();
  public readonly dailyMeta = new Map<string, DailyMetaDoc>();
  public readonly privateReplays = new Map<string, PrivateReplayDoc>();
  public readonly pendingRewards = new Map<string, PendingSeasonRewardDoc>();
  public readonly reports = new Map<string, ReportDoc>();
  public readonly seasonLocks = new Map<string, SeasonLockDoc>();

  async getPlayerPublic(uid: string): Promise<PlayerPublicDoc | null> {
    const d = this.players.get(uid);
    if (!d) return null;
    const copy: PlayerPublicDoc = { ...d };
    if (d.botProfile !== undefined) {
      copy.botProfile = { ...d.botProfile };
    }
    return copy;
  }

  async setPlayerPublic(doc: PlayerPublicDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'players');
    const copy: PlayerPublicDoc = { ...doc };
    if (doc.botProfile !== undefined) {
      copy.botProfile = { ...doc.botProfile };
    }
    this.players.set(doc.uid, copy);
  }

  async getPlayersPublicByIds(uids: readonly string[]): Promise<Map<string, PlayerPublicDoc>> {
    const out = new Map<string, PlayerPublicDoc>();
    for (const uid of uids) {
      const d = await this.getPlayerPublic(uid);
      if (d) out.set(uid, d);
    }
    return out;
  }

  async getPlayerPrivate(uid: string): Promise<PlayerPrivateDoc | null> {
    const d = this.playersPrivate.get(uid);
    if (!d) return null;
    if ('uid' in d) {
      const copy: PlayerPrivateDoc = { ...d };
      if (d.awardedSeasons !== undefined) {
        copy.awardedSeasons = [...d.awardedSeasons];
      }
      return copy;
    }
    return {
      uid,
      consentState: 'unknown',
      banned: d.banned,
      scrubbed: d.scrubbed,
      deletedAt: d.deletedAt,
    };
  }

  async setPlayerPrivate(doc: PlayerPrivateDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'players_private');
    const copy: PlayerPrivateDoc = { ...doc };
    if (doc.awardedSeasons !== undefined) {
      copy.awardedSeasons = [...doc.awardedSeasons];
    }
    this.playersPrivate.set(doc.uid, copy);
  }

  async getPlayersPrivateByIds(uids: readonly string[]): Promise<Map<string, PlayerPrivateDoc>> {
    const out = new Map<string, PlayerPrivateDoc>();
    for (const uid of uids) {
      const d = await this.getPlayerPrivate(uid);
      if (d) out.set(uid, d);
    }
    return out;
  }

  async getBan(uid: string): Promise<BanDoc | null> {
    const d = this.bans.get(uid);
    return d ? { ...d } : null;
  }

  async setBan(doc: BanDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'bans');
    this.bans.set(doc.uid, { ...doc });
  }

  async getSeason(seasonId: string): Promise<SeasonDoc | null> {
    const d = this.seasons.get(seasonId);
    return d ? { ...d } : null;
  }

  async setSeason(doc: SeasonDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'seasons');
    this.seasons.set(doc.seasonId, { ...doc });
  }

  async getCohort(cohortId: string): Promise<CohortDoc | null> {
    const d = this.cohorts.get(cohortId);
    return d ? { ...d } : null;
  }

  async setCohort(doc: CohortDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'cohorts');
    this.cohorts.set(doc.cohortId, { ...doc });
  }

  async incrementCohortMemberCount(cohortId: string, delta: number): Promise<void> {
    const existing = this.cohorts.get(cohortId);
    if (existing) {
      this.cohorts.set(cohortId, {
        ...existing,
        memberCount: existing.memberCount + delta,
      });
    }
  }

  async listCohortsBySeason(seasonId: string): Promise<CohortDoc[]> {
    return [...this.cohorts.values()]
      .filter((c) => c.seasonId === seasonId)
      .map((c) => ({ ...c }));
  }

  async findOpenCohort(
    seasonId: string,
    tier: LeagueTier,
    maxMembers: number,
  ): Promise<CohortDoc | null> {
    const open = [...this.cohorts.values()]
      .filter((c) => c.seasonId === seasonId && c.tier === tier && c.memberCount < maxMembers)
      .sort((a, b) => a.memberCount - b.memberCount);
    return open.length > 0 ? { ...open[0] } : null;
  }

  async getLeagueEntry(entryId: string): Promise<LeagueEntryDoc | null> {
    const d = this.entries.get(entryId);
    return d ? { ...d } : null;
  }

  async setLeagueEntry(doc: LeagueEntryDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'entries');
    this.entries.set(doc.entryId, { ...doc });
  }

  async deleteLeagueEntry(entryId: string): Promise<void> {
    this.entries.delete(entryId);
  }

  async listLeagueEntriesByCohort(seasonId: string, cohortId: string): Promise<LeagueEntryDoc[]> {
    return [...this.entries.values()]
      .filter((e) => e.seasonId === seasonId && e.cohortId === cohortId)
      .map((e) => ({ ...e }));
  }

  async getDailyEntry(date: string, uid: string): Promise<DailyEntryDoc | null> {
    const d = this.dailyEntries.get(`${date}_${uid}`);
    return d ? { ...d } : null;
  }

  async setDailyEntry(doc: DailyEntryDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'daily/entries');
    this.dailyEntries.set(`${doc.date}_${doc.uid}`, { ...doc });
  }

  async listDailyEntries(date: string, limit?: number): Promise<DailyEntryDoc[]> {
    const bounded = normalizeDailyLimit(limit);
    return [...this.dailyEntries.values()]
      .filter((e) => e.date === date)
      .sort((a, b) => b.score - a.score || a.submittedAt - b.submittedAt)
      .slice(0, bounded)
      .map((e) => ({ ...e }));
  }

  async getDailyEntryCount(date: string): Promise<number> {
    const meta = this.dailyMeta.get(date);
    return meta ? Math.max(0, meta.entryCount) : 0;
  }

  async countDailyEntriesAboveScore(date: string, score: number): Promise<number> {
    let count = 0;
    for (const e of this.dailyEntries.values()) {
      if (e.date === date && !e.flagged && e.replayStatus !== 'rejected' && e.score > score) {
        count += 1;
      }
    }
    return count;
  }

  async incrementDailyEntryCount(date: string, delta: number, nowMs: number): Promise<void> {
    const existing = this.dailyMeta.get(date);
    this.dailyMeta.set(date, {
      date,
      entryCount: Math.max(0, (existing?.entryCount ?? 0) + delta),
      updatedAt: nowMs,
    });
  }

  async savePrivateReplay(doc: PrivateReplayDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'replays_private');
    this.privateReplays.set(doc.entryId, {
      ...doc,
      placements: doc.placements.map((p) => ({ ...p })),
      rescueAfterPlacementIndices: [...doc.rescueAfterPlacementIndices],
    });
  }

  async getPrivateReplay(entryId: string): Promise<PrivateReplayDoc | null> {
    const d = this.privateReplays.get(entryId);
    return d ? { ...d } : null;
  }

  async setPendingSeasonReward(doc: PendingSeasonRewardDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'pending_rewards');
    this.pendingRewards.set(`${doc.uid}_${doc.seasonId}`, { ...doc });
  }

  async listUnclaimedPendingSeasonRewards(uid: string): Promise<PendingSeasonRewardDoc[]> {
    return [...this.pendingRewards.values()]
      .filter((r) => r.uid === uid && !r.claimed)
      .sort((a, b) => a.awardedAt - b.awardedAt)
      .map((r) => ({ ...r }));
  }

  async markPendingSeasonRewardClaimed(
    uid: string,
    seasonId: string,
    claimedAt: number,
  ): Promise<void> {
    const key = `${uid}_${seasonId}`;
    const existing = this.pendingRewards.get(key);
    if (existing) {
      this.pendingRewards.set(key, {
        ...existing,
        claimed: true,
        claimedAt,
      });
    }
  }

  async createReport(doc: ReportDoc): Promise<void> {
    assertNoUndefinedProperties(doc, 'reports');
    this.reports.set(doc.reportId, { ...doc });
  }

  async listReports(): Promise<ReportDoc[]> {
    return [...this.reports.values()].map((r) => ({ ...r }));
  }

  async deleteUserDataRecords(uid: string, nowMs: number): Promise<UserDataDeletionSummary> {
    const deletedPlayerPublic = this.players.delete(uid);

    let deletedLeagueEntries = 0;
    for (const [key, entry] of this.entries.entries()) {
      if (entry.uid === uid) {
        this.entries.delete(key);
        deletedLeagueEntries += 1;
      }
    }

    let deletedDailyEntries = 0;
    for (const [key, entry] of this.dailyEntries.entries()) {
      if (entry.uid === uid) {
        this.dailyEntries.delete(key);
        deletedDailyEntries += 1;
      }
    }

    let deletedPrivateReplays = 0;
    for (const [key, replay] of this.privateReplays.entries()) {
      if (replay.uid === uid) {
        this.privateReplays.delete(key);
        deletedPrivateReplays += 1;
      }
    }

    let deletedPendingRewards = 0;
    for (const [key, reward] of this.pendingRewards.entries()) {
      if (reward.uid === uid) {
        this.pendingRewards.delete(key);
        deletedPendingRewards += 1;
      }
    }

    let playerPrivateAction: UserDataDeletionSummary['playerPrivateAction'] = 'none';
    const priv = this.playersPrivate.get(uid);
    if (priv) {
      if (priv.banned === true) {
        this.playersPrivate.set(uid, {
          banned: true,
          scrubbed: true,
          deletedAt: nowMs,
        });
        playerPrivateAction = 'scrubbed_banned';
      } else {
        this.playersPrivate.delete(uid);
        playerPrivateAction = 'deleted';
      }
    }

    return {
      deletedPlayerPublic,
      deletedLeagueEntries,
      deletedDailyEntries,
      deletedPrivateReplays,
      deletedPendingRewards,
      playerPrivateAction,
    };
  }

  async acquireSeasonLock(seasonId: string, nowMs: number): Promise<boolean> {
    if (this.seasonLocks.has(seasonId)) {
      return false;
    }
    this.seasonLocks.set(seasonId, {
      seasonId,
      status: 'locked',
      lockedAt: nowMs,
    });
    return true;
  }

  async completeSeasonLock(seasonId: string, nowMs: number): Promise<void> {
    const existing = this.seasonLocks.get(seasonId);
    this.seasonLocks.set(seasonId, {
      seasonId,
      status: 'completed',
      lockedAt: existing?.lockedAt ?? nowMs,
      completedAt: nowMs,
    });
  }

  async getSeasonLock(seasonId: string): Promise<SeasonLockDoc | null> {
    const d = this.seasonLocks.get(seasonId);
    return d ? { ...d } : null;
  }

  async runTransaction<T>(fn: (txStore: LeaderboardStore) => Promise<T>): Promise<T> {
    return fn(this);
  }
}
