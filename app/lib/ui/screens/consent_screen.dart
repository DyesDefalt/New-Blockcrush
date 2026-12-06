import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Privacy-first consent gate shown BEFORE Ad SDK initialization.
///
/// Zero ads are ever rendered or initialized prior to the player's choice.
/// Both consent actions share identical visual prominence (`RT-05`); under-13
/// Child-Safe Mode skips personalized consent entirely (`RT-03`).
class ConsentScreen extends StatefulWidget {
  final AppController controller;

  const ConsentScreen({super.key, required this.controller});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _isBusy = false;

  Future<void> _submitConsent({required bool personalized}) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await widget.controller.grantConsent(personalized: personalized);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final controller = widget.controller;
    final isChild = controller.isChildAccount;

    return Scaffold(
      key: const Key('consent_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            Row(
              children: [
                if (controller.isConsentOpenedFromSettings)
                  IconButton(
                    key: const Key('consent_back_button'),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: l10n.back,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: _isBusy
                        ? null
                        : () => controller.closeConsentToSettings(),
                  ),
                const Spacer(),
                QuickA11yIconButton(controller: controller),
              ],
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ExcludeSemantics(
                            child: Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  'assets/images/kubosnap_logo_mark.png',
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Icon(
                                    isChild
                                        ? Icons.shield_outlined
                                        : Icons.privacy_tip_outlined,
                                    size: 48,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.consentTitle,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (isChild) ...[
                            const SizedBox(height: 10),
                            Center(
                              child: Chip(
                                key: const Key('consent_child_badge'),
                                avatar: ExcludeSemantics(
                                  child: Icon(
                                    Icons.shield_outlined,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                ),
                                label: Text(l10n.ageGateUnder13Badge),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            isChild
                                ? l10n.ageGateChildNotice
                                : l10n.consentBody,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 24),
                          if (!isChild) ...[
                            // RT-05: Identical visual weight for both consent choices.
                            FilledButton.tonal(
                              key: const Key('consent_personalized_button'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(50),
                              ),
                              onPressed: _isBusy
                                  ? null
                                  : () => _submitConsent(personalized: true),
                              child: Text(
                                l10n.consentAcceptPersonalized,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          FilledButton.tonal(
                            key: const Key('consent_non_personalized_button'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: _isBusy
                                ? null
                                : () => _submitConsent(personalized: false),
                            child: Text(
                              l10n.consentUseNonPersonalized,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            key: const Key('consent_privacy_policy_button'),
                            style: TextButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => showLegalDialog(
                              context,
                              title: l10n.settingPrivacyPolicy,
                              body: l10n.privacyPolicySummaryBody,
                              urlLabel: l10n.privacyPolicyUrlLabel,
                            ),
                            child: Text(l10n.settingPrivacyPolicy),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
