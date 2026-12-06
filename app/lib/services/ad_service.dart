import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/service_ports.dart';

/// Official Google AdMob test unit IDs by default; overridable at build time
/// via `--dart-define=ADMOB_*_UNIT_ID=...` for release builds (`docs/06` §11.1).
abstract final class AdUnitIds {
  static const String defaultTestBanner =
      'ca-app-pub-3940256099942544/9214589741';
  static const String defaultTestInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String defaultTestRewarded =
      'ca-app-pub-3940256099942544/5224354917';

  static const String banner = String.fromEnvironment(
    'ADMOB_BANNER_UNIT_ID',
    defaultValue: defaultTestBanner,
  );
  static const String interstitial = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_UNIT_ID',
    defaultValue: defaultTestInterstitial,
  );
  static const String rewarded = String.fromEnvironment(
    'ADMOB_REWARDED_UNIT_ID',
    defaultValue: defaultTestRewarded,
  );
}

/// Production Google AdMob adapter implementing [AdPort] (`google_mobile_ads ^9.2.0`).
///
/// Safety guarantees:
/// - Never initializes or requests ads before [initialize] is called post-consent.
/// - Sets [MaxAdContentRating.g] and child age-restricted treatment when [isChild].
/// - Passes `AdRequest(nonPersonalizedAds: nonPersonalizedOnly)` on EVERY request.
/// - Never throws or retry-loops on `onAdFailedToLoad`.
/// - Gracefully disables on Web or unsupported desktop/test hosts.
final class AdMobAdService implements AdPort {
  final String bannerUnitId;
  final String interstitialUnitId;
  final String rewardedUnitId;
  final void Function(Object error, StackTrace stack)? onError;
  final Future<void> Function(RequestConfiguration config)?
  _updateRequestConfigOverride;
  final bool? _isMobilePlatformOverride;

  final ValueNotifier<BannerAd?> _menuBannerNotifier = ValueNotifier<BannerAd?>(
    null,
  );

  bool _isChild;
  bool _personalizedAdsAllowed;
  bool _initialized = false;
  bool _consentGranted = false;
  bool _initNonPersonalizedOnly = true;
  bool _nonPersonalizedOnly = true;
  bool _menuBannerVisible = false;
  bool _isLoadingInterstitial = false;
  bool _isLoadingRewarded = false;
  int _adCacheEpoch = 0;

  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  AdMobAdService({
    bool isChild = false,
    bool personalizedAdsAllowed = false,
    this.bannerUnitId = AdUnitIds.banner,
    this.interstitialUnitId = AdUnitIds.interstitial,
    this.rewardedUnitId = AdUnitIds.rewarded,
    this.onError,
    this._updateRequestConfigOverride,
    this._isMobilePlatformOverride,
  }) : _isChild = isChild,
       _personalizedAdsAllowed = isChild ? false : personalizedAdsAllowed {
    _nonPersonalizedOnly = _isChild || !_personalizedAdsAllowed;
  }

  bool get _isMobilePlatform =>
      _isMobilePlatformOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  bool get isChild => _isChild;
  bool get personalizedAdsAllowed => _personalizedAdsAllowed;
  bool get isInitialized => _initialized;
  bool get nonPersonalizedOnly => _nonPersonalizedOnly;

  /// Reactive handle for menu-only banner rendering (`Home` / `Shop` / `Settings`).
  /// Always `null` during gameplay, on Web, or when Remove Ads is active.
  ValueListenable<BannerAd?> get menuBannerAd => _menuBannerNotifier;

  void _recomputeNonPersonalized() {
    _nonPersonalizedOnly =
        _isChild ||
        !_personalizedAdsAllowed ||
        !_consentGranted ||
        _initNonPersonalizedOnly;
  }

  AdRequest _buildAdRequest() => AdRequest(
    nonPersonalizedAds:
        !_personalizedAdsAllowed || _isChild || _nonPersonalizedOnly,
  );

  /// Exposes the effective [AdRequest] configuration for testing and audits.
  @visibleForTesting
  AdRequest buildAdRequestForTesting() => _buildAdRequest();

  /// Seeds cached ads directly in headless unit tests to verify disposal on
  /// consent revocation or child-account activation.
  @visibleForTesting
  void seedCachedAdsForTesting({
    InterstitialAd? interstitial,
    RewardedAd? rewarded,
    BannerAd? menuBanner,
  }) {
    if (interstitial != null) _interstitialAd = interstitial;
    if (rewarded != null) _rewardedAd = rewarded;
    if (menuBanner != null) _menuBannerNotifier.value = menuBanner;
  }

  Future<void> _disposeCachedAds() async {
    _adCacheEpoch++;
    final previousInterstitial = _interstitialAd;
    _interstitialAd = null;
    final previousRewarded = _rewardedAd;
    _rewardedAd = null;
    final previousBanner = _menuBannerNotifier.value;
    _menuBannerNotifier.value = null;

    if (previousInterstitial != null) {
      try {
        await previousInterstitial.dispose();
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
    if (previousRewarded != null) {
      try {
        await previousRewarded.dispose();
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
    if (previousBanner != null) {
      try {
        await previousBanner.dispose();
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
  }

  Future<void> _applyRequestConfiguration() async {
    final config = RequestConfiguration(
      maxAdContentRating: MaxAdContentRating.g,
      ageRestrictedTreatment: _isChild
          ? AgeRestrictedTreatment.child
          : AgeRestrictedTreatment.unspecified,
    );
    if (_updateRequestConfigOverride != null) {
      await _updateRequestConfigOverride(config);
      return;
    }
    if (!_isMobilePlatform) return;
    await MobileAds.instance.updateRequestConfiguration(config);
  }

  @override
  Future<void> setChildAccount(bool isChild) async {
    _isChild = isChild;
    if (_isChild) {
      _personalizedAdsAllowed = false;
    }
    _recomputeNonPersonalized();

    if (_isChild) {
      await _disposeCachedAds();
    }

    if (!_isMobilePlatform && _updateRequestConfigOverride == null) return;
    try {
      await _applyRequestConfiguration();
    } catch (error, stack) {
      onError?.call(error, stack);
    }
  }

  @override
  Future<void> setPersonalizedAdsAllowed(bool allowed) async {
    _personalizedAdsAllowed = _isChild ? false : allowed;
    if (_personalizedAdsAllowed) {
      _initNonPersonalizedOnly = false;
    }
    _recomputeNonPersonalized();
    if (!allowed || !_personalizedAdsAllowed) {
      await _disposeCachedAds();
    }
  }

  @override
  Future<void> initialize({
    required bool consentGranted,
    required bool nonPersonalizedOnly,
  }) async {
    _initialized = true;
    _consentGranted = consentGranted;
    _initNonPersonalizedOnly = nonPersonalizedOnly;
    // Skip personalized ads on init whenever personalizedAdsAllowed == false or child.
    _recomputeNonPersonalized();

    if (!_consentGranted ||
        (!_isMobilePlatform && _updateRequestConfigOverride == null)) {
      return;
    }

    final completer = Completer<void>();
    runZonedGuarded(
      () async {
        try {
          await _applyRequestConfiguration();
          if (_isMobilePlatform) {
            await MobileAds.instance.initialize();
          }
        } catch (error, stack) {
          onError?.call(error, stack);
        } finally {
          if (!completer.isCompleted) completer.complete();
        }
      },
      (Object error, StackTrace stack) {
        onError?.call(error, stack);
        if (!completer.isCompleted) completer.complete();
      },
    );
    await completer.future;
  }

  @override
  bool get isInterstitialReady =>
      _initialized && _consentGranted && _interstitialAd != null;

  @override
  bool get isRewardedReady =>
      _initialized && _consentGranted && _rewardedAd != null;

  @override
  Future<void> preloadInterstitial() async {
    if (!_initialized ||
        !_consentGranted ||
        !_isMobilePlatform ||
        _interstitialAd != null ||
        _isLoadingInterstitial) {
      return;
    }

    _isLoadingInterstitial = true;
    final epoch = _adCacheEpoch;
    final completer = Completer<void>();
    try {
      await InterstitialAd.load(
        adUnitId: interstitialUnitId,
        request: _buildAdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            _isLoadingInterstitial = false;
            if (epoch != _adCacheEpoch) {
              unawaited(ad.dispose());
            } else {
              _interstitialAd = ad;
            }
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (LoadAdError error) {
            _interstitialAd = null;
            _isLoadingInterstitial = false;
            if (!completer.isCompleted) completer.complete();
          },
        ),
      );
      await completer.future;
    } catch (error, stack) {
      _interstitialAd = null;
      _isLoadingInterstitial = false;
      onError?.call(error, stack);
    }
  }

  @override
  Future<bool> showInterstitial() async {
    if (!isInterstitialReady) return false;
    final ad = _interstitialAd;
    if (ad == null) return false;
    _interstitialAd = null;

    final completer = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (InterstitialAd dismissed) {
        dismissed.dispose();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (InterstitialAd failed, AdError err) {
        failed.dispose();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await ad.show();
      return await completer.future;
    } catch (error, stack) {
      ad.dispose();
      onError?.call(error, stack);
      return false;
    }
  }

  @override
  Future<void> preloadRewarded() async {
    if (!_initialized ||
        !_consentGranted ||
        !_isMobilePlatform ||
        _rewardedAd != null ||
        _isLoadingRewarded) {
      return;
    }

    _isLoadingRewarded = true;
    final epoch = _adCacheEpoch;
    final completer = Completer<void>();
    try {
      await RewardedAd.load(
        adUnitId: rewardedUnitId,
        request: _buildAdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _isLoadingRewarded = false;
            if (epoch != _adCacheEpoch) {
              unawaited(ad.dispose());
            } else {
              _rewardedAd = ad;
            }
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (LoadAdError error) {
            _rewardedAd = null;
            _isLoadingRewarded = false;
            if (!completer.isCompleted) completer.complete();
          },
        ),
      );
      await completer.future;
    } catch (error, stack) {
      _rewardedAd = null;
      _isLoadingRewarded = false;
      onError?.call(error, stack);
    }
  }

  @override
  Future<AdRewardOutcome> showRewarded({required String placement}) async {
    if (!_initialized || !_consentGranted || !_isMobilePlatform) {
      return AdRewardOutcome.disabled;
    }

    if (_rewardedAd == null) {
      await preloadRewarded();
    }

    final ad = _rewardedAd;
    if (ad == null) {
      return AdRewardOutcome.failedToLoad;
    }
    _rewardedAd = null;

    var rewardEarned = false;
    final completer = Completer<AdRewardOutcome>();

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (RewardedAd dismissed) {
        dismissed.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            rewardEarned
                ? AdRewardOutcome.earned
                : AdRewardOutcome.dismissedWithoutReward,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (RewardedAd failed, AdError err) {
        failed.dispose();
        if (!completer.isCompleted) {
          completer.complete(AdRewardOutcome.failedToLoad);
        }
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          rewardEarned = true;
        },
      );
      return await completer.future;
    } catch (error, stack) {
      ad.dispose();
      onError?.call(error, stack);
      return AdRewardOutcome.failedToLoad;
    }
  }

  @override
  Future<void> setMenuBannerVisible(bool visible) async {
    _menuBannerVisible = visible;
    if (!visible || !_initialized || !_consentGranted || !_isMobilePlatform) {
      final previous = _menuBannerNotifier.value;
      _menuBannerNotifier.value = null;
      await previous?.dispose();
      return;
    }

    if (_menuBannerNotifier.value != null) return;

    final epoch = _adCacheEpoch;
    try {
      final banner = BannerAd(
        size: AdSize.banner,
        adUnitId: bannerUnitId,
        request: _buildAdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (Ad ad) {
            if (_menuBannerVisible &&
                epoch == _adCacheEpoch &&
                ad is BannerAd) {
              _menuBannerNotifier.value = ad;
            } else {
              ad.dispose();
            }
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            ad.dispose();
            _menuBannerNotifier.value = null;
          },
        ),
      );
      await banner.load();
    } catch (error, stack) {
      _menuBannerNotifier.value = null;
      onError?.call(error, stack);
    }
  }

  Future<void> dispose() async {
    await _disposeCachedAds();
    _menuBannerNotifier.dispose();
  }
}

/// Deterministic [AdPort] recording every SDK call with programmable outcomes.
final class FakeAdService implements AdPort {
  bool initializeCalled = false;
  bool consentGranted = false;
  bool nonPersonalizedOnly = true;
  bool isChildAccount;
  bool? _personalizedAdsAllowed;
  int setChildAccountCallCount = 0;
  int interstitialShownCount = 0;
  int preloadInterstitialCount = 0;
  int preloadRewardedCount = 0;
  final List<String> rewardedPlacements = [];
  bool menuBannerVisible = false;

  bool _interstitialReady;
  bool _rewardedReady;
  bool failNextInterstitialLoad;
  bool failNextRewardedLoad;
  AdRewardOutcome defaultRewardedOutcome;
  final Queue<AdRewardOutcome> _queuedRewardedOutcomes =
      Queue<AdRewardOutcome>();

  FakeAdService({
    this.isChildAccount = false,
    bool? personalizedAdsAllowed,
    this._interstitialReady = false,
    this._rewardedReady = false,
    this.failNextInterstitialLoad = false,
    this.failNextRewardedLoad = false,
    this.defaultRewardedOutcome = AdRewardOutcome.earned,
  }) : _personalizedAdsAllowed = isChildAccount
           ? false
           : personalizedAdsAllowed;

  bool get personalizedAdsAllowed =>
      !isChildAccount && (_personalizedAdsAllowed ?? !nonPersonalizedOnly);

  void setInterstitialReady(bool ready) => _interstitialReady = ready;
  void setRewardedReady(bool ready) => _rewardedReady = ready;

  void enqueueRewardedOutcome(AdRewardOutcome outcome) {
    _queuedRewardedOutcomes.addLast(outcome);
  }

  @override
  Future<void> setChildAccount(bool isChild) async {
    setChildAccountCallCount++;
    isChildAccount = isChild;
    if (isChildAccount) {
      _personalizedAdsAllowed = false;
      nonPersonalizedOnly = true;
    }
  }

  @override
  Future<void> setPersonalizedAdsAllowed(bool allowed) async {
    _personalizedAdsAllowed = isChildAccount ? false : allowed;
    if (_personalizedAdsAllowed == false || isChildAccount) {
      nonPersonalizedOnly = true;
    } else if (initializeCalled && consentGranted) {
      nonPersonalizedOnly = false;
    }
  }

  @override
  Future<void> initialize({
    required bool consentGranted,
    required bool nonPersonalizedOnly,
  }) async {
    initializeCalled = true;
    this.consentGranted = consentGranted;
    this.nonPersonalizedOnly =
        isChildAccount ||
        nonPersonalizedOnly ||
        !consentGranted ||
        _personalizedAdsAllowed == false;
  }

  @override
  bool get isInterstitialReady =>
      initializeCalled && consentGranted && _interstitialReady;

  @override
  bool get isRewardedReady =>
      initializeCalled && consentGranted && _rewardedReady;

  @override
  Future<void> preloadInterstitial() async {
    if (!initializeCalled || !consentGranted) return;
    preloadInterstitialCount++;
    if (failNextInterstitialLoad) {
      failNextInterstitialLoad = false;
      _interstitialReady = false;
      return;
    }
    _interstitialReady = true;
  }

  @override
  Future<bool> showInterstitial() async {
    if (!isInterstitialReady) return false;
    _interstitialReady = false;
    interstitialShownCount++;
    return true;
  }

  @override
  Future<void> preloadRewarded() async {
    if (!initializeCalled || !consentGranted) return;
    preloadRewardedCount++;
    if (failNextRewardedLoad) {
      failNextRewardedLoad = false;
      _rewardedReady = false;
      return;
    }
    _rewardedReady = true;
  }

  @override
  Future<AdRewardOutcome> showRewarded({required String placement}) async {
    if (!initializeCalled || !consentGranted) {
      return AdRewardOutcome.disabled;
    }
    rewardedPlacements.add(placement);
    if (!_rewardedReady) {
      await preloadRewarded();
      if (!_rewardedReady) {
        return AdRewardOutcome.failedToLoad;
      }
    }
    _rewardedReady = false;
    if (_queuedRewardedOutcomes.isNotEmpty) {
      return _queuedRewardedOutcomes.removeFirst();
    }
    return defaultRewardedOutcome;
  }

  @override
  Future<void> setMenuBannerVisible(bool visible) async {
    if (!initializeCalled || !consentGranted) {
      menuBannerVisible = false;
      return;
    }
    menuBannerVisible = visible;
  }
}
