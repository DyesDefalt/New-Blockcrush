import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../l10n/generated/app_localizations.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/pacer_badge.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Main Home Hub displaying player stats, Weekly League mini-card, primary
/// play modes, meta progression sheets, and optional menu-only banner.
class HomeScreen extends StatefulWidget {
  final AppController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isClaimingDailyGift = false;

  AppController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final save = controller.save;
    final scheme = Theme.of(context).colorScheme;
    final leagueEntries =
        controller.cachedLeaguePage?.entries ?? const <LeaderboardEntry>[];
    final currentTier =
        controller.seasonState?.tier ??
        LeagueTier.fromWireName(save.leaderboard.tier);

    return Scaffold(
      key: const Key('home_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            // Header bar with >=48dp touch targets
            Row(
              children: [
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/kubosnap_logo_mark.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.grid_view_rounded,
                        size: 28,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                QuickA11yIconButton(controller: controller),
                const SizedBox(width: 8),
                IconButton(
                  key: const Key('home_shop_button'),
                  icon: const Icon(Icons.storefront_rounded),
                  tooltip: l10n.shop,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => controller.navigateTo(AppRoute.shop),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const Key('home_settings_button'),
                  icon: const Icon(Icons.settings_rounded),
                  tooltip: l10n.settings,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => controller.navigateTo(AppRoute.settings),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Stat pills with descriptive screen reader units (H4)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        KuboStatPill(
                          icon: Icons.monetization_on_rounded,
                          label: l10n.coinsWithLabel(save.player.coins),
                          semanticsLabel: l10n.coinsWithLabel(
                            save.player.coins,
                          ),
                          color: controller.palette.comboGold,
                        ),
                        KuboStatPill(
                          icon: Icons.military_tech_rounded,
                          label: l10n.levelBadge(save.player.level),
                          semanticsLabel: l10n.levelBadge(save.player.level),
                          color: scheme.primary,
                        ),
                        KuboStatPill(
                          key: const Key('home_streak_pill'),
                          icon: Icons.local_fire_department_rounded,
                          label: l10n.dailyStreakBadge(save.daily.streak),
                          semanticsLabel: l10n.dailyStreakLabel(
                            save.daily.streak,
                          ),
                          color: const Color(0xFFFB923C),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Best score hero card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Semantics(
                          label:
                              '${l10n.bestScoreFull}: ${formatScore(save.player.bestScore, locale: localeCode)}',
                          child: ExcludeSemantics(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.bestScoreFull,
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatScore(
                                    save.player.bestScore,
                                    locale: localeCode,
                                  ),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Primary CTAs (>= 52dp, >= 8dp spacing)
                    FilledButton.icon(
                      key: const Key('home_play_classic_button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l10n.playClassic),
                      onPressed: () => controller.startClassicRun(),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      key: const Key('home_daily_challenge_button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(l10n.dailyChallenge),
                      onPressed: () => controller.navigateTo(AppRoute.daily),
                    ),
                    const SizedBox(height: 12),

                    // RT-03 / RT-10: Respect minor lockout & Remote Config kill switch
                    if (controller.isChildAccount)
                      Card(
                        key: const Key('home_child_safe_card'),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ExcludeSemantics(
                                    child: Icon(
                                      Icons.shield_outlined,
                                      color: scheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Semantics(
                                      header: true,
                                      child: Text(
                                        l10n.ageGateUnder13Badge,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l10n.leagueMinorBlockedBody,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (!controller.isLeaderboardEnabled)
                      Card(
                        key: const Key('home_league_maintenance_card'),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  l10n.leagueMaintenanceTitle,
                                  style: Theme.of(context).textTheme.titleSmall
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
                      )
                    else
                      LeagueFailClosedGuard(
                        entries: leagueEntries,
                        forceAuditFailure:
                            controller.forceLeaderboardAuditFailure,
                        child: _WeeklyLeagueMiniCard(
                          controller: controller,
                          tier: currentTier,
                          entries: leagueEntries,
                        ),
                      ),
                    const SizedBox(height: 12),

                    // Meta progression buttons (Daily Login, Daily Gift, Missions, Achievements)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('home_daily_login_button'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.card_giftcard_rounded),
                          label: Text(l10n.dailyLoginTitle),
                          onPressed: () => _showDailyLoginSheet(context),
                        ),
                        OutlinedButton.icon(
                          key: const Key('home_missions_button'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.checklist_rounded),
                          label: Text(l10n.missions),
                          onPressed: () => _showMissionsSheet(context),
                        ),
                        OutlinedButton.icon(
                          key: const Key('home_achievements_button'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.emoji_events_rounded),
                          label: Text(l10n.achievements),
                          onPressed: () => _showAchievementsSheet(context),
                        ),
                        if (controller.shouldShowRewardedAdButtons &&
                            controller.dailyGiftsRemainingToday > 0 &&
                            !controller.isRewardedDailyCapReached)
                          OutlinedButton.icon(
                            key: const Key('home_daily_gift_button'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.ondemand_video_rounded),
                            label: Text(
                              l10n.dailyGiftButton(Tuning.dailyGiftCoins),
                            ),
                            onPressed: _isClaimingDailyGift
                                ? null
                                : () => _claimDailyGift(context),
                          ),
                      ],
                    ),
                    if (controller.shouldShowRewardedAdButtons &&
                        controller.isRewardedDailyCapReached) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n.rewardedDailyCapReached,
                        key: const Key('home_rewarded_cap_notice'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            // Menu-only non-intrusive banner (hidden when Remove Ads owned)
            MenuBannerSlot(controller: controller),
          ],
        ),
      ),
    );
  }

  Future<void> _claimDailyGift(BuildContext context) async {
    if (_isClaimingDailyGift) return;
    setState(() => _isClaimingDailyGift = true);
    try {
      final l10n = AppLocalizations.of(context);
      final res = await controller.claimDailyGift();
      if (!context.mounted) return;
      final message = res.applied
          ? l10n.coinsEarned(res.coinsDelta)
          : (res.reason == 'REWARDED_DAILY_CAP' ||
                res.reason == 'DAILY_GIFT_CAP')
          ? l10n.rewardedDailyCapReached
          : l10n.adUnavailable;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _isClaimingDailyGift = false);
      }
    }
  }

  Future<void> _showDailyLoginSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ListenableBuilder(
            listenable: controller,
            builder: (ctx, _) {
              final l10n = AppLocalizations.of(ctx);
              final currentDay = controller.save.daily.loginDay;
              final nextDay =
                  (currentDay % Tuning.dailyLoginRewards.length) + 1;
              final nextCoins = Tuning.dailyLoginRewards[nextDay - 1];
              final canClaim = controller.canClaimDailyLoginToday;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.dailyLoginTitle,
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (
                          var i = 0;
                          i < Tuning.dailyLoginRewards.length;
                          i++
                        )
                          Semantics(
                            label:
                                '${l10n.dailyLoginDay(i + 1)}, ${l10n.coinsEarned(Tuning.dailyLoginRewards[i])}, ${i < currentDay ? l10n.claimed : l10n.claim}',
                            child: ExcludeSemantics(
                              child: Chip(
                                label: Text(
                                  '${l10n.dailyLoginDay(i + 1)}: +${Tuning.dailyLoginRewards[i]}',
                                ),
                                avatar: i < currentDay
                                    ? const Icon(Icons.check_circle, size: 18)
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: canClaim
                          ? () async {
                              await controller.claimDailyLogin();
                            }
                          : null,
                      child: Text(
                        canClaim
                            ? l10n.dailyLoginClaim(nextCoins)
                            : l10n.claimed,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showMissionsSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ListenableBuilder(
            listenable: controller,
            builder: (ctx, _) {
              final l10n = AppLocalizations.of(ctx);
              final missions = controller.todayMissions;
              final eco = controller.save.economy;
              final sameDate = eco.missionDate == controller.localDate;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.dailyMissionsTitle,
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final m in missions) ...[
                      Builder(
                        builder: (itemCtx) {
                          final progress = sameDate
                              ? (eco.missionProgress[m.id] ?? 0)
                              : 0;
                          final clamped = progress.clamp(0, m.target);
                          final claimed =
                              sameDate && eco.claimedMissionIds.contains(m.id);
                          final ready = clamped >= m.target && !claimed;
                          final title = _missionTitle(l10n, m);
                          final progressText = l10n.missionProgress(
                            clamped,
                            m.target,
                          );
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: Theme.of(itemCtx)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(l10n.coinsEarned(m.rewardCoins)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  LinearProgressIndicator(
                                    value: m.target > 0
                                        ? clamped / m.target
                                        : 0,
                                    semanticsLabel: title,
                                    semanticsValue: progressText,
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(progressText),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(88, 48),
                                        ),
                                        onPressed: ready
                                            ? () =>
                                                  controller.claimMission(m.id)
                                            : null,
                                        child: Text(
                                          claimed ? l10n.claimed : l10n.claim,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showAchievementsSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ListenableBuilder(
            listenable: controller,
            builder: (ctx, _) {
              final l10n = AppLocalizations.of(ctx);
              final unlocked = controller.save.economy.unlockedAchievements
                  .toSet();
              return DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.7,
                maxChildSize: 0.9,
                minChildSize: 0.4,
                builder: (scrollCtx, scrollController) {
                  return ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.achievementsTitle,
                          style: Theme.of(scrollCtx).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final ach in AchievementCatalog.all)
                        Semantics(
                          label:
                              '${_achievementTitle(l10n, ach.id)}, ${_achievementDesc(l10n, ach.id)}, ${unlocked.contains(ach.id) ? l10n.claimed : l10n.a11yPieceStatusBlocked}, ${l10n.coinsEarned(ach.rewardCoins)}',
                          child: ExcludeSemantics(
                            child: Card(
                              child: ListTile(
                                leading: Icon(
                                  unlocked.contains(ach.id)
                                      ? Icons.emoji_events_rounded
                                      : Icons.lock_outline_rounded,
                                  color: unlocked.contains(ach.id)
                                      ? controller.palette.comboGold
                                      : null,
                                ),
                                title: Text(_achievementTitle(l10n, ach.id)),
                                subtitle: Text(_achievementDesc(l10n, ach.id)),
                                trailing: Text(
                                  l10n.coinsEarned(ach.rewardCoins),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  String _missionTitle(AppLocalizations l10n, DailyMission mission) {
    return switch (mission.type) {
      DailyMissionType.clearLines => l10n.missionClearLines(mission.target),
      DailyMissionType.playRuns => l10n.missionPlayRuns(mission.target),
      DailyMissionType.reachCombo => l10n.missionReachCombo(mission.target),
      DailyMissionType.scoreInSingleRun => l10n.missionScoreInRun(
        mission.target,
      ),
      DailyMissionType.reachStreak => l10n.missionReachStreak(mission.target),
    };
  }

  String _achievementTitle(AppLocalizations l10n, String id) {
    return switch (id) {
      'lines_100' => l10n.achLines100Title,
      'combo_4' => l10n.achCombo4Title,
      'streak_10' => l10n.achStreak10Title,
      'perfect_clear_1' => l10n.achPerfectClearTitle,
      'score_10k' => l10n.achScore10kTitle,
      'score_25k' => l10n.achScore25kTitle,
      'daily_streak_7' => l10n.achDailyStreak7Title,
      'runs_50' => l10n.achRuns50Title,
      'all_themes' => l10n.achAllThemesTitle,
      'score_5k_no_rescue' => l10n.achScore5kNoRescueTitle,
      _ => id,
    };
  }

  String _achievementDesc(AppLocalizations l10n, String id) {
    return switch (id) {
      'lines_100' => l10n.achLines100Desc,
      'combo_4' => l10n.achCombo4Desc,
      'streak_10' => l10n.achStreak10Desc,
      'perfect_clear_1' => l10n.achPerfectClearDesc,
      'score_10k' => l10n.achScore10kDesc,
      'score_25k' => l10n.achScore25kDesc,
      'daily_streak_7' => l10n.achDailyStreak7Desc,
      'runs_50' => l10n.achRuns50Desc,
      'all_themes' => l10n.achAllThemesDesc,
      'score_5k_no_rescue' => l10n.achScore5kNoRescueDesc,
      _ => id,
    };
  }
}

class _WeeklyLeagueMiniCard extends StatelessWidget {
  final AppController controller;
  final LeagueTier tier;
  final List<LeaderboardEntry> entries;

  const _WeeklyLeagueMiniCard({
    required this.controller,
    required this.tier,
    required this.entries,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final visibleEntries = [
      for (final e in entries)
        if (!controller.blockedUids.contains(e.uid)) e,
    ];
    final topPreview = visibleEntries.take(3).toList();

    return Card(
      key: const Key('home_league_mini_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.leaderboard_rounded,
                    color: tierAccentColor(tier),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      '${l10n.leagueWeeklyTab} • ${localizedTierName(l10n, tier)}',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (topPreview.isEmpty)
              Text(
                l10n.leagueEmptyNoRuns,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              for (final entry in topPreview)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 28),
                        child: Text(
                          '#${entry.rank ?? '-'}',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Wrap(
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
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatScore(entry.score, locale: localeCode),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('home_view_league_button'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(l10n.leagueViewButton),
                onPressed: () => controller.navigateTo(AppRoute.league),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
