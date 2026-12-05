import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Privacy-first consent gate shown BEFORE Ad SDK initialization.
///
/// Zero ads are ever rendered or initialized prior to the player's choice.
class ConsentScreen extends StatelessWidget {
  final AppController controller;

  const ConsentScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      key: const Key('consent_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [QuickA11yIconButton(controller: controller)],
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
                          Icon(
                            Icons.privacy_tip_outlined,
                            size: 48,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.consentTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.consentBody,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 24),
                          FilledButton(
                            key: const Key('consent_personalized_button'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: () =>
                                controller.grantConsent(personalized: true),
                            child: Text(
                              l10n.consentAcceptPersonalized,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            key: const Key('consent_non_personalized_button'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: () =>
                                controller.grantConsent(personalized: false),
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
                              body: l10n.consentBody,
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
