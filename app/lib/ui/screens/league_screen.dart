import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/pacer_badge.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Weekly League, Daily Rank, and Friends Leaderboard screen (`docs/10`).
///
/// Compliance invariants:
/// - ZERO ads ever displayed on this screen.
/// - Every `isBot == true` entry displays [PacerBadge] (non-removable).
/// - Wrapped in [LeagueFailClosedGuard] so any labeling failure hides all rows
///   and shows [AppLocalizations.leagueMaintenanceNotice].
class LeagueScreen extends StatelessWidget {
  final AppController controller;

  const LeagueScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isChild = controller.isChildAccount;
    final isEnabled = controller.isLeaderboardEnabled;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        key: const Key('league_screen'),
        body: KuboPageContainer(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    key: const Key('league_back_button'),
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
                        l10n.league,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('league_info_button'),
                    icon: const Icon(Icons.info_outline_rounded),
                    tooltip: l10n.leagueHowRankingWorks,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () => _showHowRankingWorks(context, l10n),
                  ),
                  const SizedBox(width: 4),
                  QuickA11yIconButton(controller: controller),
                ],
              ),
              if (isChild)
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Card(
                        key: const Key('league_minor_blocked_card'),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.shield_outlined,
                                  size: 48,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Chip(label: Text(l10n.ageGateUnder13Badge)),
                              const SizedBox(height: 12),
                              Semantics(
                                header: true,
                                child: Text(
                                  l10n.leagueMinorBlockedTitle,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.leagueMinorBlockedBody,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (!isEnabled)
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Card(
                        key: const Key('league_maintenance_kill_switch_card'),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.build_circle_outlined,
                                  size: 48,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Semantics(
                                header: true,
                                child: Text(
                                  l10n.leagueMaintenanceTitle,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.leagueMaintenanceBody,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else ...[
                // M1: Scrollable TabBar prevents overflow at 1.5x text scale on 320dp screens.
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  onTap: (index) {
                    if (index == 0) {
                      controller.loadLeaderboard(LeaderboardTab.league);
                    } else if (index == 1) {
                      controller.loadLeaderboard(LeaderboardTab.daily);
                    }
                  },
                  tabs: [
                    Tab(text: l10n.leagueWeeklyTab),
                    Tab(text: l10n.leagueDailyTab),
                    Tab(text: l10n.leagueFriendsTab),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    children: [
                      _WeeklyLeagueTab(controller: controller),
                      _DailyRankTab(controller: controller),
                      _FriendsTab(),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showHowRankingWorks(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Semantics(header: true, child: Text(l10n.leagueHowRankingWorks)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.leagueHowRankingBody),
              const SizedBox(height: 12),
              Text(l10n.pacerDisclosureNote),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }
}

class _WeeklyLeagueTab extends StatefulWidget {
  final AppController controller;

  const _WeeklyLeagueTab({required this.controller});

  @override
  State<_WeeklyLeagueTab> createState() => _WeeklyLeagueTabState();
}

class _WeeklyLeagueTabState extends State<_WeeklyLeagueTab> {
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
    final page = controller.cachedLeaguePage;
    final rawEntries = page?.entries ?? const <LeaderboardEntry>[];
    final tier =
        controller.seasonState?.tier ??
        LeagueTier.fromWireName(controller.save.leaderboard.tier);
    final countdown = formatCountdown(
      controller.timeUntilSeasonEnd(),
      locale: localeCode,
    );

    final visibleEntries = [
      for (final e in rawEntries)
        if (!controller.blockedUids.contains(e.uid)) e,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              // Tier & season countdown card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          KuboStatPill(
                            icon: Icons.shield_rounded,
                            label: localizedTierName(l10n, tier),
                            color: tierAccentColor(tier),
                          ),
                          KuboStatPill(
                            key: const Key('league_countdown_pill'),
                            icon: Icons.schedule_rounded,
                            label: l10n.dailyResetsIn(countdown),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Pacer disclosure banner
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PacerBadge(),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.pacerDisclosureNote,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('league_edit_name_button'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.edit_rounded, size: 18),
                            label: Text(l10n.leagueEditDisplayName),
                            onPressed: () =>
                                _showEditDisplayNameDialog(context, controller),
                          ),
                        ],
                      ),
                      SwitchListTile(
                        key: const Key('league_opt_out_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.leagueOptOutTitle),
                        subtitle: Text(l10n.leagueOptOutSubtitle),
                        value: controller.save.leaderboard.optOut,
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
              ),
              const SizedBox(height: 8),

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

              // Explicit Loading / Error / Empty / Fail-Closed guarded list
              if (controller.isLeaderboardLoading && page == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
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
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(l10n.leagueErrorLoad),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(96, 48),
                          ),
                          onPressed: () => controller.loadLeaderboard(
                            LeaderboardTab.league,
                            forceRefresh: true,
                          ),
                          child: Text(l10n.retry),
                        ),
                      ],
                    ),
                  ),
                )
              else
                LeagueFailClosedGuard(
                  entries: rawEntries,
                  forceAuditFailure: controller.forceLeaderboardAuditFailure,
                  child: visibleEntries.isEmpty
                      ? Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(l10n.leagueEmptyNoRuns),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top-3 podium summary
                            if (visibleEntries.isNotEmpty)
                              _Top3Podium(
                                entries: visibleEntries.take(3).toList(),
                              ),
                            const SizedBox(height: 8),
                            // Up to 50 cohort rows
                            for (final entry in visibleEntries.take(
                              Tuning.leagueCohortSize,
                            ))
                              _LeaderboardEntryTile(
                                entry: entry,
                                total: visibleEntries.length,
                                isMe: page?.me?.uid == entry.uid,
                                controller: controller,
                                showZoneBadge: true,
                              ),
                          ],
                        ),
                ),
            ],
          ),
        ),

        // Pinned "You" footer row when participating and guard passes
        if (page?.me != null &&
            !controller.save.leaderboard.optOut &&
            LeagueFailClosedGuard.verifyAllBotsLabeled(
              rawEntries,
              forceAuditFailure: controller.forceLeaderboardAuditFailure,
            ))
          Card(
            key: const Key('league_pinned_you_row'),
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Text(
                    '#${page!.me!.rank ?? '-'}',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${page.me!.displayName} (${l10n.leagueYouLabel})',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatScore(page.me!.score, locale: localeCode),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Top3Podium extends StatelessWidget {
  final List<LeaderboardEntry> entries;

  const _Top3Podium({required this.entries});

  @override
  Widget build(BuildContext context) {
    final localeCode = Localizations.localeOf(context).languageCode;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in entries)
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 120, maxWidth: 156),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '#${entry.rank ?? '-'}',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (entry.isBot) ...[
                      const SizedBox(height: 4),
                      const PacerBadge(),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      formatScore(entry.score, locale: localeCode),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LeaderboardEntryTile extends StatelessWidget {
  final LeaderboardEntry entry;
  final int total;
  final bool isMe;
  final AppController controller;
  final bool showZoneBadge;

  const _LeaderboardEntryTile({
    required this.entry,
    required this.total,
    required this.isMe,
    required this.controller,
    this.showZoneBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    final rank = entry.rank ?? 0;
    final isPromotion = rank > 0 && rank <= Tuning.leaguePromoteRankMax;
    final isDemotion = rank >= Tuning.leagueDemoteRankMin;

    final zoneColor = isPromotion
        ? const Color(0xFF34D399)
        : isDemotion
        ? const Color(0xFFFCA5A5)
        : scheme.onSurfaceVariant;
    final zoneIcon = isPromotion
        ? Icons.arrow_upward_rounded
        : isDemotion
        ? Icons.arrow_downward_rounded
        : Icons.horizontal_rule_rounded;
    final zoneBadgeText = isPromotion
        ? l10n.leagueBadgePromotion
        : isDemotion
        ? l10n.leagueBadgeDemotion
        : l10n.leagueBadgeSafe;

    final formattedScore = formatScore(entry.score, locale: localeCode);
    final rowSemantics = showZoneBadge
        ? '${l10n.leagueEntryRowSemantics(rank, total, entry.displayName, formattedScore)}, $zoneBadgeText'
        : l10n.leagueEntryRowSemantics(
            rank,
            total,
            entry.displayName,
            formattedScore,
          );

    return Semantics(
      label: rowSemantics,
      child: Card(
        key: Key('league_row_${entry.uid}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 4,
                  height: 36,
                  decoration: BoxDecoration(
                    color: zoneColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: ExcludeSemantics(
                  child: Text(
                    '#$rank',
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            isMe
                                ? '${entry.displayName} (${l10n.leagueYouLabel})'
                                : entry.displayName,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontWeight: isMe
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                          ),
                        ),
                        if (entry.isBot) const PacerBadge(),
                        // H1: Non-color-encoded Promotion / Safe / Demotion icon + text badge.
                        if (showZoneBadge)
                          ExcludeSemantics(
                            child: Container(
                              key: Key('league_zone_badge_${entry.uid}'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: zoneColor.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(zoneIcon, size: 12, color: zoneColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    zoneBadgeText,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (entry.replayStatus ==
                            ReplayVerificationStatus.pending)
                          ExcludeSemantics(
                            child: Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(l10n.leagueReplayPending),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ExcludeSemantics(
                child: Text(
                  formattedScore,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (!entry.isBot && !isMe)
                PopupMenuButton<String>(
                  tooltip: l10n.leagueReportPlayer,
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (action) {
                    if (action == 'report') {
                      _showReportDialog(context, controller, entry);
                    } else if (action == 'block') {
                      _showBlockDialog(context, controller, entry);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'report',
                      child: Text(l10n.leagueReportPlayer),
                    ),
                    PopupMenuItem(
                      value: 'block',
                      child: Text(l10n.leagueBlockPlayer),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyRankTab extends StatelessWidget {
  final AppController controller;

  const _DailyRankTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final page = controller.cachedDailyPage;

    if (controller.isLeaderboardLoading && page == null) {
      return Center(child: Text(l10n.leagueLoading));
    }
    if (controller.leaderboardError != null && page == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.leagueErrorLoad),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(96, 48)),
              onPressed: () => controller.loadLeaderboard(
                LeaderboardTab.daily,
                forceRefresh: true,
              ),
              child: Text(l10n.retry),
            ),
          ],
        ),
      );
    }

    final rawEntries = page?.entries ?? const <LeaderboardEntry>[];
    final entries = [
      for (final e in rawEntries)
        if (!controller.blockedUids.contains(e.uid)) e,
    ];

    // RT-14: Wrap Daily Rank tab inside LeagueFailClosedGuard as well.
    return LeagueFailClosedGuard(
      entries: rawEntries,
      forceAuditFailure: controller.forceLeaderboardAuditFailure,
      child: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.leagueEmptyCohortFilling,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              itemCount: entries.length,
              itemBuilder: (ctx, i) => _LeaderboardEntryTile(
                entry: entries[i],
                total: entries.length,
                isMe: page?.me?.uid == entries[i].uid,
                controller: controller,
                showZoneBadge: false,
              ),
            ),
    );
  }
}

class _FriendsTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.group_outlined,
                  size: 44,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.leagueFriendsEmptyNotice,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showEditDisplayNameDialog(
  BuildContext context,
  AppController controller,
) {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogCtx) => _LeagueDisplayNameDialog(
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

class _LeagueDisplayNameDialog extends StatefulWidget {
  final AppController controller;
  final VoidCallback onUpdated;

  const _LeagueDisplayNameDialog({
    required this.controller,
    required this.onUpdated,
  });

  @override
  State<_LeagueDisplayNameDialog> createState() =>
      _LeagueDisplayNameDialogState();
}

class _LeagueDisplayNameDialogState extends State<_LeagueDisplayNameDialog> {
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
                        _errorText = _localizedNameError(l10n, res.reason);
                      });
                    }
                    return;
                  }
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                  widget.onUpdated();
                },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

String _localizedNameError(AppLocalizations l10n, String? reason) {
  return switch (reason) {
    'EMPTY_NAME' => l10n.nameErrorEmpty,
    'TOO_LONG' => l10n.nameErrorTooLong,
    'URL_BLOCKED' => l10n.nameErrorUrlBlocked,
    'PHONE_BLOCKED' => l10n.nameErrorPhoneBlocked,
    'INVALID_CHARACTERS' => l10n.nameErrorInvalidChars,
    'SERVER_ERROR' => l10n.settingsDisplayNameFailed,
    _ => l10n.nameErrorBlockedTerm,
  };
}

Future<void> _showReportDialog(
  BuildContext context,
  AppController controller,
  LeaderboardEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  var selectedReason = 'inappropriate_name';
  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Semantics(header: true, child: Text(l10n.leagueReportPlayer)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioGroup<String>(
                  groupValue: selectedReason,
                  onChanged: (v) {
                    if (v != null) setState(() => selectedReason = v);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RadioListTile<String>(
                        title: Text(l10n.reportReasonOffensiveName),
                        value: 'inappropriate_name',
                      ),
                      RadioListTile<String>(
                        title: Text(l10n.reportReasonSuspectedCheat),
                        value: 'cheating',
                      ),
                      RadioListTile<String>(
                        title: Text(l10n.reportReasonImpersonation),
                        value: 'other',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () async {
                // RT-01 & RT-12: Check server result before showing success feedback.
                final ok = await controller.reportPlayer(
                  entry.uid,
                  selectedReason,
                );
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok ? l10n.leagueReportSuccess : l10n.leagueReportFailed,
                      ),
                    ),
                  );
                }
              },
              child: Text(l10n.leagueReportConfirm),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _showBlockDialog(
  BuildContext context,
  AppController controller,
  LeaderboardEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      title: Semantics(header: true, child: Text(l10n.leagueBlockPlayer)),
      content: Text(l10n.leagueBlockConfirm(entry.displayName)),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(dialogCtx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(dialogCtx).pop(true),
          child: Text(l10n.confirm),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    controller.blockPlayer(entry.uid);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.leaguePlayerBlocked(entry.displayName))),
      );
    }
  }
}
