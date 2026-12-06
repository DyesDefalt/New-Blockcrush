import 'package:material_ui/material_ui.dart';

import '../../core/run_state.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';

/// Post-run Rescue Offer (`Watch Ad (~30s)` + `Use 250 Coins` + `Decline`)
/// and Final Result summary overlay (`docs/01` §3.6 & `docs/02` §2.3).
class ResultScreen extends StatefulWidget {
  final AppController controller;

  const ResultScreen({super.key, required this.controller});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _isBusy = false;

  Future<void> _runGuarded(Future<void> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final engine = controller.runEngine;
    final isRescuePhase = engine.phase == RunPhase.rescueOffer;

    return Positioned.fill(
      child: BlockSemantics(
        child: FocusScope(
          autofocus: true,
          child: Material(
            key: const Key('result_screen'),
            color: Colors.black.withValues(alpha: 0.78),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: isRescuePhase
                            ? _buildRescueOffer(context, l10n, controller)
                            : _buildFinalResult(context, l10n, controller),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRescueOffer(
    BuildContext context,
    AppLocalizations l10n,
    AppController controller,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final coinCost = controller.rescueCoinCost;
    final hasEnoughCoins = controller.save.player.coins >= coinCost;
    final capReached = controller.isRewardedDailyCapReached;

    return Column(
      key: const Key('rescue_offer_panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Icon(
            Icons.health_and_safety_rounded,
            size: 48,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            l10n.rescueTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.rescueSubtitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        Center(
          child: KuboStatPill(
            icon: Icons.monetization_on_rounded,
            label: l10n.coinsWithLabel(controller.save.player.coins),
            color: controller.palette.comboGold,
          ),
        ),
        const SizedBox(height: 20),
        if (controller.shouldShowRewardedAdButtons) ...[
          if (capReached)
            Container(
              key: const Key('rescue_rewarded_cap_notice'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outline),
              ),
              child: Text(
                l10n.rewardedDailyCapReached,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            FilledButton.icon(
              key: const Key('rescue_watch_ad_button'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(Icons.ondemand_video_rounded),
              label: Text(l10n.rescueWatchAd),
              onPressed: _isBusy
                  ? null
                  : () => _runGuarded(() async {
                      final ok = await controller.rescueWithAd();
                      if (!ok && context.mounted) {
                        final msg = controller.isRewardedDailyCapReached
                            ? l10n.rewardedDailyCapReached
                            : l10n.adUnavailable;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(content: Text(msg)));
                      }
                    }),
            ),
          const SizedBox(height: 10),
        ],
        FilledButton.tonalIcon(
          key: const Key('rescue_use_coins_button'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.monetization_on_rounded),
          label: Text(l10n.rescueUseCoinsAmount(coinCost)),
          onPressed: _isBusy
              ? null
              : hasEnoughCoins
              ? () => _runGuarded(() async {
                  await controller.rescueWithCoins();
                })
              : () {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(content: Text(l10n.shopInsufficientCoins)),
                    );
                },
        ),
        const SizedBox(height: 10),
        TextButton(
          key: const Key('rescue_decline_button'),
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: _isBusy
              ? null
              : () => _runGuarded(() => controller.declineRescue()),
          child: Text(l10n.rescueNoThanks),
        ),
      ],
    );
  }

  Widget _buildFinalResult(
    BuildContext context,
    AppLocalizations l10n,
    AppController controller,
  ) {
    final engine = controller.runEngine;
    final scheme = Theme.of(context).colorScheme;
    final localeCode = Localizations.localeOf(context).languageCode;
    final showDoubleCoinsSection =
        controller.runCoinsJustEarned > 0 &&
        !controller.doubleCoinsClaimedThisRun &&
        controller.shouldShowRewardedAdButtons;
    final capReached = controller.isRewardedDailyCapReached;

    return Column(
      key: const Key('final_result_panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.gameOverTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        if (controller.isNewBestThisRun) ...[
          const SizedBox(height: 8),
          Center(
            child: Chip(
              key: const Key('result_new_best_badge'),
              avatar: ExcludeSemantics(
                child: Icon(
                  Icons.star_rounded,
                  color: controller.palette.comboGold,
                ),
              ),
              label: Text(l10n.newBestBadge),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Semantics(
          label:
              '${l10n.finalScoreLabel}: ${formatScore(engine.score, locale: localeCode)}',
          child: ExcludeSemantics(
            child: Column(
              children: [
                Text(
                  l10n.finalScoreLabel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                Text(
                  formatScore(engine.score, locale: localeCode),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            KuboStatPill(
              icon: Icons.view_week_rounded,
              label: l10n.linesClearedCount(engine.linesCleared),
            ),
            KuboStatPill(
              icon: Icons.bolt_rounded,
              label: '${l10n.maxComboLabel}: x${engine.maxCombo}',
            ),
            KuboStatPill(
              icon: Icons.local_fire_department_rounded,
              label: '${l10n.maxStreakLabel}: ${engine.maxStreak}',
            ),
            if (controller.runCoinsJustEarned > 0)
              KuboStatPill(
                icon: Icons.monetization_on_rounded,
                label: l10n.coinsEarned(controller.runCoinsJustEarned),
                color: controller.palette.comboGold,
              ),
            if (controller.runXpJustEarned > 0)
              KuboStatPill(
                icon: Icons.trending_up_rounded,
                label: l10n.xpGain(controller.runXpJustEarned),
              ),
          ],
        ),
        if (controller.runLevelsGained > 0) ...[
          const SizedBox(height: 10),
          Text(
            l10n.levelUpTitle(controller.save.player.level),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700),
          ),
        ],
        if (showDoubleCoinsSection) ...[
          const SizedBox(height: 16),
          if (capReached)
            Container(
              key: const Key('result_rewarded_cap_notice'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outline),
              ),
              child: Text(
                l10n.rewardedDailyCapReached,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            OutlinedButton.icon(
              key: const Key('result_double_coins_button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.ondemand_video_rounded),
              label: Text(
                l10n.doubleCoinsAdLabel(controller.runCoinsJustEarned),
                textAlign: TextAlign.center,
              ),
              onPressed: _isBusy
                  ? null
                  : () => _runGuarded(() async {
                      final ok = await controller.claimDoubleCoins();
                      if (!context.mounted) return;
                      final msg = ok
                          ? l10n.coinsEarned(controller.runCoinsJustEarned)
                          : (controller.isRewardedDailyCapReached
                                ? l10n.rewardedDailyCapReached
                                : l10n.adUnavailable);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text(msg)));
                    }),
            ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('result_play_again_button'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.replay_rounded),
          label: Text(l10n.playAgain),
          onPressed: _isBusy
              ? null
              : () => _runGuarded(() => controller.leaveResultToPlayAgain()),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const Key('result_home_button'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.home_rounded),
          label: Text(l10n.home),
          onPressed: _isBusy
              ? null
              : () => _runGuarded(() => controller.leaveResultToHome()),
        ),
      ],
    );
  }
}
