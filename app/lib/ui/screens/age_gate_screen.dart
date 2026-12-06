import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Neutral birth-year age-screening gate shown BEFORE Consent & Ad SDK init (`RT-03`).
///
/// Strictly avoids leading copy or default adult pre-selection so COPPA /
/// UU PDP Art. 25 / Google Play Mixed-Audience protections activate honestly
/// for players under 13.
class AgeGateScreen extends StatefulWidget {
  final AppController controller;

  const AgeGateScreen({super.key, required this.controller});

  @override
  State<AgeGateScreen> createState() => _AgeGateScreenState();
}

class _AgeGateScreenState extends State<AgeGateScreen> {
  int? _selectedYear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final currentYear = widget.controller.services.clock.localNow.year;
    final years = List<int>.generate(101, (index) => currentYear - index);
    final isUnder13Selected =
        _selectedYear != null && (currentYear - _selectedYear!) < 13;

    return Scaffold(
      key: const Key('age_gate_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [QuickA11yIconButton(controller: widget.controller)],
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
                                    Icons.cake_outlined,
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
                              l10n.ageGateTitle,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.ageGateBody,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          DropdownButtonFormField<int>(
                            key: const Key('age_gate_year_dropdown'),
                            initialValue: _selectedYear,
                            decoration: InputDecoration(
                              labelText: l10n.ageGatePromptYear,
                              hintText: l10n.ageGateSelectYear,
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                            ),
                            isExpanded: true,
                            items: [
                              for (final year in years)
                                DropdownMenuItem<int>(
                                  value: year,
                                  child: Text(year.toString()),
                                ),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedYear = value;
                              });
                            },
                          ),
                          if (isUnder13Selected) ...[
                            const SizedBox(height: 14),
                            Container(
                              key: const Key('age_gate_child_notice'),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: scheme.outline),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      ExcludeSemantics(
                                        child: Icon(
                                          Icons.shield_outlined,
                                          size: 18,
                                          color: scheme.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          l10n.ageGateUnder13Badge,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    l10n.ageGateChildNotice,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            key: const Key('age_gate_confirm_button'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: _selectedYear == null
                                ? null
                                : () => widget.controller.completeAgeGate(
                                    birthYear: _selectedYear!,
                                  ),
                            child: Text(
                              l10n.ageGateConfirm,
                              textAlign: TextAlign.center,
                            ),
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
