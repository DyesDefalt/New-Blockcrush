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

  /// Wires all production adapters safely for Android & Web runtimes.
  factory ServiceRegistry.production({
    bool isChildAccount = false,
    String appVersion = '1.0.0',
    String locale = 'id',
    ReceiptVerifier? receiptVerifier,
  }) {
    const clock = SystemClockService();
    return ServiceRegistry(
      save: createSaveService(),
      analytics: FirebaseAnalyticsService(
        appVersion: appVersion,
        locale: locale,
      ),
      ads: AdMobAdService(isChild: isChildAccount),
      iap: PlayBillingIapService(receiptVerifier: receiptVerifier),
      remoteConfig: FirebaseRemoteConfigService(),
      consent: UmpConsentService(isChildAccount: isChildAccount),
      audio: AudioPlayersAudioService(),
      haptics: PlatformHapticService(),
      clock: clock,
      leaderboard: FirebaseLeaderboardService(clock: clock),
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
  /// 2. Apply consent state to analytics and flush any eligible events.
  /// 3. Fetch Remote Config with safe fallback defaults.
  /// 4. Initialize Ad SDK with `consentGranted` + `nonPersonalizedOnly`.
  /// 5. Initialize Play Billing IAP and Audio subsystems.
  Future<ConsentStatus> initializeAll() async {
    final consentStatus = await consent.requestConsentIfRequired();

    analytics.setConsentGranted(consent.isAdSdkAllowed);
    await remoteConfig.fetchAndActivate();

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
