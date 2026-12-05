import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../game/theme_palette.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Settings screen covering Audio/Haptics, Accessibility, Ad Preferences,
/// Language (`id`/`en`), Leaderboard profile controls, and Privacy/Deletion.
class SettingsScreen extends StatelessWidget {
  final AppController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final save = controller.save;
    final settings = save.settings;
    final cb = controller.activeColorblindMode;

    return Scaffold(
      key: const Key('settings_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('settings_back_button'),
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: l10n.back,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => controller.navigateTo(AppRoute.home),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    l10n.settingsTitle,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                QuickA11yIconButton(controller: controller),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  // Audio & Haptics
                  _SettingsSectionTitle(l10n.settingsSectionAudio),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: Text(l10n.settingMusic),
                          value: settings.music,
                          onChanged: (_) => controller.toggleMusic(),
                        ),
                        SwitchListTile(
                          title: Text(l10n.settingSfx),
                          value: settings.sfx,
                          onChanged: (_) => controller.toggleSfx(),
                        ),
                        SwitchListTile(
                          title: Text(l10n.settingHaptics),
                          value: settings.haptics,
                          onChanged: (_) => controller.toggleHaptics(),
                        ),
                      ],
                    ),
                  ),

                  // Accessibility
                  _SettingsSectionTitle(l10n.settingsSectionAccessibility),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile(
                            key: const Key('settings_reduced_motion_switch'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.settingReducedMotion),
                            subtitle: Text(l10n.settingReducedMotionDesc),
                            value: settings.reducedMotion,
                            onChanged: (v) => controller.setReducedMotion(v),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.settingColorblindMode,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: Text(l10n.colorblindOff),
                                selected: cb == ColorblindMode.off,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                                onSelected: (_) => controller.setColorblindMode(
                                  ColorblindMode.off,
                                ),
                              ),
                              ChoiceChip(
                                label: Text(l10n.colorblindSymbols),
                                selected: cb == ColorblindMode.symbols,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                                onSelected: (_) => controller.setColorblindMode(
                                  ColorblindMode.symbols,
                                ),
                              ),
                              ChoiceChip(
                                label: Text(l10n.colorblindHighContrast),
                                selected: cb == ColorblindMode.highContrast,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                                onSelected: (_) => controller.setColorblindMode(
                                  ColorblindMode.highContrast,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Language
                  _SettingsSectionTitle(l10n.settingsSectionLanguage),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            key: const Key('settings_lang_id'),
                            label: Text(l10n.languageIndonesian),
                            selected: settings.language == 'id',
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.setLanguage('id'),
                          ),
                          ChoiceChip(
                            key: const Key('settings_lang_en'),
                            label: Text(l10n.languageEnglish),
                            selected: settings.language == 'en',
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => controller.setLanguage('en'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Ad Preferences
                  _SettingsSectionTitle(l10n.settingsSectionAds),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          key: const Key('settings_disable_rewarded_switch'),
                          title: Text(l10n.settingDisableRewardedAds),
                          subtitle: Text(l10n.settingDisableRewardedAdsDesc),
                          value: settings.disableRewardedAds,
                          onChanged: save.entitlements.removeAds
                              ? (v) => controller.setDisableRewardedAds(v)
                              : null,
                        ),
                        ListTile(
                          leading: const Icon(Icons.privacy_tip_outlined),
                          title: Text(l10n.settingManageAdConsent),
                          onTap: () => controller.openAdConsentOptions(),
                        ),
                        ListTile(
                          leading: const Icon(Icons.restore_rounded),
                          title: Text(l10n.shopRestorePurchases),
                          onTap: () async {
                            await controller.restorePurchases();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(l10n.shopRestoreSuccess)),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Leaderboard Profile
                  _SettingsSectionTitle(l10n.league),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: Text(l10n.leagueEditDisplayName),
                          subtitle: Text(save.leaderboard.displayName),
                          onTap: () => _showNameDialog(context, l10n),
                        ),
                        SwitchListTile(
                          title: Text(l10n.leagueOptOutTitle),
                          subtitle: Text(l10n.leagueOptOutSubtitle),
                          value: save.leaderboard.optOut,
                          onChanged: (v) => controller.setOptOut(v),
                        ),
                      ],
                    ),
                  ),

                  // Privacy & Legal
                  _SettingsSectionTitle(l10n.settingsSectionPrivacy),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: Text(l10n.settingPrivacyPolicy),
                          onTap: () => showLegalDialog(
                            context,
                            title: l10n.settingPrivacyPolicy,
                            body: l10n.consentBody,
                          ),
                        ),
                        ListTile(
                          leading: const Icon(Icons.gavel_rounded),
                          title: Text(l10n.settingTermsOfService),
                          onTap: () => showLegalDialog(
                            context,
                            title: l10n.settingTermsOfService,
                            body: l10n.leagueHowRankingBody,
                          ),
                        ),
                        ListTile(
                          key: const Key('settings_delete_data_tile'),
                          leading: Icon(
                            Icons.delete_forever_rounded,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          title: Text(
                            l10n.settingDeleteMyData,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onTap: () => _confirmDeleteData(context, l10n),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            MenuBannerSlot(controller: controller),
          ],
        ),
      ),
    );
  }

  Future<void> _showNameDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final textController = TextEditingController(
      text: controller.save.leaderboard.displayName,
    );
    String? errorText;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: Text(l10n.leagueEditDisplayName),
            content: SingleChildScrollView(
              child: TextField(
                controller: textController,
                maxLength: Tuning.displayNameMaxLength,
                decoration: InputDecoration(
                  hintText: l10n.leagueDisplayNameHint,
                  errorText: errorText,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () async {
                  final res = await controller.setDisplayName(
                    textController.text,
                  );
                  if (!res.valid) {
                    setState(() {
                      errorText = switch (res.reason) {
                        'EMPTY_NAME' => l10n.nameErrorEmpty,
                        'TOO_LONG' => l10n.nameErrorTooLong,
                        'URL_BLOCKED' => l10n.nameErrorUrlBlocked,
                        'PHONE_BLOCKED' => l10n.nameErrorPhoneBlocked,
                        'INVALID_CHARACTERS' => l10n.nameErrorInvalidChars,
                        _ => l10n.nameErrorBlockedTerm,
                      };
                    });
                    return;
                  }
                  if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.leagueDisplayNameUpdated)),
                    );
                  }
                },
                child: Text(l10n.save),
              ),
            ],
          ),
        );
      },
    );
    textController.dispose();
  }

  Future<void> _confirmDeleteData(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.deleteDataConfirmTitle),
        content: SingleChildScrollView(child: Text(l10n.deleteDataConfirmBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
              foregroundColor: Theme.of(dialogCtx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.deleteDataConfirmButton),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.deleteMyData();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.deleteDataSuccess)));
      }
    }
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  final String title;

  const _SettingsSectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}
