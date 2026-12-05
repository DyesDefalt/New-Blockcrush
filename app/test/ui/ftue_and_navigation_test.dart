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
    'Consent -> 3-step FTUE (0 ads, 0 purchase popups) -> Home -> Game -> Pause cancels drag -> Settings (id/en & QuickA11ySheet <= 2 taps)',
    (WidgetTester tester) async {
      final ads = FakeAdService();
      final iap = FakeIapService();
      final services = ServiceRegistry.fake(ads: ads, iap: iap);
      final controller = AppController(services: services);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // 1. Consent gate before Ad SDK initialization
      expect(find.byKey(const Key('consent_screen')), findsOneWidget);
      expect(ads.initializeCalled, isFalse);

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

      // 4. Home -> Game (Flame GameWidget -> bounded pump) -> Start drag -> Pause cancels active drag cleanly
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

      // Tap Pause -> active drag is cancelled and PauseOverlay opens
      await tester.tap(find.byKey(const Key('game_pause_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.isPaused, isTrue);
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

      // 5. Home -> Settings -> Switch language 'id' <-> 'en' and colorblind via QuickA11ySheet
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

      await tester.ensureVisible(find.byKey(const Key('settings_lang_id')));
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
}
