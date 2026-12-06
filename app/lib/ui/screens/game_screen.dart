import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/run_state.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';
import 'pause_overlay.dart';
import 'result_screen.dart';

/// Active Gameplay HUD + Flame canvas (`docs/01` §6, ZERO ads ever shown).
class GameScreen extends StatefulWidget {
  final AppController controller;

  const GameScreen({super.key, required this.controller});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final FocusNode _boardFocusNode = FocusNode(debugLabel: 'kubosnap_board');

  bool _isModalSheetOpen = false;
  String _liveAnnouncement = '';
  int _lastPlacementsCount = 0;
  int _lastLinesCleared = 0;
  RunPhase _lastPhase = RunPhase.idle;

  @override
  void initState() {
    super.initState();
    final engine = widget.controller.runEngine;
    _lastPlacementsCount = engine.placementsCount;
    _lastLinesCleared = engine.linesCleared;
    _lastPhase = engine.phase;
  }

  @override
  void dispose() {
    _boardFocusNode.dispose();
    super.dispose();
  }

  KeyEventResult _handleBoardKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final game = widget.controller.game;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowUp) {
      game.moveCursor(0, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      game.moveCursor(0, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      game.moveCursor(-1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      game.moveCursor(1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      game.selectTraySlot(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      game.selectTraySlot(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      game.selectTraySlot(2);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab &&
        !HardwareKeyboard.instance.isShiftPressed &&
        (game.isKeyboardCursorActive || game.selectedSlotIndex != null)) {
      game.cycleSelectedTraySlot();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (game.selectedSlotIndex == null) {
        game.selectTraySlot(0);
      } else {
        game.placeSelectedAtCursor();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      game.clearSelection();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _syncLiveAnnouncement(AppLocalizations l10n, RunEngine engine) {
    if (engine.phase != _lastPhase) {
      if (engine.phase == RunPhase.rescueOffer) {
        _liveAnnouncement = l10n.rescueTitle;
      } else if (engine.phase == RunPhase.result) {
        _liveAnnouncement = l10n.gameOverTitle;
      } else if (engine.phase == RunPhase.awaitingPlacement &&
          _lastPhase == RunPhase.rescueOffer) {
        _liveAnnouncement = l10n.resume;
      }
      _lastPhase = engine.phase;
    }

    if (engine.placementsCount != _lastPlacementsCount ||
        engine.linesCleared != _lastLinesCleared) {
      final deltaLines = engine.linesCleared - _lastLinesCleared;
      if (deltaLines > 0) {
        if (engine.combo >= 2) {
          _liveAnnouncement =
              '${l10n.linesClearedCount(deltaLines)}, ${l10n.comboBadge(engine.combo)}';
        } else {
          _liveAnnouncement = l10n.linesClearedCount(deltaLines);
        }
      } else if (engine.placementsCount > _lastPlacementsCount) {
        _liveAnnouncement = l10n.a11yPiecePlaced;
      }
      _lastPlacementsCount = engine.placementsCount;
      _lastLinesCleared = engine.linesCleared;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final controller = widget.controller;
    final engine = controller.runEngine;

    // RT-16: Keep Flame canvas popups synced to the active AppLocalizations.
    controller.game.updatePopupStrings(buildLocalizedPopupStrings(l10n));
    _syncLiveAnnouncement(l10n, engine);

    final bestScore = controller.save.player.bestScore > engine.score
        ? controller.save.player.bestScore
        : engine.score;
    final progress = bestScore > 0
        ? (engine.score / bestScore).clamp(0.0, 1.0)
        : 0.0;
    final boardAndTraySemantics = buildAccessibleBoardAndTrayLabel(
      l10n,
      engine,
    );

    final showResultOverlay =
        engine.phase == RunPhase.rescueOffer || engine.phase == RunPhase.result;
    final isModalOpen =
        controller.isPaused || showResultOverlay || _isModalSheetOpen;
    // Pause Flame game engine only for Pause or Quick A11y sheet so the 300ms
    // game-over desaturation ramp animates smoothly on the canvas behind Result.
    final shouldPauseEngine = controller.isPaused || _isModalSheetOpen;
    if (shouldPauseEngine && !controller.game.paused) {
      controller.game.pauseEngine();
    } else if (!shouldPauseEngine && controller.game.paused) {
      controller.game.resumeEngine();
    }

    return Scaffold(
      key: const Key('game_screen'),
      backgroundColor: controller.palette.canvasBackground,
      body: Stack(
        children: [
          // C2: Background semantics & keyboard focus excluded while modal is open.
          ExcludeSemantics(
            excluding: isModalOpen,
            child: FocusScope(
              canRequestFocus: !isModalOpen,
              child: KuboPageContainer(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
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
                            child: ExcludeSemantics(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        formatScore(
                                          engine.score,
                                          locale: localeCode,
                                        ),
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
                                        '${l10n.bestScoreLabel}: ${formatScore(bestScore, locale: localeCode)}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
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
                        ),
                        const SizedBox(width: 8),
                        QuickA11yIconButton(
                          controller: controller,
                          onSheetOpened: () {
                            if (mounted) {
                              setState(() => _isModalSheetOpen = true);
                            }
                          },
                          onSheetClosed: () {
                            if (mounted) {
                              setState(() => _isModalSheetOpen = false);
                            }
                          },
                        ),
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

                    // H2: Dedicated compact live-region announcer solely for key events.
                    SizedBox(
                      width: 1,
                      height: 1,
                      child: Semantics(
                        key: const Key('game_live_announcer'),
                        container: true,
                        liveRegion: true,
                        label: _liveAnnouncement,
                      ),
                    ),

                    // C1 & H2: Non-live board semantics + keyboard focus + autofocus: false GameWidget
                    Expanded(
                      child: Focus(
                        key: const Key('game_keyboard_focus'),
                        focusNode: _boardFocusNode,
                        autofocus: true,
                        onKeyEvent: _handleBoardKeyEvent,
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: (_) {
                            if (!isModalOpen && !_boardFocusNode.hasFocus) {
                              _boardFocusNode.requestFocus();
                            }
                          },
                          child: Semantics(
                            key: const Key('game_board_semantics'),
                            label: boardAndTraySemantics,
                            child: GameWidget(
                              key: const Key('kubosnap_game_widget'),
                              autofocus: false,
                              game: controller.game,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (controller.isPaused) PauseOverlay(controller: controller),
          if (showResultOverlay) ResultScreen(controller: controller),
        ],
      ),
    );
  }
}
