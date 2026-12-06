import 'package:material_ui/material_ui.dart';

import '../../game/theme_palette.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/quick_a11y_sheet.dart';

/// In-run Pause overlay with Resume, confirmed Restart/Quit, and inline
/// audio, haptics, Reduced Motion, and Colorblind Mode controls.
class PauseOverlay extends StatelessWidget {
  final AppController controller;

  const PauseOverlay({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = controller.save.settings;
    final cb = controller.activeColorblindMode;

    return Positioned.fill(
      child: BlockSemantics(
        child: FocusScope(
          autofocus: true,
          child: Material(
            key: const Key('pause_overlay'),
            color: Colors.black.withValues(alpha: 0.72),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Semantics(
                                    header: true,
                                    child: Text(
                                      l10n.paused,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ),
                                QuickA11yIconButton(controller: controller),
                              ],
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              key: const Key('pause_resume_button'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(50),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: Text(l10n.resume),
                              onPressed: () => controller.resumeGame(),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              key: const Key('pause_restart_button'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(l10n.restart),
                              onPressed: () => _confirmRestart(context, l10n),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              key: const Key('pause_quit_button'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              icon: const Icon(Icons.exit_to_app_rounded),
                              label: Text(l10n.quit),
                              onPressed: () => _confirmQuit(context, l10n),
                            ),
                            const Divider(height: 24),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.settingMusic),
                              value: settings.music,
                              onChanged: (_) => controller.toggleMusic(),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.settingSfx),
                              value: settings.sfx,
                              onChanged: (_) => controller.toggleSfx(),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.settingHaptics),
                              value: settings.haptics,
                              onChanged: (_) => controller.toggleHaptics(),
                            ),
                            SwitchListTile(
                              key: const Key('pause_reduced_motion_switch'),
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.settingReducedMotion),
                              value: settings.reducedMotion,
                              onChanged: (v) => controller.setReducedMotion(v),
                            ),
                            const SizedBox(height: 8),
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
                                    label: Text(l10n.colorblindOff),
                                    selected: cb == ColorblindMode.off,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                    onSelected: (_) => controller
                                        .setColorblindMode(ColorblindMode.off),
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 56,
                                    minHeight: 48,
                                  ),
                                  child: ChoiceChip(
                                    label: Text(l10n.colorblindSymbols),
                                    selected: cb == ColorblindMode.symbols,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                    onSelected: (_) =>
                                        controller.setColorblindMode(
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
                                    label: Text(l10n.colorblindHighContrast),
                                    selected: cb == ColorblindMode.highContrast,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                    onSelected: (_) =>
                                        controller.setColorblindMode(
                                          ColorblindMode.highContrast,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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

  Future<void> _confirmRestart(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.restart),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      controller.restartGame();
    }
  }

  Future<void> _confirmQuit(BuildContext context, AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.quit),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.quitGame();
    }
  }
}
