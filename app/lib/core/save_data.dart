import 'tuning.dart';

/// Root persistent save schema matching `docs/06` §8 plus economy tracking.
final class SaveData {
  static const int currentVersion = 1;

  final int version;
  final PlayerSaveData player;
  final SettingsSaveData settings;
  final EntitlementsSaveData entitlements;
  final DailySaveData daily;
  final StatsSaveData stats;
  final LeaderboardSaveData leaderboard;
  final FlagsSaveData flags;
  final EconomySaveData economy;

  const SaveData({
    this.version = currentVersion,
    required this.player,
    required this.settings,
    required this.entitlements,
    required this.daily,
    required this.stats,
    required this.leaderboard,
    required this.flags,
    required this.economy,
  });

  factory SaveData.initial({String defaultDisplayName = 'Player-1000'}) {
    return SaveData(
      version: currentVersion,
      player: const PlayerSaveData(),
      settings: const SettingsSaveData(),
      entitlements: const EntitlementsSaveData(),
      daily: const DailySaveData(),
      stats: const StatsSaveData(),
      leaderboard: LeaderboardSaveData(displayName: defaultDisplayName),
      flags: const FlagsSaveData(),
      economy: const EconomySaveData(),
    );
  }

  SaveData copyWith({
    int? version,
    PlayerSaveData? player,
    SettingsSaveData? settings,
    EntitlementsSaveData? entitlements,
    DailySaveData? daily,
    StatsSaveData? stats,
    LeaderboardSaveData? leaderboard,
    FlagsSaveData? flags,
    EconomySaveData? economy,
  }) {
    return SaveData(
      version: version ?? this.version,
      player: player ?? this.player,
      settings: settings ?? this.settings,
      entitlements: entitlements ?? this.entitlements,
      daily: daily ?? this.daily,
      stats: stats ?? this.stats,
      leaderboard: leaderboard ?? this.leaderboard,
      flags: flags ?? this.flags,
      economy: economy ?? this.economy,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'player': player.toJson(),
    'settings': settings.toJson(),
    'entitlements': entitlements.toJson(),
    'daily': daily.toJson(),
    'stats': stats.toJson(),
    'leaderboard': leaderboard.toJson(),
    'flags': flags.toJson(),
    'economy': economy.toJson(),
  };

  factory SaveData.fromJson(Map<String, dynamic> json) =>
      SaveMigrator.migrate(json);
}

final class PlayerSaveData {
  final int level;
  final int xp;
  final int coins;
  final int bestScore;
  final int totalRuns;
  final int runsWithoutRescueStreak;
  final int sessionCount;

  const PlayerSaveData({
    this.level = 1,
    this.xp = 0,
    this.coins = 0,
    this.bestScore = 0,
    this.totalRuns = 0,
    this.runsWithoutRescueStreak = 0,
    this.sessionCount = 0,
  });

  PlayerSaveData copyWith({
    int? level,
    int? xp,
    int? coins,
    int? bestScore,
    int? totalRuns,
    int? runsWithoutRescueStreak,
    int? sessionCount,
  }) {
    return PlayerSaveData(
      level: level ?? this.level,
      xp: xp ?? this.xp,
      coins: coins ?? this.coins,
      bestScore: bestScore ?? this.bestScore,
      totalRuns: totalRuns ?? this.totalRuns,
      runsWithoutRescueStreak:
          runsWithoutRescueStreak ?? this.runsWithoutRescueStreak,
      sessionCount: sessionCount ?? this.sessionCount,
    );
  }

  Map<String, dynamic> toJson() => {
    'level': level,
    'xp': xp,
    'coins': coins,
    'bestScore': bestScore,
    'totalRuns': totalRuns,
    'runsWithoutRescueStreak': runsWithoutRescueStreak,
    'sessionCount': sessionCount,
  };

  factory PlayerSaveData.fromJson(Map<String, dynamic> json) {
    return PlayerSaveData(
      level: _clampMin(_asInt(json['level'], 1), 1),
      xp: _clampMin(_asInt(json['xp'], 0), 0),
      coins: _clampMin(_asInt(json['coins'], 0), 0),
      bestScore: _clampMin(_asInt(json['bestScore'], 0), 0),
      totalRuns: _clampMin(_asInt(json['totalRuns'], 0), 0),
      runsWithoutRescueStreak: _clampMin(
        _asInt(json['runsWithoutRescueStreak'], 0),
        0,
      ),
      sessionCount: _clampMin(_asInt(json['sessionCount'], 0), 0),
    );
  }
}

final class SettingsSaveData {
  final bool music;
  final bool sfx;
  final bool haptics;
  final bool reducedMotion;
  final String colorblind; // 'off' | 'symbols' | 'high_contrast'
  final String language; // 'id' | 'en'
  final bool disableRewardedAds;
  final String activeTheme;

  const SettingsSaveData({
    this.music = true,
    this.sfx = true,
    this.haptics = true,
    this.reducedMotion = false,
    this.colorblind = 'off',
    this.language = 'id',
    this.disableRewardedAds = false,
    this.activeTheme = 'classic',
  });

  SettingsSaveData copyWith({
    bool? music,
    bool? sfx,
    bool? haptics,
    bool? reducedMotion,
    String? colorblind,
    String? language,
    bool? disableRewardedAds,
    String? activeTheme,
  }) {
    return SettingsSaveData(
      music: music ?? this.music,
      sfx: sfx ?? this.sfx,
      haptics: haptics ?? this.haptics,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      colorblind: colorblind ?? this.colorblind,
      language: language ?? this.language,
      disableRewardedAds: disableRewardedAds ?? this.disableRewardedAds,
      activeTheme: activeTheme ?? this.activeTheme,
    );
  }

  Map<String, dynamic> toJson() => {
    'music': music,
    'sfx': sfx,
    'haptics': haptics,
    'reducedMotion': reducedMotion,
    'colorblind': colorblind,
    'language': language,
    'disableRewardedAds': disableRewardedAds,
    'activeTheme': activeTheme,
  };

  factory SettingsSaveData.fromJson(Map<String, dynamic> json) {
    final lang = _asString(json['language'], 'id');
    final cb = _asString(json['colorblind'], 'off');
    final theme = _asString(json['activeTheme'], 'classic');
    return SettingsSaveData(
      music: _asBool(json['music'], true),
      sfx: _asBool(json['sfx'], true),
      haptics: _asBool(json['haptics'], true),
      reducedMotion: _asBool(json['reducedMotion'], false),
      colorblind: cb,
      language: (lang == 'en' || lang == 'id') ? lang : 'id',
      disableRewardedAds: _asBool(json['disableRewardedAds'], false),
      activeTheme: Tuning.allThemes.contains(theme) ? theme : 'classic',
    );
  }
}

final class EntitlementsSaveData {
  final bool removeAds;
  final List<String> themes;
  final List<String> badges;
  final List<String> particles;

  const EntitlementsSaveData({
    this.removeAds = false,
    this.themes = const ['classic', 'monochrome'],
    this.badges = const [],
    this.particles = const [],
  });

  EntitlementsSaveData copyWith({
    bool? removeAds,
    List<String>? themes,
    List<String>? badges,
    List<String>? particles,
  }) {
    return EntitlementsSaveData(
      removeAds: removeAds ?? this.removeAds,
      themes: themes != null ? _ensureFreeThemes(themes) : this.themes,
      badges: badges ?? this.badges,
      particles: particles ?? this.particles,
    );
  }

  Map<String, dynamic> toJson() => {
    'removeAds': removeAds,
    'themes': themes,
    'badges': badges,
    'particles': particles,
  };

  factory EntitlementsSaveData.fromJson(Map<String, dynamic> json) {
    return EntitlementsSaveData(
      removeAds: _asBool(json['removeAds'], false),
      themes: _ensureFreeThemes(_asStringList(json['themes'])),
      badges: List<String>.unmodifiable(_asStringList(json['badges']).toSet()),
      particles: List<String>.unmodifiable(
        _asStringList(json['particles']).toSet(),
      ),
    );
  }

  /// Accessibility rule: `'classic'` and `'monochrome'` are always free & unlocked.
  static List<String> _ensureFreeThemes(Iterable<String> input) {
    final merged = <String>{...Tuning.freeThemes};
    for (final t in input) {
      if (Tuning.allThemes.contains(t)) {
        merged.add(t);
      }
    }
    return List<String>.unmodifiable(merged);
  }
}

final class DailySaveData {
  final String lastClaimDate;
  final int loginDay; // 0..7
  final int streak;
  final int graceTokens;
  final String graceTokenMonth; // YYYY-MM
  final String lastChallengeDate;
  final int lastChallengeScore;
  final String lastChallengeSeedHex;

  const DailySaveData({
    this.lastClaimDate = '',
    this.loginDay = 0,
    this.streak = 0,
    this.graceTokens = Tuning.monthlyGraceTokens,
    this.graceTokenMonth = '',
    this.lastChallengeDate = '',
    this.lastChallengeScore = 0,
    this.lastChallengeSeedHex = '',
  });

  DailySaveData copyWith({
    String? lastClaimDate,
    int? loginDay,
    int? streak,
    int? graceTokens,
    String? graceTokenMonth,
    String? lastChallengeDate,
    int? lastChallengeScore,
    String? lastChallengeSeedHex,
  }) {
    return DailySaveData(
      lastClaimDate: lastClaimDate ?? this.lastClaimDate,
      loginDay: loginDay ?? this.loginDay,
      streak: streak ?? this.streak,
      graceTokens: graceTokens ?? this.graceTokens,
      graceTokenMonth: graceTokenMonth ?? this.graceTokenMonth,
      lastChallengeDate: lastChallengeDate ?? this.lastChallengeDate,
      lastChallengeScore: lastChallengeScore ?? this.lastChallengeScore,
      lastChallengeSeedHex: lastChallengeSeedHex ?? this.lastChallengeSeedHex,
    );
  }

  Map<String, dynamic> toJson() => {
    'lastClaimDate': lastClaimDate,
    'loginDay': loginDay,
    'streak': streak,
    'graceTokens': graceTokens,
    'graceTokenMonth': graceTokenMonth,
    'lastChallengeDate': lastChallengeDate,
    'lastChallengeScore': lastChallengeScore,
    'lastChallengeSeedHex': lastChallengeSeedHex,
  };

  factory DailySaveData.fromJson(Map<String, dynamic> json) {
    return DailySaveData(
      lastClaimDate: _asString(json['lastClaimDate'], ''),
      loginDay: _asInt(json['loginDay'], 0).clamp(0, 7),
      streak: _clampMin(_asInt(json['streak'], 0), 0),
      graceTokens: _asInt(
        json['graceTokens'],
        Tuning.monthlyGraceTokens,
      ).clamp(0, Tuning.monthlyGraceTokens),
      graceTokenMonth: _asString(json['graceTokenMonth'], ''),
      lastChallengeDate: _asString(json['lastChallengeDate'], ''),
      lastChallengeScore: _clampMin(_asInt(json['lastChallengeScore'], 0), 0),
      lastChallengeSeedHex: _asString(json['lastChallengeSeedHex'], ''),
    );
  }
}

final class StatsSaveData {
  final int linesTotal;
  final int perfectClears;
  final int bestCombo;
  final int bestStreak;
  final int rescuesTotal;

  const StatsSaveData({
    this.linesTotal = 0,
    this.perfectClears = 0,
    this.bestCombo = 0,
    this.bestStreak = 0,
    this.rescuesTotal = 0,
  });

  StatsSaveData copyWith({
    int? linesTotal,
    int? perfectClears,
    int? bestCombo,
    int? bestStreak,
    int? rescuesTotal,
  }) {
    return StatsSaveData(
      linesTotal: linesTotal ?? this.linesTotal,
      perfectClears: perfectClears ?? this.perfectClears,
      bestCombo: bestCombo ?? this.bestCombo,
      bestStreak: bestStreak ?? this.bestStreak,
      rescuesTotal: rescuesTotal ?? this.rescuesTotal,
    );
  }

  Map<String, dynamic> toJson() => {
    'linesTotal': linesTotal,
    'perfectClears': perfectClears,
    'bestCombo': bestCombo,
    'bestStreak': bestStreak,
    'rescuesTotal': rescuesTotal,
  };

  factory StatsSaveData.fromJson(Map<String, dynamic> json) {
    return StatsSaveData(
      linesTotal: _clampMin(_asInt(json['linesTotal'], 0), 0),
      perfectClears: _clampMin(_asInt(json['perfectClears'], 0), 0),
      bestCombo: _clampMin(_asInt(json['bestCombo'], 0), 0),
      bestStreak: _clampMin(_asInt(json['bestStreak'], 0), 0),
      rescuesTotal: _clampMin(_asInt(json['rescuesTotal'], 0), 0),
    );
  }
}

final class LeaderboardSaveData {
  final String displayName;
  final bool optOut;
  final String lastSeasonId;
  final int lastRank;
  final String tier; // bronze | silver | gold | platinum | diamond

  const LeaderboardSaveData({
    this.displayName = 'Player-1000',
    this.optOut = false,
    this.lastSeasonId = '',
    this.lastRank = 0,
    this.tier = 'bronze',
  });

  LeaderboardSaveData copyWith({
    String? displayName,
    bool? optOut,
    String? lastSeasonId,
    int? lastRank,
    String? tier,
  }) {
    return LeaderboardSaveData(
      displayName: displayName ?? this.displayName,
      optOut: optOut ?? this.optOut,
      lastSeasonId: lastSeasonId ?? this.lastSeasonId,
      lastRank: lastRank ?? this.lastRank,
      tier: tier ?? this.tier,
    );
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'optOut': optOut,
    'lastSeasonId': lastSeasonId,
    'lastRank': lastRank,
    'tier': tier,
  };

  factory LeaderboardSaveData.fromJson(Map<String, dynamic> json) {
    const validTiers = {'bronze', 'silver', 'gold', 'platinum', 'diamond'};
    final rawTier = _asString(json['tier'], 'bronze').toLowerCase();
    return LeaderboardSaveData(
      displayName: _asString(json['displayName'], 'Player-1000'),
      optOut: _asBool(json['optOut'], false),
      lastSeasonId: _asString(json['lastSeasonId'], ''),
      lastRank: _clampMin(_asInt(json['lastRank'], 0), 0),
      tier: validTiers.contains(rawTier) ? rawTier : 'bronze',
    );
  }
}

final class FlagsSaveData {
  static const int maxOfflineQueueLength = 20;

  final bool ftueComplete;
  final bool starterPackSeen;
  final bool consentGranted;
  final bool isChildAccount;
  final bool ageVerified;
  final bool personalizedAdsAllowed;
  final List<String> blockedUids;
  final List<Map<String, dynamic>> offlineQueue;

  const FlagsSaveData({
    this.ftueComplete = false,
    this.starterPackSeen = false,
    this.consentGranted = false,
    this.isChildAccount = false,
    this.ageVerified = false,
    this.personalizedAdsAllowed = false,
    this.blockedUids = const [],
    this.offlineQueue = const [],
  });

  FlagsSaveData copyWith({
    bool? ftueComplete,
    bool? starterPackSeen,
    bool? consentGranted,
    bool? isChildAccount,
    bool? ageVerified,
    bool? personalizedAdsAllowed,
    List<String>? blockedUids,
    List<Map<String, dynamic>>? offlineQueue,
  }) {
    return FlagsSaveData(
      ftueComplete: ftueComplete ?? this.ftueComplete,
      starterPackSeen: starterPackSeen ?? this.starterPackSeen,
      consentGranted: consentGranted ?? this.consentGranted,
      isChildAccount: isChildAccount ?? this.isChildAccount,
      ageVerified: ageVerified ?? this.ageVerified,
      personalizedAdsAllowed:
          personalizedAdsAllowed ?? this.personalizedAdsAllowed,
      blockedUids: blockedUids != null
          ? _normalizeBlockedUids(blockedUids)
          : this.blockedUids,
      offlineQueue: offlineQueue != null
          ? _capOfflineQueue(offlineQueue)
          : this.offlineQueue,
    );
  }

  Map<String, dynamic> toJson() => {
    'ftueComplete': ftueComplete,
    'starterPackSeen': starterPackSeen,
    'consentGranted': consentGranted,
    'isChildAccount': isChildAccount,
    'ageVerified': ageVerified,
    'personalizedAdsAllowed': personalizedAdsAllowed,
    'blockedUids': _normalizeBlockedUids(blockedUids),
    'offlineQueue': _capOfflineQueue(offlineQueue),
  };

  factory FlagsSaveData.fromJson(Map<String, dynamic> json) {
    return FlagsSaveData(
      ftueComplete: _asBool(json['ftueComplete'], false),
      starterPackSeen: _asBool(json['starterPackSeen'], false),
      consentGranted: _asBool(json['consentGranted'], false),
      isChildAccount: _asBool(json['isChildAccount'], false),
      ageVerified: _asBool(json['ageVerified'], false),
      personalizedAdsAllowed: _asBool(json['personalizedAdsAllowed'], false),
      blockedUids: _normalizeBlockedUids(_asStringList(json['blockedUids'])),
      offlineQueue: _parseOfflineQueue(json['offlineQueue']),
    );
  }

  static List<String> _normalizeBlockedUids(Iterable<String> input) {
    final cleaned = <String>{
      for (final raw in input)
        if (raw.trim().isNotEmpty) raw.trim(),
    };
    return List<String>.unmodifiable(cleaned);
  }

  static List<Map<String, dynamic>> _parseOfflineQueue(Object? raw) {
    if (raw is! List) return const [];
    final items = <Map<String, dynamic>>[];
    for (final entry in raw) {
      if (entry is Map) {
        items.add(
          Map<String, dynamic>.unmodifiable(
            entry.map((k, v) => MapEntry(k.toString(), v)),
          ),
        );
      }
    }
    return _capOfflineQueue(items);
  }

  static List<Map<String, dynamic>> _capOfflineQueue(
    List<Map<String, dynamic>> items,
  ) {
    if (items.isEmpty) return const [];
    final sliced = items.length > maxOfflineQueueLength
        ? items.sublist(items.length - maxOfflineQueueLength)
        : items;
    return List<Map<String, dynamic>>.unmodifiable([
      for (final item in sliced)
        Map<String, dynamic>.unmodifiable(Map<String, dynamic>.from(item)),
    ]);
  }
}

final class EconomySaveData {
  final String dailyResetDate;
  final int rewardedToday;
  final int dailyGiftsToday;
  final int interstitialsToday;
  final int lastInterstitialEpochMs;
  final int lastRewardedEpochMs;
  final int lastPurchaseEpochMs;
  final List<String> claimedIds;
  final List<String> unlockedAchievements;
  final String missionDate;
  final Map<String, int> missionProgress;
  final List<String> claimedMissionIds;
  final String themeTrialId;
  final int themeTrialExpiresEpochMs;

  const EconomySaveData({
    this.dailyResetDate = '',
    this.rewardedToday = 0,
    this.dailyGiftsToday = 0,
    this.interstitialsToday = 0,
    this.lastInterstitialEpochMs = 0,
    this.lastRewardedEpochMs = 0,
    this.lastPurchaseEpochMs = 0,
    this.claimedIds = const [],
    this.unlockedAchievements = const [],
    this.missionDate = '',
    this.missionProgress = const {},
    this.claimedMissionIds = const [],
    this.themeTrialId = '',
    this.themeTrialExpiresEpochMs = 0,
  });

  EconomySaveData copyWith({
    String? dailyResetDate,
    int? rewardedToday,
    int? dailyGiftsToday,
    int? interstitialsToday,
    int? lastInterstitialEpochMs,
    int? lastRewardedEpochMs,
    int? lastPurchaseEpochMs,
    List<String>? claimedIds,
    List<String>? unlockedAchievements,
    String? missionDate,
    Map<String, int>? missionProgress,
    List<String>? claimedMissionIds,
    String? themeTrialId,
    int? themeTrialExpiresEpochMs,
  }) {
    return EconomySaveData(
      dailyResetDate: dailyResetDate ?? this.dailyResetDate,
      rewardedToday: rewardedToday ?? this.rewardedToday,
      dailyGiftsToday: dailyGiftsToday ?? this.dailyGiftsToday,
      interstitialsToday: interstitialsToday ?? this.interstitialsToday,
      lastInterstitialEpochMs:
          lastInterstitialEpochMs ?? this.lastInterstitialEpochMs,
      lastRewardedEpochMs: lastRewardedEpochMs ?? this.lastRewardedEpochMs,
      lastPurchaseEpochMs: lastPurchaseEpochMs ?? this.lastPurchaseEpochMs,
      claimedIds: claimedIds ?? this.claimedIds,
      unlockedAchievements: unlockedAchievements ?? this.unlockedAchievements,
      missionDate: missionDate ?? this.missionDate,
      missionProgress: missionProgress ?? this.missionProgress,
      claimedMissionIds: claimedMissionIds ?? this.claimedMissionIds,
      themeTrialId: themeTrialId ?? this.themeTrialId,
      themeTrialExpiresEpochMs:
          themeTrialExpiresEpochMs ?? this.themeTrialExpiresEpochMs,
    );
  }

  Map<String, dynamic> toJson() => {
    'dailyResetDate': dailyResetDate,
    'rewardedToday': rewardedToday,
    'dailyGiftsToday': dailyGiftsToday,
    'interstitialsToday': interstitialsToday,
    'lastInterstitialEpochMs': lastInterstitialEpochMs,
    'lastRewardedEpochMs': lastRewardedEpochMs,
    'lastPurchaseEpochMs': lastPurchaseEpochMs,
    'claimedIds': claimedIds,
    'unlockedAchievements': unlockedAchievements,
    'missionDate': missionDate,
    'missionProgress': missionProgress,
    'claimedMissionIds': claimedMissionIds,
    'themeTrialId': themeTrialId,
    'themeTrialExpiresEpochMs': themeTrialExpiresEpochMs,
  };

  factory EconomySaveData.fromJson(Map<String, dynamic> json) {
    final rawProgress = _asMap(json['missionProgress']);
    final progress = <String, int>{};
    rawProgress.forEach((key, value) {
      progress[key] = _clampMin(_asInt(value, 0), 0);
    });
    return EconomySaveData(
      dailyResetDate: _asString(json['dailyResetDate'], ''),
      rewardedToday: _clampMin(_asInt(json['rewardedToday'], 0), 0),
      dailyGiftsToday: _clampMin(_asInt(json['dailyGiftsToday'], 0), 0),
      interstitialsToday: _clampMin(_asInt(json['interstitialsToday'], 0), 0),
      lastInterstitialEpochMs: _clampMin(
        _asInt(json['lastInterstitialEpochMs'], 0),
        0,
      ),
      lastRewardedEpochMs: _clampMin(_asInt(json['lastRewardedEpochMs'], 0), 0),
      lastPurchaseEpochMs: _clampMin(_asInt(json['lastPurchaseEpochMs'], 0), 0),
      claimedIds: List<String>.unmodifiable(
        _asStringList(json['claimedIds']).toSet(),
      ),
      unlockedAchievements: List<String>.unmodifiable(
        _asStringList(json['unlockedAchievements']).toSet(),
      ),
      missionDate: _asString(json['missionDate'], ''),
      missionProgress: Map<String, int>.unmodifiable(progress),
      claimedMissionIds: List<String>.unmodifiable(
        _asStringList(json['claimedMissionIds']).toSet(),
      ),
      themeTrialId: _asString(json['themeTrialId'], ''),
      themeTrialExpiresEpochMs: _clampMin(
        _asInt(json['themeTrialExpiresEpochMs'], 0),
        0,
      ),
    );
  }
}

/// Migrates arbitrary or older JSON save payloads safely to [SaveData.currentVersion].
abstract final class SaveMigrator {
  static SaveData migrate(Map<String, dynamic> raw) {
    final version = _asInt(raw['version'], 0);
    if (version <= 0) {
      return _migrateV0ToV1(raw);
    }
    return _parseV1(raw);
  }

  /// Handles legacy v0 saves (flat top-level keys or partial maps) safely.
  static SaveData _migrateV0ToV1(Map<String, dynamic> raw) {
    final playerMap = _asMap(raw['player']);
    final mergedPlayer = <String, dynamic>{
      'level': playerMap['level'] ?? raw['level'] ?? 1,
      'xp': playerMap['xp'] ?? raw['xp'] ?? 0,
      'coins': playerMap['coins'] ?? raw['coins'] ?? 0,
      'bestScore':
          playerMap['bestScore'] ?? raw['bestScore'] ?? raw['highScore'] ?? 0,
      'totalRuns': playerMap['totalRuns'] ?? raw['totalRuns'] ?? 0,
      'runsWithoutRescueStreak': playerMap['runsWithoutRescueStreak'] ?? 0,
      'sessionCount': playerMap['sessionCount'] ?? raw['sessionCount'] ?? 0,
    };

    final settingsMap = _asMap(raw['settings']);
    final entitlementsMap = _asMap(raw['entitlements']);
    final mergedEntitlements = <String, dynamic>{
      'removeAds': entitlementsMap['removeAds'] ?? raw['removeAds'] ?? false,
      'themes':
          entitlementsMap['themes'] ??
          raw['themes'] ??
          const ['classic', 'monochrome'],
      'badges': entitlementsMap['badges'] ?? const <String>[],
      'particles': entitlementsMap['particles'] ?? const <String>[],
    };

    return _parseV1({
      'version': SaveData.currentVersion,
      'player': mergedPlayer,
      'settings': settingsMap,
      'entitlements': mergedEntitlements,
      'daily': _asMap(raw['daily']),
      'stats': _asMap(raw['stats']),
      'leaderboard': _asMap(raw['leaderboard']),
      'flags': _asMap(raw['flags']),
      'economy': _asMap(raw['economy']),
    });
  }

  static SaveData _parseV1(Map<String, dynamic> raw) {
    final entitlements = EntitlementsSaveData.fromJson(
      _asMap(raw['entitlements']),
    );
    var settings = SettingsSaveData.fromJson(_asMap(raw['settings']));
    if (!entitlements.themes.contains(settings.activeTheme)) {
      settings = settings.copyWith(activeTheme: 'classic');
    }
    return SaveData(
      version: SaveData.currentVersion,
      player: PlayerSaveData.fromJson(_asMap(raw['player'])),
      settings: settings,
      entitlements: entitlements,
      daily: DailySaveData.fromJson(_asMap(raw['daily'])),
      stats: StatsSaveData.fromJson(_asMap(raw['stats'])),
      leaderboard: LeaderboardSaveData.fromJson(_asMap(raw['leaderboard'])),
      flags: FlagsSaveData.fromJson(_asMap(raw['flags'])),
      economy: EconomySaveData.fromJson(_asMap(raw['economy'])),
    );
  }
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), v));
  }
  return const {};
}

int _asInt(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

bool _asBool(Object? value, bool fallback) {
  if (value is bool) return value;
  if (value is String) {
    if (value == 'true') return true;
    if (value == 'false') return false;
  }
  return fallback;
}

String _asString(Object? value, String fallback) {
  if (value is String) return value;
  return fallback;
}

List<String> _asStringList(Object? value) {
  if (value is List) {
    return [
      for (final item in value)
        if (item != null) item.toString(),
    ];
  }
  return const [];
}

int _clampMin(int value, int min) => value < min ? min : value;
