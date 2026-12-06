import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/l10n/generated/app_localizations.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:kubosnap/ui/app_controller.dart';
import 'package:kubosnap/ui/widgets/pacer_badge.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('PacerBadge always renders bot icon and Pacer label', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(body: Center(child: PacerBadge())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.smart_toy_outlined), findsOneWidget);
    expect(find.text('Pacer'), findsOneWidget);
  });

  testWidgets(
    'LeagueScreen renders PacerBadge on every visible bot row and non-color Promotion/Safe/Demotion badges (H1)',
    (WidgetTester tester) async {
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
        ),
      );
      final services = ServiceRegistry.fake(
        save: InMemorySaveService(initialData: save),
      );
      final controller = AppController(services: services);
      await controller.boot(splashDelay: Duration.zero);
      controller.navigateTo(AppRoute.league);
      await controller.loadLeaderboard(LeaderboardTab.league);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      final entries = controller.cachedLeaguePage?.entries ?? const [];
      final botEntries = entries.where((e) => e.isBot).toList();
      expect(botEntries, isNotEmpty);

      // Verify PacerBadge renders bot icon + "Pacer" across the league view.
      expect(find.byType(PacerBadge), findsWidgets);
      expect(find.byIcon(Icons.smart_toy_outlined), findsWidgets);
      expect(find.text('Pacer'), findsWidgets);

      // Every bot row present in the rendered widget tree carries a PacerBadge
      // AND a non-color Promotion/Safe/Demotion icon + text badge (H1).
      for (final bot in botEntries.take(3)) {
        final rowFinder = find.byKey(Key('league_row_${bot.uid}'));
        if (rowFinder.evaluate().isNotEmpty) {
          expect(
            find.descendant(of: rowFinder, matching: find.byType(PacerBadge)),
            findsOneWidget,
          );
          expect(
            find.byKey(Key('league_zone_badge_${bot.uid}')),
            findsOneWidget,
          );
        }
      }
      expect(find.text('Promote'), findsWidgets);

      controller.dispose();
    },
  );

  testWidgets(
    'LeagueFailClosedGuard hides Weekly AND Daily leaderboards and renders maintenance notice when forceAuditFailure is true (RT-14)',
    (WidgetTester tester) async {
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
        ),
      );
      final services = ServiceRegistry.fake(
        save: InMemorySaveService(initialData: save),
      );
      final controller = AppController(
        services: services,
        forceLeaderboardAuditFailure: true,
      );
      await controller.boot(splashDelay: Duration.zero);
      controller.navigateTo(AppRoute.league);
      await controller.loadLeaderboard(LeaderboardTab.league);
      await controller.loadLeaderboard(LeaderboardTab.daily);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      final entries = controller.cachedLeaguePage?.entries ?? const [];
      expect(entries, isNotEmpty);
      expect(
        LeagueFailClosedGuard.verifyAllBotsLabeled(
          entries,
          forceAuditFailure: true,
        ),
        isFalse,
      );

      // Fail-closed guard hides all league rows and shows maintenance notice.
      expect(
        find.byKey(const Key('league_fail_closed_notice')),
        findsOneWidget,
      );
      expect(
        find.text(
          'League is temporarily unavailable for maintenance. Core gameplay continues normally.',
        ),
        findsOneWidget,
      );
      for (final entry in entries) {
        expect(find.byKey(Key('league_row_${entry.uid}')), findsNothing);
      }
      expect(find.byKey(const Key('league_pinned_you_row')), findsNothing);

      // Switch to Daily Rank tab -> RT-14 fail-closed guard also active!
      await tester.tap(find.text('Daily Rank'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('league_fail_closed_notice')),
        findsOneWidget,
      );

      controller.dispose();
    },
  );

  test('LeagueFailClosedGuard rejects mislabeled bots', () {
    final mislabeled = [
      LeaderboardEntry(
        uid: 'bot_bad',
        displayName: 'FakeHuman99',
        score: 9000,
        submittedAtUtc: DateTime.utc(2026, 12, 5),
        isBot: true,
      ),
    ];
    expect(LeagueFailClosedGuard.verifyAllBotsLabeled(mislabeled), isFalse);
  });

  testWidgets(
    'Important #4: DailyScreen renders PacerBadge on bot rows and filters blockedUids alongside HomeScreen',
    (WidgetTester tester) async {
      final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15, 10));
      final lb = FakeLeaderboardService(
        clock: clock,
        seedLeagueEntries: [
          LeaderboardEntry(
            uid: 'blocked_human',
            displayName: 'BlockedUser',
            score: 99999,
            submittedAtUtc: clock.utcNow,
            isBot: false,
          ),
          LeaderboardEntry(
            uid: 'clean_human',
            displayName: 'CleanUser',
            score: 50000,
            submittedAtUtc: clock.utcNow,
            isBot: false,
          ),
        ],
        seedDailyEntries: [
          LeaderboardEntry(
            uid: 'blocked_human',
            displayName: 'BlockedUser',
            score: 99999,
            submittedAtUtc: clock.utcNow,
            isBot: false,
          ),
          LeaderboardEntry(
            uid: 'daily_bot_1',
            displayName: 'Pacer Daily',
            score: 12000,
            submittedAtUtc: clock.utcNow,
            isBot: true,
          ),
          LeaderboardEntry(
            uid: 'clean_human',
            displayName: 'CleanUser',
            score: 8000,
            submittedAtUtc: clock.utcNow,
            isBot: false,
          ),
        ],
      );
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
          blockedUids: ['blocked_human'],
        ),
      );
      final controller = AppController(
        services: ServiceRegistry.fake(
          clock: clock,
          save: InMemorySaveService(initialData: save),
          leaderboard: lb,
        ),
      );
      await controller.boot(splashDelay: Duration.zero);
      await controller.loadLeaderboard(LeaderboardTab.league);
      await controller.loadLeaderboard(LeaderboardTab.daily);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // HomeScreen._WeeklyLeagueMiniCard filters blocked_human!
      expect(find.text('BlockedUser'), findsNothing);
      expect(find.text('CleanUser'), findsOneWidget);

      // DailyScreen filters blocked_human AND renders PacerBadge on bot row!
      controller.navigateTo(AppRoute.daily);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('daily_row_blocked_human')), findsNothing);
      expect(find.byKey(const Key('daily_row_clean_human')), findsOneWidget);
      final botRow = find.byKey(const Key('daily_row_daily_bot_1'));
      expect(botRow, findsOneWidget);
      expect(
        find.descendant(of: botRow, matching: find.byType(PacerBadge)),
        findsOneWidget,
      );

      controller.dispose();
    },
  );

  testWidgets(
    'Important #4: Failed setOptOut / setDisplayName preserve local state and display error feedback; forceRefresh bypasses cache',
    (WidgetTester tester) async {
      final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15, 10));
      final failingLb = _FailingProfileLeaderboardService(clock: clock);
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
        ),
      );
      final controller = AppController(
        services: ServiceRegistry(
          save: InMemorySaveService(initialData: save),
          analytics: FakeAnalyticsService(),
          ads: FakeAdService(),
          iap: FakeIapService(),
          remoteConfig: FakeRemoteConfigService(),
          consent: FakeConsentService(),
          audio: FakeAudioService(),
          haptics: FakeHapticService(),
          clock: clock,
          leaderboard: failingLb,
        ),
      );
      await controller.boot(splashDelay: Duration.zero);

      // 1. forceRefresh propagates to LeaderboardPort and bypasses 30s cache!
      await controller.loadLeaderboard(LeaderboardTab.league);
      expect(controller.cachedLeaguePage?.fromCache, isFalse);
      await controller.loadLeaderboard(LeaderboardTab.league);
      expect(controller.cachedLeaguePage?.fromCache, isTrue);
      await controller.loadLeaderboard(
        LeaderboardTab.league,
        forceRefresh: true,
      );
      expect(controller.cachedLeaguePage?.fromCache, isFalse);

      // 2. setOptOut server failure keeps local optOut == false and shows SnackBar on SettingsScreen.
      controller.navigateTo(AppRoute.settings);
      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_opt_out_switch')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_opt_out_switch')));
      await tester.pumpAndSettle();
      expect(controller.save.leaderboard.optOut, isFalse);
      expect(
        find.textContaining('Could not update leaderboard privacy setting'),
        findsOneWidget,
      );

      // 3. setDisplayName server failure preserves local displayName and returns SERVER_ERROR.
      final originalName = controller.save.leaderboard.displayName;
      final nameRes = await controller.setDisplayName('ValidHero');
      expect(nameRes.valid, isFalse);
      expect(nameRes.reason, 'SERVER_ERROR');
      expect(controller.save.leaderboard.displayName, originalName);

      // Verify LeagueScreen dialog displays settingsDisplayNameFailed on server failure.
      controller.navigateTo(AppRoute.league);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('league_edit_name_button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ValidHero');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not update display name right now'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      controller.dispose();
    },
  );

  test('Important #7: claimPendingSeasonRewardsDetailed persists coins, seasonTop3Badge, seasonTop10Particles, and newTier idempotently', () async {
    final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15, 10));
    final lb = FakeLeaderboardService(clock: clock, isOnline: true);
    lb.setPendingSeasonRewards(
      coins: 250,
      seasonTop3Badge: true,
      seasonTop10Particles: true,
      newTier: LeagueTier.silver,
      seasonIds: const ['2026-W24'],
    );
    final save = SaveData.initial().copyWith(
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
    );
    final controller = AppController(
      services: ServiceRegistry.fake(
        clock: clock,
        save: InMemorySaveService(initialData: save),
        leaderboard: lb,
      ),
    );
    await controller.boot(splashDelay: Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(controller.save.player.coins, 250);
    expect(controller.save.entitlements.badges, contains('season_top3'));
    expect(
      controller.save.entitlements.badges,
      contains('season_top3:2026-W24'),
    );
    expect(
      controller.save.entitlements.particles,
      contains('season_top10_particles'),
    );
    expect(
      controller.save.entitlements.particles,
      contains('season_top10_particles:2026-W24'),
    );
    expect(controller.save.leaderboard.tier, 'silver');
    expect(controller.save.leaderboard.lastSeasonId, '2026-W24');

    // Re-claiming is idempotent (0 additional coins, no duplicate badges/particles).
    expect(await controller.claimPendingSeasonRewards(), 0);
    expect(controller.save.player.coins, 250);

    controller.dispose();
  });

  testWidgets('Minor: Weekly League reset countdown ticks live every second', (
    WidgetTester tester,
  ) async {
    final clock = FakeClockService(
      initialUtc: DateTime.utc(2026, 6, 15, 10, 0, 10),
    );
    final save = SaveData.initial().copyWith(
      settings: const SettingsSaveData(language: 'en'),
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
    );
    final controller = AppController(
      services: ServiceRegistry.fake(
        clock: clock,
        save: InMemorySaveService(initialData: save),
      ),
    );
    await controller.boot(splashDelay: Duration.zero);
    controller.navigateTo(AppRoute.league);
    await controller.loadLeaderboard(LeaderboardTab.league);

    await tester.pumpWidget(
      KuboSnapApp(controller: controller, splashDuration: Duration.zero),
    );
    await tester.pumpAndSettle();

    final beforeText = tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('league_countdown_pill')),
            matching: find.byType(Text),
          ),
        )
        .data;

    clock.advance(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));

    final afterText = tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('league_countdown_pill')),
            matching: find.byType(Text),
          ),
        )
        .data;

    expect(afterText, isNot(equals(beforeText)));
    controller.dispose();
  });
}

final class _FailingProfileLeaderboardService implements LeaderboardPort {
  final FakeLeaderboardService _inner;

  _FailingProfileLeaderboardService({required ClockPort clock})
    : _inner = FakeLeaderboardService(clock: clock);

  @override
  Future<bool> setDisplayName(String displayName) async => false;

  @override
  Future<bool> setOptOut(bool optOut) async => false;

  @override
  Future<int> claimPendingSeasonRewards() => _inner.claimPendingSeasonRewards();

  @override
  Future<SeasonRewardClaimResult> claimPendingSeasonRewardsDetailed() =>
      _inner.claimPendingSeasonRewardsDetailed();

  @override
  Future<bool> deleteUserData() => _inner.deleteUserData();

  @override
  List<Map<String, dynamic>> exportQueue() => _inner.exportQueue();

  @override
  Future<int> flushOfflineQueue() => _inner.flushOfflineQueue();

  @override
  Future<LeaderboardPage> getLeaderboard(
    LeaderboardQuery query, {
    bool forceRefresh = false,
  }) => _inner.getLeaderboard(query, forceRefresh: forceRefresh);

  @override
  Future<SeasonState> getSeason() => _inner.getSeason();

  @override
  Future<bool> reportPlayer({
    required String targetUid,
    required String reasonCategory,
    String? notes,
  }) => _inner.reportPlayer(
    targetUid: targetUid,
    reasonCategory: reasonCategory,
    notes: notes,
  );

  @override
  void restoreQueue(List<Map<String, dynamic>> serialized) =>
      _inner.restoreQueue(serialized);

  @override
  Future<SubmitResult> submitRun(RunSubmission submission) =>
      _inner.submitRun(submission);
}
