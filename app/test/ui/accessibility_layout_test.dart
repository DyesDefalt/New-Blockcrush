import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:kubosnap/ui/app_controller.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<AppController> createBootedController({String language = 'en'}) async {
    final save = SaveData.initial().copyWith(
      settings: SettingsSaveData(language: language),
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
      player: const PlayerSaveData(coins: 1200, bestScore: 4200, level: 3),
    );
    final services = ServiceRegistry.fake(
      save: InMemorySaveService(initialData: save),
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);
    await controller.loadShopProducts();
    await controller.loadLeaderboard(LeaderboardTab.league);
    return controller;
  }

  for (final locale in ['en', 'id']) {
    testWidgets(
      'M1: Zero overflow at Size(320, 640) with 1.5x text scale in "$locale" across AgeGate, Consent, FTUE, Home, Game, League, Shop, Settings, and Daily',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final overflowErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          overflowErrors.add(details);
        };

        final controller = await createBootedController(language: locale);
        addTearDown(controller.dispose);

        try {
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.5),
              ),
              child: KuboSnapApp(
                controller: controller,
                splashDuration: Duration.zero,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Home
          expect(find.byKey(const Key('home_screen')), findsOneWidget);
          expect(overflowErrors, isEmpty, reason: 'Home ($locale) overflowed');

          // AgeGate
          controller.navigateTo(AppRoute.ageGate);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('age_gate_screen')), findsOneWidget);
          expect(
            overflowErrors,
            isEmpty,
            reason: 'AgeGate ($locale) overflowed',
          );

          // Consent
          controller.navigateTo(AppRoute.consent);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('consent_screen')), findsOneWidget);
          expect(
            overflowErrors,
            isEmpty,
            reason: 'Consent ($locale) overflowed',
          );

          // FTUE
          controller.navigateTo(AppRoute.ftue);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('ftue_overlay')), findsOneWidget);
          expect(overflowErrors, isEmpty, reason: 'FTUE ($locale) overflowed');

          // Game (Flame GameWidget -> bounded pump)
          controller.startClassicRun();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byKey(const Key('game_screen')), findsOneWidget);
          expect(overflowErrors, isEmpty, reason: 'Game ($locale) overflowed');

          // League
          controller.navigateTo(AppRoute.league);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('league_screen')), findsOneWidget);
          expect(
            overflowErrors,
            isEmpty,
            reason: 'League ($locale) overflowed',
          );

          // Shop
          controller.navigateTo(AppRoute.shop);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('shop_screen')), findsOneWidget);
          expect(overflowErrors, isEmpty, reason: 'Shop ($locale) overflowed');

          // Settings
          controller.navigateTo(AppRoute.settings);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('settings_screen')), findsOneWidget);
          expect(
            overflowErrors,
            isEmpty,
            reason: 'Settings ($locale) overflowed',
          );

          // Daily
          controller.navigateTo(AppRoute.daily);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byKey(const Key('daily_screen')), findsOneWidget);
          expect(overflowErrors, isEmpty, reason: 'Daily ($locale) overflowed');
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );
  }

  for (final locale in ['en', 'id']) {
    testWidgets(
      'M3: Automated Flutter accessibility guidelines (tapTarget, labeledTapTarget, textContrast) pass across all screens in "$locale"',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final semanticsHandle = tester.ensureSemantics();
        final controller = await createBootedController(language: locale);
        addTearDown(controller.dispose);

        try {
          await tester.pumpWidget(
            KuboSnapApp(controller: controller, splashDuration: Duration.zero),
          );
          await tester.pumpAndSettle();

          Future<void> checkAllGuidelines(String screenName) async {
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
              reason: '$screenName ($locale) failed androidTapTargetGuideline',
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
              reason: '$screenName ($locale) failed labeledTapTargetGuideline',
            );
            await expectLater(
              tester,
              meetsGuideline(textContrastGuideline),
              reason: '$screenName ($locale) failed textContrastGuideline',
            );
          }

          // Home + QuickA11ySheet
          await checkAllGuidelines('HomeScreen');
          await tester.tap(find.byKey(const Key('quick_a11y_button')));
          await tester.pumpAndSettle();
          await checkAllGuidelines('QuickA11ySheet');
          Navigator.of(
            tester.element(find.byKey(const Key('quick_a11y_cb_off'))),
          ).pop();
          await tester.pumpAndSettle();

          // AgeGate
          controller.navigateTo(AppRoute.ageGate);
          await tester.pumpAndSettle();
          await checkAllGuidelines('AgeGateScreen');

          // Consent
          controller.navigateTo(AppRoute.consent);
          await tester.pumpAndSettle();
          await checkAllGuidelines('ConsentScreen');

          // FTUE Step 1
          controller.navigateTo(AppRoute.ftue);
          await tester.pumpAndSettle();
          await checkAllGuidelines('FtueOverlay');

          // League
          controller.navigateTo(AppRoute.league);
          await tester.pumpAndSettle();
          await checkAllGuidelines('LeagueScreen');

          // Shop
          controller.navigateTo(AppRoute.shop);
          await tester.pumpAndSettle();
          await checkAllGuidelines('ShopScreen');

          // Settings
          controller.navigateTo(AppRoute.settings);
          await tester.pumpAndSettle();
          await checkAllGuidelines('SettingsScreen');

          // Daily (uses periodic timer -> bounded pump)
          controller.navigateTo(AppRoute.daily);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await checkAllGuidelines('DailyScreen');

          // GameScreen
          controller.startClassicRun();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await checkAllGuidelines('GameScreen');

          // PauseOverlay
          controller.pauseGame();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await checkAllGuidelines('PauseOverlay');

          // ResultScreen
          controller.resumeGame();
          controller.runEngine.quitRun();
          await controller.onGameOverOrResult();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byKey(const Key('result_screen')), findsOneWidget);
          await checkAllGuidelines('ResultScreen');
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  }

  testWidgets(
    'C1, C2, H2, M2: GameScreen & FTUE use autofocus:false, human shape semantics, dedicated liveRegion announcer, keyboard playability, modal focus/pause containment, and MediaQuery.disableAnimations',
    (WidgetTester tester) async {
      final controller = await createBootedController(language: 'en');
      addTearDown(controller.dispose);

      // M2: Verify MediaQuery(disableAnimations: true) propagates to game.reducedMotion
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: KuboSnapApp(
            controller: controller,
            splashDuration: Duration.zero,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.effectiveReducedMotion, isTrue);
      expect(controller.game.reducedMotion, isTrue);

      // Enter GameScreen with a known tray including R23 to verify NO raw codes leak (H2).
      controller.startClassicRun();
      controller.runEngine.startRun(
        seed: const BitMask64(42, 0),
        customInitialTray: [
          TraySlot(
            piece: PieceCatalog.byId('R23'),
            variantIndex: 0,
            colorId: 1,
          ),
          TraySlot(piece: PieceCatalog.byId('I1'), variantIndex: 0, colorId: 2),
          TraySlot(piece: PieceCatalog.byId('O2'), variantIndex: 0, colorId: 3),
        ],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // C1: GameWidget has autofocus: false
      final gameWidget = tester.widget<GameWidget>(
        find.byKey(const Key('kubosnap_game_widget')),
      );
      expect(gameWidget.autofocus, isFalse);

      // H2: Board semantics is NOT a liveRegion, uses localized shape names, zero raw IDs!
      final boardSemantics = tester.widget<Semantics>(
        find.byKey(const Key('game_board_semantics')),
      );
      expect(boardSemantics.properties.liveRegion, isNot(isTrue));
      expect(boardSemantics.properties.label, contains('2 by 3 rectangle'));
      expect(boardSemantics.properties.label, isNot(contains('R23')));
      expect(boardSemantics.properties.label, isNot(contains('O2')));
      expect(boardSemantics.properties.label, contains('placeable'));

      // H2: Dedicated liveRegion announcer exists separately.
      final announcer = tester.widget<Semantics>(
        find.byKey(const Key('game_live_announcer')),
      );
      expect(announcer.properties.liveRegion, isTrue);

      // C1: Keyboard playability via Focus + KeyDownEvent places slot 1 (I1) at (2, 1)!
      final focusWidget = tester.widget<Focus>(
        find.byKey(const Key('game_keyboard_focus')),
      );
      focusWidget.focusNode!.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump();
      expect(controller.game.selectedSlotIndex, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(controller.game.cursorCol, 2);
      expect(controller.game.cursorRow, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.runEngine.board.isOccupied(2, 1), isTrue);
      expect(controller.runEngine.tray[1].placed, isTrue);

      // H2: Dedicated announcer now announces piece placement!
      final updatedAnnouncer = tester.widget<Semantics>(
        find.byKey(const Key('game_live_announcer')),
      );
      expect(updatedAnnouncer.properties.label, 'Placed');

      // C2: Pause modal pauses engine and blocks background semantics/focus
      controller.pauseGame();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.game.paused, isTrue);
      expect(find.byType(BlockSemantics), findsWidgets);

      controller.resumeGame();
      await tester.pump();
      expect(controller.game.paused, isFalse);

      // C1 & H2 on FTUE Step 2: autofocus: false, semantics present, keyboard clears row 0!
      controller.navigateTo(AppRoute.ftue);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ftue_next_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final ftueGameWidget = tester.widget<GameWidget>(
        find.byKey(const Key('ftue_practice_game_widget')),
      );
      expect(ftueGameWidget.autofocus, isFalse);

      final ftueSemantics = tester.widget<Semantics>(
        find.byKey(const Key('ftue_board_semantics')),
      );
      expect(ftueSemantics.properties.label, contains('3-cell bar'));
      expect(ftueSemantics.properties.label, isNot(contains('I3')));

      final ftueFocus = tester.widget<Focus>(
        find.byKey(const Key('ftue_keyboard_focus')),
      );
      ftueFocus.focusNode!.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.ftuePracticeCleared, isTrue);
    },
  );

  testWidgets(
    'Important #1, #2 & Minor: Keyboard autofocus works immediately without manual requestFocus on Game & FTUE Step 2; Daily Scored hides Restart & 0-move quit preserves attempt/streak; GameScreen does not pause engine on Result',
    (WidgetTester tester) async {
      final controller = await createBootedController(language: 'en');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // 1. Desktop/Web keyboard play works IMMEDIATELY on GameScreen mount (no manual requestFocus).
      controller.startClassicRun();
      controller.runEngine.startRun(
        seed: const BitMask64(42, 0),
        customInitialTray: [
          TraySlot(piece: PieceCatalog.byId('I1'), variantIndex: 0, colorId: 1),
          TraySlot(piece: PieceCatalog.byId('I1'), variantIndex: 0, colorId: 2),
          TraySlot(piece: PieceCatalog.byId('O2'), variantIndex: 0, colorId: 3),
        ],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.runEngine.board.isOccupied(1, 0), isTrue);

      // Pause confirmation dialogs include clear body explanations.
      controller.pauseGame();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('pause_restart_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('abandon your current board'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(const Key('pause_quit_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('end your current run'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // On ResultScreen, controller.game stays unpaused so 300ms desaturation animates smoothly.
      controller.resumeGame();
      controller.runEngine.quitRun();
      await controller.onGameOverOrResult();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('result_screen')), findsOneWidget);
      expect(controller.game.paused, isFalse);

      // 2. Daily Scored: PauseOverlay hides Restart, shows dailyScoredNoRestartNote,
      //    restartGame() is blocked, and 0-move quit does NOT burn attempt, streak, or totalRuns!
      final runsBeforeDaily = controller.save.player.totalRuns;
      final streakBeforeDaily = controller.save.daily.streak;
      controller.startDailyRun(scored: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.runEngine.mode, GameMode.dailyScored);

      controller.pauseGame();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('pause_restart_button')), findsNothing);
      expect(
        find.byKey(const Key('pause_daily_no_restart_note')),
        findsOneWidget,
      );
      expect(
        find.textContaining('1 attempt per day and cannot be restarted'),
        findsOneWidget,
      );

      // Programmatic restartGame() is also blocked for dailyScored.
      controller.restartGame();
      expect(controller.isPaused, isTrue);
      expect(controller.runEngine.mode, GameMode.dailyScored);

      // Quitting with 0 placements returns cleanly to Home without burning the scored attempt!
      await controller.quitGame();
      await tester.pumpAndSettle();
      expect(controller.activeRoute, AppRoute.home);
      expect(controller.hasCompletedDailyToday, isFalse);
      expect(controller.save.daily.streak, streakBeforeDaily);
      expect(controller.save.player.totalRuns, runsBeforeDaily);

      // 3. FTUE Step 2 auto-focuses keyboard immediately without manual requestFocus!
      controller.navigateTo(AppRoute.ftue);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ftue_next_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.ftuePracticeCleared, isTrue);
    },
  );
}
