import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/core.dart';
import '../game/kubosnap_game.dart';
import '../game/theme_palette.dart';
import '../services/services.dart';

/// Top-level routes managed by [AppController].
enum AppRoute {
  splash,
  ageGate,
  consent,
  ftue,
  home,
  game,
  daily,
  league,
  shop,
  settings,
}

/// Central reactive UI shell controller for KuboSnap (`Phase 3.5–3.7`).
///
/// Coordinates pure-Dart core rules ([RunEngine], [RewardService],
/// [evaluateInterstitial]), Flame gameplay canvases ([KuboSnapGame]), and
/// all service ports ([ServiceRegistry]) while enforcing neutral age screening,
/// privacy-first consent, zero-ad gameplay/league rules, and deterministic state
/// transitions.
class AppController extends ChangeNotifier {
  final ServiceRegistry services;
  final int sessionIndex;

  SaveData _save = SaveData.initial();
  final RunEngine runEngine = RunEngine();
  late final KuboSnapGame game;

  final RunEngine ftueRunEngine = RunEngine();
  late final KuboSnapGame ftuePracticeGame;

  AppRoute _activeRoute = AppRoute.splash;
  bool _isPaused = false;
  bool _isLoading = true;
  bool _isBooted = false;
  bool _bootInProgress = false;
  String? _errorMessage;
  bool _isOffline;
  bool _ftuePracticeCleared = false;
  bool _systemDisableAnimations = false;

  LeaderboardPage? _cachedLeaguePage;
  LeaderboardPage? _cachedDailyPage;
  LeaderboardPage? _cachedFriendsPage;
  bool _isLeaderboardLoading = false;
  String? _leaderboardError;

  SeasonState? _seasonState;
  List<IapProductInfo> _shopProducts = const [];
  bool _isShopLoading = false;
  String? _shopError;

  final Set<String> _pendingSkus = <String>{};
  final Set<String> _handledPurchaseTokens = <String>{};
  final Set<String> _blockedUids = <String>{};
  StreamSubscription<IapPurchaseResult>? _iapResultsSubscription;

  int _runCoinsJustEarned = 0;
  int _runXpJustEarned = 0;
  int _runLevelsGained = 0;
  List<String> _newlyUnlockedAchievements = const [];
  bool _doubleCoinsClaimedThisRun = false;
  bool _isNewBestThisRun = false;
  int? _newlyAchievedBestScore;
  bool _newBestCelebratedMidRun = false;

  int _interstitialsThisSession = 0;
  int _runSequence = 0;
  int _runStartBestScore = 0;
  int _runStartEpochMs = 0;
  String _currentRunId = '';
  String _finalizedRunId = '';
  bool _servicesInitializedAfterConsent = false;
  bool _consentOpenedFromSettings = false;
  bool _forceLeaderboardAuditFailure;
  @visibleForTesting
  final bool? isWebDemoOverride;
  bool _disposed = false;

  AppController({
    required this.services,
    this.sessionIndex = 0,
    bool isOnline = true,
    this._forceLeaderboardAuditFailure = false,
    this.isWebDemoOverride,
  }) : _isOffline = !isOnline {
    game = KuboSnapGame(
      runEngine: runEngine,
      audio: services.audio,
      haptics: services.haptics,
      onStateChanged: _handleGameStateChanged,
      onPlacementOutcome: _handleGamePlacementOutcome,
    );
    ftuePracticeGame = KuboSnapGame(
      runEngine: ftueRunEngine,
      audio: services.audio,
      haptics: services.haptics,
      onStateChanged: _safeNotifyListeners,
      onPlacementOutcome: _handleFtuePlacementOutcome,
    );
    _iapResultsSubscription = services.iap.purchaseResultsStream.listen(
      (result) => unawaited(_handleIapPurchaseResult(result)),
    );
  }

  // ---- Public state getters ----

  SaveData get save => _save;
  AppRoute get activeRoute => _activeRoute;
  bool get isPaused => _isPaused;
  bool get isLoading => _isLoading;
  bool get isBooted => _isBooted;
  bool get isConsentOpenedFromSettings => _consentOpenedFromSettings;
  bool get isWebDemoMode => isWebDemoOverride ?? kIsWeb;
  String? get errorMessage => _errorMessage;
  bool get isOffline => _isOffline;
  bool get ftuePracticeCleared => _ftuePracticeCleared;
  bool get isChildAccount => _save.flags.isChildAccount;

  /// Effective reduced motion honoring both in-app toggle and OS accessibility setting (`M2`).
  bool get effectiveReducedMotion =>
      _save.settings.reducedMotion || _systemDisableAnimations;

  /// Remote Config kill switch for online leaderboards (`RT-10`).
  bool get isLeaderboardEnabled =>
      services.remoteConfig.getBool(RemoteConfigKeys.leaderboardEnabled, true);

  /// Zero-based session index derived from persisted `sessionCount` (`RT-10`).
  int get effectiveSessionIndex {
    final fromSave = _save.player.sessionCount > 0
        ? _save.player.sessionCount - 1
        : 0;
    return math.max(sessionIndex, fromSave);
  }

  /// Anonymous support identifier shown in Settings → About (`RT-09`).
  String get supportId {
    try {
      if (Firebase.apps.isNotEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null && uid.isNotEmpty) return uid;
      }
    } catch (_) {
      // Fallback for offline/test environments without Firebase Auth.
    }
    return 'local-${_save.leaderboard.displayName}';
  }

  LeaderboardPage? get cachedLeaguePage => _cachedLeaguePage;
  LeaderboardPage? get cachedDailyPage => _cachedDailyPage;
  LeaderboardPage? get cachedFriendsPage => _cachedFriendsPage;
  bool get isLeaderboardLoading => _isLeaderboardLoading;
  String? get leaderboardError => _leaderboardError;

  SeasonState? get seasonState => _seasonState;
  List<IapProductInfo> get shopProducts =>
      List<IapProductInfo>.unmodifiable(_shopProducts);
  bool get isShopLoading => _isShopLoading;
  String? get shopError => _shopError;

  Set<String> get pendingSkus => Set<String>.unmodifiable(_pendingSkus);
  Set<String> get blockedUids => Set<String>.unmodifiable(_blockedUids);

  int get runCoinsJustEarned => _runCoinsJustEarned;
  int get runXpJustEarned => _runXpJustEarned;
  int get runLevelsGained => _runLevelsGained;
  List<String> get newlyUnlockedAchievements =>
      List<String>.unmodifiable(_newlyUnlockedAchievements);
  bool get doubleCoinsClaimedThisRun => _doubleCoinsClaimedThisRun;
  bool get isNewBestThisRun => _isNewBestThisRun;
  int? get newlyAchievedBestScore => _newlyAchievedBestScore;
  int get interstitialsThisSession => _interstitialsThisSession;
  bool get forceLeaderboardAuditFailure => _forceLeaderboardAuditFailure;

  String get dailyDateUtc7 =>
      DailySeed.utcPlus7DateString(services.clock.utcNow);

  String get localDate {
    final local = services.clock.localNow;
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  KuboThemeId get activeThemeId =>
      KuboThemeId.fromWireName(_save.settings.activeTheme);

  ColorblindMode get activeColorblindMode =>
      ColorblindMode.fromWireName(_save.settings.colorblind);

  KuboThemePalette get palette => KuboThemePalette.resolve(
    themeId: activeThemeId,
    colorblindMode: activeColorblindMode,
  );

  Locale get locale => Locale(_save.settings.language);

  /// Updates OS `MediaQuery.disableAnimationsOf(context)` without triggering build loops (`M2`).
  void syncSystemDisableAnimations(bool disabled) {
    if (_systemDisableAnimations == disabled) return;
    _systemDisableAnimations = disabled;
    final effective = effectiveReducedMotion;
    game.updateSettings(reducedMotion: effective, notify: false);
    ftuePracticeGame.updateSettings(reducedMotion: effective, notify: false);
  }

  /// Whether a non-intrusive menu banner may be shown on the current screen.
  ///
  /// Strictly disallowed during gameplay, FTUE, ageGate, consent, splash, daily,
  /// and league screens, or whenever `removeAds` is owned.
  bool get canShowMenuBanner {
    if (_save.entitlements.removeAds) return false;
    if (!_save.flags.ageVerified) return false;
    if (!_save.flags.consentGranted) return false;
    if (!services.consent.isAdSdkAllowed) return false;
    if (!services.remoteConfig.getBool(
      RemoteConfigKeys.bannerMenuEnabled,
      true,
    )) {
      return false;
    }
    return _activeRoute == AppRoute.home ||
        _activeRoute == AppRoute.shop ||
        _activeRoute == AppRoute.settings;
  }

  /// Whether optional rewarded ad buttons should be offered.
  bool get shouldShowRewardedAdButtons {
    if (_save.entitlements.removeAds && _save.settings.disableRewardedAds) {
      return false;
    }
    return true;
  }

  bool get hasCompletedDailyToday =>
      _save.daily.lastChallengeDate == dailyDateUtc7;

  bool get canClaimDailyLoginToday {
    final last = _save.daily.lastClaimDate;
    return last.isEmpty || localDate.compareTo(last) > 0;
  }

  int get rewardedDailyCap => services.remoteConfig.getInt(
    RemoteConfigKeys.rewardedDailyCap,
    Tuning.rewardedDailyCap,
  );

  int get rewardedUsedToday =>
      _rolloverEconomyIfNeeded(_save).economy.rewardedToday;

  bool get isRewardedDailyCapReached => rewardedUsedToday >= rewardedDailyCap;

  int get dailyGiftsRemainingToday {
    final rolled = _rolloverEconomyIfNeeded(_save);
    return (Tuning.dailyGiftCap - rolled.economy.dailyGiftsToday).clamp(
      0,
      Tuning.dailyGiftCap,
    );
  }

  int get rescueCoinCost => services.remoteConfig.getInt(
    RemoteConfigKeys.rescueCoinCost,
    Tuning.rescueCoinCost,
  );

  List<DailyMission> get todayMissions =>
      RewardService.generateDailyMissions(localDate);

  Duration timeUntilDailyResetUtc7() {
    final wibNow = services.clock.utcNow.add(DailySeed.utcPlus7Offset);
    final nextMidnightWib = DateTime.utc(
      wibNow.year,
      wibNow.month,
      wibNow.day + 1,
    );
    final diff = nextMidnightWib.difference(wibNow);
    return diff.isNegative ? Duration.zero : diff;
  }

  Duration timeUntilSeasonEnd() {
    final endsAt =
        _seasonState?.endsAtUtc ??
        DailySeed.nextSeasonResetUtc(services.clock.utcNow);
    final diff = endsAt.difference(services.clock.utcNow);
    return diff.isNegative ? Duration.zero : diff;
  }

  void setOnline(bool online) {
    _isOffline = !online;
    final lb = services.leaderboard;
    if (lb is FakeLeaderboardService) {
      lb.setOnline(online);
    } else if (lb is FirebaseLeaderboardService) {
      lb.setOnline(online);
    }
    if (online && !isChildAccount && isLeaderboardEnabled) {
      unawaited(_flushOfflineQueueAndPersist());
      unawaited(claimPendingSeasonRewards());
    }
    _safeNotifyListeners();
  }

  void setForceLeaderboardAuditFailure(bool value) {
    _forceLeaderboardAuditFailure = value;
    _safeNotifyListeners();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      _safeNotifyListeners();
    }
  }

  // ---- Privacy-first Boot, Neutral Age Gate & Consent ----

  /// Loads persisted save data, increments session count (`RT-10`), restores
  /// blocked UIDs & offline queue (`RT-12`), propagates minor/consent flags
  /// (`RT-03`, `RT-05`), and gates Ad SDK init behind age & consent screens.
  Future<void> boot({
    Duration splashDelay = const Duration(milliseconds: 400),
  }) async {
    if (_bootInProgress || _isBooted) return;
    _bootInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      _save = await services.save.load();

      // RT-10: Persist incremented sessionCount across launches.
      _save = _save.copyWith(
        player: _save.player.copyWith(
          sessionCount: _save.player.sessionCount + 1,
        ),
      );
      await _persistSave();

      // RT-12: Restore persisted blocked UIDs and offline submission queue.
      _blockedUids
        ..clear()
        ..addAll(_save.flags.blockedUids);
      services.leaderboard.restoreQueue(_save.flags.offlineQueue);

      // RT-03 & RT-05: Propagate persisted child & personalized-ad flags on boot.
      final isChild = _save.flags.isChildAccount;
      final allowPersonalized = !isChild && _save.flags.personalizedAdsAllowed;
      await services.consent.setChildAccount(isChild);
      await services.consent.setPersonalizedAdsAllowed(allowPersonalized);
      await services.ads.setChildAccount(isChild);
      await services.ads.setPersonalizedAdsAllowed(allowPersonalized);
      services.analytics.setChildAccount(isChild);

      _syncSubsystemSettings();
      _syncWebFakeIapLocale(_save.settings.language);

      services.analytics.logEvent('app_open', {
        'daily_date': dailyDateUtc7,
        'local_date': localDate,
      });
      services.analytics.logEvent('session_start', {
        'session_index': effectiveSessionIndex,
        'total_runs': _save.player.totalRuns,
      });

      if (splashDelay > Duration.zero) {
        await Future<void>.delayed(splashDelay);
      }
      if (_disposed) return;

      // RT-03: Neutral age-screening gate before Consent and Ad SDK init.
      if (!_save.flags.ageVerified) {
        _isBooted = true;
        _isLoading = false;
        _setRoute(AppRoute.ageGate);
        return;
      }

      // Privacy-first gate: NEVER initialize Ad SDK before consent is granted.
      if (!_save.flags.consentGranted) {
        _isBooted = true;
        _isLoading = false;
        _setRoute(AppRoute.consent);
        return;
      }

      await _initializeConsentedServices();
      if (_disposed) return;

      _isBooted = true;
      _isLoading = false;
      if (!_save.flags.ftueComplete) {
        startFtuePractice();
        _setRoute(AppRoute.ftue);
      } else {
        _setRoute(AppRoute.home);
        if (!isChildAccount && isLeaderboardEnabled) {
          unawaited(loadLeaderboard(LeaderboardTab.league));
        }
      }
    } catch (error) {
      _errorMessage = error.toString();
      _isLoading = false;
      _isBooted = true;
      // Never bypass AgeGate or Consent even if boot/storage encounters an error.
      if (!_save.flags.ageVerified) {
        _setRoute(AppRoute.ageGate);
      } else if (!_save.flags.consentGranted) {
        _setRoute(AppRoute.consent);
      } else if (!_save.flags.ftueComplete) {
        startFtuePractice();
        _setRoute(AppRoute.ftue);
      } else {
        _setRoute(AppRoute.home);
      }
    } finally {
      _bootInProgress = false;
    }
  }

  /// Completes neutral birth-year screening (`RT-03`) using a conservative
  /// birth-year-only boundary (`currentYear - birthYear <= 13`) so 12-year-olds
  /// born later in the calendar year are never admitted as 13+, persists flags,
  /// propagates child protections to Consent, Ads, and Analytics, and advances
  /// to [ConsentScreen].
  Future<void> completeAgeGate({required int birthYear}) async {
    final currentYear = services.clock.localNow.year;
    final age = currentYear - birthYear;
    final isUnder13 = age <= 13;

    _save = _save.copyWith(
      flags: _save.flags.copyWith(
        ageVerified: true,
        isChildAccount: isUnder13,
        personalizedAdsAllowed: isUnder13
            ? false
            : _save.flags.personalizedAdsAllowed,
      ),
    );
    await _persistSave();

    await services.consent.setChildAccount(isUnder13);
    await services.ads.setChildAccount(isUnder13);
    services.analytics.setChildAccount(isUnder13);
    if (isUnder13) {
      await services.consent.setPersonalizedAdsAllowed(false);
      await services.ads.setPersonalizedAdsAllowed(false);
      services.analytics.setConsentGranted(false);
    }

    if (_disposed) return;
    if (!_save.flags.consentGranted) {
      _setRoute(AppRoute.consent);
      return;
    }

    await _initializeConsentedServices(
      forceNonPersonalized: isUnder13
          ? true
          : !_save.flags.personalizedAdsAllowed,
    );
    if (_disposed) return;
    if (!_save.flags.ftueComplete) {
      startFtuePractice();
      _setRoute(AppRoute.ftue);
    } else {
      _setRoute(AppRoute.home);
    }
  }

  /// Grants personalized or non-personalized consent (`RT-05`), persists
  /// `personalizedAdsAllowed`, then initializes the Ad SDK and dependent
  /// services before routing to Settings (if reopened from Settings), FTUE,
  /// or Home.
  Future<void> grantConsent({required bool personalized}) async {
    final isChild = _save.flags.isChildAccount;
    final effectivePersonalized = personalized && !isChild;
    final desiredStatus = effectivePersonalized
        ? ConsentStatus.personalizedGranted
        : ConsentStatus.nonPersonalizedOnly;

    final consentPort = services.consent;
    await consentPort.setChildAccount(isChild);
    await consentPort.setPersonalizedAdsAllowed(effectivePersonalized);
    if (consentPort is FakeConsentService) {
      consentPort.setStatus(desiredStatus);
    }

    await services.ads.setChildAccount(isChild);
    await services.ads.setPersonalizedAdsAllowed(effectivePersonalized);
    services.analytics.setChildAccount(isChild);
    services.analytics.setConsentGranted(!isChild);

    _save = _save.copyWith(
      flags: _save.flags.copyWith(
        consentGranted: true,
        personalizedAdsAllowed: effectivePersonalized,
      ),
    );
    await _persistSave();

    if (!isChild) {
      services.analytics.logEvent('consent_granted', {
        'personalized': effectivePersonalized,
      });
    }

    await _initializeConsentedServices(
      forceNonPersonalized: !effectivePersonalized,
    );
    if (_disposed) return;

    final returnToSettings = _consentOpenedFromSettings;
    _consentOpenedFromSettings = false;

    if (returnToSettings) {
      _setRoute(AppRoute.settings);
    } else if (!_save.flags.ftueComplete) {
      startFtuePractice();
      _setRoute(AppRoute.ftue);
    } else {
      _setRoute(AppRoute.home);
      if (!isChildAccount && isLeaderboardEnabled) {
        unawaited(loadLeaderboard(LeaderboardTab.league));
      }
    }
  }

  Future<void> _initializeConsentedServices({
    bool? forceNonPersonalized,
  }) async {
    if (_servicesInitializedAfterConsent && forceNonPersonalized == null) {
      return;
    }

    final isChild = _save.flags.isChildAccount;
    final allowPersonalized =
        !isChild &&
        (forceNonPersonalized == true
            ? false
            : _save.flags.personalizedAdsAllowed);

    final consentPort = services.consent;
    await consentPort.setChildAccount(isChild);
    await consentPort.setPersonalizedAdsAllowed(allowPersonalized);

    if (consentPort.status == ConsentStatus.unknown) {
      if (consentPort is FakeConsentService) {
        consentPort.setStatus(
          allowPersonalized
              ? ConsentStatus.personalizedGranted
              : ConsentStatus.nonPersonalizedOnly,
        );
      } else {
        await consentPort.requestConsentIfRequired();
      }
    }

    final nonPersonalized =
        isChild || !allowPersonalized || consentPort.useNonPersonalizedAds;

    services.analytics.setChildAccount(isChild);
    services.analytics.setConsentGranted(
      consentPort.isAdSdkAllowed && !isChild,
    );
    await services.remoteConfig.fetchAndActivate();
    await services.ads.setChildAccount(isChild);
    await services.ads.setPersonalizedAdsAllowed(!nonPersonalized);
    await services.ads.initialize(
      consentGranted: consentPort.isAdSdkAllowed,
      nonPersonalizedOnly: nonPersonalized,
    );
    await services.iap.initialize();
    await services.audio.initialize();
    _syncSubsystemSettings();

    _servicesInitializedAfterConsent = true;
    unawaited(loadShopProducts());
    if (!isChild && isLeaderboardEnabled) {
      unawaited(_refreshSeason());
      if (!_isOffline) {
        unawaited(_flushOfflineQueueAndPersist());
        unawaited(claimPendingSeasonRewards());
      }
    }
  }

  // ---- Navigation ----

  void navigateTo(AppRoute route) {
    if (route != AppRoute.consent) {
      _consentOpenedFromSettings = false;
    }
    if (route == AppRoute.ftue) {
      startFtuePractice();
    }
    if (route == AppRoute.league) {
      if (!isChildAccount && isLeaderboardEnabled) {
        unawaited(loadLeaderboard(LeaderboardTab.league));
        if (!_isOffline) {
          unawaited(claimPendingSeasonRewards());
        }
      }
    } else if (route == AppRoute.daily) {
      if (!isChildAccount && isLeaderboardEnabled) {
        unawaited(loadLeaderboard(LeaderboardTab.daily));
      }
    } else if (route == AppRoute.shop) {
      if (_shopProducts.isEmpty) {
        unawaited(loadShopProducts());
      }
    } else if (route == AppRoute.home &&
        _cachedLeaguePage == null &&
        !isChildAccount &&
        isLeaderboardEnabled) {
      unawaited(loadLeaderboard(LeaderboardTab.league));
    }
    _setRoute(route);
  }

  void closeConsentToSettings() {
    _consentOpenedFromSettings = false;
    _setRoute(AppRoute.settings);
  }

  void _setRoute(AppRoute route) {
    _activeRoute = route;
    if (route != AppRoute.game) {
      _isPaused = false;
      if (game.paused) {
        game.resumeEngine();
      }
    }
    _syncMenuBanner();
    _safeNotifyListeners();
  }

  void _syncMenuBanner() {
    unawaited(services.ads.setMenuBannerVisible(canShowMenuBanner));
  }

  // ---- FTUE (<30s, 0 ads, 0 purchase popups) ----

  /// Creates the deterministic FTUE practice board where row 0 has cells
  /// `(0,0)..(4,0)` filled and tray slot 0 holds `I3` (`1x3` horizontal) so
  /// placing `I3` at `(5,0)` immediately clears row 0.
  void startFtuePractice() {
    final board = BoardModel();
    final i1Variant = PieceCatalog.byId('I1').variants.first;
    for (var x = 0; x < 5; x++) {
      board.place(i1Variant, x, 0, (x % Tuning.colorCount) + 1);
    }

    final tray = <TraySlot>[
      TraySlot(piece: PieceCatalog.byId('I3'), variantIndex: 0, colorId: 1),
      TraySlot(piece: PieceCatalog.byId('I1'), variantIndex: 0, colorId: 2),
      TraySlot(piece: PieceCatalog.byId('O2'), variantIndex: 0, colorId: 3),
    ];

    ftueRunEngine.startRun(
      seed: DeterministicRng.defaultSeed,
      mode: GameMode.ftue,
      initialBoard: board,
      customInitialTray: tray,
    );
    ftuePracticeGame.resetVisualEffects();
    _ftuePracticeCleared = false;
    _safeNotifyListeners();
  }

  Future<void> completeFtue() async {
    if (!_save.flags.ftueComplete) {
      _save = _save.copyWith(flags: _save.flags.copyWith(ftueComplete: true));
      await _persistSave();
      services.analytics.logEvent('ftue_complete');
    }
    _setRoute(AppRoute.home);
    if (!isChildAccount && isLeaderboardEnabled) {
      unawaited(loadLeaderboard(LeaderboardTab.league));
    }
  }

  // ---- Core Gameplay & Run Lifecycle ----

  void startClassicRun() {
    final nowMs = services.clock.utcNow.millisecondsSinceEpoch;
    _runSequence++;
    final lo = (nowMs ^ (_runSequence * 0x9E3779B9)) & 0xFFFFFFFF;
    final hi = ((nowMs ~/ 1000) ^ (_runSequence * 0x85EBCA6B)) & 0xFFFFFFFF;
    final seed = BitMask64(lo == 0 ? 1 : lo, hi == 0 ? 1 : hi);

    _beginRun(seed: seed, mode: GameMode.classic);
  }

  void startDailyRun({required bool scored}) {
    final date = dailyDateUtc7;
    final salt = services.remoteConfig.getString(
      RemoteConfigKeys.dailySeedSalt,
      Tuning.dailySalt,
    );
    final normalizedSalt = salt.endsWith(':') ? salt : '$salt:';
    final seed = DailySeed.computeDailySeed(date, salt: normalizedSalt);
    final effectiveMode = (scored && !hasCompletedDailyToday)
        ? GameMode.dailyScored
        : GameMode.dailyPractice;
    _beginRun(seed: seed, mode: effectiveMode);
  }

  void _beginRun({required BitMask64 seed, required GameMode mode}) {
    _runStartEpochMs = services.clock.utcNow.millisecondsSinceEpoch;
    _currentRunId = 'run_${_runStartEpochMs}_$_runSequence';
    _finalizedRunId = '';
    _runStartBestScore = _save.player.bestScore;
    _runCoinsJustEarned = 0;
    _runXpJustEarned = 0;
    _runLevelsGained = 0;
    _newlyUnlockedAchievements = const [];
    _doubleCoinsClaimedThisRun = false;
    _isNewBestThisRun = false;
    _newlyAchievedBestScore = null;
    _newBestCelebratedMidRun = false;
    _isPaused = false;

    runEngine.startRun(seed: seed, mode: mode);
    game.resetVisualEffects();
    if (game.paused) {
      game.resumeEngine();
    }
    _syncSubsystemSettings();

    services.analytics.logEvent('run_start', {
      'mode': mode.wireName,
      'daily_date': mode.isDaily ? dailyDateUtc7 : null,
    });

    // Preload ads quietly off the hot path when allowed.
    if (_save.flags.consentGranted && services.consent.isAdSdkAllowed) {
      if (!_save.entitlements.removeAds && mode == GameMode.classic) {
        unawaited(services.ads.preloadInterstitial());
      }
      if (shouldShowRewardedAdButtons) {
        unawaited(services.ads.preloadRewarded());
      }
    }

    _setRoute(AppRoute.game);
  }

  void pauseGame() {
    if (_activeRoute != AppRoute.game) return;
    if (runEngine.phase == RunPhase.rescueOffer ||
        runEngine.phase == RunPhase.result) {
      return;
    }
    game.cancelActiveDrag();
    game.pauseEngine();
    unawaited(services.audio.pauseMusic());
    _isPaused = true;
    _safeNotifyListeners();
  }

  void resumeGame() {
    if (!_isPaused) return;
    _isPaused = false;
    game.resumeEngine();
    unawaited(services.audio.resumeMusic());
    _safeNotifyListeners();
  }

  void restartGame() {
    if (runEngine.mode == GameMode.dailyScored) {
      return;
    }
    game.cancelActiveDrag();
    _isPaused = false;
    if (game.paused) {
      game.resumeEngine();
    }
    unawaited(services.audio.resumeMusic());
    if (runEngine.mode == GameMode.classic) {
      startClassicRun();
    } else {
      startDailyRun(scored: false);
    }
  }

  Future<void> quitGame() async {
    game.cancelActiveDrag();
    _isPaused = false;
    if (game.paused) {
      game.resumeEngine();
    }
    unawaited(services.audio.resumeMusic());
    if (runEngine.phase != RunPhase.result &&
        runEngine.phase != RunPhase.idle) {
      final hasPlacements = runEngine.placementsCount > 0;
      runEngine.quitRun();
      if (hasPlacements) {
        await onGameOverOrResult();
      }
    }
    _setRoute(AppRoute.home);
  }

  /// Declines the Rescue offer and transitions to the Result screen.
  Future<void> declineRescue() async {
    if (runEngine.phase != RunPhase.rescueOffer &&
        runEngine.phase != RunPhase.gameOver) {
      return;
    }
    services.analytics.logEvent('rescue_decline', {
      'mode': runEngine.mode.wireName,
      'score': runEngine.score,
    });
    runEngine.declineRescue();
    await onGameOverOrResult();
    _safeNotifyListeners();
  }

  /// Attempts Rescue via optional Rewarded Ad (`~30s`).
  Future<bool> rescueWithAd() async {
    if (runEngine.phase != RunPhase.rescueOffer || !runEngine.canOfferRescue) {
      return false;
    }
    _save = _rolloverEconomyIfNeeded(_save);
    if (_save.economy.rewardedToday >= rewardedDailyCap) {
      _safeNotifyListeners();
      return false;
    }
    final outcome = await services.ads.showRewarded(placement: 'rescue');
    if (outcome != AdRewardOutcome.earned || _disposed) {
      return false;
    }
    if (runEngine.phase != RunPhase.rescueOffer || !runEngine.canOfferRescue) {
      return false;
    }
    final res = runEngine.applyRescue();
    if (!res.accepted) return false;

    final nowMs = services.clock.utcNow.millisecondsSinceEpoch;
    final rolled = _rolloverEconomyIfNeeded(_save);
    _save = rolled.copyWith(
      economy: rolled.economy.copyWith(
        rewardedToday: rolled.economy.rewardedToday + 1,
        lastRewardedEpochMs: nowMs,
      ),
    );
    await _persistSave();

    if (game.paused) {
      game.resumeEngine();
    }
    game.triggerRescueEffect(res.clearedRows);
    services.analytics.logEvent('rescue_accept', {
      'method': 'ad',
      'mode': runEngine.mode.wireName,
      'score': runEngine.score,
    });
    _safeNotifyListeners();
    return true;
  }

  /// Attempts Rescue by spending [rescueCoinCost] coins (default `Tuning.rescueCoinCost`).
  Future<bool> rescueWithCoins() async {
    if (runEngine.phase != RunPhase.rescueOffer || !runEngine.canOfferRescue) {
      return false;
    }
    final spend = RewardService.spendRescueCoins(
      _save,
      runId: _currentRunId,
      cost: rescueCoinCost,
    );
    if (!spend.applied) {
      return false;
    }
    final res = runEngine.applyRescue();
    if (!res.accepted) return false;

    _save = spend.save;
    await _persistSave();

    if (game.paused) {
      game.resumeEngine();
    }
    game.triggerRescueEffect(res.clearedRows);
    services.analytics.logEvent('rescue_accept', {
      'method': 'coins',
      'mode': runEngine.mode.wireName,
      'score': runEngine.score,
    });
    _safeNotifyListeners();
    return true;
  }

  /// Finalizes run rewards, best score, achievements, daily streak, and
  /// leaderboard submission once the run reaches [RunPhase.result].
  Future<void> onGameOverOrResult() async {
    if (_currentRunId.isEmpty || _finalizedRunId == _currentRunId) {
      return;
    }
    _finalizedRunId = _currentRunId;

    final score = runEngine.score;
    final lines = runEngine.linesCleared;
    final mode = runEngine.mode;

    if (score > _save.player.bestScore && score > 0) {
      _isNewBestThisRun = true;
      _newlyAchievedBestScore = score;
      if (!_newBestCelebratedMidRun) {
        _newBestCelebratedMidRun = true;
        game.triggerNewBestCelebration();
      }
    }

    final reward = RewardService.grantRunCoins(
      _save,
      runId: _currentRunId,
      score: score,
      lines: lines,
      maxCombo: runEngine.maxCombo,
      maxStreak: runEngine.maxStreak,
      hadPerfectClear: runEngine.perfectClears > 0,
      rescuesUsed: runEngine.rescuesUsed,
      localDate: localDate,
      countAsScoredRun: mode != GameMode.dailyPractice && mode != GameMode.ftue,
    );

    _save = reward.save;
    _runCoinsJustEarned =
        (mode != GameMode.dailyPractice && mode != GameMode.ftue)
        ? RewardService.computeRunCoins(score)
        : 0;
    _runXpJustEarned = reward.xpDelta;
    _runLevelsGained = reward.levelsGained;
    final unlocked = List<String>.from(reward.newlyUnlockedAchievements);

    if (mode == GameMode.dailyScored) {
      final dailyRes = RewardService.completeDailyChallenge(
        _save,
        challengeDateUtc7: dailyDateUtc7,
        score: score,
        seedHex: runEngine.seed.toHex(),
      );
      _save = dailyRes.save;
      unlocked.addAll(dailyRes.newlyUnlockedAchievements);
    }
    _newlyUnlockedAchievements = List<String>.unmodifiable(unlocked);

    await _persistSave();

    final durationMs =
        (services.clock.utcNow.millisecondsSinceEpoch - _runStartEpochMs).clamp(
          0,
          86400000,
        );

    services.analytics.logEvent('run_end', {
      'mode': mode.wireName,
      'score': score,
      'lines': lines,
      'max_combo': runEngine.maxCombo,
      'max_streak': runEngine.maxStreak,
      'rescues': runEngine.rescuesUsed,
      'duration_ms': durationMs,
    });

    if ((mode == GameMode.classic || mode == GameMode.dailyScored) &&
        runEngine.placementsCount > 0 &&
        !isChildAccount &&
        isLeaderboardEnabled) {
      unawaited(_submitCurrentRun(durationMs));
    }

    _safeNotifyListeners();
  }

  Future<void> _submitCurrentRun(int durationMs) async {
    if (isChildAccount || !isLeaderboardEnabled) return;

    final submission = RunSubmission(
      replay: runEngine.toReplayLog(),
      durationMs: durationMs,
      dailyDateUtc7: runEngine.mode == GameMode.dailyScored
          ? dailyDateUtc7
          : null,
      displayName: _save.leaderboard.displayName,
    );
    final result = await services.leaderboard.submitRun(submission);
    if (_disposed) return;

    // RT-12: Always sync offline queue snapshot to persistent save after submitRun.
    final exportedQueue = services.leaderboard.exportQueue();
    var updated = _save.copyWith(
      flags: _save.flags.copyWith(offlineQueue: exportedQueue),
    );

    if (result.accepted) {
      updated = updated.copyWith(
        leaderboard: updated.leaderboard.copyWith(
          lastRank: result.rank ?? updated.leaderboard.lastRank,
          lastSeasonId: result.seasonId ?? updated.leaderboard.lastSeasonId,
          tier: result.tier?.wireName ?? updated.leaderboard.tier,
        ),
      );
    }
    _save = updated;
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<int> _flushOfflineQueueAndPersist() async {
    if (isChildAccount || !isLeaderboardEnabled || _isOffline) return 0;
    final flushed = await services.leaderboard.flushOfflineQueue();
    if (_disposed) return flushed;
    final exportedQueue = services.leaderboard.exportQueue();
    _save = _save.copyWith(
      flags: _save.flags.copyWith(offlineQueue: exportedQueue),
    );
    await _persistSave();
    return flushed;
  }

  /// Evaluates the strict 11-rule interstitial policy strictly when leaving
  /// a finished Classic run from [ResultScreen].
  Future<bool> maybeShowPostRunInterstitial() async {
    if (runEngine.phase != RunPhase.result) return false;
    final now = services.clock.utcNow;
    final rolled = _rolloverEconomyIfNeeded(_save);
    if (!identical(rolled, _save)) {
      _save = rolled;
    }

    final ctx = InterstitialContext(
      consentGranted:
          _save.flags.consentGranted && services.consent.isAdSdkAllowed,
      removeAdsEntitled: _save.entitlements.removeAds,
      interstitialEnabled: services.remoteConfig.getBool(
        RemoteConfigKeys.interstitialEnabled,
        true,
      ),
      sessionIndex: effectiveSessionIndex,
      runsCompleted: _save.player.totalRuns,
      mode: runEngine.mode,
      now: now,
      lastInterstitialAt: _epochToUtc(_save.economy.lastInterstitialEpochMs),
      lastRewardedAt: _epochToUtc(_save.economy.lastRewardedEpochMs),
      lastPurchaseAt: _epochToUtc(_save.economy.lastPurchaseEpochMs),
      interstitialsThisSession: _interstitialsThisSession,
      interstitialsToday: _save.economy.interstitialsToday,
      interstitialLoaded: services.ads.isInterstitialReady,
      ftueAdFreeRuns: services.remoteConfig.getInt(
        RemoteConfigKeys.ftueAdFreeRuns,
        Tuning.ftueAdFreeRuns,
      ),
      cooldownSeconds: services.remoteConfig.getInt(
        RemoteConfigKeys.interstitialCooldownSec,
        Tuning.interstitialCooldownSeconds,
      ),
      sessionCap: services.remoteConfig.getInt(
        RemoteConfigKeys.interstitialSessionCap,
        Tuning.interstitialSessionCap,
      ),
      dailyCap: services.remoteConfig.getInt(
        RemoteConfigKeys.interstitialDailyCap,
        Tuning.interstitialDailyCap,
      ),
    );

    final decision = evaluateInterstitial(ctx);
    if (!decision.allowed) return false;

    final shown = await services.ads.showInterstitial();
    if (!shown) return false;

    _interstitialsThisSession++;
    _save = _save.copyWith(
      economy: _save.economy.copyWith(
        interstitialsToday: _save.economy.interstitialsToday + 1,
        lastInterstitialEpochMs: now.millisecondsSinceEpoch,
      ),
    );
    await _persistSave();
    services.analytics.logEvent('interstitial_shown', {
      'session_count': _interstitialsThisSession,
      'daily_count': _save.economy.interstitialsToday,
    });
    unawaited(services.ads.preloadInterstitial());
    _safeNotifyListeners();
    return true;
  }

  Future<void> leaveResultToPlayAgain() async {
    await maybeShowPostRunInterstitial();
    if (_disposed) return;
    if (runEngine.mode == GameMode.classic) {
      startClassicRun();
    } else {
      startDailyRun(scored: false);
    }
  }

  Future<void> leaveResultToHome() async {
    await maybeShowPostRunInterstitial();
    if (_disposed) return;
    _setRoute(AppRoute.home);
  }

  /// Optional rewarded ad to double run coins (`+runCoinsJustEarned`, max `+50`).
  Future<bool> claimDoubleCoins() async {
    if (_doubleCoinsClaimedThisRun || _runCoinsJustEarned <= 0) return false;
    _save = _rolloverEconomyIfNeeded(_save);
    if (_save.economy.rewardedToday >= rewardedDailyCap) {
      _safeNotifyListeners();
      return false;
    }
    final outcome = await services.ads.showRewarded(placement: 'double_coins');
    if (outcome != AdRewardOutcome.earned ||
        _disposed ||
        _doubleCoinsClaimedThisRun) {
      return false;
    }

    _save = _rolloverEconomyIfNeeded(_save);
    final res = RewardService.grantDoubleRunCoins(
      _save,
      runId: _currentRunId,
      baseRunCoins: _runCoinsJustEarned,
      localDate: localDate,
      rewardedEpochMs: services.clock.utcNow.millisecondsSinceEpoch,
    );
    if (!res.applied) return false;

    _save = res.save;
    _doubleCoinsClaimedThisRun = true;
    await _persistSave();
    services.analytics.logEvent('double_coins_claimed', {
      'coins': res.coinsDelta,
    });
    _safeNotifyListeners();
    return true;
  }

  // ---- Meta Progression & Daily Rewards ----

  Future<EconomyResult> claimDailyLogin() async {
    final res = RewardService.grantDailyLogin(_save, localDate: localDate);
    if (res.applied) {
      _save = res.save;
      await _persistSave();
      services.analytics.logEvent('daily_login_claimed', {
        'day': _save.daily.loginDay,
        'coins': res.coinsDelta,
      });
      _safeNotifyListeners();
    }
    return res;
  }

  Future<EconomyResult> claimDailyGift() async {
    _save = _rolloverEconomyIfNeeded(_save);
    if (_save.economy.dailyGiftsToday >= Tuning.dailyGiftCap) {
      _safeNotifyListeners();
      return EconomyResult(
        save: _save,
        applied: false,
        reason: 'DAILY_GIFT_CAP',
      );
    }
    if (_save.economy.rewardedToday >= rewardedDailyCap) {
      _safeNotifyListeners();
      return EconomyResult(
        save: _save,
        applied: false,
        reason: 'REWARDED_DAILY_CAP',
      );
    }

    final outcome = await services.ads.showRewarded(placement: 'daily_gift');
    if (outcome != AdRewardOutcome.earned || _disposed) {
      return EconomyResult(
        save: _save,
        applied: false,
        reason: 'AD_UNAVAILABLE',
      );
    }

    _save = _rolloverEconomyIfNeeded(_save);
    final giftNum = _save.economy.dailyGiftsToday + 1;
    final res = RewardService.grantDailyGift(
      _save,
      giftId: 'gift_$giftNum',
      localDate: localDate,
      rewardedEpochMs: services.clock.utcNow.millisecondsSinceEpoch,
    );
    if (res.applied) {
      _save = res.save;
      await _persistSave();
      services.analytics.logEvent('daily_gift_claimed', {
        'coins': res.coinsDelta,
      });
      _safeNotifyListeners();
    }
    return res;
  }

  Future<EconomyResult> claimMission(String missionId) async {
    final res = RewardService.claimMission(
      _save,
      dateYyyyMmDd: localDate,
      missionId: missionId,
    );
    if (res.applied) {
      _save = res.save;
      await _persistSave();
      services.analytics.logEvent('mission_claimed', {
        'mission_id': missionId,
        'coins': res.coinsDelta,
      });
      _safeNotifyListeners();
    }
    return res;
  }

  // ---- Themes & Shop (IAP) ----

  Future<void> loadShopProducts() async {
    _isShopLoading = true;
    _shopError = null;
    _safeNotifyListeners();
    try {
      final queried = await services.iap.queryProducts(IapCatalog.allSkus);
      if (_disposed) return;
      _shopProducts = queried;
      if (queried.isEmpty) {
        _shopError = 'STORE_UNAVAILABLE';
      }
    } catch (error) {
      _shopError = error.toString();
    } finally {
      _isShopLoading = false;
      _safeNotifyListeners();
    }
  }

  IapProductInfo? productForSku(String sku) {
    for (final p in _shopProducts) {
      if (p.sku == sku) return p;
    }
    return null;
  }

  bool isSkuOwned(String sku) {
    if (sku == IapCatalog.removeAds || sku == IapCatalog.removeAdsBundle) {
      if (_save.entitlements.removeAds) return true;
    }
    if (sku == IapCatalog.themeSunset &&
        _save.entitlements.themes.contains('sunset')) {
      return true;
    }
    if (sku == IapCatalog.themeNeon &&
        _save.entitlements.themes.contains('neon')) {
      return true;
    }
    if (sku == IapCatalog.themeBundle &&
        _save.entitlements.themes.contains('sunset') &&
        _save.entitlements.themes.contains('neon')) {
      return true;
    }
    if (sku == IapCatalog.starterPack &&
        _save.economy.claimedIds.contains('iap_starter_pack')) {
      return true;
    }
    return services.iap.isEntitled(sku);
  }

  Future<EconomyResult> purchaseThemeWithCoins(String themeId) async {
    final res = RewardService.purchaseThemeWithCoins(_save, themeId: themeId);
    if (res.applied) {
      _save = res.save;
      await equipTheme(themeId);
      services.analytics.logEvent('theme_unlocked_coins', {'theme': themeId});
    }
    return res;
  }

  Future<void> equipTheme(String themeId) async {
    final normalized = themeId.trim().toLowerCase();
    if (!_save.entitlements.themes.contains(normalized)) return;
    _save = _save.copyWith(
      settings: _save.settings.copyWith(activeTheme: normalized),
    );
    _syncSubsystemSettings();
    await _persistSave();
    _safeNotifyListeners();
  }

  /// Executes a store purchase AFTER explicit UI confirmation dialog.
  Future<IapPurchaseResult> purchaseSku(String sku) async {
    final result = await services.iap.purchase(sku);
    if (_disposed) return result;
    await _handleIapPurchaseResult(result);
    return result;
  }

  Future<List<IapPurchaseResult>> restorePurchases() async {
    final restored = await services.iap.restorePurchases();
    if (_disposed) return restored;
    for (final item in restored) {
      await _handleIapPurchaseResult(item, isRestore: true);
    }
    return restored;
  }

  Future<void> _handleIapPurchaseResult(
    IapPurchaseResult result, {
    bool isRestore = false,
  }) async {
    if (_disposed) return;

    if (result.status == IapPurchaseStatus.pending) {
      _pendingSkus.add(result.sku);
      _safeNotifyListeners();
      return;
    }

    _pendingSkus.remove(result.sku);
    if (result.status == IapPurchaseStatus.purchased) {
      final token = result.purchaseToken;
      if (token != null && token.isNotEmpty) {
        final dedupKey = '${result.sku}:$token';
        if (!_handledPurchaseTokens.add(dedupKey)) {
          _safeNotifyListeners();
          return;
        }
      }
      await _applyPurchasedSku(
        result.sku,
        purchaseToken: token,
        isRestore: isRestore,
        alreadyClaimed: result.alreadyClaimed,
      );
    }
    _safeNotifyListeners();
  }

  Future<void> _applyPurchasedSku(
    String sku, {
    String? purchaseToken,
    bool isRestore = false,
    bool alreadyClaimed = false,
  }) async {
    final nowMs = services.clock.utcNow.millisecondsSinceEpoch;
    final token = purchaseToken ?? 'local_${sku}_$nowMs';
    final isRestoredOrAlreadyClaimed = isRestore || alreadyClaimed;

    final coinGrant = IapCatalog.coinGrantForSku(sku);
    if (coinGrant > 0 && !isRestoredOrAlreadyClaimed) {
      final grant = RewardService.grantIapCoins(
        _save,
        purchaseToken: token,
        coins: coinGrant,
        purchaseEpochMs: nowMs,
      );
      if (grant.applied) {
        _save = grant.save;
      }
    }

    var removeAds = _save.entitlements.removeAds;
    final themes = <String>{..._save.entitlements.themes};
    var claimedIds = _save.economy.claimedIds;

    switch (sku) {
      case IapCatalog.removeAds:
        removeAds = true;
      case IapCatalog.removeAdsBundle:
        removeAds = true;
        // RT-13: On initial purchase, if Sunset is already owned, grant Neon instead.
        if (!isRestoredOrAlreadyClaimed &&
            themes.contains('sunset') &&
            !themes.contains('neon')) {
          themes.add('neon');
        } else {
          themes.add('sunset');
        }
      case IapCatalog.themeSunset:
        themes.add('sunset');
      case IapCatalog.themeNeon:
        themes.add('neon');
      case IapCatalog.themeBundle:
        themes.addAll(['sunset', 'neon']);
      case IapCatalog.starterPack:
        themes.add('sunset');
        if (!claimedIds.contains('iap_starter_pack')) {
          claimedIds = List<String>.unmodifiable([
            ...claimedIds,
            'iap_starter_pack',
          ]);
        }
    }

    _save = _save.copyWith(
      entitlements: _save.entitlements.copyWith(
        removeAds: removeAds,
        themes: themes.toList(),
      ),
      economy: _save.economy.copyWith(
        lastPurchaseEpochMs: isRestoredOrAlreadyClaimed
            ? _save.economy.lastPurchaseEpochMs
            : nowMs,
        claimedIds: claimedIds,
      ),
    );

    final achRes = RewardService.unlockAchievements(_save);
    _save = achRes.save;

    await _persistSave();
    _syncMenuBanner();
    services.analytics.logEvent(
      isRestoredOrAlreadyClaimed ? 'iap_restored' : 'iap_purchased',
      {'sku': sku},
    );
  }

  // ---- Leaderboards & Social Safety ----

  Future<void> _refreshSeason() async {
    if (isChildAccount || !isLeaderboardEnabled) return;
    try {
      _seasonState = await services.leaderboard.getSeason();
      _safeNotifyListeners();
    } catch (_) {
      // Non-fatal; fallback season countdown uses DailySeed.
    }
  }

  /// Claims any pending Weekly League season coin, cosmetic badge/particle,
  /// and tier rewards from the server (`RT-08`) and persists them idempotently
  /// into local save state.
  Future<int> claimPendingSeasonRewards() async {
    if (_isOffline || isChildAccount || !isLeaderboardEnabled) return 0;
    try {
      final res = await services.leaderboard
          .claimPendingSeasonRewardsDetailed();
      if (_disposed || !res.hasRewards) return 0;

      final seasonKey = res.seasonIds.isNotEmpty
          ? res.seasonIds.join(',')
          : (_seasonState?.seasonId ?? dailyDateUtc7);
      final claimId = 'season_reward:$seasonKey:${res.claimedCoins}';

      var coinsToCredit = 0;
      var claimedIds = _save.economy.claimedIds;
      if (res.claimedCoins > 0 && !claimedIds.contains(claimId)) {
        coinsToCredit = res.claimedCoins;
        claimedIds = List<String>.unmodifiable([...claimedIds, claimId]);
      }

      final badges = <String>{..._save.entitlements.badges};
      if (res.seasonTop3Badge) {
        if (res.seasonIds.isNotEmpty) {
          for (final sid in res.seasonIds) {
            badges.add('season_top3:$sid');
          }
        } else {
          badges.add('season_top3:$seasonKey');
        }
        badges.add('season_top3');
      }

      final particles = <String>{..._save.entitlements.particles};
      if (res.seasonTop10Particles) {
        if (res.seasonIds.isNotEmpty) {
          for (final sid in res.seasonIds) {
            particles.add('season_top10_particles:$sid');
          }
        } else {
          particles.add('season_top10_particles:$seasonKey');
        }
        particles.add('season_top10_particles');
      }

      final nextTierWire = res.newTier?.wireName ?? _save.leaderboard.tier;
      final latestSeasonId = res.seasonIds.isNotEmpty
          ? res.seasonIds.last
          : _save.leaderboard.lastSeasonId;

      final badgesChanged = badges.length != _save.entitlements.badges.length;
      final particlesChanged =
          particles.length != _save.entitlements.particles.length;
      final tierChanged = nextTierWire != _save.leaderboard.tier;
      final seasonIdChanged = latestSeasonId != _save.leaderboard.lastSeasonId;

      if (coinsToCredit == 0 &&
          !badgesChanged &&
          !particlesChanged &&
          !tierChanged &&
          !seasonIdChanged) {
        return 0;
      }

      _save = _save.copyWith(
        player: _save.player.copyWith(
          coins: _save.player.coins + coinsToCredit,
        ),
        entitlements: _save.entitlements.copyWith(
          badges: List<String>.unmodifiable(badges),
          particles: List<String>.unmodifiable(particles),
        ),
        leaderboard: _save.leaderboard.copyWith(
          tier: nextTierWire,
          lastSeasonId: latestSeasonId,
        ),
        economy: _save.economy.copyWith(claimedIds: claimedIds),
      );
      if (res.newTier != null && _seasonState != null) {
        _seasonState = SeasonState(
          seasonId: _seasonState!.seasonId,
          startsAtUtc: _seasonState!.startsAtUtc,
          endsAtUtc: _seasonState!.endsAtUtc,
          tier: res.newTier!,
          status: _seasonState!.status,
        );
      }
      await _persistSave();
      services.analytics.logEvent('season_rewards_claimed', {
        'coins': coinsToCredit,
        'top3_badge': res.seasonTop3Badge,
        'top10_particles': res.seasonTop10Particles,
        if (res.newTier != null) 'new_tier': res.newTier!.wireName,
      });
      _safeNotifyListeners();
      return coinsToCredit;
    } catch (_) {
      return 0;
    }
  }

  Future<void> loadLeaderboard(
    LeaderboardTab tab, {
    bool forceRefresh = false,
  }) async {
    if (isChildAccount || !isLeaderboardEnabled) {
      _isLeaderboardLoading = false;
      _safeNotifyListeners();
      return;
    }
    _isLeaderboardLoading = true;
    _leaderboardError = null;
    _safeNotifyListeners();
    try {
      final page = await services.leaderboard.getLeaderboard(
        LeaderboardQuery(
          tab: tab,
          dailyDateUtc7: tab == LeaderboardTab.daily ? dailyDateUtc7 : null,
        ),
        forceRefresh: forceRefresh,
      );
      if (_disposed) return;

      switch (tab) {
        case LeaderboardTab.league:
          _cachedLeaguePage = page;
        case LeaderboardTab.daily:
          _cachedDailyPage = page;
        case LeaderboardTab.friends:
          _cachedFriendsPage = page;
      }
      if (page.season != null) {
        _seasonState = page.season;
      }
    } catch (error) {
      _leaderboardError = error.toString();
    } finally {
      _isLeaderboardLoading = false;
      _safeNotifyListeners();
    }
  }

  Future<DisplayNameValidationResult> setDisplayName(String name) async {
    if (isChildAccount) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'MINOR_ACCOUNT_RESTRICTED',
      );
    }
    final validation = DisplayNameValidator.validate(name);
    if (!validation.valid) return validation;

    bool ok;
    try {
      ok = await services.leaderboard.setDisplayName(validation.sanitized);
    } catch (_) {
      ok = false;
    }
    if (!ok || _disposed) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'SERVER_ERROR',
      );
    }

    _save = _save.copyWith(
      leaderboard: _save.leaderboard.copyWith(
        displayName: validation.sanitized,
      ),
    );
    await _persistSave();
    _safeNotifyListeners();
    if (isLeaderboardEnabled) {
      unawaited(loadLeaderboard(LeaderboardTab.league, forceRefresh: true));
    }
    return validation;
  }

  Future<bool> setOptOut(bool optOut) async {
    bool ok;
    try {
      ok = await services.leaderboard.setOptOut(optOut);
    } catch (_) {
      ok = false;
    }
    if (!ok || _disposed) {
      return false;
    }
    _save = _save.copyWith(
      leaderboard: _save.leaderboard.copyWith(optOut: optOut),
    );
    await _persistSave();
    _safeNotifyListeners();
    if (!isChildAccount && isLeaderboardEnabled) {
      unawaited(loadLeaderboard(LeaderboardTab.league, forceRefresh: true));
    }
    return true;
  }

  Future<bool> reportPlayer(String uid, String reasonCategory) async {
    final ok = await services.leaderboard.reportPlayer(
      targetUid: uid,
      reasonCategory: reasonCategory,
    );
    if (ok) {
      services.analytics.logEvent('player_reported', {
        'reason': reasonCategory,
      });
    }
    return ok;
  }

  void blockPlayer(String uid) {
    final trimmed = uid.trim();
    if (trimmed.isEmpty) return;
    _blockedUids.add(trimmed);
    _save = _save.copyWith(
      flags: _save.flags.copyWith(blockedUids: _blockedUids.toList()),
    );
    unawaited(_persistSave());
    services.analytics.logEvent('player_blocked');
    _safeNotifyListeners();
  }

  // ---- Settings & Accessibility ----

  Future<void> toggleMusic() async {
    final next = !_save.settings.music;
    _save = _save.copyWith(settings: _save.settings.copyWith(music: next));
    services.audio.setMusicEnabled(next);
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> toggleSfx() async {
    final next = !_save.settings.sfx;
    _save = _save.copyWith(settings: _save.settings.copyWith(sfx: next));
    services.audio.setSfxEnabled(next);
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> toggleHaptics() async {
    final next = !_save.settings.haptics;
    _save = _save.copyWith(settings: _save.settings.copyWith(haptics: next));
    services.haptics.setEnabled(next);
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> setReducedMotion(bool value) async {
    _save = _save.copyWith(
      settings: _save.settings.copyWith(reducedMotion: value),
    );
    final effective = effectiveReducedMotion;
    game.updateSettings(reducedMotion: effective);
    ftuePracticeGame.updateSettings(reducedMotion: effective);
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> setColorblindMode(ColorblindMode mode) async {
    _save = _save.copyWith(
      settings: _save.settings.copyWith(colorblind: mode.wireName),
    );
    game.updateSettings(colorblindMode: mode);
    ftuePracticeGame.updateSettings(colorblindMode: mode);
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'id' && languageCode != 'en') return;
    _save = _save.copyWith(
      settings: _save.settings.copyWith(language: languageCode),
    );
    final analytics = services.analytics;
    if (analytics is BufferedAnalyticsService) {
      analytics.setLocale(languageCode);
    }
    _syncWebFakeIapLocale(languageCode, reloadProducts: true);
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> setDisableRewardedAds(bool value) async {
    if (!_save.entitlements.removeAds) return;
    _save = _save.copyWith(
      settings: _save.settings.copyWith(disableRewardedAds: value),
    );
    await _persistSave();
    _safeNotifyListeners();
  }

  Future<void> openAdConsentOptions() async {
    await services.consent.openPrivacyOptions();
    if (_disposed) return;
    _consentOpenedFromSettings = true;
    _setRoute(AppRoute.consent);
  }

  /// Permanently deletes server profile & anonymous Auth ID FIRST (`RT-04`)
  /// for 13+ accounts (failing honestly if the server is unreachable), or
  /// performs clean local erasure for under-13 Child-Safe accounts that never
  /// created a server leaderboard profile. Upon success, revokes analytics
  /// consent, resets UMP consent, clears offline queue & local save, resets
  /// all flags, and routes back to [AppRoute.ageGate].
  Future<bool> deleteMyData() async {
    if (!_save.flags.isChildAccount) {
      var serverDeleted = false;
      try {
        serverDeleted = await services.leaderboard.deleteUserData();
      } catch (_) {
        serverDeleted = false;
      }
      if (!serverDeleted) {
        return false;
      }
    }

    services.analytics.setConsentGranted(false);
    services.analytics.setChildAccount(false);
    services.leaderboard.restoreQueue(const []);
    try {
      await services.save.delete();
    } catch (_) {
      // Allow local reset even when backing storage rejects deletes.
    }

    await services.consent.resetConsent();
    await services.consent.setChildAccount(false);
    await services.consent.setPersonalizedAdsAllowed(false);
    await services.ads.setChildAccount(false);
    await services.ads.setPersonalizedAdsAllowed(false);

    _save = SaveData.initial();
    _servicesInitializedAfterConsent = false;
    _consentOpenedFromSettings = false;
    _pendingSkus.clear();
    _handledPurchaseTokens.clear();
    _blockedUids.clear();
    _cachedLeaguePage = null;
    _cachedDailyPage = null;
    _cachedFriendsPage = null;
    _syncSubsystemSettings();
    _syncWebFakeIapLocale(_save.settings.language);
    _setRoute(AppRoute.ageGate);
    return true;
  }

  // ---- Internal helpers ----

  void _syncWebFakeIapLocale(
    String languageCode, {
    bool reloadProducts = false,
  }) {
    if (!isWebDemoMode) return;
    final iap = services.iap;
    if (iap is FakeIapService) {
      iap.setLocale(languageCode);
      if (reloadProducts && _shopProducts.isNotEmpty) {
        unawaited(loadShopProducts());
      }
    }
  }

  void _handleGameStateChanged() {
    _safeNotifyListeners();
  }

  void _handleGamePlacementOutcome(PlacementOutcome outcome) {
    if (runEngine.score > _runStartBestScore &&
        _runStartBestScore > 0 &&
        !_newBestCelebratedMidRun) {
      _newBestCelebratedMidRun = true;
      _isNewBestThisRun = true;
      _newlyAchievedBestScore = runEngine.score;
      game.triggerNewBestCelebration();
    }

    if (outcome.isGameOver && outcome.newPhase == RunPhase.result) {
      unawaited(onGameOverOrResult());
    }
    _safeNotifyListeners();
  }

  void _handleFtuePlacementOutcome(PlacementOutcome outcome) {
    if (outcome.clearResult.lineCount > 0) {
      _ftuePracticeCleared = true;
    }
    _safeNotifyListeners();
  }

  void _syncSubsystemSettings() {
    services.audio.setMusicEnabled(_save.settings.music);
    services.audio.setSfxEnabled(_save.settings.sfx);
    services.haptics.setEnabled(_save.settings.haptics);

    final theme = activeThemeId;
    final cb = activeColorblindMode;
    final reduced = effectiveReducedMotion;
    game.updateSettings(
      themeId: theme,
      colorblindMode: cb,
      reducedMotion: reduced,
    );
    ftuePracticeGame.updateSettings(
      themeId: theme,
      colorblindMode: cb,
      reducedMotion: reduced,
    );
  }

  SaveData _rolloverEconomyIfNeeded(SaveData current) {
    return RewardService.rolloverDailyCounters(
      current,
      services.clock.utcNow,
      localDate: localDate,
    );
  }

  DateTime? _epochToUtc(int epochMs) => epochMs <= 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);

  Future<void> _persistSave() async {
    try {
      await services.save.save(_save);
    } catch (_) {
      // Graceful fallback when backing storage rejects writes (e.g., private
      // browsing quota) so boot() and gameplay never crash or skip gates.
    }
  }

  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_iapResultsSubscription?.cancel());
    _iapResultsSubscription = null;
    super.dispose();
  }
}
