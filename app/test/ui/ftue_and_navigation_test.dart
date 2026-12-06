import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/game/theme_palette.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:kubosnap/ui/app_controller.dart';

void main() {
  testWidgets(
    'AgeGate -> Consent -> 3-step FTUE (0 ads, 0 purchase popups) -> Home -> Game -> Pause cancels drag & pauses engine -> Settings (id/en, Licenses, About/Support ID & QuickA11ySheet <= 2 taps)',
    (WidgetTester tester) async {
      final ads = FakeAdService();
      final iap = FakeIapService();
      final services = ServiceRegistry.fake(ads: ads, iap: iap);
      final controller = AppController(services: services);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // 0. Neutral AgeGate before Consent & Ad SDK init (RT-03)
      expect(find.byKey(const Key('age_gate_screen')), findsOneWidget);
      expect(ads.initializeCalled, isFalse);

      await tester.tap(find.byKey(const Key('age_gate_year_dropdown')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('2000'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('2000').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('age_gate_confirm_button')),
      );
      await tester.tap(find.byKey(const Key('age_gate_confirm_button')));
      await tester.pumpAndSettle();

      // 1. Consent gate before Ad SDK initialization (RT-05 equal visual weight)
      expect(find.byKey(const Key('consent_screen')), findsOneWidget);
      expect(ads.initializeCalled, isFalse);
      final personalizedWidget = tester.widget<FilledButton>(
        find.byKey(const Key('consent_personalized_button')),
      );
      final nonPersonalizedWidget = tester.widget<FilledButton>(
        find.byKey(const Key('consent_non_personalized_button')),
      );
      expect(personalizedWidget.runtimeType, nonPersonalizedWidget.runtimeType);

      await tester.tap(find.byKey(const Key('consent_personalized_button')));
      await tester.pumpAndSettle();

      // 2. FTUE Step 1 -> Step 2 (deterministic practice clear) -> Step 3 -> Home
      expect(find.byKey(const Key('ftue_overlay')), findsOneWidget);
      expect(ads.interstitialShownCount, 0);
      expect(ads.menuBannerVisible, isFalse);
      expect(iap.purchaseHistory, isEmpty);

      // Step 1 -> Step 2 (embeds Flame GameWidget -> use bounded pump)
      await tester.tap(find.byKey(const Key('ftue_next_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const Key('ftue_practice_game_widget')),
        findsOneWidget,
      );

      // Verify deterministic FTUE board clears row 0 when placing I3 at (5, 0)
      final ftueOutcome = controller.ftueRunEngine.placePiece(0, 5, 0);
      expect(ftueOutcome.accepted, isTrue);
      expect(ftueOutcome.clearResult.lineCount, 1);

      // Step 2 -> Step 3 -> Start Playing
      await tester.tap(find.byKey(const Key('ftue_next_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ftue_start_playing_button')));
      await tester.pumpAndSettle();

      expect(controller.save.flags.ftueComplete, isTrue);
      expect(ads.interstitialShownCount, 0);
      expect(iap.purchaseHistory, isEmpty);
      expect(find.byKey(const Key('home_screen')), findsOneWidget);

      // 3. Home -> QuickA11ySheet in <= 2 taps (Tap 1: header icon, Tap 2: Reduced Motion)
      await tester.tap(find.byKey(const Key('quick_a11y_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('quick_a11y_reduced_motion_switch')),
      );
      await tester.pumpAndSettle();
      expect(controller.save.settings.reducedMotion, isTrue);
      expect(controller.game.reducedMotion, isTrue);

      // Close sheet
      Navigator.of(tester.element(find.byKey(const Key('quick_a11y_cb_off'))))
          .pop();
      await tester.pumpAndSettle();

      // 4. Home -> Game -> Start drag -> Pause cancels active drag cleanly & pauses engine (C2)
      await tester.tap(find.byKey(const Key('home_play_classic_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('game_screen')), findsOneWidget);
      expect(ads.menuBannerVisible, isFalse);

      // Simulate active drag on tray slot 0 before pausing
      final slot0Center = controller.game.traySlotRects.first.center;
      final started = controller.game.startDragAt(
        Vector2(slot0Center.dx, slot0Center.dy),
      );
      expect(started, isTrue);
      expect(controller.game.isDragging, isTrue);
      expect(controller.runEngine.phase, RunPhase.placing);

      // Tap Pause -> active drag is cancelled, Flame engine paused, PauseOverlay opens
      await tester.tap(find.byKey(const Key('game_pause_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.isPaused, isTrue);
      expect(controller.game.paused, isTrue);
      expect(controller.game.isDragging, isFalse);
      expect(controller.runEngine.phase, RunPhase.awaitingPlacement);
      expect(find.byKey(const Key('pause_overlay')), findsOneWidget);

      // Quit via confirmation dialog back to Home
      await tester.tap(find.byKey(const Key('pause_quit_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_screen')), findsOneWidget);

      // 5. Home -> Settings -> Switch language 'id' <-> 'en', check Licenses & Support ID (RT-09)
      await tester.tap(find.byKey(const Key('home_settings_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_screen')), findsOneWidget);
      expect(controller.save.settings.language, 'id');

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_lang_en')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_lang_en')));
      await tester.pumpAndSettle();
      expect(controller.save.settings.language, 'en');
      expect(find.text('Settings'), findsOneWidget);

      // RT-09: Verify Open Source Licenses & About/Support ID tiles exist & open cleanly.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_about_tile')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_licenses_tile')), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings_about_tile')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings_support_id_value')),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Switch back to Indonesian
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_lang_id')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_lang_id')));
      await tester.pumpAndSettle();
      expect(controller.save.settings.language, 'id');
      expect(find.text('Pengaturan'), findsOneWidget);

      // QuickA11ySheet reachable from Settings in <= 2 taps
      await tester.tap(find.byKey(const Key('quick_a11y_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_a11y_cb_symbols')));
      await tester.pumpAndSettle();
      expect(controller.activeColorblindMode, ColorblindMode.symbols);
      expect(controller.game.colorblindMode, ColorblindMode.symbols);

      controller.dispose();
    },
  );

  testWidgets(
    'RT-03: Under-13 AgeGate enforces Child-Safe Mode across Consent, Ads, Analytics, League, and Settings',
    (WidgetTester tester) async {
      final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15));
      final ads = FakeAdService();
      final consent = FakeConsentService();
      final analytics = FakeAnalyticsService();
      final services = ServiceRegistry.fake(
        clock: clock,
        ads: ads,
        consent: consent,
        analytics: analytics,
      );
      final controller = AppController(services: services);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('age_gate_screen')), findsOneWidget);
      await tester.tap(find.byKey(const Key('age_gate_year_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2018').last); // 8 years old (<= 13)
      await tester.pumpAndSettle();

      // AgeGateScreen stays strictly neutral before submit (no dynamic warning coaching kids).
      expect(find.byKey(const Key('age_gate_child_notice')), findsNothing);

      await tester.ensureVisible(
        find.byKey(const Key('age_gate_confirm_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('age_gate_confirm_button')));
      await tester.pumpAndSettle();

      // Propagated to all 3 services and persisted!
      expect(controller.isChildAccount, isTrue);
      expect(controller.save.flags.ageVerified, isTrue);
      expect(consent.isChildAccount, isTrue);
      expect(ads.isChildAccount, isTrue);
      expect(analytics.isChildAccount, isTrue);

      // ConsentScreen hides personalized ads button for minors.
      expect(find.byKey(const Key('consent_screen')), findsOneWidget);
      expect(
        find.byKey(const Key('consent_personalized_button')),
        findsNothing,
      );
      expect(find.byKey(const Key('consent_child_badge')), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('consent_non_personalized_button')),
      );
      await tester.pumpAndSettle();
      expect(ads.nonPersonalizedOnly, isTrue);

      // Complete FTUE -> Home shows Child-Safe card instead of public league.
      await controller.completeFtue();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_child_safe_card')), findsOneWidget);

      // LeagueScreen blocks public rankings for minors.
      controller.navigateTo(AppRoute.league);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('league_minor_blocked_card')),
        findsOneWidget,
      );

      // Custom display-name editing rejected for minors.
      final nameRes = await controller.setDisplayName('KidName');
      expect(nameRes.valid, isFalse);

      controller.dispose();
    },
  );

  test('RT-05, RT-08, RT-10, RT-12: Consent NPA, sessionCount, blockedUids, offlineQueue persist across restarts & season rewards claim idempotently', () async {
    final savePort = InMemorySaveService();
    final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15));
    final leaderboard1 = FakeLeaderboardService(
      clock: clock,
      isOnline: false,
      pendingSeasonRewardCoins: 150,
    );
    final ads1 = FakeAdService();
    final services1 = ServiceRegistry.fake(
      save: savePort,
      clock: clock,
      ads: ads1,
      leaderboard: leaderboard1,
    );

    final c1 = AppController(services: services1, isOnline: false);
    await c1.boot(splashDelay: Duration.zero);
    expect(c1.save.player.sessionCount, 1);
    expect(c1.effectiveSessionIndex, 0);

    await c1.completeAgeGate(birthYear: 1990);
    await c1.grantConsent(personalized: false);
    expect(c1.save.flags.personalizedAdsAllowed, isFalse);
    expect(ads1.nonPersonalizedOnly, isTrue);

    await c1.completeFtue();
    c1.blockPlayer('toxic_user_1');
    await Future<void>.delayed(Duration.zero);

    // Finish a classic run while offline -> submission is queued & persisted!
    c1.startClassicRun();
    c1.runEngine.placePiece(0, 0, 0);
    await c1.quitGame();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c1.save.flags.blockedUids, contains('toxic_user_1'));
    expect(c1.save.flags.offlineQueue, isNotEmpty);
    c1.dispose();

    // Launch #2 (restart with same SavePort):
    final ads2 = FakeAdService();
    final leaderboard2 = FakeLeaderboardService(
      clock: clock,
      isOnline: true,
      pendingSeasonRewardCoins: 150,
    );
    final services2 = ServiceRegistry.fake(
      save: savePort,
      clock: clock,
      ads: ads2,
      leaderboard: leaderboard2,
    );
    final c2 = AppController(services: services2, isOnline: true);
    await c2.boot(splashDelay: Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // RT-10: sessionCount incremented to 2 -> effectiveSessionIndex == 1
    expect(c2.save.player.sessionCount, 2);
    expect(c2.effectiveSessionIndex, 1);

    // RT-05: Non-personalized preference persisted across restart!
    expect(ads2.nonPersonalizedOnly, isTrue);

    // RT-12: blockedUids restored and offlineQueue flushed cleanly!
    expect(c2.blockedUids, contains('toxic_user_1'));
    expect(leaderboard2.offlineQueueLength, 0);

    // RT-08: Pending season rewards claimed & credited idempotently!
    expect(leaderboard2.claimSeasonRewardsCallCount, greaterThanOrEqualTo(1));
    expect(c2.save.player.coins, greaterThanOrEqualTo(150));
    final coinsAfterFirst = c2.save.player.coins;
    expect(await c2.claimPendingSeasonRewards(), 0);
    expect(c2.save.player.coins, coinsAfterFirst);

    c2.dispose();
  });

  testWidgets(
    'RT-04 & RT-10: Delete My Data fails honestly offline, succeeds online returning to AgeGate; leaderboard kill switch hides rankings',
    (WidgetTester tester) async {
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
          personalizedAdsAllowed: true,
        ),
      );
      final clock = FakeClockService();
      final leaderboard = FakeLeaderboardService(clock: clock, isOnline: false);
      final analytics = FakeAnalyticsService();
      final remoteConfig = FakeRemoteConfigService(
        overrides: {RemoteConfigKeys.leaderboardEnabled: false},
      );
      final services = ServiceRegistry.fake(
        save: InMemorySaveService(initialData: save),
        leaderboard: leaderboard,
        analytics: analytics,
        remoteConfig: remoteConfig,
      );
      final controller = AppController(services: services, isOnline: false);
      await controller.boot(splashDelay: Duration.zero);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // RT-10: RemoteConfig leaderboard_enabled == false shows maintenance card on Home & League.
      expect(
        find.byKey(const Key('home_league_maintenance_card')),
        findsOneWidget,
      );
      controller.navigateTo(AppRoute.league);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('league_maintenance_kill_switch_card')),
        findsOneWidget,
      );

      // RT-04: Delete My Data while offline fails honestly and keeps route on Settings!
      controller.navigateTo(AppRoute.settings);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_delete_data_tile')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_delete_data_tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Permanently'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not reach the server'), findsOneWidget);
      expect(controller.activeRoute, AppRoute.settings);

      // Go online -> Delete My Data succeeds, revokes analytics, resets flags, routes to AgeGate!
      controller.setOnline(true);
      await tester.tap(find.byKey(const Key('settings_delete_data_tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Permanently'));
      await tester.pumpAndSettle();
      expect(leaderboard.deleteUserDataCallCount, greaterThanOrEqualTo(2));
      expect(analytics.consentGranted, isFalse);
      expect(controller.save.flags.ageVerified, isFalse);
      expect(controller.save.flags.consentGranted, isFalse);
      expect(controller.save.flags.personalizedAdsAllowed, isFalse);
      expect(find.byKey(const Key('age_gate_screen')), findsOneWidget);

      controller.dispose();
    },
  );

  test('Important #6: Conservative under-13 boundary (age <= 13), throwing SavePort never skips AgeGate, and child offline deleteMyData resets consent cleanly', () async {
    final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15));

    // 1. Failing save.save() during boot MUST NOT crash or bypass AgeGateScreen.
    final throwingSave = _ThrowingWriteSavePort();
    final cThrow = AppController(
      services: ServiceRegistry.fake(clock: clock, save: throwingSave),
    );
    await cThrow.boot(splashDelay: Duration.zero);
    expect(cThrow.activeRoute, AppRoute.ageGate);
    cThrow.dispose();

    // 2. Conservative under-13 boundary: in 2026, birthYear 2013 (2026-2013=13)
    //    could still be 12 later in the year -> protected as child!
    final consent = FakeConsentService();
    final leaderboard = FakeLeaderboardService(clock: clock, isOnline: false);
    final cChild = AppController(
      services: ServiceRegistry.fake(
        clock: clock,
        consent: consent,
        leaderboard: leaderboard,
      ),
      isOnline: false,
    );
    await cChild.boot(splashDelay: Duration.zero);
    await cChild.completeAgeGate(birthYear: 2013);
    expect(cChild.isChildAccount, isTrue);
    await cChild.grantConsent(personalized: true);
    expect(cChild.save.flags.personalizedAdsAllowed, isFalse);

    // Child offline deleteMyData succeeds locally without blocking on remote deleteUserData()
    // and resets ConsentPort to ConsentStatus.unknown!
    expect(await cChild.deleteMyData(), isTrue);
    expect(leaderboard.deleteUserDataCallCount, 0);
    expect(consent.resetCount, greaterThanOrEqualTo(1));
    expect(consent.status, ConsentStatus.unknown);
    expect(cChild.activeRoute, AppRoute.ageGate);
    cChild.dispose();

    // 3. birthYear 2012 in 2026 (2026-2012=14) is guaranteed 13+ -> non-child.
    final cAdult = AppController(services: ServiceRegistry.fake(clock: clock));
    await cAdult.boot(splashDelay: Duration.zero);
    await cAdult.completeAgeGate(birthYear: 2012);
    expect(cAdult.isChildAccount, isFalse);
    cAdult.dispose();
  });

  testWidgets(
    'Important #3, #6 & Minor: PopScope Back handling across all routes, ConsentScreen return-to-Settings, Support ID copied SnackBar, and Legal Copy URL',
    (WidgetTester tester) async {
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
          personalizedAdsAllowed: true,
        ),
      );
      final controller = AppController(
        services: ServiceRegistry.fake(
          save: InMemorySaveService(initialData: save),
        ),
      );
      await controller.boot(splashDelay: Duration.zero);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // 1. PopScope Back from sub-screens returns to HomeScreen.
      for (final route in [
        AppRoute.shop,
        AppRoute.league,
        AppRoute.daily,
        AppRoute.settings,
      ]) {
        controller.navigateTo(route);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.activeRoute, route);

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.activeRoute, AppRoute.home);
      }

      // 2. PopScope Back from Game -> pauses; Back from Pause -> resumes; Back from Result -> Home.
      controller.startClassicRun();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.isPaused, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.isPaused, isTrue);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.isPaused, isFalse);

      controller.runEngine.quitRun();
      await controller.onGameOverOrResult();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('result_screen')), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(controller.activeRoute, AppRoute.home);

      // 3. Non-bypassable onboarding routes ignore Back.
      for (final lockedRoute in [
        AppRoute.ageGate,
        AppRoute.consent,
        AppRoute.ftue,
      ]) {
        controller.navigateTo(lockedRoute);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(controller.activeRoute, lockedRoute);
      }

      // 4. Settings -> openAdConsentOptions -> Back button & choice both return cleanly to Settings!
      controller.navigateTo(AppRoute.settings);
      await tester.pumpAndSettle();
      await controller.openAdConsentOptions();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('consent_screen')), findsOneWidget);
      expect(find.byKey(const Key('consent_back_button')), findsOneWidget);

      // Tap Back button -> returns to Settings.
      await tester.tap(find.byKey(const Key('consent_back_button')));
      await tester.pumpAndSettle();
      expect(controller.activeRoute, AppRoute.settings);

      // Reopen from Settings and submit non-personalized -> updates preference & returns to Settings!
      await controller.openAdConsentOptions();
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('consent_non_personalized_button')),
      );
      await tester.pumpAndSettle();
      expect(controller.activeRoute, AppRoute.settings);
      expect(controller.save.flags.personalizedAdsAllowed, isFalse);

      // 5. Settings -> Support ID Copy shows SnackBar; Legal dialog shows Copy URL button.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_about_tile')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_about_tile')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('settings_copy_support_id_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Support ID copied to clipboard.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_privacy_policy_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('legal_copy_url_button')), findsOneWidget);
      expect(find.text('Copy URL'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      controller.dispose();
    },
  );
}

final class _ThrowingWriteSavePort implements SavePort {
  @override
  Future<SaveData> load() async => SaveData.initial();

  @override
  Future<void> save(SaveData data) async {
    throw StateError('Simulated QuotaExceededError');
  }

  @override
  Future<void> delete() async {}
}
