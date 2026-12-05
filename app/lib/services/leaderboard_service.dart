import 'dart:collection';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../core/daily_seed.dart';
import '../core/leaderboard_models.dart';
import '../core/pacer.dart';
import '../core/replay_validator.dart';
import '../core/run_state.dart';
import '../core/service_ports.dart';
import '../core/tuning.dart';
import 'clock_service.dart';

/// Recorded player report for test verification and moderation audits.
final class PlayerReportRecord {
  final String targetUid;
  final String reasonCategory;
  final DateTime reportedAtUtc;

  const PlayerReportRecord({
    required this.targetUid,
    required this.reasonCategory,
    required this.reportedAtUtc,
  });
}

/// Production Firebase Cloud Functions v2 [LeaderboardPort] (`docs/06` §17).
///
/// Calls:
/// - `submitRun`
/// - `getLeaderboard`
/// - `setDisplayName`
/// - `optOutLeaderboard`
/// - `reportPlayer`
///
/// Enforces:
/// - Anonymous Firebase Auth sign-in before callable invocations.
/// - 30-second per-tab client cache (`Tuning.leaderboardCacheSeconds`).
/// - Deduplicated offline submission queue with `flushOfflineQueue()`.
final class FirebaseLeaderboardService implements LeaderboardPort {
  final ClockPort clock;
  final FirebaseFunctions? _injectedFunctions;
  final FirebaseAuth? _injectedAuth;
  final String region;
  final int cacheSeconds;
  final void Function(Object error, StackTrace stack)? onError;

  FirebaseFunctions? _functions;
  FirebaseAuth? _auth;
  bool _isOnline;

  final Map<String, LeaderboardPage> _cache = {};
  final ListQueue<RunSubmission> _offlineQueue = ListQueue<RunSubmission>();
  final Set<String> _queuedHashes = {};
  SeasonState? _cachedSeason;

  FirebaseLeaderboardService({
    ClockPort? clock,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    this.region = 'asia-southeast2',
    this.cacheSeconds = Tuning.leaderboardCacheSeconds,
    this._isOnline = true,
    this.onError,
  }) : clock = clock ?? const SystemClockService(),
       _injectedFunctions = functions,
       _injectedAuth = auth;

  bool get isOnline => _isOnline;
  int get offlineQueueLength => _offlineQueue.length;

  void setOnline(bool online) {
    _isOnline = online;
  }

  FirebaseFunctions? _resolveFunctions() {
    if (_functions != null) return _functions;
    if (_injectedFunctions != null) {
      _functions = _injectedFunctions;
      return _functions;
    }
    if (Firebase.apps.isEmpty) return null;
    try {
      _functions = FirebaseFunctions.instanceFor(region: region);
      return _functions;
    } catch (error, stack) {
      onError?.call(error, stack);
      return null;
    }
  }

  FirebaseAuth? _resolveAuth() {
    if (_auth != null) return _auth;
    if (_injectedAuth != null) {
      _auth = _injectedAuth;
      return _auth;
    }
    if (Firebase.apps.isEmpty) return null;
    try {
      _auth = FirebaseAuth.instance;
      return _auth;
    } catch (error, stack) {
      onError?.call(error, stack);
      return null;
    }
  }

  Future<bool> _ensureSignedIn() async {
    final auth = _resolveAuth();
    if (auth == null) return false;
    try {
      if (auth.currentUser != null) return true;
      await auth.signInAnonymously();
      return auth.currentUser != null;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  void _enqueueOffline(RunSubmission submission) {
    final hash = ReplayValidator.computeReplayHash(submission.replay);
    if (_queuedHashes.add(hash)) {
      _offlineQueue.addLast(submission);
    }
  }

  @override
  Future<SubmitResult> submitRun(RunSubmission submission) async {
    final functions = _resolveFunctions();
    if (!_isOnline || functions == null) {
      _enqueueOffline(submission);
      return const SubmitResult(
        accepted: false,
        queuedOffline: true,
        reason: 'OFFLINE_QUEUED',
      );
    }

    final signedIn = await _ensureSignedIn();
    if (!signedIn) {
      _enqueueOffline(submission);
      return const SubmitResult(
        accepted: false,
        queuedOffline: true,
        reason: 'AUTH_UNAVAILABLE',
      );
    }

    try {
      final callable = functions.httpsCallable('submitRun');
      final response = await callable.call<dynamic>({
        'replay': submission.replay.toJson(),
        'durationMs': submission.durationMs,
        if (submission.dailyDateUtc7 != null)
          'dailyDateUtc7': submission.dailyDateUtc7,
      });

      final data = _asMap(response.data);
      final accepted = data['accepted'] == true;
      if (accepted) {
        _cache.clear();
      }
      return SubmitResult(
        accepted: accepted,
        rank: _asNullableInt(data['rank']),
        seasonId: data['seasonId'] as String?,
        tier: data['tier'] is String
            ? LeagueTier.fromWireName(data['tier'] as String)
            : null,
        reason: data['reason'] as String?,
      );
    } catch (error, stack) {
      onError?.call(error, stack);
      _enqueueOffline(submission);
      return const SubmitResult(
        accepted: false,
        queuedOffline: true,
        reason: 'NETWORK_ERROR_QUEUED',
      );
    }
  }

  @override
  Future<LeaderboardPage> getLeaderboard(LeaderboardQuery query) async {
    final cacheKey = _cacheKeyFor(query);
    final now = clock.utcNow;
    final cached = _cache[cacheKey];
    if (cached != null &&
        now.difference(cached.fetchedAtUtc).inSeconds < cacheSeconds) {
      return _withFromCache(cached, true);
    }

    final functions = _resolveFunctions();
    if (!_isOnline || functions == null) {
      if (cached != null) return _withFromCache(cached, true);
      return LeaderboardPage(
        entries: const [],
        season: await getSeason(),
        totalPlayers: 0,
        fromCache: true,
        fetchedAtUtc: now,
      );
    }

    final signedIn = await _ensureSignedIn();
    if (!signedIn) {
      if (cached != null) return _withFromCache(cached, true);
      return LeaderboardPage(
        entries: const [],
        season: await getSeason(),
        totalPlayers: 0,
        fromCache: true,
        fetchedAtUtc: now,
      );
    }

    try {
      final callable = functions.httpsCallable('getLeaderboard');
      final response = await callable.call<dynamic>({
        'tab': query.tab.name,
        if (query.cursor != null) 'cursor': query.cursor,
        if (query.dailyDateUtc7 != null) 'dailyDateUtc7': query.dailyDateUtc7,
      });

      final data = _asMap(response.data);
      final rawEntries = data['entries'] as List<dynamic>? ?? const [];
      final entries = <LeaderboardEntry>[
        for (final item in rawEntries) _parseEntry(_asMap(item)),
      ];
      final meMap = data['me'];
      final me = meMap is Map ? _parseEntry(_asMap(meMap)) : null;
      final seasonMap = data['season'];
      final season = seasonMap is Map
          ? _parseSeason(_asMap(seasonMap), now)
          : _defaultSeasonState(now);
      _cachedSeason = season;

      final page = LeaderboardPage(
        entries: List<LeaderboardEntry>.unmodifiable(entries),
        me: me,
        season: season,
        totalPlayers: _asNullableInt(data['totalPlayers']) ?? entries.length,
        nextCursor: data['nextCursor'] as String?,
        fromCache: false,
        fetchedAtUtc: now,
      );
      _cache[cacheKey] = page;
      return page;
    } catch (error, stack) {
      onError?.call(error, stack);
      if (cached != null) return _withFromCache(cached, true);
      return LeaderboardPage(
        entries: const [],
        season: _cachedSeason ?? _defaultSeasonState(now),
        totalPlayers: 0,
        fromCache: true,
        fetchedAtUtc: now,
      );
    }
  }

  @override
  Future<SeasonState> getSeason() async {
    final now = clock.utcNow;
    final cached = _cachedSeason;
    if (cached != null && now.isBefore(cached.endsAtUtc)) {
      return cached;
    }
    return _defaultSeasonState(now);
  }

  @override
  Future<bool> setDisplayName(String displayName) async {
    final validation = DisplayNameValidator.validate(displayName);
    if (!validation.valid) return false;

    final functions = _resolveFunctions();
    if (!_isOnline || functions == null) return false;
    if (!await _ensureSignedIn()) return false;

    try {
      final callable = functions.httpsCallable('setDisplayName');
      final response = await callable.call<dynamic>({
        'displayName': validation.sanitized,
      });
      final data = _asMap(response.data);
      final ok = data['ok'] == true || data['accepted'] == true;
      if (ok) _cache.clear();
      return ok;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<bool> setOptOut(bool optOut) async {
    final functions = _resolveFunctions();
    if (!_isOnline || functions == null) return false;
    if (!await _ensureSignedIn()) return false;

    try {
      final callable = functions.httpsCallable('optOutLeaderboard');
      final response = await callable.call<dynamic>({'optOut': optOut});
      final data = _asMap(response.data);
      final ok = data['ok'] == true || data['accepted'] == true;
      if (ok) _cache.clear();
      return ok;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<bool> reportPlayer({
    required String targetUid,
    required String reasonCategory,
  }) async {
    if (targetUid.trim().isEmpty || reasonCategory.trim().isEmpty) return false;

    final functions = _resolveFunctions();
    if (!_isOnline || functions == null) return false;
    if (!await _ensureSignedIn()) return false;

    try {
      final callable = functions.httpsCallable('reportPlayer');
      final response = await callable.call<dynamic>({
        'targetUid': targetUid,
        'reasonCategory': reasonCategory,
      });
      final data = _asMap(response.data);
      return data['ok'] == true || data['accepted'] == true;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<int> flushOfflineQueue() async {
    if (!_isOnline || _offlineQueue.isEmpty) return 0;
    final functions = _resolveFunctions();
    if (functions == null || !await _ensureSignedIn()) return 0;

    var flushed = 0;
    final pending = List<RunSubmission>.from(_offlineQueue);
    _offlineQueue.clear();
    _queuedHashes.clear();

    for (final submission in pending) {
      final result = await submitRun(submission);
      if (result.queuedOffline) {
        // Re-queued by submitRun; stop draining until connectivity returns.
        break;
      }
      flushed++;
    }
    return flushed;
  }

  String _cacheKeyFor(LeaderboardQuery query) =>
      '${query.tab.name}:${query.dailyDateUtc7 ?? ''}:${query.cursor ?? ''}';

  LeaderboardPage _withFromCache(LeaderboardPage page, bool fromCache) {
    return LeaderboardPage(
      entries: page.entries,
      me: page.me,
      season: page.season,
      totalPlayers: page.totalPlayers,
      nextCursor: page.nextCursor,
      fromCache: fromCache,
      fetchedAtUtc: page.fetchedAtUtc,
    );
  }

  SeasonState _defaultSeasonState(DateTime nowUtc) {
    final seasonId = DailySeed.utcPlus7SeasonId(nowUtc);
    final endsAt = DailySeed.nextSeasonResetUtc(nowUtc);
    final startsAt = endsAt.subtract(const Duration(days: 7));
    return SeasonState(
      seasonId: seasonId,
      startsAtUtc: startsAt,
      endsAtUtc: endsAt,
      tier: LeagueTier.bronze,
      status: 'active',
    );
  }

  SeasonState _parseSeason(Map<String, dynamic> map, DateTime nowUtc) {
    final fallback = _defaultSeasonState(nowUtc);
    return SeasonState(
      seasonId: (map['seasonId'] as String?) ?? fallback.seasonId,
      startsAtUtc: _parseTimestamp(map['startsAtUtc']) ?? fallback.startsAtUtc,
      endsAtUtc: _parseTimestamp(map['endsAtUtc']) ?? fallback.endsAtUtc,
      tier: map['tier'] is String
          ? LeagueTier.fromWireName(map['tier'] as String)
          : fallback.tier,
      status: (map['status'] as String?) ?? 'active',
    );
  }

  LeaderboardEntry _parseEntry(Map<String, dynamic> map) {
    return LeaderboardEntry(
      uid: (map['uid'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? 'Player-1000',
      score: _asNullableInt(map['score']) ?? 0,
      submittedAtUtc: _parseTimestamp(map['submittedAtUtc']) ?? clock.utcNow,
      rescues: _asNullableInt(map['rescues']) ?? 0,
      lines: _asNullableInt(map['lines']) ?? 0,
      isBot: map['isBot'] == true,
      optedOut: map['optedOut'] == true,
      banned: map['banned'] == true,
      replayStatus: map['replayStatus'] is String
          ? ReplayVerificationStatus.fromWireName(map['replayStatus'] as String)
          : ReplayVerificationStatus.verified,
      avatarId: (map['avatarId'] as String?) ?? 'geometric_0',
      rank: _asNullableInt(map['rank']),
    );
  }

  DateTime? _parseTimestamp(Object? raw) {
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    if (raw is String) {
      return DateTime.tryParse(raw)?.toUtc();
    }
    return null;
  }

  Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }

  int? _asNullableInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return null;
  }
}

/// Deterministic [LeaderboardPort] backed by real [PacerEngine],
/// [rankLeaderboardEntries], [ReplayValidator], and [DisplayNameValidator].
final class FakeLeaderboardService implements LeaderboardPort {
  final ClockPort clock;
  final String currentUserUid;
  final PacerEngine pacerEngine;
  final int cacheSeconds;
  final bool validateReplays;

  String _displayName;
  bool _optedOut = false;
  LeagueTier _tier;
  int _globalDau;
  PacerMode? _pacerOverride;
  bool _isOnline;

  // SeasonId -> (uid -> LeaderboardEntry)
  final Map<String, Map<String, LeaderboardEntry>> _leagueBySeason = {};
  // DailyDateUtc7 -> (uid -> LeaderboardEntry)
  final Map<String, Map<String, LeaderboardEntry>> _dailyByDate = {};
  // Tab cache
  final Map<String, LeaderboardPage> _cache = {};
  // Offline submission queue deduplicated by replay hash
  final ListQueue<RunSubmission> _offlineQueue = ListQueue<RunSubmission>();
  final Set<String> _queuedHashes = {};
  final Set<String> _processedHashes = {};

  final List<PlayerReportRecord> reports = [];

  FakeLeaderboardService({
    required this.clock,
    this.currentUserUid = 'local_player',
    String initialDisplayName = 'Player-1000',
    LeagueTier initialTier = LeagueTier.bronze,
    this._globalDau = 5,
    this._pacerOverride,
    this.pacerEngine = const PacerEngine(),
    this.cacheSeconds = Tuning.leaderboardCacheSeconds,
    List<LeaderboardEntry> seedLeagueEntries = const [],
    List<LeaderboardEntry> seedDailyEntries = const [],
    this._isOnline = true,
    this.validateReplays = true,
  }) : _displayName = initialDisplayName,
       _tier = initialTier {
    final seasonId = DailySeed.utcPlus7SeasonId(clock.utcNow);
    final leagueMap = _leagueBySeason.putIfAbsent(seasonId, () => {});
    for (final e in seedLeagueEntries) {
      leagueMap[e.uid] = e;
    }

    final dailyDate = DailySeed.utcPlus7DateString(clock.utcNow);
    final dailyMap = _dailyByDate.putIfAbsent(dailyDate, () => {});
    for (final e in seedDailyEntries) {
      dailyMap[e.uid] = e;
    }
  }

  String get displayName => _displayName;
  bool get isOptedOut => _optedOut;
  bool get isOnline => _isOnline;
  int get offlineQueueLength => _offlineQueue.length;
  LeagueTier get tier => _tier;

  void setOnline(bool online) => _isOnline = online;
  void setGlobalDau(int dau) => _globalDau = dau;
  void setPacerOverride(PacerMode? mode) {
    _pacerOverride = mode;
    _cache.clear();
  }

  void setTier(LeagueTier tier) {
    _tier = tier;
    _cache.clear();
  }

  void addRealLeagueEntry(LeaderboardEntry entry, {String? seasonId}) {
    final targetSeason = seasonId ?? DailySeed.utcPlus7SeasonId(clock.utcNow);
    _leagueBySeason.putIfAbsent(targetSeason, () => {})[entry.uid] = entry;
    _cache.clear();
  }

  @override
  Future<SubmitResult> submitRun(RunSubmission submission) async {
    final now = clock.utcNow;
    final seasonId = DailySeed.utcPlus7SeasonId(now);
    final mode = submission.replay.mode;

    if (mode != GameMode.classic && mode != GameMode.dailyScored) {
      return SubmitResult(
        accepted: false,
        seasonId: seasonId,
        tier: _tier,
        reason: 'MODE_NOT_RANKED',
      );
    }

    final replayHash = ReplayValidator.computeReplayHash(submission.replay);

    if (!_isOnline) {
      if (_queuedHashes.add(replayHash)) {
        _offlineQueue.addLast(submission);
      }
      return SubmitResult(
        accepted: false,
        queuedOffline: true,
        seasonId: seasonId,
        tier: _tier,
        reason: 'OFFLINE_QUEUED',
      );
    }

    if (validateReplays) {
      final check = ReplayValidator.validate(submission.replay);
      if (!check.valid) {
        return SubmitResult(
          accepted: false,
          seasonId: seasonId,
          tier: _tier,
          reason: check.reason ?? 'INVALID_REPLAY',
        );
      }
    }

    if (_processedHashes.contains(replayHash)) {
      return SubmitResult(
        accepted: true,
        seasonId: seasonId,
        tier: _tier,
        reason: 'ALREADY_PROCESSED',
      );
    }
    _processedHashes.add(replayHash);

    final entry = LeaderboardEntry(
      uid: currentUserUid,
      displayName: _displayName,
      score: submission.replay.score,
      submittedAtUtc: now,
      rescues: submission.replay.rescuesUsed,
      lines: submission.replay.linesCleared,
      isBot: false,
      optedOut: _optedOut,
    );

    if (mode == GameMode.classic) {
      final map = _leagueBySeason.putIfAbsent(seasonId, () => {});
      final prev = map[currentUserUid];
      if (prev == null || entry.score > prev.score) {
        map[currentUserUid] = entry;
      }
      _cache.clear();

      final ranked = _composeLeagueRanked(seasonId);
      final myRank = _findRank(ranked, currentUserUid);
      return SubmitResult(
        accepted: true,
        rank: myRank,
        seasonId: seasonId,
        tier: _tier,
      );
    } else {
      final dateKey =
          submission.dailyDateUtc7 ?? DailySeed.utcPlus7DateString(now);
      final map = _dailyByDate.putIfAbsent(dateKey, () => {});
      final prev = map[currentUserUid];
      if (prev == null || entry.score > prev.score) {
        map[currentUserUid] = entry;
      }
      _cache.clear();

      final ranked = rankLeaderboardEntries(map.values);
      final myRank = _findRank(ranked, currentUserUid);
      return SubmitResult(
        accepted: true,
        rank: myRank,
        seasonId: seasonId,
        tier: _tier,
      );
    }
  }

  @override
  Future<LeaderboardPage> getLeaderboard(LeaderboardQuery query) async {
    final now = clock.utcNow;
    final cacheKey =
        '${query.tab.name}:${query.dailyDateUtc7 ?? ''}:${query.cursor ?? ''}';
    final cached = _cache[cacheKey];
    if (cached != null &&
        now.difference(cached.fetchedAtUtc).inSeconds < cacheSeconds) {
      return _copyWithCacheFlag(cached, true);
    }

    if (!_isOnline) {
      if (cached != null) return _copyWithCacheFlag(cached, true);
      return LeaderboardPage(
        entries: const [],
        season: await getSeason(),
        totalPlayers: 0,
        fromCache: true,
        fetchedAtUtc: now,
      );
    }

    final season = await getSeason();
    final List<LeaderboardEntry> ranked;
    switch (query.tab) {
      case LeaderboardTab.league:
        ranked = _composeLeagueRanked(season.seasonId);
      case LeaderboardTab.daily:
        final dateKey =
            query.dailyDateUtc7 ?? DailySeed.utcPlus7DateString(now);
        final map = _dailyByDate[dateKey] ?? const <String, LeaderboardEntry>{};
        ranked = rankLeaderboardEntries(map.values);
      case LeaderboardTab.friends:
        ranked = const [];
    }

    LeaderboardEntry? me;
    if (!_optedOut) {
      for (final e in ranked) {
        if (e.uid == currentUserUid) {
          me = e;
          break;
        }
      }
    }

    final page = LeaderboardPage(
      entries: ranked,
      me: me,
      season: season,
      totalPlayers: ranked.length,
      fromCache: false,
      fetchedAtUtc: now,
    );
    _cache[cacheKey] = page;
    return page;
  }

  @override
  Future<SeasonState> getSeason() async {
    final now = clock.utcNow;
    final seasonId = DailySeed.utcPlus7SeasonId(now);
    final endsAt = DailySeed.nextSeasonResetUtc(now);
    final startsAt = endsAt.subtract(const Duration(days: 7));
    return SeasonState(
      seasonId: seasonId,
      startsAtUtc: startsAt,
      endsAtUtc: endsAt,
      tier: _tier,
      status: 'active',
    );
  }

  @override
  Future<bool> setDisplayName(String displayName) async {
    final validation = DisplayNameValidator.validate(displayName);
    if (!validation.valid) return false;
    _displayName = validation.sanitized;

    for (final seasonMap in _leagueBySeason.values) {
      final existing = seasonMap[currentUserUid];
      if (existing != null) {
        seasonMap[currentUserUid] = existing.copyWith(
          displayName: _displayName,
        );
      }
    }
    for (final dailyMap in _dailyByDate.values) {
      final existing = dailyMap[currentUserUid];
      if (existing != null) {
        dailyMap[currentUserUid] = existing.copyWith(displayName: _displayName);
      }
    }
    _cache.clear();
    return true;
  }

  @override
  Future<bool> setOptOut(bool optOut) async {
    _optedOut = optOut;
    for (final seasonMap in _leagueBySeason.values) {
      final existing = seasonMap[currentUserUid];
      if (existing != null) {
        seasonMap[currentUserUid] = existing.copyWith(optedOut: optOut);
      }
    }
    for (final dailyMap in _dailyByDate.values) {
      final existing = dailyMap[currentUserUid];
      if (existing != null) {
        dailyMap[currentUserUid] = existing.copyWith(optedOut: optOut);
      }
    }
    _cache.clear();
    return true;
  }

  @override
  Future<bool> reportPlayer({
    required String targetUid,
    required String reasonCategory,
  }) async {
    if (targetUid.trim().isEmpty || reasonCategory.trim().isEmpty) {
      return false;
    }
    reports.add(
      PlayerReportRecord(
        targetUid: targetUid,
        reasonCategory: reasonCategory,
        reportedAtUtc: clock.utcNow,
      ),
    );
    return true;
  }

  @override
  Future<int> flushOfflineQueue() async {
    if (!_isOnline || _offlineQueue.isEmpty) return 0;

    final pending = List<RunSubmission>.from(_offlineQueue);
    _offlineQueue.clear();
    _queuedHashes.clear();

    var flushed = 0;
    for (final submission in pending) {
      final res = await submitRun(submission);
      if (res.accepted) {
        flushed++;
      } else if (res.queuedOffline) {
        break;
      }
    }
    return flushed;
  }

  List<LeaderboardEntry> _composeLeagueRanked(String seasonId) {
    final map = _leagueBySeason[seasonId] ?? const <String, LeaderboardEntry>{};
    final endsAt = DailySeed.nextSeasonResetUtc(clock.utcNow);
    final startsAt = endsAt.subtract(const Duration(days: 7));
    return pacerEngine.composeCohort(
      seasonId: seasonId,
      tier: _tier,
      realEntries: map.values.toList(),
      globalDau: _globalDau,
      remoteOverride: _pacerOverride,
      seasonStartUtc: startsAt,
    );
  }

  int? _findRank(List<LeaderboardEntry> ranked, String uid) {
    for (final entry in ranked) {
      if (entry.uid == uid) return entry.rank;
    }
    return null;
  }

  LeaderboardPage _copyWithCacheFlag(LeaderboardPage page, bool fromCache) {
    return LeaderboardPage(
      entries: page.entries,
      me: page.me,
      season: page.season,
      totalPlayers: page.totalPlayers,
      nextCursor: page.nextCursor,
      fromCache: fromCache,
      fetchedAtUtc: page.fetchedAtUtc,
    );
  }
}
