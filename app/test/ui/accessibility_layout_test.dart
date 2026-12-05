import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:kubosnap/ui/app_controller.dart';

void main() {
  Future<AppController> createBootedController() async {
    final save = SaveData.initial().copyWith(
      settings: const SettingsSaveData(language: 'en'),
      flags: const FlagsSaveData(consentGranted: true, ftueComplete: true),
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

  testWidgets(
    'Zero overflow at Size(360, 800) with 1.5x text scale across Home, Game, League, Shop, Settings, and Daily',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final overflowErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        overflowErrors.add(details);
      };

      final controller = await createBootedController();
      addTearDown(controller.dispose);

      try {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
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
        expect(
          overflowErrors,
          isEmpty,
          reason: 'Home screen overflowed at 1.5x',
        );

        // Game (Flame GameWidget runs continuous ticker -> use bounded pump)
        controller.startClassicRun();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('game_screen')), findsOneWidget);
        expect(
          overflowErrors,
          isEmpty,
          reason: 'Game screen overflowed at 1.5x',
        );

        // League
        controller.navigateTo(AppRoute.league);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('league_screen')), findsOneWidget);
        expect(
          overflowErrors,
          isEmpty,
          reason: 'League screen overflowed at 1.5x',
        );

        // Shop
        controller.navigateTo(AppRoute.shop);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('shop_screen')), findsOneWidget);
        expect(
          overflowErrors,
          isEmpty,
          reason: 'Shop screen overflowed at 1.5x',
        );

        // Settings
        controller.navigateTo(AppRoute.settings);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('settings_screen')), findsOneWidget);
        expect(
          overflowErrors,
          isEmpty,
          reason: 'Settings screen overflowed at 1.5x',
        );

        // Daily
        controller.navigateTo(AppRoute.daily);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('daily_screen')), findsOneWidget);
        expect(
          overflowErrors,
          isEmpty,
          reason: 'Daily screen overflowed at 1.5x',
        );
      } finally {
        FlutterError.onError = previousOnError;
      }
    },
  );

  testWidgets(
    'GameScreen exposes Semantics board summary and >= 48dp touch targets',
    (WidgetTester tester) async {
      final controller = await createBootedController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // Check Home touch targets >= 48dp
      final playSize = tester.getSize(
        find.byKey(const Key('home_play_classic_button')),
      );
      expect(playSize.height, greaterThanOrEqualTo(48));
      final a11ySize = tester.getSize(
        find.byKey(const Key('quick_a11y_button')),
      );
      expect(a11ySize.width, greaterThanOrEqualTo(48));
      expect(a11ySize.height, greaterThanOrEqualTo(48));

      // Enter GameScreen and verify Semantics board summary + Pause/A11y >= 48dp
      controller.startClassicRun();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final pauseSize = tester.getSize(
        find.byKey(const Key('game_pause_button')),
      );
      expect(pauseSize.width, greaterThanOrEqualTo(48));
      expect(pauseSize.height, greaterThanOrEqualTo(48));

      final semanticsWidget = tester.widget<Semantics>(
        find.byKey(const Key('game_board_semantics')),
      );
      expect(
        semanticsWidget.properties.label,
        contains('64 empty cells, 0 filled'),
      );
      expect(semanticsWidget.properties.label, contains('Tray slot 1'));
    },
  );
}
