import 'package:material_ui/material_ui.dart';

import '../../core/leaderboard_models.dart';
import '../../core/tuning.dart';
import '../../l10n/generated/app_localizations.dart';

/// Mandatory, non-configurable bot disclosure badge (`docs/10` §9.1 & §9.5).
///
/// Intentionally exposes ZERO boolean parameters to hide or disable the label:
/// every Pacer bot row MUST display the bot icon alongside `"Pacer"`.
class PacerBadge extends StatelessWidget {
  const PacerBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final label = l10n?.pacerBadgeLabel ?? Tuning.pacerLabel;
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          key: const Key('pacer_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: scheme.outline.withValues(alpha: 0.8),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.smart_toy_outlined,
                size: 14,
                color: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fail-closed compliance guard (`docs/10` §9.5):
///
/// Verifies that every bot entry in [entries] carries the immutable `'Pacer'`
/// label and naming convention. If any bot fails verification — or if
/// [forceAuditFailure] is active — hides ALL leaderboard rows and renders
/// the localized maintenance notice instead.
class LeagueFailClosedGuard extends StatelessWidget {
  final List<LeaderboardEntry> entries;
  final bool forceAuditFailure;
  final Widget child;
  final Widget? maintenanceFallback;

  const LeagueFailClosedGuard({
    super.key,
    required this.entries,
    required this.child,
    this.forceAuditFailure = false,
    this.maintenanceFallback,
  });

  /// Returns `true` only when every `isBot == true` row is unambiguously
  /// labeled with [Tuning.pacerLabel] and no audit failure is forced.
  static bool verifyAllBotsLabeled(
    List<LeaderboardEntry> entries, {
    bool forceAuditFailure = false,
  }) {
    if (forceAuditFailure) return false;
    for (final entry in entries) {
      if (!entry.isBot) continue;
      if (entry.botLabel != Tuning.pacerLabel) return false;
      if (!entry.displayName.contains(Tuning.pacerLabel)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final passed = verifyAllBotsLabeled(
      entries,
      forceAuditFailure: forceAuditFailure,
    );
    if (passed) {
      return child;
    }
    if (maintenanceFallback != null) {
      return maintenanceFallback!;
    }

    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final notice =
        l10n?.leagueMaintenanceNotice ??
        'League is temporarily unavailable for maintenance. Core gameplay continues normally.';

    return Card(
      key: const Key('league_fail_closed_notice'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.build_circle_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                notice,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
