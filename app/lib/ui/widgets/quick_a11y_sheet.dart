import 'package:material_ui/material_ui.dart';

import '../../game/theme_palette.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';

/// Persistent >= 48x48dp header button so Reduced Motion and Colorblind Mode
/// are reachable in <= 2 taps from ANY screen (`docs/01` §8).
class QuickA11yIconButton extends StatelessWidget {
  final AppController controller;
  final VoidCallback? onSheetOpened;
  final VoidCallback? onSheetClosed;

  const QuickA11yIconButton({
    super.key,
    required this.controller,
    this.onSheetOpened,
    this.onSheetClosed,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      key: const Key('quick_a11y_button'),
      icon: const Icon(Icons.accessibility_new_rounded),
      tooltip: l10n.quickA11yButtonLabel,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () async {
        onSheetOpened?.call();
        try {
          await showQuickA11ySheet(context, controller);
        } finally {
          onSheetClosed?.call();
        }
      },
    );
  }
}

/// Opens the accessible Quick Accessibility bottom sheet (`<= 2 taps` to
/// toggle Reduced Motion, Colorblind Mode, and quick audio/haptics).
Future<void> showQuickA11ySheet(
  BuildContext context,
  AppController controller,
) async {
  final wasGameActive =
      controller.activeRoute == AppRoute.game && !controller.game.paused;
  if (wasGameActive) {
    controller.game.cancelActiveDrag();
    controller.game.pauseEngine();
  }
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final l10n = AppLocalizations.of(context);
              final cb = controller.activeColorblindMode;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const ExcludeSemantics(
                          child: Icon(Icons.accessibility_new_rounded),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              l10n.quickA11yTitle,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ),
                        IconButton(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          tooltip: l10n.close,
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      key: const Key('quick_a11y_reduced_motion_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.settingReducedMotion),
                      subtitle: Text(l10n.settingReducedMotionDesc),
                      value: controller.save.settings.reducedMotion,
                      onChanged: (value) => controller.setReducedMotion(value),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.settingColorblindMode,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 48,
                          ),
                          child: ChoiceChip(
                            key: const Key('quick_a11y_cb_off'),
                            label: Text(l10n.colorblindOff),
                            selected: cb == ColorblindMode.off,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.setColorblindMode(
                              ColorblindMode.off,
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 48,
                          ),
                          child: ChoiceChip(
                            key: const Key('quick_a11y_cb_symbols'),
                            label: Text(l10n.colorblindSymbols),
                            selected: cb == ColorblindMode.symbols,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.setColorblindMode(
                              ColorblindMode.symbols,
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 48,
                          ),
                          child: ChoiceChip(
                            key: const Key('quick_a11y_cb_high_contrast'),
                            label: Text(l10n.colorblindHighContrast),
                            selected: cb == ColorblindMode.highContrast,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.setColorblindMode(
                              ColorblindMode.highContrast,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 48,
                          ),
                          child: FilterChip(
                            label: Text(l10n.settingMusic),
                            avatar: ExcludeSemantics(
                              child: Icon(
                                controller.save.settings.music
                                    ? Icons.music_note_rounded
                                    : Icons.music_off_rounded,
                                size: 18,
                              ),
                            ),
                            selected: controller.save.settings.music,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.toggleMusic(),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 48,
                          ),
                          child: FilterChip(
                            label: Text(l10n.settingSfx),
                            avatar: ExcludeSemantics(
                              child: Icon(
                                controller.save.settings.sfx
                                    ? Icons.volume_up_rounded
                                    : Icons.volume_off_rounded,
                                size: 18,
                              ),
                            ),
                            selected: controller.save.settings.sfx,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.toggleSfx(),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 48,
                          ),
                          child: FilterChip(
                            label: Text(l10n.settingHaptics),
                            avatar: const ExcludeSemantics(
                              child: Icon(Icons.vibration_rounded, size: 18),
                            ),
                            selected: controller.save.settings.haptics,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.toggleHaptics(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  } finally {
    if (wasGameActive &&
        controller.activeRoute == AppRoute.game &&
        !controller.isPaused &&
        controller.game.paused) {
      controller.game.resumeEngine();
    }
  }
}
