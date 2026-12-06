import 'leaderboard_models.dart';
import 'run_state.dart';
import 'save_data.dart';

/// Pure-Dart service port abstractions (`docs/06` §7).
///
/// Zero Flutter framework imports — implemented in `app/lib/services/` with both
/// production adapters and deterministic fakes for testing.

/// Persistence abstraction supporting atomic save and backup recovery.
abstract interface class SavePort {
  Future<SaveData> load();
  Future<void> save(SaveData data);
  Future<void> delete();
}

/// PII-free analytics telemetry abstraction with offline buffering.
abstract interface class AnalyticsPort {
  void logEvent(String name, [Map<String, Object?> parameters = const {}]);
  void setConsentGranted(bool granted);
  void setChildAccount(bool isChild);
  Future<void> flush();
}

/// Result of a rewarded ad presentation.
enum AdRewardOutcome { earned, dismissedWithoutReward, failedToLoad, disabled }

/// Ad SDK port supporting interstitial, rewarded, and menu-only banner formats.
abstract interface class AdPort {
  Future<void> initialize({
    required bool consentGranted,
    required bool nonPersonalizedOnly,
  });
  Future<void> setChildAccount(bool isChild);
  Future<void> setPersonalizedAdsAllowed(bool allowed);
  bool get isInterstitialReady;
  bool get isRewardedReady;
  Future<void> preloadInterstitial();
  Future<bool> showInterstitial();
  Future<void> preloadRewarded();
  Future<AdRewardOutcome> showRewarded({required String placement});
  Future<void> setMenuBannerVisible(bool visible);
}

/// Store product metadata fetched from Google Play Billing (never hardcoded).
final class IapProductInfo {
  final String sku;
  final String title;
  final String description;
  final String formattedPrice;
  final bool isConsumable;

  const IapProductInfo({
    required this.sku,
    required this.title,
    required this.description,
    required this.formattedPrice,
    required this.isConsumable,
  });
}

/// Outcome of an IAP purchase or restore attempt.
enum IapPurchaseStatus { purchased, pending, canceled, error, unavailable }

final class IapPurchaseResult {
  final String sku;
  final IapPurchaseStatus status;
  final String? purchaseToken;
  final String? errorMessage;
  final bool alreadyClaimed;

  const IapPurchaseResult({
    required this.sku,
    required this.status,
    this.purchaseToken,
    this.errorMessage,
    this.alreadyClaimed = false,
  });
}

/// Server-side Play Billing receipt verification result (`RT-02`).
class IapVerificationResult {
  final bool verified;
  final bool alreadyClaimed;

  const IapVerificationResult({
    required this.verified,
    this.alreadyClaimed = false,
  });
}

/// In-app purchase port (`docs/06` §11.2).
abstract interface class IapPort {
  Future<void> initialize();
  Future<List<IapProductInfo>> queryProducts(Set<String> skus);
  Future<IapPurchaseResult> purchase(String sku);
  Future<List<IapPurchaseResult>> restorePurchases();
  Stream<IapPurchaseResult> get purchaseResultsStream;
  bool isEntitled(String sku);
}

/// Remote config port with safe fallback defaults (`docs/06` §10).
abstract interface class RemoteConfigPort {
  Future<void> fetchAndActivate();
  int getInt(String key, int fallback);
  bool getBool(String key, bool fallback);
  double getDouble(String key, double fallback);
  String getString(String key, String fallback);
}

/// Privacy & ad consent state (`UMP` / GDPR / UU PDP).
enum ConsentStatus { unknown, personalizedGranted, nonPersonalizedOnly, denied }

/// Consent management platform port (`docs/06` §11.3).
abstract interface class ConsentPort {
  ConsentStatus get status;
  bool get isAdSdkAllowed;
  bool get useNonPersonalizedAds;
  bool get isChildAccount;
  bool get personalizedAdsAllowed;
  Future<void> setChildAccount(bool isChild);
  Future<void> setPersonalizedAdsAllowed(bool allowed);
  Future<ConsentStatus> requestConsentIfRequired();
  Future<ConsentStatus> openPrivacyOptions();
  Future<void> resetConsent();
}

/// Named original sound effects matching `docs/01` §6 & §9.
enum SfxId {
  pick,
  snap,
  invalid,
  clear1,
  clear2,
  clear3,
  clear4,
  comboImpact,
  perfectFanfare,
  gameOver,
  newBest,
}

/// Audio playback port respecting system silent mode & separate music/SFX toggles.
abstract interface class AudioPort {
  Future<void> initialize();
  void setMusicEnabled(bool enabled);
  void setSfxEnabled(bool enabled);
  Future<void> playSfx(SfxId id);
  Future<void> setMusicIntensity({required bool highIntensity});
  Future<void> pauseMusic();
  Future<void> resumeMusic();
}

/// Tactile haptic feedback patterns (`docs/01` §6).
enum HapticPattern { light, medium, heavy, error }

/// Haptic feedback port respecting system and in-app toggles.
abstract interface class HapticPort {
  void setEnabled(bool enabled);
  Future<void> trigger(HapticPattern pattern);
}

/// Deterministic clock port for testable timezones, daily resets, and ad cooldowns.
abstract interface class ClockPort {
  DateTime get utcNow;
  DateTime get localNow;
}

/// Payload submitted to the server leaderboard callable (`submitRun`).
final class RunSubmission {
  final ReplayLog replay;
  final int durationMs;
  final String? dailyDateUtc7;
  final String? displayName;
  final String? country;

  const RunSubmission({
    required this.replay,
    required this.durationMs,
    this.dailyDateUtc7,
    this.displayName,
    this.country,
  });

  Map<String, dynamic> toJson() => {
    'replay': replay.toJson(),
    'durationMs': durationMs,
    if (dailyDateUtc7 != null) 'date': dailyDateUtc7,
    if (displayName != null) 'displayName': displayName,
    if (country != null) 'country': country,
  };

  factory RunSubmission.fromJson(Map<String, dynamic> json) {
    final replayRaw = json['replay'];
    final replayMap = replayRaw is Map
        ? Map<String, dynamic>.from(replayRaw)
        : json;
    return RunSubmission(
      replay: ReplayLog.fromJson(replayMap),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      dailyDateUtc7:
          (json['date'] as String?) ?? (json['dailyDateUtc7'] as String?),
      displayName: json['displayName'] as String?,
      country: json['country'] as String?,
    );
  }
}

/// Server response for a leaderboard run submission.
final class SubmitResult {
  final bool accepted;
  final bool queuedOffline;
  final int? score;
  final int? rank;
  final int? percentile;
  final int? totalEntries;
  final String? seasonId;
  final String? cohortId;
  final LeagueTier? tier;
  final String? status;
  final DateTime? submittedAt;
  final String? reason;

  const SubmitResult({
    required this.accepted,
    this.queuedOffline = false,
    this.score,
    this.rank,
    this.percentile,
    this.totalEntries,
    this.seasonId,
    this.cohortId,
    this.tier,
    this.status,
    this.submittedAt,
    this.reason,
  });
}

/// Query parameters for fetching leaderboard pages.
enum LeaderboardTab { league, daily, friends }

final class LeaderboardQuery {
  final LeaderboardTab tab;
  final String? cursor;
  final String? dailyDateUtc7;

  const LeaderboardQuery({required this.tab, this.cursor, this.dailyDateUtc7});
}

/// Snapshot of the active Weekly League season.
final class SeasonState {
  final String seasonId;
  final DateTime startsAtUtc;
  final DateTime endsAtUtc;
  final LeagueTier tier;
  final String status; // 'active' | 'finalizing' | 'closed'

  const SeasonState({
    required this.seasonId,
    required this.startsAtUtc,
    required this.endsAtUtc,
    required this.tier,
    required this.status,
  });
}

/// Paginated leaderboard response with separate `me` row and cache metadata.
final class LeaderboardPage {
  final List<LeaderboardEntry> entries;
  final LeaderboardEntry? me;
  final SeasonState? season;
  final String? cohortId;
  final int? totalPlayers;
  final int? percentile;
  final String? nextCursor;
  final bool fromCache;
  final DateTime fetchedAtUtc;

  const LeaderboardPage({
    required this.entries,
    this.me,
    this.season,
    this.cohortId,
    this.totalPlayers,
    this.percentile,
    this.nextCursor,
    this.fromCache = false,
    required this.fetchedAtUtc,
  });
}

/// Detailed result from claiming pending Weekly League season rewards (`RT-08`).
final class SeasonRewardClaimResult {
  final int claimedCoins;
  final bool seasonTop3Badge;
  final bool seasonTop10Particles;
  final LeagueTier? newTier;
  final List<String> seasonIds;

  const SeasonRewardClaimResult({
    this.claimedCoins = 0,
    this.seasonTop3Badge = false,
    this.seasonTop10Particles = false,
    this.newTier,
    this.seasonIds = const [],
  });

  static const SeasonRewardClaimResult empty = SeasonRewardClaimResult();

  bool get hasRewards =>
      claimedCoins > 0 ||
      seasonTop3Badge ||
      seasonTop10Particles ||
      newTier != null;
}

/// Server-backed competitive leaderboard port (`docs/06` §7 & §17).
abstract interface class LeaderboardPort {
  Future<SubmitResult> submitRun(RunSubmission submission);
  Future<LeaderboardPage> getLeaderboard(
    LeaderboardQuery query, {
    bool forceRefresh = false,
  });
  Future<SeasonState> getSeason();
  Future<bool> setDisplayName(String displayName);
  Future<bool> setOptOut(bool optOut);
  Future<bool> reportPlayer({
    required String targetUid,
    required String reasonCategory,
    String? notes,
  });
  Future<int> flushOfflineQueue();
  Future<bool> deleteUserData();
  Future<int> claimPendingSeasonRewards();
  Future<SeasonRewardClaimResult> claimPendingSeasonRewardsDetailed();
  void restoreQueue(List<Map<String, dynamic>> serialized);
  List<Map<String, dynamic>> exportQueue();
}
