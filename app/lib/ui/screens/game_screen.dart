import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/run_state.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';
import 'pause_overlay.dart';
import 'result_screen.dart';

/// Active Gameplay HUD + Flame canvas (`docs/01` §6, ZERO ads ever shown).
class GameScreen extends StatelessWidget {
  final AppController controller;

  const GameScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final engine = controller.runEngine;
    final bestScore = controller.save.player.bestScore > engine.score
        ? controller.save.player.bestScore
        : engine.score;
    final progress = bestScore > 0
        ? (engine.score / bestScore).clamp(0.0, 1.0)
        : 0.0;
    final summary = engine.board.boardSummary;
    final boardSemantics = l10n.semanticsBoardSummary(
      summary.emptyCount,
      summary.occupiedCount,
      summary.fullestRowCount,
    );

    final trayDescriptions = <String>[
      for (var i = 0; i < engine.tray.length; i++)
        engine.tray[i].placed
            ? l10n.semanticsTraySlotEmpty(i + 1)
            : l10n.semanticsTrayPiece(
                i + 1,
                engine.tray[i].piece.id,
                engine.tray[i].piece.cellCount,
              ),
    ];

    final showResultOverlay =
        engine.phase == RunPhase.rescueOffer || engine.phase == RunPhase.result;

    return Scaffold(
      key: const Key('game_screen'),
      backgroundColor: controller.palette.canvasBackground,
      body: Stack(
        children: [
          KuboPageContainer(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top HUD: tabular score, best score, Quick A11y & Pause (>= 48dp)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Semantics(
                        label: l10n.semanticsScoreSummary(
                          engine.score,
                          bestScore,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  formatScore(engine.score),
                                  key: const Key('game_hud_score'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                Text(
                                  '${l10n.bestScoreLabel}: ${formatScore(bestScore)}',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            // Personal-best hairline progress bar
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                minHeight: 3,
                                value: progress,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    QuickA11yIconButton(controller: controller),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const Key('game_pause_button'),
                      icon: const Icon(Icons.pause_rounded),
                      tooltip: l10n.pause,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => controller.pauseGame(),
                    ),
                  ],
                ),

                // Separate COMBO and STREAK chips
                if (engine.combo >= 2 ||
                    engine.streak >= 1 ||
                    engine.mode != GameMode.classic)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (engine.mode == GameMode.dailyScored)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(l10n.dailyChallenge),
                          )
                        else if (engine.mode == GameMode.dailyPractice)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(l10n.practiceMode),
                          ),
                        if (engine.combo >= 2)
                          Chip(
                            key: const Key('game_combo_chip'),
                            visualDensity: VisualDensity.compact,
                            label: Text(l10n.comboBadge(engine.combo)),
                          ),
                        if (engine.streak >= 1)
                          Chip(
                            key: const Key('game_streak_chip'),
                            visualDensity: VisualDensity.compact,
                            label: Text(l10n.streakBadge(engine.streak)),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),

                // Live Semantics summary + Flame GameWidget (ZERO ads!)
                Expanded(
                  child: Semantics(
                    key: const Key('game_board_semantics'),
                    label: '$boardSemantics. ${trayDescriptions.join('. ')}',
                    liveRegion: true,
                    child: GameWidget(
                      key: const Key('kubosnap_game_widget'),
                      game: controller.game,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (controller.isPaused) PauseOverlay(controller: controller),
          if (showResultOverlay) ResultScreen(controller: controller),
        ],
      ),
    );
  }
}
