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
                    child: Text(
                      l10n.league,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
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
              TabBar(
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
        title: Text(l10n.leagueHowRankingWorks),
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
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }
}

class _WeeklyLeagueTab extends StatelessWidget {
  final AppController controller;

  const _WeeklyLeagueTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final page = controller.cachedLeaguePage;
    final rawEntries = page?.entries ?? const <LeaderboardEntry>[];
    final tier =
        controller.seasonState?.tier ??
        LeagueTier.fromWireName(controller.save.leaderboard.tier);
    final countdown = formatCountdown(controller.timeUntilSeasonEnd());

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
                        onChanged: (v) => controller.setOptOut(v),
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
                      (page?.fetchedAtUtc ?? controller.services.clock.utcNow)
                          .toIso8601String()
                          .substring(11, 16),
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
                    formatScore(page.me!.score),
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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in entries)
          SizedBox(
            width: 140,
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
                      formatScore(entry.score),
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

  const _LeaderboardEntryTile({
    required this.entry,
    required this.total,
    required this.isMe,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rank = entry.rank ?? 0;
    final zoneColor = rank > 0 && rank <= Tuning.leaguePromoteRankMax
        ? const Color(0xFF10B981)
        : rank >= Tuning.leagueDemoteRankMin
        ? const Color(0xFFF87171)
        : Theme.of(context).colorScheme.outline;

    return Semantics(
      label: l10n.leagueEntryRowSemantics(
        rank,
        total,
        entry.displayName,
        formatScore(entry.score),
      ),
      child: Card(
        key: Key('league_row_${entry.uid}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: zoneColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 34,
                child: Text(
                  '#$rank',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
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
                        if (entry.isBot) const PacerBadge(),
                        if (entry.replayStatus ==
                            ReplayVerificationStatus.pending)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(l10n.leagueReplayPending),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatScore(entry.score),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
    final entries = [
      for (final e in page?.entries ?? const <LeaderboardEntry>[])
        if (!controller.blockedUids.contains(e.uid)) e,
    ];
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            l10n.leagueEmptyCohortFilling,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (ctx, i) => _LeaderboardEntryTile(
        entry: entries[i],
        total: entries.length,
        isMe: page?.me?.uid == entries[i].uid,
        controller: controller,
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
              Icon(
                Icons.group_outlined,
                size: 44,
                color: Theme.of(context).colorScheme.primary,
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
) async {
  final l10n = AppLocalizations.of(context);
  final textController = TextEditingController(
    text: controller.save.leaderboard.displayName,
  );
  String? errorText;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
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
                    setDialogState(() {
                      errorText = _localizedNameError(l10n, res.reason);
                    });
                    return;
                  }
                  if (dialogCtx.mounted) {
                    Navigator.of(dialogCtx).pop();
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.leagueDisplayNameUpdated)),
                    );
                  }
                },
                child: Text(l10n.save),
              ),
            ],
          );
        },
      );
    },
  );
  textController.dispose();
}

String _localizedNameError(AppLocalizations l10n, String? reason) {
  return switch (reason) {
    'EMPTY_NAME' => l10n.nameErrorEmpty,
    'TOO_LONG' => l10n.nameErrorTooLong,
    'URL_BLOCKED' => l10n.nameErrorUrlBlocked,
    'PHONE_BLOCKED' => l10n.nameErrorPhoneBlocked,
    'INVALID_CHARACTERS' => l10n.nameErrorInvalidChars,
    _ => l10n.nameErrorBlockedTerm,
  };
}

Future<void> _showReportDialog(
  BuildContext context,
  AppController controller,
  LeaderboardEntry entry,
) async {
  final l10n = AppLocalizations.of(context);
  var selectedReason = 'offensive_name';
  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l10n.leagueReportPlayer),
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
                        value: 'offensive_name',
                      ),
                      RadioListTile<String>(
                        title: Text(l10n.reportReasonSuspectedCheat),
                        value: 'suspected_cheat',
                      ),
                      RadioListTile<String>(
                        title: Text(l10n.reportReasonImpersonation),
                        value: 'impersonation',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () async {
                await controller.reportPlayer(entry.uid, selectedReason);
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.leagueReportSubmitted)),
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
      title: Text(l10n.leagueBlockPlayer),
      content: Text(l10n.leagueBlockConfirm(entry.displayName)),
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
    controller.blockPlayer(entry.uid);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.leaguePlayerBlocked(entry.displayName))),
      );
    }
  }
}
