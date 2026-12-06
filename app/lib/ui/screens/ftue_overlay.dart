import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// 3-step interactive FTUE onboarding (`< 30s`, zero ads, zero purchase popups).
///
/// Step 2 embeds the live deterministic practice canvas (`ftuePracticeGame`)
/// playable via drag-and-drop, tap-to-select/tap-to-place, or keyboard cursor (`C1`).
class FtueOverlay extends StatefulWidget {
  final AppController controller;

  const FtueOverlay({super.key, required this.controller});

  @override
  State<FtueOverlay> createState() => _FtueOverlayState();
}

class _FtueOverlayState extends State<FtueOverlay> {
  int _step = 1;
  final FocusNode _ftueBoardFocusNode = FocusNode(debugLabel: 'ftue_board');

  @override
  void initState() {
    super.initState();
    if (widget.controller.ftueRunEngine.tray.isEmpty) {
      widget.controller.startFtuePractice();
    }
  }

  @override
  void dispose() {
    _ftueBoardFocusNode.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step < 3) {
      final nextStep = _step + 1;
      setState(() {
        _step = nextStep;
      });
      if (nextStep == 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _step == 2) {
            _ftueBoardFocusNode.requestFocus();
          }
        });
      }
    } else {
      widget.controller.completeFtue();
    }
  }

  KeyEventResult _handleFtueKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final game = widget.controller.ftuePracticeGame;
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final scheme = Theme.of(context).colorScheme;

    controller.ftuePracticeGame.updatePopupStrings(
      buildLocalizedPopupStrings(l10n),
    );

    return Scaffold(
      key: const Key('ftue_overlay'),
      body: KuboPageContainer(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.ftueStepLabel(_step, 3),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    QuickA11yIconButton(controller: controller),
                    const SizedBox(width: 8),
                    TextButton(
                      key: const Key('ftue_skip_button'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(64, 48),
                      ),
                      onPressed: () => controller.completeFtue(),
                      child: Text(l10n.skip),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _step / 3,
                  semanticsLabel: l10n.ftueStepLabel(_step, 3),
                  borderRadius: BorderRadius.circular(999),
                ),
                const SizedBox(height: 16),
                Expanded(child: _buildStepBody(context, l10n, controller)),
                const SizedBox(height: 12),
                FilledButton(
                  key: Key(
                    _step == 3
                        ? 'ftue_start_playing_button'
                        : 'ftue_next_button',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _nextStep,
                  child: Text(_step == 3 ? l10n.ftueStartPlaying : l10n.next),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStepBody(
    BuildContext context,
    AppLocalizations l10n,
    AppController controller,
  ) {
    final scheme = Theme.of(context).colorScheme;

    if (_step == 1) {
      return SingleChildScrollView(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.touch_app_rounded,
                    size: 64,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.ftueStep1Title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.ftueStep1Body,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_step == 2) {
      final ftueBoardSemantics = buildAccessibleBoardAndTrayLabel(
        l10n,
        controller.ftueRunEngine,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.ftueStep2Title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            controller.ftuePracticeCleared
                ? l10n.ftueStep2Success
                : l10n.ftueStep2Body,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: controller.ftuePracticeCleared
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
              fontWeight: controller.ftuePracticeCleared
                  ? FontWeight.w700
                  : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 1,
            height: 1,
            child: Semantics(
              key: const Key('ftue_live_announcer'),
              container: true,
              liveRegion: true,
              label: controller.ftuePracticeCleared
                  ? l10n.ftueStep2Success
                  : '',
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Focus(
                key: const Key('ftue_keyboard_focus'),
                focusNode: _ftueBoardFocusNode,
                autofocus: true,
                onKeyEvent: _handleFtueKeyEvent,
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) {
                    if (!_ftueBoardFocusNode.hasFocus) {
                      _ftueBoardFocusNode.requestFocus();
                    }
                  },
                  child: Semantics(
                    key: const Key('ftue_board_semantics'),
                    label: ftueBoardSemantics,
                    child: GameWidget(
                      key: const Key('ftue_practice_game_widget'),
                      autofocus: false,
                      game: controller.ftuePracticeGame,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 64,
                  color: controller.palette.comboGold,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  l10n.ftueStep3Title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.ftueStep3Body,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  Chip(label: Text(l10n.comboBadge(3))),
                  Chip(label: Text(l10n.streakBadge(5))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
