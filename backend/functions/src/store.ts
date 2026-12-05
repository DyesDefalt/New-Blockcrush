import { Firestore } from 'firebase-admin/firestore';
import {
  COLLECTIONS,
  CohortDoc,
  DailyEntryDoc,
  LeagueEntryDoc,
  LeagueTier,
  PlayerPrivateDoc,
  PlayerPublicDoc,
  ReplayPayload,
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
  listCohortsBySeason(seasonId: string): Promise<CohortDoc[]>;
  findOpenCohort(seasonId: string, tier: LeagueTier, maxMembers: number): Promise<CohortDoc | null>;

  getLeagueEntry(entryId: string): Promise<LeagueEntryDoc | null>;
  setLeagueEntry(doc: LeagueEntryDoc): Promise<void>;
  deleteLeagueEntry(entryId: string): Promise<void>;
  listLeagueEntriesByCohort(seasonId: string, cohortId: string): Promise<LeagueEntryDoc[]>;

  getDailyEntry(date: string, uid: string): Promise<DailyEntryDoc | null>;
  setDailyEntry(doc: DailyEntryDoc): Promise<void>;
  listDailyEntries(date: string): Promise<DailyEntryDoc[]>;

  savePrivateReplay(doc: PrivateReplayDoc): Promise<void>;
  getPrivateReplay(entryId: string): Promise<PrivateReplayDoc | null>;

  createReport(doc: ReportDoc): Promise<void>;
  listReports(): Promise<ReportDoc[]>;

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

export class FirestoreLeaderboardStore implements LeaderboardStore {
  constructor(private readonly db: Firestore) {}

  async getPlayerPublic(uid: string): Promise<PlayerPublicDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.players).doc(uid).get();
    return snap.exists ? (snap.data() as PlayerPublicDoc) : null;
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
        const data = snap.data() as PlayerPublicDoc;
        map.set(snap.id, data);
      }
    }
    return map;
  }

  async getPlayerPrivate(uid: string): Promise<PlayerPrivateDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.playersPrivate).doc(uid).get();
    return snap.exists ? (snap.data() as PlayerPrivateDoc) : null;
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
        map.set(snap.id, snap.data() as PlayerPrivateDoc);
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

  async listDailyEntries(date: string): Promise<DailyEntryDoc[]> {
    const snap = await this.db
      .collection(COLLECTIONS.daily)
      .doc(date)
      .collection('entries')
      .orderBy('score', 'desc')
      .orderBy('submittedAt', 'asc')
      .get();
    return snap.docs.map((d) => d.data() as DailyEntryDoc);
  }

  async savePrivateReplay(doc: PrivateReplayDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.replaysPrivate).doc(doc.entryId).set(doc);
  }

  async getPrivateReplay(entryId: string): Promise<PrivateReplayDoc | null> {
    const snap = await this.db.collection(COLLECTIONS.replaysPrivate).doc(entryId).get();
    return snap.exists ? (snap.data() as PrivateReplayDoc) : null;
  }

  async createReport(doc: ReportDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.reports).doc(doc.reportId).set(doc);
  }

  async listReports(): Promise<ReportDoc[]> {
    const snap = await this.db.collection(COLLECTIONS.reports).get();
    return snap.docs.map((d) => d.data() as ReportDoc);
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
    return this.db.runTransaction(async () => fn(this));
  }
}

/** Deterministic in-memory store for fast Vitest unit & integration tests. */
export class InMemoryLeaderboardStore implements LeaderboardStore {
  public readonly players = new Map<string, PlayerPublicDoc>();
  public readonly playersPrivate = new Map<string, PlayerPrivateDoc>();
  public readonly bans = new Map<string, BanDoc>();
  public readonly seasons = new Map<string, SeasonDoc>();
  public readonly cohorts = new Map<string, CohortDoc>();
  public readonly entries = new Map<string, LeagueEntryDoc>();
  public readonly dailyEntries = new Map<string, DailyEntryDoc>();
  public readonly privateReplays = new Map<string, PrivateReplayDoc>();
  public readonly reports = new Map<string, ReportDoc>();
  public readonly seasonLocks = new Map<string, SeasonLockDoc>();

  async getPlayerPublic(uid: string): Promise<PlayerPublicDoc | null> {
    const d = this.players.get(uid);
    return d ? { ...d, botProfile: d.botProfile ? { ...d.botProfile } : undefined } : null;
  }

  async setPlayerPublic(doc: PlayerPublicDoc): Promise<void> {
    this.players.set(doc.uid, {
      ...doc,
      botProfile: doc.botProfile ? { ...doc.botProfile } : undefined,
    });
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
    return d ? { ...d, awardedSeasons: d.awardedSeasons ? [...d.awardedSeasons] : undefined } : null;
  }

  async setPlayerPrivate(doc: PlayerPrivateDoc): Promise<void> {
    this.playersPrivate.set(doc.uid, {
      ...doc,
      awardedSeasons: doc.awardedSeasons ? [...doc.awardedSeasons] : undefined,
    });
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
    this.bans.set(doc.uid, { ...doc });
  }

  async getSeason(seasonId: string): Promise<SeasonDoc | null> {
    const d = this.seasons.get(seasonId);
    return d ? { ...d } : null;
  }

  async setSeason(doc: SeasonDoc): Promise<void> {
    this.seasons.set(doc.seasonId, { ...doc });
  }

  async getCohort(cohortId: string): Promise<CohortDoc | null> {
    const d = this.cohorts.get(cohortId);
    return d ? { ...d } : null;
  }

  async setCohort(doc: CohortDoc): Promise<void> {
    this.cohorts.set(doc.cohortId, { ...doc });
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
    this.dailyEntries.set(`${doc.date}_${doc.uid}`, { ...doc });
  }

  async listDailyEntries(date: string): Promise<DailyEntryDoc[]> {
    return [...this.dailyEntries.values()]
      .filter((e) => e.date === date)
      .map((e) => ({ ...e }));
  }

  async savePrivateReplay(doc: PrivateReplayDoc): Promise<void> {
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

  async createReport(doc: ReportDoc): Promise<void> {
    this.reports.set(doc.reportId, { ...doc });
  }

  async listReports(): Promise<ReportDoc[]> {
    return [...this.reports.values()].map((r) => ({ ...r }));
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
