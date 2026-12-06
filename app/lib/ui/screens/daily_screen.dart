import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/pacer_badge.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Daily Challenge screen (UTC+7 date + live reset countdown, 1 scored attempt
/// per day + unlimited practice, streak + free monthly Grace Token, standings).
class DailyScreen extends StatefulWidget {
  final AppController controller;

  const DailyScreen({super.key, required this.controller});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final controller = widget.controller;
    final save = controller.save;
    final completedToday = controller.hasCompletedDailyToday;
    final dailyPage = controller.cachedDailyPage;
    final countdown = formatCountdown(
      controller.timeUntilDailyResetUtc7(),
      locale: localeCode,
    );

    return Scaffold(
      key: const Key('daily_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('daily_back_button'),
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
                      l10n.dailyChallengeTitle,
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
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                KuboStatPill(
                                  icon: Icons.event_rounded,
                                  label: '${controller.dailyDateUtc7} (UTC+7)',
                                ),
                                KuboStatPill(
                                  icon: Icons.timer_outlined,
                                  label: l10n.dailyResetsIn(countdown),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l10n.dailyChallengeSubtitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.dailyScoredAttemptNotice,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                KuboStatPill(
                                  icon: Icons.local_fire_department_rounded,
                                  label: l10n.dailyStreakLabel(
                                    save.daily.streak,
                                  ),
                                  color: const Color(0xFFFB923C),
                                ),
                                KuboStatPill(
                                  icon: Icons.shield_outlined,
                                  label: l10n.graceTokenBadge(
                                    save.daily.graceTokens,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.graceTokenInfo,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (!completedToday)
                      FilledButton.icon(
                        key: const Key('daily_start_scored_button'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(l10n.dailyStartScored),
                        onPressed: () => controller.startDailyRun(scored: true),
                      )
                    else
                      Card(
                        child: ListTile(
                          leading: const ExcludeSemantics(
                            child: Icon(Icons.check_circle_rounded),
                          ),
                          title: Text(l10n.dailyAlreadyCompleted),
                          subtitle: Text(
                            '${l10n.scoreLabel}: ${formatScore(save.daily.lastChallengeScore, locale: localeCode)}',
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      key: const Key('daily_practice_button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.fitness_center_rounded),
                      label: Text(l10n.dailyPracticeUnlimited),
                      onPressed: () => controller.startDailyRun(scored: false),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.dailyPracticeNotice,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),

                    // Daily Standings with Minor/KillSwitch/Fail-Closed protection
                    _buildStandingsCard(context, l10n, controller, dailyPage),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStandingsCard(
    BuildContext context,
    AppLocalizations l10n,
    AppController controller,
    LeaderboardPage? page,
  ) {
    final localeCode = Localizations.localeOf(context).languageCode;
    if (controller.isChildAccount) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.leagueMinorBlockedTitle,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.leagueMinorBlockedBody,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }
    if (!controller.isLeaderboardEnabled) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.leagueMaintenanceTitle,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.leagueMaintenanceBody,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    final rawEntries = page?.entries ?? const <LeaderboardEntry>[];
    final visibleEntries = [
      for (final e in rawEntries)
        if (!controller.blockedUids.contains(e.uid)) e,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.leagueDailyTab,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.retry,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => controller.loadLeaderboard(
                    LeaderboardTab.daily,
                    forceRefresh: true,
                  ),
                ),
              ],
            ),
            if (controller.isOffline || (page?.fromCache ?? false))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l10n.leagueOfflineLastUpdated(
                    formatUtcPlus7Time(
                      page?.fetchedAtUtc ?? controller.services.clock.utcNow,
                    ),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (controller.isLeaderboardLoading && page == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: Text(l10n.leagueLoading)),
                  ],
                ),
              )
            else if (controller.leaderboardError != null && page == null)
              Column(
                children: [
                  Text(l10n.leagueErrorLoad),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(96, 48),
                    ),
                    onPressed: () => controller.loadLeaderboard(
                      LeaderboardTab.daily,
                      forceRefresh: true,
                    ),
                    child: Text(l10n.retry),
                  ),
                ],
              )
            else
              LeagueFailClosedGuard(
                entries: rawEntries,
                forceAuditFailure: controller.forceLeaderboardAuditFailure,
                child: visibleEntries.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(l10n.leagueEmptyCohortFilling),
                      )
                    : Column(
                        children: [
                          for (final entry in visibleEntries.take(100))
                            ListTile(
                              key: Key('daily_row_${entry.uid}'),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Text(
                                '#${entry.rank ?? '-'}',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              title: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    entry.displayName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (entry.isBot) const PacerBadge(),
                                ],
                              ),
                              trailing: Text(
                                formatScore(entry.score, locale: localeCode),
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
