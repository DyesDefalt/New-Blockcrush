import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

import '../core/service_ports.dart';
import '../core/tuning.dart';

/// Safe fallback Remote Config keys & defaults matching `docs/06` §10.
abstract final class RemoteConfigKeys {
  static const String interstitialCooldownSec = 'interstitial_cooldown_sec';
  static const String interstitialSessionCap = 'interstitial_session_cap';
  static const String interstitialDailyCap = 'interstitial_daily_cap';
  static const String ftueAdFreeRuns = 'ftue_ad_free_runs';
  static const String rewardedDailyCap = 'rewarded_daily_cap';
  static const String rescueCoinCost = 'rescue_coin_cost';
  static const String economyMultiplier = 'economy_multiplier';
  static const String featureJourney = 'feature_journey';
  static const String featureSeasonPass = 'feature_season_pass';
  static const String bannerMenuEnabled = 'banner_menu_enabled';
  static const String interstitialEnabled = 'interstitial_enabled';
  static const String minSupportedVersion = 'min_supported_version';
  static const String dailySeedSalt = 'daily_seed_salt';
  static const String leaderboardEnabled = 'leaderboard_enabled';
  static const String pacerMode = 'pacer_mode';
  static const String pacerMaxRatio = 'pacer_max_ratio';
  static const String pacerMinRealPlayers = 'pacer_min_real_players';
  static const String pacerMaxTop3 = 'pacer_max_top3';
  static const String pacerMaxTop10 = 'pacer_max_top10';
  static const String leaderboardSeasonTz = 'leaderboard_season_tz';
  static const String leaderboardCacheSec = 'leaderboard_cache_sec';

  static const Map<String, Object> defaults = {
    interstitialCooldownSec: Tuning.interstitialCooldownSeconds,
    interstitialSessionCap: Tuning.interstitialSessionCap,
    interstitialDailyCap: Tuning.interstitialDailyCap,
    ftueAdFreeRuns: Tuning.ftueAdFreeRuns,
    rewardedDailyCap: Tuning.rewardedDailyCap,
    rescueCoinCost: Tuning.rescueCoinCost,
    economyMultiplier: 1.0,
    featureJourney: false,
    featureSeasonPass: false,
    bannerMenuEnabled: true,
    interstitialEnabled: true,
    minSupportedVersion: '1.0.0',
    dailySeedSalt: 'blockcrush-v1',
    leaderboardEnabled: true,
    pacerMode: 'cold_start',
    pacerMaxRatio: Tuning.pacerMaxRatio,
    pacerMinRealPlayers: Tuning.pacerHybridRealThreshold,
    pacerMaxTop3: Tuning.pacerMaxTop3,
    pacerMaxTop10: Tuning.pacerMaxTop10,
    leaderboardSeasonTz: 'Asia/Jakarta',
    leaderboardCacheSec: Tuning.leaderboardCacheSeconds,
  };
}

/// Offline-safe Firebase Remote Config adapter implementing [RemoteConfigPort].
///
/// Falls back to [RemoteConfigKeys.defaults] (or caller fallback) whenever
/// Firebase is uninitialized, offline, or fetch fails.
final class FirebaseRemoteConfigService implements RemoteConfigPort {
  final FirebaseRemoteConfig? _injected;
  final Duration fetchTimeout;
  final Duration minimumFetchInterval;
  final void Function(Object error, StackTrace stack)? onError;

  FirebaseRemoteConfig? _client;
  bool _initialized = false;

  FirebaseRemoteConfigService({
    FirebaseRemoteConfig? remoteConfig,
    this.fetchTimeout = const Duration(seconds: 10),
    this.minimumFetchInterval = const Duration(hours: 1),
    this.onError,
  }) : _injected = remoteConfig;

  FirebaseRemoteConfig? _resolveClient() {
    if (_client != null) return _client;
    if (_injected != null) {
      _client = _injected;
      return _client;
    }
    if (Firebase.apps.isEmpty) return null;
    try {
      _client = FirebaseRemoteConfig.instance;
      return _client;
    } catch (error, stack) {
      onError?.call(error, stack);
      return null;
    }
  }

  @override
  Future<void> fetchAndActivate() async {
    final client = _resolveClient();
    if (client == null) return;
    try {
      if (!_initialized) {
        await client.setConfigSettings(
          RemoteConfigSettings(
            fetchTimeout: fetchTimeout,
            minimumFetchInterval: minimumFetchInterval,
          ),
        );
        await client.setDefaults(RemoteConfigKeys.defaults);
        _initialized = true;
      }
      await client.fetchAndActivate();
    } catch (error, stack) {
      onError?.call(error, stack);
    }
  }

  @override
  int getInt(String key, int fallback) {
    final client = _resolveClient();
    if (client != null && _initialized) {
      try {
        final raw = client.getValue(key);
        if (raw.source != ValueSource.valueStatic) {
          return raw.asInt();
        }
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
    final def = RemoteConfigKeys.defaults[key];
    if (def is int) return def;
    if (def is num) return def.toInt();
    return fallback;
  }

  @override
  bool getBool(String key, bool fallback) {
    final client = _resolveClient();
    if (client != null && _initialized) {
      try {
        final raw = client.getValue(key);
        if (raw.source != ValueSource.valueStatic) {
          return raw.asBool();
        }
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
    final def = RemoteConfigKeys.defaults[key];
    if (def is bool) return def;
    return fallback;
  }

  @override
  double getDouble(String key, double fallback) {
    final client = _resolveClient();
    if (client != null && _initialized) {
      try {
        final raw = client.getValue(key);
        if (raw.source != ValueSource.valueStatic) {
          return raw.asDouble();
        }
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
    final def = RemoteConfigKeys.defaults[key];
    if (def is double) return def;
    if (def is num) return def.toDouble();
    return fallback;
  }

  @override
  String getString(String key, String fallback) {
    final client = _resolveClient();
    if (client != null && _initialized) {
      try {
        final raw = client.getValue(key);
        if (raw.source != ValueSource.valueStatic) {
          final text = raw.asString();
          if (text.isNotEmpty) return text;
        }
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
    final def = RemoteConfigKeys.defaults[key];
    if (def is String) return def;
    return fallback;
  }
}

/// Deterministic in-memory [RemoteConfigPort] pre-seeded with `docs/06` §10 defaults.
final class FakeRemoteConfigService implements RemoteConfigPort {
  final Map<String, Object> _values;
  bool shouldFailFetch;
  int fetchCount = 0;

  FakeRemoteConfigService({
    Map<String, Object> overrides = const {},
    this.shouldFailFetch = false,
  }) : _values = {...RemoteConfigKeys.defaults, ...overrides};

  void setOverride(String key, Object value) {
    _values[key] = value;
  }

  void clearOverrides() {
    _values
      ..clear()
      ..addAll(RemoteConfigKeys.defaults);
  }

  @override
  Future<void> fetchAndActivate() async {
    fetchCount++;
    // Safe fallback on simulated fetch failure: keep existing safe defaults.
    if (shouldFailFetch) return;
  }

  @override
  int getInt(String key, int fallback) {
    final value = _values[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }

  @override
  bool getBool(String key, bool fallback) {
    final value = _values[key];
    if (value is bool) return value;
    return fallback;
  }

  @override
  double getDouble(String key, double fallback) {
    final value = _values[key];
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return fallback;
  }

  @override
  String getString(String key, String fallback) {
    final value = _values[key];
    if (value is String) return value;
    return fallback;
  }
}
