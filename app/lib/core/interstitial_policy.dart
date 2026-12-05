import 'run_state.dart';
import 'tuning.dart';

/// Specific gate that blocked an interstitial impression (`docs/02` §2.2).
enum InterstitialBlockReason {
  consentNotGranted,
  removeAdsEntitled,
  killSwitchDisabled,
  firstSession,
  ftueRunsNotMet,
  disallowedMode,
  interstitialCooldown,
  rewardedCooldown,
  purchaseCooldown,
  sessionCapReached,
  dailyCapReached,
  notLoaded,
}

/// Pure input snapshot for evaluating whether an interstitial may be displayed.
final class InterstitialContext {
  final bool consentGranted;
  final bool removeAdsEntitled;
  final bool interstitialEnabled;
  final int sessionIndex;
  final int runsCompleted;
  final GameMode mode;
  final DateTime now;
  final DateTime? lastInterstitialAt;
  final DateTime? lastRewardedAt;
  final DateTime? lastPurchaseAt;
  final int interstitialsThisSession;
  final int interstitialsToday;
  final bool interstitialLoaded;

  // Remote-configurable cap overrides defaulting to Tuning constants.
  final int ftueAdFreeRuns;
  final int cooldownSeconds;
  final int rewardedCooldownSeconds;
  final int purchaseCooldownSeconds;
  final int sessionCap;
  final int dailyCap;

  const InterstitialContext({
    required this.consentGranted,
    required this.removeAdsEntitled,
    this.interstitialEnabled = true,
    required this.sessionIndex,
    required this.runsCompleted,
    required this.mode,
    required this.now,
    this.lastInterstitialAt,
    this.lastRewardedAt,
    this.lastPurchaseAt,
    required this.interstitialsThisSession,
    required this.interstitialsToday,
    required this.interstitialLoaded,
    this.ftueAdFreeRuns = Tuning.ftueAdFreeRuns,
    this.cooldownSeconds = Tuning.interstitialCooldownSeconds,
    this.rewardedCooldownSeconds =
        Tuning.interstitialAfterRewardedCooldownSeconds,
    this.purchaseCooldownSeconds =
        Tuning.interstitialAfterPurchaseCooldownSeconds,
    this.sessionCap = Tuning.interstitialSessionCap,
    this.dailyCap = Tuning.interstitialDailyCap,
  });
}

/// Decision result exposing both boolean eligibility and first blocking rule.
final class InterstitialDecision {
  final bool allowed;
  final InterstitialBlockReason? blockReason;

  const InterstitialDecision._(this.allowed, this.blockReason);

  static const InterstitialDecision allow = InterstitialDecision._(true, null);

  factory InterstitialDecision.block(InterstitialBlockReason reason) =>
      InterstitialDecision._(false, reason);
}

/// Evaluates all 11 interstitial rules from `docs/02` §2.2 plus kill switch.
InterstitialDecision evaluateInterstitial(InterstitialContext ctx) {
  if (!ctx.consentGranted) {
    return InterstitialDecision.block(
      InterstitialBlockReason.consentNotGranted,
    );
  }
  if (ctx.removeAdsEntitled) {
    return InterstitialDecision.block(
      InterstitialBlockReason.removeAdsEntitled,
    );
  }
  if (!ctx.interstitialEnabled) {
    return InterstitialDecision.block(
      InterstitialBlockReason.killSwitchDisabled,
    );
  }
  if (ctx.sessionIndex <= 0) {
    return InterstitialDecision.block(InterstitialBlockReason.firstSession);
  }
  if (ctx.runsCompleted < ctx.ftueAdFreeRuns) {
    return InterstitialDecision.block(InterstitialBlockReason.ftueRunsNotMet);
  }
  if (ctx.mode != GameMode.classic) {
    return InterstitialDecision.block(InterstitialBlockReason.disallowedMode);
  }
  if (ctx.lastInterstitialAt != null &&
      ctx.now.difference(ctx.lastInterstitialAt!).inSeconds <
          ctx.cooldownSeconds) {
    return InterstitialDecision.block(
      InterstitialBlockReason.interstitialCooldown,
    );
  }
  if (ctx.lastRewardedAt != null &&
      ctx.now.difference(ctx.lastRewardedAt!).inSeconds <
          ctx.rewardedCooldownSeconds) {
    return InterstitialDecision.block(
      InterstitialBlockReason.rewardedCooldown,
    );
  }
  if (ctx.lastPurchaseAt != null &&
      ctx.now.difference(ctx.lastPurchaseAt!).inSeconds <
          ctx.purchaseCooldownSeconds) {
    return InterstitialDecision.block(
      InterstitialBlockReason.purchaseCooldown,
    );
  }
  if (ctx.interstitialsThisSession >= ctx.sessionCap) {
    return InterstitialDecision.block(
      InterstitialBlockReason.sessionCapReached,
    );
  }
  if (ctx.interstitialsToday >= ctx.dailyCap) {
    return InterstitialDecision.block(InterstitialBlockReason.dailyCapReached);
  }
  if (!ctx.interstitialLoaded) {
    return InterstitialDecision.block(InterstitialBlockReason.notLoaded);
  }
  return InterstitialDecision.allow;
}

/// Top-level boolean gate matching `docs/02` §2.2 `canShowInterstitial()`.
bool canShowInterstitial(InterstitialContext ctx) =>
    evaluateInterstitial(ctx).allowed;
