import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/service_ports.dart';
import 'ad_service.dart';
import 'analytics_service.dart';
import 'audio_service.dart';
import 'clock_service.dart';
import 'consent_service.dart';
import 'haptic_service.dart';
import 'iap_service.dart';
import 'leaderboard_service.dart';
import 'remote_config_service.dart';
import 'save_service.dart';

/// Default Cloud Functions region matching all backend callables (`RT-01`).
const String kKuboSnapFunctionsRegion = 'asia-southeast2';

/// Canonical Android application package name (`RT-02`).
const String kKuboSnapPackageName = 'com.kubosnap.app';

/// Optional Web reCAPTCHA v3 site key supplied via `--dart-define=APP_CHECK_WEB_SITE_KEY=...`.
const String _appCheckWebSiteKey = String.fromEnvironment(
  'APP_CHECK_WEB_SITE_KEY',
  defaultValue: '',
);

/// Activates Firebase App Check with Play Integrity in release mode, Android
/// debug provider in debug/profile builds, and Web reCAPTCHA v3 (when
/// `APP_CHECK_WEB_SITE_KEY` is provided) or WebDebugProvider (`RT-01`).
Future<void> activateFirebaseAppCheck({
  void Function(Object error, StackTrace stack)? onError,
}) async {
  if (Firebase.apps.isEmpty) return;
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kReleaseMode
          ? const AndroidPlayIntegrityProvider()
          : const AndroidDebugProvider(),
      providerWeb: _appCheckWebSiteKey.isNotEmpty
          ? ReCaptchaV3Provider(_appCheckWebSiteKey)
          : WebDebugProvider(),
    );
  } catch (error, stack) {
    onError?.call(error, stack);
  }
}

/// Builds the production Play Billing receipt verifier calling the
/// `verifyPlayPurchase` Cloud Function in `asia-southeast2` (`RT-02`).
///
/// Fails closed (`verified: false`) whenever Firebase is uninitialized, the
/// token is empty, auth fails, or the backend does not return `verified == true`.
/// Rejects consumable replays (`coins_500`, `coins_1500`, `coins_4000`) when
/// `alreadyClaimed == true`.
PlayBillingReceiptVerifier createPlayBillingReceiptVerifier({
  FirebaseFunctions? functions,
  FirebaseAuth? auth,
  String region = kKuboSnapFunctionsRegion,
  String packageName = kKuboSnapPackageName,
  Future<Map<String, dynamic>> Function(
    String callableName,
    Map<String, dynamic> payload,
  )?
  callableInvoker,
  void Function(Object error, StackTrace stack)? onError,
}) => _buildPlayBillingReceiptVerifier(
  functions: functions,
  auth: auth,
  region: region,
  packageName: packageName,
  callableInvoker: callableInvoker,
  onError: onError,
);

PlayBillingReceiptVerifier _buildPlayBillingReceiptVerifier({
  FirebaseFunctions? functions,
  FirebaseAuth? auth,
  String region = kKuboSnapFunctionsRegion,
  String packageName = kKuboSnapPackageName,
  Future<Map<String, dynamic>> Function(
    String callableName,
    Map<String, dynamic> payload,
  )?
  callableInvoker,
  void Function(Object error, StackTrace stack)? onError,
}) {
  IapVerificationResult parseResponse(
    Map<dynamic, dynamic> raw, {
    required String sku,
    required bool isConsumable,
  }) {
    final verified = raw['verified'] == true;
    final alreadyClaimed = raw['alreadyClaimed'] == true;
    final consumable = isConsumable || IapCatalog.isConsumable(sku);
    if (consumable && alreadyClaimed) {
      return const IapVerificationResult(verified: false, alreadyClaimed: true);
    }
    return IapVerificationResult(
      verified: verified,
      alreadyClaimed: alreadyClaimed,
    );
  }

  return ({
    required String sku,
    required String? purchaseToken,
    required String serverVerificationData,
    required bool isConsumable,
  }) async {
    final resolvedToken = serverVerificationData.trim().isNotEmpty
        ? serverVerificationData.trim()
        : (purchaseToken ?? '').trim();
    if (sku.trim().isEmpty || resolvedToken.isEmpty) {
      return const IapVerificationResult(verified: false);
    }

    final payload = <String, dynamic>{
      'productId': sku,
      'purchaseToken': resolvedToken,
      'packageName': packageName,
    };

    try {
      if (callableInvoker != null) {
        final data = await callableInvoker('verifyPlayPurchase', payload);
        return parseResponse(data, sku: sku, isConsumable: isConsumable);
      }

      if (Firebase.apps.isEmpty) {
        return const IapVerificationResult(verified: false);
      }
      final resolvedAuth = auth ?? FirebaseAuth.instance;
      if (resolvedAuth.currentUser == null) {
        await resolvedAuth.signInAnonymously();
      }
      if (resolvedAuth.currentUser == null) {
        return const IapVerificationResult(verified: false);
      }

      final resolvedFunctions =
          functions ?? FirebaseFunctions.instanceFor(region: region);
      final callable = resolvedFunctions.httpsCallable('verifyPlayPurchase');
      final response = await callable.call<dynamic>(payload);
      final raw = response.data;
      if (raw is Map) {
        return parseResponse(raw, sku: sku, isConsumable: isConsumable);
      }
      return const IapVerificationResult(verified: false);
    } catch (error, stack) {
      onError?.call(error, stack);
      return const IapVerificationResult(verified: false);
    }
  };
}

/// Explicit dependency composition root holding all service port adapters
/// without global singletons (`docs/06` §7).
final class ServiceRegistry {
  final SavePort save;
  final AnalyticsPort analytics;
  final AdPort ads;
  final IapPort iap;
  final RemoteConfigPort remoteConfig;
  final ConsentPort consent;
  final AudioPort audio;
  final HapticPort haptics;
  final ClockPort clock;
  final LeaderboardPort leaderboard;

  const ServiceRegistry({
    required this.save,
    required this.analytics,
    required this.ads,
    required this.iap,
    required this.remoteConfig,
    required this.consent,
    required this.audio,
    required this.haptics,
    required this.clock,
    required this.leaderboard,
  });

  /// Convenience static forwarder to top-level [activateFirebaseAppCheck].
  static Future<void> activateAppCheck({
    void Function(Object error, StackTrace stack)? onError,
  }) => activateFirebaseAppCheck(onError: onError);

  /// Convenience static forwarder to top-level [createPlayBillingReceiptVerifier].
  static PlayBillingReceiptVerifier createPlayBillingReceiptVerifier({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    String region = kKuboSnapFunctionsRegion,
    String packageName = kKuboSnapPackageName,
    Future<Map<String, dynamic>> Function(
      String callableName,
      Map<String, dynamic> payload,
    )?
    callableInvoker,
    void Function(Object error, StackTrace stack)? onError,
  }) => _buildPlayBillingReceiptVerifier(
    functions: functions,
    auth: auth,
    region: region,
    packageName: packageName,
    callableInvoker: callableInvoker,
    onError: onError,
  );

  /// Wires all production adapters safely for Android & Web runtimes.
  factory ServiceRegistry.production({
    bool isChildAccount = false,
    bool personalizedAdsAllowed = false,
    String appVersion = '1.0.0',
    String locale = 'id',
    PlayBillingReceiptVerifier? receiptVerifier,
  }) {
    const clock = SystemClockService();
    return ServiceRegistry(
      save: createSaveService(),
      analytics: FirebaseAnalyticsService(
        appVersion: appVersion,
        locale: locale,
        isChildAccount: isChildAccount,
      ),
      ads: AdMobAdService(
        isChild: isChildAccount,
        personalizedAdsAllowed: personalizedAdsAllowed,
      ),
      iap: PlayBillingIapService(
        receiptVerifier: receiptVerifier ?? createPlayBillingReceiptVerifier(),
      ),
      remoteConfig: FirebaseRemoteConfigService(),
      consent: UmpConsentService(
        isChildAccount: isChildAccount,
        personalizedAdsAllowed: personalizedAdsAllowed,
      ),
      audio: AudioPlayersAudioService(),
      haptics: PlatformHapticService(),
      clock: clock,
      leaderboard: FirebaseLeaderboardService(
        clock: clock,
        region: kKuboSnapFunctionsRegion,
      ),
    );
  }

  /// Wires deterministic fake adapters for unit/widget tests and offline previews.
  factory ServiceRegistry.fake({
    FakeClockService? clock,
    SavePort? save,
    FakeAnalyticsService? analytics,
    FakeAdService? ads,
    FakeIapService? iap,
    FakeRemoteConfigService? remoteConfig,
    FakeConsentService? consent,
    FakeAudioService? audio,
    FakeHapticService? haptics,
    FakeLeaderboardService? leaderboard,
  }) {
    final fakeClock = clock ?? FakeClockService();
    return ServiceRegistry(
      save: save ?? InMemorySaveService(),
      analytics: analytics ?? FakeAnalyticsService(),
      ads: ads ?? FakeAdService(),
      iap: iap ?? FakeIapService(),
      remoteConfig: remoteConfig ?? FakeRemoteConfigService(),
      consent: consent ?? FakeConsentService(),
      audio: audio ?? FakeAudioService(),
      haptics: haptics ?? FakeHapticService(),
      clock: fakeClock,
      leaderboard: leaderboard ?? FakeLeaderboardService(clock: fakeClock),
    );
  }

  /// Enforces the mandatory privacy-first initialization sequence:
  /// 1. Request UMP/privacy consent FIRST (before any Ad SDK initialization).
  /// 2. Apply child-account + consent state to analytics and ad services.
  /// 3. Fetch Remote Config with safe fallback defaults.
  /// 4. Initialize Ad SDK with `consentGranted` + `nonPersonalizedOnly`.
  /// 5. Initialize Play Billing IAP and Audio subsystems.
  Future<ConsentStatus> initializeAll() async {
    final consentStatus = await consent.requestConsentIfRequired();

    final isChild = consent.isChildAccount;
    analytics.setChildAccount(isChild);
    analytics.setConsentGranted(consent.isAdSdkAllowed && !isChild);

    await remoteConfig.fetchAndActivate();

    await ads.setChildAccount(isChild);
    await ads.setPersonalizedAdsAllowed(!consent.useNonPersonalizedAds);
    await ads.initialize(
      consentGranted: consent.isAdSdkAllowed,
      nonPersonalizedOnly: consent.useNonPersonalizedAds,
    );

    await iap.initialize();
    await audio.initialize();

    return consentStatus;
  }

  /// Disposes native resources held by production adapters.
  Future<void> dispose() async {
    final currentAds = ads;
    if (currentAds is AdMobAdService) {
      await currentAds.dispose();
    }
    final currentIap = iap;
    if (currentIap is PlayBillingIapService) {
      await currentIap.dispose();
    }
    final currentAudio = audio;
    if (currentAudio is AudioPlayersAudioService) {
      await currentAudio.dispose();
    }
  }
}
