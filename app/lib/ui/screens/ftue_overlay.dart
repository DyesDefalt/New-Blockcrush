import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// 3-step interactive FTUE onboarding (`< 30s`, zero ads, zero purchase popups).
///
/// Step 2 embeds the live deterministic practice canvas (`ftuePracticeGame`)
/// where dragging the 1x3 horizontal block onto row 0 immediately clears a line.
class FtueOverlay extends StatefulWidget {
  final AppController controller;

  const FtueOverlay({super.key, required this.controller});

  @override
  State<FtueOverlay> createState() => _FtueOverlayState();
}

class _FtueOverlayState extends State<FtueOverlay> {
  int _step = 1;

  @override
  void initState() {
    super.initState();
    if (widget.controller.ftueRunEngine.tray.isEmpty) {
      widget.controller.startFtuePractice();
    }
  }

  void _nextStep() {
    if (_step < 3) {
      setState(() {
        _step++;
      });
    } else {
      widget.controller.completeFtue();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final scheme = Theme.of(context).colorScheme;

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
                Icon(Icons.touch_app_rounded, size: 64, color: scheme.primary),
                const SizedBox(height: 16),
                Text(
                  l10n.ftueStep1Title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.ftueStep2Title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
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
          const SizedBox(height: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: GameWidget(
                key: const Key('ftue_practice_game_widget'),
                game: controller.ftuePracticeGame,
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
              Icon(
                Icons.auto_awesome_rounded,
                size: 64,
                color: controller.palette.comboGold,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.ftueStep3Title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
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
