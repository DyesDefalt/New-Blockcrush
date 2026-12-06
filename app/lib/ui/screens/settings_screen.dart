import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../game/theme_palette.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Settings screen covering Audio/Haptics, Accessibility, Ad Preferences,
/// Language (`id`/`en`), Leaderboard profile controls, Open Source Licenses,
/// About/Support ID, and Privacy/Deletion.
class SettingsScreen extends StatelessWidget {
  final AppController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final save = controller.save;
    final settings = save.settings;
    final cb = controller.activeColorblindMode;
    final isChild = controller.isChildAccount;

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
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.settingsTitle,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                QuickA11yIconButton(controller: controller),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  if (isChild)
                    Card(
                      key: const Key('settings_child_safe_banner'),
                      child: ListTile(
                        leading: ExcludeSemantics(
                          child: Icon(
                            Icons.shield_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        title: Text(l10n.ageGateUnder13Badge),
                        subtitle: Text(l10n.ageGateChildNotice),
                      ),
                    ),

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

                  // Language
                  _SettingsSectionTitle(l10n.settingsSectionLanguage),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 64,
                              minHeight: 48,
                            ),
                            child: ChoiceChip(
                              key: const Key('settings_lang_id'),
                              label: Text(l10n.languageIndonesian),
                              selected: settings.language == 'id',
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (_) => controller.setLanguage('id'),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 64,
                              minHeight: 48,
                            ),
                            child: ChoiceChip(
                              key: const Key('settings_lang_en'),
                              label: Text(l10n.languageEnglish),
                              selected: settings.language == 'en',
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (_) => controller.setLanguage('en'),
                            ),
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
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.privacy_tip_outlined),
                          ),
                          title: Text(l10n.settingManageAdConsent),
                          onTap: () => controller.openAdConsentOptions(),
                        ),
                        ListTile(
                          key: const Key('settings_restore_purchases_tile'),
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.restore_rounded),
                          ),
                          title: Text(l10n.shopRestorePurchases),
                          onTap: () async {
                            final restored = await controller
                                .restorePurchases();
                            if (!context.mounted) return;
                            final count = restored
                                .where(
                                  (r) =>
                                      r.status == IapPurchaseStatus.purchased,
                                )
                                .length;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  count > 0
                                      ? l10n.shopRestoreCount(count)
                                      : l10n.shopRestoreNoneFound,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Leaderboard Profile (disabled for under-13 Child-Safe Mode, RT-03)
                  if (!isChild) ...[
                    _SettingsSectionTitle(l10n.league),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const ExcludeSemantics(
                              child: Icon(Icons.badge_outlined),
                            ),
                            title: Text(l10n.leagueEditDisplayName),
                            subtitle: Text(save.leaderboard.displayName),
                            onTap: () => _showNameDialog(context, l10n),
                          ),
                          SwitchListTile(
                            key: const Key('settings_opt_out_switch'),
                            title: Text(l10n.leagueOptOutTitle),
                            subtitle: Text(l10n.leagueOptOutSubtitle),
                            value: save.leaderboard.optOut,
                            onChanged: (v) async {
                              final ok = await controller.setOptOut(v);
                              if (!ok && context.mounted) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(l10n.settingsOptOutFailed),
                                    ),
                                  );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Privacy, Legal, Open Source Licenses & Support ID (RT-09, RT-04)
                  _SettingsSectionTitle(l10n.settingsSectionPrivacy),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          key: const Key('settings_privacy_policy_tile'),
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.description_outlined),
                          ),
                          title: Text(l10n.settingPrivacyPolicy),
                          onTap: () => showLegalDialog(
                            context,
                            title: l10n.settingPrivacyPolicy,
                            body: l10n.privacyPolicySummaryBody,
                            urlLabel: l10n.privacyPolicyUrlLabel,
                          ),
                        ),
                        ListTile(
                          key: const Key('settings_terms_of_service_tile'),
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.gavel_rounded),
                          ),
                          title: Text(l10n.settingTermsOfService),
                          onTap: () => showLegalDialog(
                            context,
                            title: l10n.settingTermsOfService,
                            body: l10n.termsOfServiceSummaryBody,
                            urlLabel: l10n.termsOfServiceUrlLabel,
                          ),
                        ),
                        ListTile(
                          key: const Key('settings_licenses_tile'),
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.article_outlined),
                          ),
                          title: Text(l10n.settingsLicensesTitle),
                          subtitle: Text(l10n.settingsLicensesSubtitle),
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: l10n.appTitle,
                            applicationVersion: '1.0.0',
                          ),
                        ),
                        ListTile(
                          key: const Key('settings_about_tile'),
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.info_outline_rounded),
                          ),
                          title: Text(l10n.settingsAboutTitle),
                          subtitle: Text(
                            'v1.0.0 • ${controller.supportId}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _showAboutSupportDialog(context, l10n),
                        ),
                        ListTile(
                          key: const Key('settings_delete_data_tile'),
                          leading: ExcludeSemantics(
                            child: Icon(
                              Icons.delete_forever_rounded,
                              color: Theme.of(context).colorScheme.error,
                            ),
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

  Future<void> _showAboutSupportDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final supportId = controller.supportId;
    final messenger = ScaffoldMessenger.of(context);
    final copied = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Semantics(header: true, child: Text(l10n.settingsAboutTitle)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${l10n.appTitle} v1.0.0',
                style: Theme.of(dialogCtx).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.settingsSupportIdLabel,
                style: Theme.of(dialogCtx).textTheme.labelMedium,
              ),
              const SizedBox(height: 4),
              SelectableText(
                supportId,
                key: const Key('settings_support_id_value'),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton.tonal(
            key: const Key('settings_copy_support_id_button'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () {
              unawaited(
                Clipboard.setData(ClipboardData(text: supportId))
                    .catchError((Object _) {}),
              );
              if (dialogCtx.mounted) {
                Navigator.of(dialogCtx).pop(true);
              }
            },
            child: Text(l10n.settingsCopyId),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
    if (copied == true) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.settingsCopiedSupportId)));
    }
  }

  Future<void> _showNameDialog(BuildContext context, AppLocalizations l10n) {
    final messenger = ScaffoldMessenger.of(context);
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => _SettingsDisplayNameDialog(
        controller: controller,
        onUpdated: () {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(l10n.leagueDisplayNameUpdated)),
            );
        },
      ),
    );
  }

  Future<void> _confirmDeleteData(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Semantics(
          header: true,
          child: Text(l10n.deleteDataConfirmTitle),
        ),
        content: SingleChildScrollView(child: Text(l10n.deleteDataConfirmBody)),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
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
      final deleted = await controller.deleteMyData();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                deleted ? l10n.deleteDataSuccess : l10n.settingsDeleteFailed,
              ),
            ),
          );
      }
    }
  }
}

class _SettingsDisplayNameDialog extends StatefulWidget {
  final AppController controller;
  final VoidCallback onUpdated;

  const _SettingsDisplayNameDialog({
    required this.controller,
    required this.onUpdated,
  });

  @override
  State<_SettingsDisplayNameDialog> createState() =>
      _SettingsDisplayNameDialogState();
}

class _SettingsDisplayNameDialogState
    extends State<_SettingsDisplayNameDialog> {
  late final TextEditingController _textController;
  String? _errorText;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: widget.controller.save.leaderboard.displayName,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Semantics(header: true, child: Text(l10n.leagueEditDisplayName)),
      content: SingleChildScrollView(
        child: TextField(
          controller: _textController,
          maxLength: Tuning.displayNameMaxLength,
          decoration: InputDecoration(
            hintText: l10n.leagueDisplayNameHint,
            errorText: _errorText,
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: _isSaving
              ? null
              : () async {
                  setState(() => _isSaving = true);
                  final res = await widget.controller.setDisplayName(
                    _textController.text,
                  );
                  if (!res.valid) {
                    if (mounted) {
                      setState(() {
                        _isSaving = false;
                        _errorText = switch (res.reason) {
                          'EMPTY_NAME' => l10n.nameErrorEmpty,
                          'TOO_LONG' => l10n.nameErrorTooLong,
                          'URL_BLOCKED' => l10n.nameErrorUrlBlocked,
                          'PHONE_BLOCKED' => l10n.nameErrorPhoneBlocked,
                          'INVALID_CHARACTERS' => l10n.nameErrorInvalidChars,
                          'SERVER_ERROR' => l10n.settingsDisplayNameFailed,
                          _ => l10n.nameErrorBlockedTerm,
                        };
                      });
                    }
                    return;
                  }
                  if (context.mounted) Navigator.of(context).pop();
                  widget.onUpdated();
                },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  final String title;

  const _SettingsSectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
