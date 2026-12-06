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
  final String? notes;
  final DateTime reportedAtUtc;

  const PlayerReportRecord({
    required this.targetUid,
    required this.reasonCategory,
    this.notes,
    required this.reportedAtUtc,
  });
}

/// Injectable callable invoker for unit testing [FirebaseLeaderboardService]
/// wire contracts without live Firebase transport.
typedef FunctionsCallableInvoker = Future<Map<String, dynamic>> Function(
  String callableName,
  Map<String, dynamic> payload,
);

/// Maps client report reason labels to the canonical backend enum
/// (`'inappropriate_name' | 'cheating' | 'other'`).
String mapReportReasonToWire(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'inappropriate_name':
    case 'offensive_name':
    case 'impersonation':
      return 'inappropriate_name';
    case 'cheating':
    case 'suspected_cheat':
      return 'cheating';
    default:
      return 'other';
  }
}

/// Production Firebase Cloud Functions v2 [LeaderboardPort] (`docs/06` §17).
///
/// Calls (region `asia-southeast2`):
/// - `submitRun`
/// - `getLeaderboard`
/// - `setDisplayName`
/// - `optOutLeaderboard`
/// - `reportPlayer`
/// - `deleteUserData`
/// - `claimPendingSeasonRewards`
///
/// Enforces:
/// - Anonymous Firebase Auth sign-in before callable invocations.
/// - 30-second per-tab client cache (`Tuning.leaderboardCacheSeconds`).
/// - Deduplicated, bounded (max 20) offline submission queue with lossless
///   `flushOfflineQueue()`, `exportQueue()`, and `restoreQueue()`.
final class FirebaseLeaderboardService implements LeaderboardPort {
  static const int maxOfflineQueueSize = 20;

  static const Set<String> _nonRetryableFunctionErrorCodes = {
    'invalid-argument',
    'permission-denied',
    'failed-precondition',
    'already-exists',
    'unauthenticated',
    'resource-exhausted',
  };

  final ClockPort clock;
  final FirebaseFunctions? _injectedFunctions;
  final FirebaseAuth? _injectedAuth;
  final FunctionsCallableInvoker? _callableInvoker;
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
    this._callableInvoker,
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
    if (_callableInvoker != null) return true;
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

  bool get _hasTransport =>
      _callableInvoker != null || _resolveFunctions() != null;

  Future<Map<String, dynamic>> _callFunction(
    String name,
    Map<String, dynamic> payload,
  ) async {
    if (_callableInvoker != null) {
      return _callableInvoker(name, payload);
    }
    final functions = _resolveFunctions();
    if (functions == null) {
      throw StateError('FirebaseFunctions unavailable');
    }
    final callable = functions.httpsCallable(name);
    final response = await callable.call<dynamic>(payload);
    return _asMap(response.data);
  }

  void _enqueueOffline(RunSubmission submission) {
    final hash = ReplayValidator.computeReplayHash(submission.replay);
    if (!_queuedHashes.add(hash)) return;
    while (_offlineQueue.length >= maxOfflineQueueSize) {
      final dropped = _offlineQueue.removeFirst();
      _queuedHashes.remove(ReplayValidator.computeReplayHash(dropped.replay));
    }
    _offlineQueue.addLast(submission);
  }

  @override
  void restoreQueue(List<Map<String, dynamic>> serialized) {
    _offlineQueue.clear();
    _queuedHashes.clear();
    for (final raw in serialized) {
      try {
        final submission = RunSubmission.fromJson(raw);
        _enqueueOffline(submission);
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
  }

  @override
  List<Map<String, dynamic>> exportQueue() {
    return List<Map<String, dynamic>>.unmodifiable([
      for (final submission in _offlineQueue) submission.toJson(),
    ]);
  }

  @override
  Future<SubmitResult> submitRun(RunSubmission submission) async {
    if (!_isOnline || !_hasTransport) {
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
      final payload = <String, dynamic>{
        'mode': submission.replay.mode.wireName,
        'seedHex': submission.replay.seedHex,
        'placements': [
          for (final p in submission.replay.placements) p.toJson(),
        ],
        'rescueAfterPlacementIndices':
            submission.replay.rescueAfterPlacementIndices,
        'score': submission.replay.score,
        'lines': submission.replay.linesCleared,
        'rescues': submission.replay.rescuesUsed,
        'durationMs': submission.durationMs,
        if (submission.dailyDateUtc7 != null) 'date': submission.dailyDateUtc7,
        if (submission.displayName != null)
          'displayName': submission.displayName,
        if (submission.country != null) 'country': submission.country,
      };

      final data = await _callFunction('submitRun', payload);
      final rawStatus =
          (data['status'] as String?) ?? (data['replayStatus'] as String?);
      final accepted =
          data['accepted'] == true ||
          rawStatus == 'accepted' ||
          rawStatus == 'verified';
      if (accepted) {
        _cache.clear();
      }
      return SubmitResult(
        accepted: accepted,
        score:
            _asNullableInt(data['score']) ?? _asNullableInt(data['bestScore']),
        rank: _asNullableInt(data['rank']),
        percentile: _asNullableInt(data['percentile']),
        totalEntries: _asNullableInt(data['totalEntries']),
        seasonId: data['seasonId'] as String?,
        cohortId: data['cohortId'] as String?,
        tier: data['tier'] is String
            ? LeagueTier.fromWireName(data['tier'] as String)
            : null,
        status: rawStatus,
        submittedAt: _parseTimestamp(data['submittedAt']),
        reason:
            (data['reason'] as String?) ??
            (data['validationReason'] as String?),
      );
    } on FirebaseFunctionsException catch (error, stack) {
      onError?.call(error, stack);
      if (_nonRetryableFunctionErrorCodes.contains(error.code)) {
        return SubmitResult(
          accepted: false,
          queuedOffline: false,
          reason: error.message ?? error.code,
        );
      }
      _enqueueOffline(submission);
      return const SubmitResult(
        accepted: false,
        queuedOffline: true,
        reason: 'NETWORK_ERROR_QUEUED',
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
  Future<LeaderboardPage> getLeaderboard(
    LeaderboardQuery query, {
    bool forceRefresh = false,
  }) async {
    final now = clock.utcNow;
    if (query.tab == LeaderboardTab.friends) {
      return LeaderboardPage(
        entries: const [],
        season: await getSeason(),
        totalPlayers: 0,
        fromCache: false,
        fetchedAtUtc: now,
      );
    }

    final cacheKey = _cacheKeyFor(query);
    final cached = _cache[cacheKey];
    if (!forceRefresh &&
        cached != null &&
        now.difference(cached.fetchedAtUtc).inSeconds < cacheSeconds) {
      return _withFromCache(cached, true);
    }

    if (!_isOnline || !_hasTransport) {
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
      final data = await _callFunction('getLeaderboard', {
        'type': query.tab == LeaderboardTab.daily ? 'daily' : 'league',
        if (query.cursor != null) 'cursor': query.cursor,
        if (query.dailyDateUtc7 != null) 'date': query.dailyDateUtc7,
      });

      final rawRows =
          (data['rows'] as List<dynamic>?) ??
          (data['entries'] as List<dynamic>?) ??
          const [];
      final entries = <LeaderboardEntry>[
        for (final item in rawRows) _parseEntry(_asMap(item)),
      ];
      final meMap = data['me'];
      final me = meMap is Map ? _parseEntry(_asMap(meMap)) : null;

      final season = _resolveSeasonFromResponse(data, now);
      _cachedSeason = season;

      final totalEntries =
          _asNullableInt(data['totalEntries']) ??
          _asNullableInt(data['totalPlayers']) ??
          entries.length;

      final page = LeaderboardPage(
        entries: List<LeaderboardEntry>.unmodifiable(entries),
        me: me,
        season: season,
        cohortId: data['cohortId'] as String?,
        totalPlayers: totalEntries,
        percentile: _asNullableInt(data['percentile']),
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

    if (!_isOnline || !_hasTransport) return false;
    if (!await _ensureSignedIn()) return false;

    try {
      final data = await _callFunction('setDisplayName', {
        'displayName': validation.sanitized,
      });
      final returnedName = data['displayName'];
      final ok =
          data['ok'] == true ||
          data['accepted'] == true ||
          (returnedName is String && returnedName.isNotEmpty);
      if (ok) _cache.clear();
      return ok;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<bool> setOptOut(bool optOut) async {
    if (!_isOnline || !_hasTransport) return false;
    if (!await _ensureSignedIn()) return false;

    try {
      final data = await _callFunction('optOutLeaderboard', {'optOut': optOut});
      final ok =
          data['ok'] == true ||
          data['accepted'] == true ||
          data['leaderboardOptOut'] == optOut;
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
    String? notes,
  }) async {
    if (targetUid.trim().isEmpty || reasonCategory.trim().isEmpty) return false;

    if (!_isOnline || !_hasTransport) return false;
    if (!await _ensureSignedIn()) return false;

    final mappedReason = mapReportReasonToWire(reasonCategory);
    final cleanNotes = notes?.trim();

    try {
      final data = await _callFunction('reportPlayer', {
        'targetUid': targetUid.trim(),
        'reason': mappedReason,
        if (cleanNotes != null && cleanNotes.isNotEmpty) 'notes': cleanNotes,
        if (cleanNotes != null && cleanNotes.isNotEmpty) 'details': cleanNotes,
      });
      final reportId = data['reportId'];
      return data['reported'] == true ||
          data['ok'] == true ||
          (reportId is String && reportId.isNotEmpty);
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<bool> deleteUserData() async {
    if (!_isOnline || !_hasTransport) return false;
    if (!await _ensureSignedIn()) return false;

    try {
      final data = await _callFunction('deleteUserData', const {});
      final ok = data['deleted'] == true || data['ok'] == true;
      if (ok) {
        _cache.clear();
        _offlineQueue.clear();
        _queuedHashes.clear();
        _cachedSeason = null;
        try {
          await _resolveAuth()?.signOut();
        } catch (_) {
          // Server already deleted the Auth UID; ignore client sign-out error.
        }
      }
      return ok;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<int> claimPendingSeasonRewards() async {
    final detailed = await claimPendingSeasonRewardsDetailed();
    return detailed.claimedCoins;
  }

  @override
  Future<SeasonRewardClaimResult> claimPendingSeasonRewardsDetailed() async {
    if (!_isOnline || !_hasTransport) return SeasonRewardClaimResult.empty;
    if (!await _ensureSignedIn()) return SeasonRewardClaimResult.empty;

    try {
      final data = await _callFunction('claimPendingSeasonRewards', const {});
      final rawClaimed =
          _asNullableInt(data['claimedCoins']) ??
          _asNullableInt(data['coins']) ??
          0;
      final claimedCoins = rawClaimed < 0 ? 0 : rawClaimed;

      var top3Badge = data['seasonTop3Badge'] == true;
      var top10Particles = data['seasonTop10Particles'] == true;
      LeagueTier? latestNewTier = data['newTier'] is String
          ? LeagueTier.fromWireName(data['newTier'] as String)
          : null;
      String? latestSeasonId;
      final seasonIds = <String>[];

      final rawRewards = data['rewards'];
      if (rawRewards is List) {
        for (final item in rawRewards) {
          final map = _asMap(item);
          if (map['seasonTop3Badge'] == true) {
            top3Badge = true;
          }
          if (map['seasonTop10Particles'] == true) {
            top10Particles = true;
          }
          final sid = map['seasonId'] as String?;
          if (sid != null && sid.isNotEmpty) {
            seasonIds.add(sid);
          }
          final rawTier = map['newTier'];
          if (rawTier is String && rawTier.isNotEmpty) {
            if (latestSeasonId == null ||
                sid == null ||
                sid.compareTo(latestSeasonId) >= 0) {
              latestNewTier = LeagueTier.fromWireName(rawTier);
              if (sid != null && sid.isNotEmpty) {
                latestSeasonId = sid;
              }
            }
          }
        }
      }

      final result = SeasonRewardClaimResult(
        claimedCoins: claimedCoins,
        seasonTop3Badge: top3Badge,
        seasonTop10Particles: top10Particles,
        newTier: latestNewTier,
        seasonIds: List<String>.unmodifiable(seasonIds),
      );
      if (result.hasRewards) {
        _cache.clear();
      }
      return result;
    } catch (error, stack) {
      onError?.call(error, stack);
      return SeasonRewardClaimResult.empty;
    }
  }

  @override
  Future<int> flushOfflineQueue() async {
    if (!_isOnline || _offlineQueue.isEmpty) return 0;
    if (!_hasTransport || !await _ensureSignedIn()) return 0;

    var flushed = 0;
    final pending = List<RunSubmission>.from(_offlineQueue);
    _offlineQueue.clear();
    _queuedHashes.clear();

    for (var i = 0; i < pending.length; i++) {
      final submission = pending[i];
      final result = await submitRun(submission);
      if (result.queuedOffline) {
        // submitRun already re-queued pending[i]; preserve all remaining items!
        for (var j = i + 1; j < pending.length; j++) {
          _enqueueOffline(pending[j]);
        }
        break;
      }
      if (result.accepted) {
        flushed++;
      }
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
      cohortId: page.cohortId,
      totalPlayers: page.totalPlayers,
      percentile: page.percentile,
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

  SeasonState _resolveSeasonFromResponse(
    Map<String, dynamic> data,
    DateTime nowUtc,
  ) {
    final seasonMap = data['season'];
    if (seasonMap is Map) {
      return _parseSeason(_asMap(seasonMap), nowUtc);
    }
    final fallback = _defaultSeasonState(nowUtc);
    final seasonId = data['seasonId'] as String?;
    final tierRaw = data['tier'] as String?;
    if (seasonId == null && tierRaw == null) {
      return _cachedSeason ?? fallback;
    }
    return SeasonState(
      seasonId: seasonId ?? fallback.seasonId,
      startsAtUtc: fallback.startsAtUtc,
      endsAtUtc: fallback.endsAtUtc,
      tier: tierRaw != null ? LeagueTier.fromWireName(tierRaw) : fallback.tier,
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
      submittedAtUtc:
          _parseTimestamp(map['submittedAt'] ?? map['submittedAtUtc']) ??
          clock.utcNow,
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
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true);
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
  static const int maxOfflineQueueSize = 20;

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
  int _pendingSeasonRewardCoins;
  bool _pendingSeasonTop3Badge;
  bool _pendingSeasonTop10Particles;
  LeagueTier? _pendingSeasonNewTier;
  List<String> _pendingSeasonIds;
  int deleteUserDataCallCount = 0;
  int claimSeasonRewardsCallCount = 0;

  // SeasonId -> (uid -> LeaderboardEntry)
  final Map<String, Map<String, LeaderboardEntry>> _leagueBySeason = {};
  // DailyDateUtc7 -> (uid -> LeaderboardEntry)
  final Map<String, Map<String, LeaderboardEntry>> _dailyByDate = {};
  // Tab cache
  final Map<String, LeaderboardPage> _cache = {};
  // Offline submission queue deduplicated by replay hash (bounded at 20)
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
    this._pendingSeasonRewardCoins = 0,
    this._pendingSeasonTop3Badge = false,
    this._pendingSeasonTop10Particles = false,
    this._pendingSeasonNewTier,
    List<String> pendingSeasonIds = const [],
  }) : _displayName = initialDisplayName,
       _tier = initialTier,
       _pendingSeasonIds = List<String>.unmodifiable(pendingSeasonIds) {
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
  void setPendingSeasonRewardCoins(int coins) =>
      _pendingSeasonRewardCoins = coins < 0 ? 0 : coins;
  void setPendingSeasonRewards({
    int coins = 0,
    bool seasonTop3Badge = false,
    bool seasonTop10Particles = false,
    LeagueTier? newTier,
    List<String> seasonIds = const [],
  }) {
    _pendingSeasonRewardCoins = coins < 0 ? 0 : coins;
    _pendingSeasonTop3Badge = seasonTop3Badge;
    _pendingSeasonTop10Particles = seasonTop10Particles;
    _pendingSeasonNewTier = newTier;
    _pendingSeasonIds = List<String>.unmodifiable(seasonIds);
  }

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

  void _enqueueOffline(RunSubmission submission) {
    final hash = ReplayValidator.computeReplayHash(submission.replay);
    if (!_queuedHashes.add(hash)) return;
    while (_offlineQueue.length >= maxOfflineQueueSize) {
      final dropped = _offlineQueue.removeFirst();
      _queuedHashes.remove(ReplayValidator.computeReplayHash(dropped.replay));
    }
    _offlineQueue.addLast(submission);
  }

  @override
  void restoreQueue(List<Map<String, dynamic>> serialized) {
    _offlineQueue.clear();
    _queuedHashes.clear();
    for (final raw in serialized) {
      try {
        _enqueueOffline(RunSubmission.fromJson(raw));
      } catch (_) {
        // Ignore corrupted queue entries.
      }
    }
  }

  @override
  List<Map<String, dynamic>> exportQueue() {
    return List<Map<String, dynamic>>.unmodifiable([
      for (final submission in _offlineQueue) submission.toJson(),
    ]);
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
      _enqueueOffline(submission);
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
        score: submission.replay.score,
        seasonId: seasonId,
        tier: _tier,
        submittedAt: now,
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
        score: map[currentUserUid]?.score ?? entry.score,
        rank: myRank,
        totalEntries: ranked.length,
        seasonId: seasonId,
        tier: _tier,
        status: 'verified',
        submittedAt: now,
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
        score: map[currentUserUid]?.score ?? entry.score,
        rank: myRank,
        percentile: myRank != null
            ? computeTopPercentile(rank: myRank, totalPlayers: ranked.length)
            : null,
        totalEntries: ranked.length,
        seasonId: seasonId,
        tier: _tier,
        status: 'verified',
        submittedAt: now,
      );
    }
  }

  @override
  Future<LeaderboardPage> getLeaderboard(
    LeaderboardQuery query, {
    bool forceRefresh = false,
  }) async {
    final now = clock.utcNow;
    final cacheKey =
        '${query.tab.name}:${query.dailyDateUtc7 ?? ''}:${query.cursor ?? ''}';
    final cached = _cache[cacheKey];
    if (!forceRefresh &&
        cached != null &&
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
    String? notes,
  }) async {
    if (targetUid.trim().isEmpty || reasonCategory.trim().isEmpty) {
      return false;
    }
    if (!_isOnline) return false;
    reports.add(
      PlayerReportRecord(
        targetUid: targetUid.trim(),
        reasonCategory: mapReportReasonToWire(reasonCategory),
        notes: notes?.trim(),
        reportedAtUtc: clock.utcNow,
      ),
    );
    return true;
  }

  @override
  Future<bool> deleteUserData() async {
    deleteUserDataCallCount++;
    if (!_isOnline) return false;
    for (final seasonMap in _leagueBySeason.values) {
      seasonMap.remove(currentUserUid);
    }
    for (final dailyMap in _dailyByDate.values) {
      dailyMap.remove(currentUserUid);
    }
    _cache.clear();
    _offlineQueue.clear();
    _queuedHashes.clear();
    _processedHashes.clear();
    _pendingSeasonRewardCoins = 0;
    _pendingSeasonTop3Badge = false;
    _pendingSeasonTop10Particles = false;
    _pendingSeasonNewTier = null;
    _pendingSeasonIds = const [];
    _optedOut = false;
    _displayName = 'Player-1000';
    return true;
  }

  @override
  Future<int> claimPendingSeasonRewards() async {
    final detailed = await claimPendingSeasonRewardsDetailed();
    return detailed.claimedCoins;
  }

  @override
  Future<SeasonRewardClaimResult> claimPendingSeasonRewardsDetailed() async {
    claimSeasonRewardsCallCount++;
    if (!_isOnline) return SeasonRewardClaimResult.empty;
    final result = SeasonRewardClaimResult(
      claimedCoins: _pendingSeasonRewardCoins,
      seasonTop3Badge: _pendingSeasonTop3Badge,
      seasonTop10Particles: _pendingSeasonTop10Particles,
      newTier: _pendingSeasonNewTier,
      seasonIds: _pendingSeasonIds,
    );
    if (_pendingSeasonNewTier != null) {
      _tier = _pendingSeasonNewTier!;
    }
    _pendingSeasonRewardCoins = 0;
    _pendingSeasonTop3Badge = false;
    _pendingSeasonTop10Particles = false;
    _pendingSeasonNewTier = null;
    _pendingSeasonIds = const [];
    if (result.hasRewards) {
      _cache.clear();
    }
    return result;
  }

  @override
  Future<int> flushOfflineQueue() async {
    if (!_isOnline || _offlineQueue.isEmpty) return 0;

    final pending = List<RunSubmission>.from(_offlineQueue);
    _offlineQueue.clear();
    _queuedHashes.clear();

    var flushed = 0;
    for (var i = 0; i < pending.length; i++) {
      final submission = pending[i];
      final res = await submitRun(submission);
      if (res.queuedOffline) {
        for (var j = i + 1; j < pending.length; j++) {
          _enqueueOffline(pending[j]);
        }
        break;
      }
      if (res.accepted) {
        flushed++;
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
      cohortId: page.cohortId,
      totalPlayers: page.totalPlayers,
      percentile: page.percentile,
      nextCursor: page.nextCursor,
      fromCache: fromCache,
      fetchedAtUtc: page.fetchedAtUtc,
    );
  }
}
