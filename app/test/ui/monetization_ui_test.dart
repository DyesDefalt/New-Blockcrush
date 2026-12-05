import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:kubosnap/ui/app_controller.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Shop displays SDK prices, requires confirmation before purchase(), marks Monochrome free, and uses honest Remove Ads copy',
    (WidgetTester tester) async {
      final iap = FakeIapService(currency: 'IDR');
      final ads = FakeAdService();
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(consentGranted: true, ftueComplete: true),
      );
      final services = ServiceRegistry.fake(
        save: InMemorySaveService(initialData: save),
        iap: iap,
        ads: ads,
      );
      final controller = AppController(services: services);
      await controller.boot(splashDelay: Duration.zero);
      await controller.loadShopProducts();
      controller.navigateTo(AppRoute.shop);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // 1. SDK price rendered (never hardcoded)
      expect(find.text('Rp 39.000'), findsWidgets);

      // 2. Honest Remove Ads copy never claims "no ads" or "tanpa iklan"
      final allTextEn = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => (t.data ?? '').toLowerCase())
          .join(' ');
      expect(allTextEn, isNot(contains('no ads')));
      expect(allTextEn, isNot(contains('tanpa iklan')));
      expect(allTextEn, contains('rewarded ads remain optional'));

      // Verify Indonesian copy also never claims "tanpa iklan"
      await controller.setLanguage('id');
      await tester.pumpAndSettle();
      final allTextId = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => (t.data ?? '').toLowerCase())
          .join(' ');
      expect(allTextId, isNot(contains('tanpa iklan')));
      await controller.setLanguage('en');
      await tester.pumpAndSettle();

      // 3. Tapping buy opens confirmation dialog first; Cancel does NOT call purchase()
      final buyBtn = find.byKey(const Key('shop_buy_remove_ads'));
      await tester.ensureVisible(buyBtn);
      await tester.tap(buyBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('shop_confirm_purchase_dialog')),
        findsOneWidget,
      );
      expect(iap.purchaseHistory, isEmpty);

      await tester.tap(find.byKey(const Key('shop_confirm_cancel_button')));
      await tester.pumpAndSettle();
      expect(iap.purchaseHistory, isEmpty);

      // 4. Confirming calls purchase() and grants Remove Ads entitlement
      await tester.tap(buyBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shop_confirm_ok_button')));
      await tester.pumpAndSettle();

      expect(iap.purchaseHistory, hasLength(1));
      expect(iap.purchaseHistory.first.sku, IapCatalog.removeAds);
      expect(controller.save.entitlements.removeAds, isTrue);
      expect(ads.menuBannerVisible, isFalse);

      // 5. Scroll to Monochrome theme and verify it is explicitly Free
      final monoFinder = find.byKey(const Key('shop_theme_free_monochrome'));
      await tester.scrollUntilVisible(
        monoFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(monoFinder, findsOneWidget);
      expect(
        find.descendant(of: monoFinder, matching: find.text('Free')),
        findsOneWidget,
      );

      controller.dispose();
    },
  );

  testWidgets('Rescue offer displays BOTH Watch Ad and 250-coin buttons', (
    WidgetTester tester,
  ) async {
    final save = SaveData.initial().copyWith(
      settings: const SettingsSaveData(language: 'en'),
      flags: const FlagsSaveData(consentGranted: true, ftueComplete: true),
      player: const PlayerSaveData(coins: 500),
    );
    final services = ServiceRegistry.fake(
      save: InMemorySaveService(initialData: save),
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);

    // Construct a deterministic run that hits score >= 500 and triggers RescueOffer.
    // Fill rows 0..7 except a single O2 (2x2) pocket at (6, 0) while tray has
    // slot 0 = O2 (completes 2 rows + 2 cols -> >500 pts? Wait: let's clear 4 lines!).
    // Even simpler: pre-fill rows 0..3 cols 0..6 (7 cells per row) and cols 0..7 rows 4..7
    // with one vertical I4 at (7, 0) -> clears 4 rows (32 cells -> 32*10*2.5 = 800 pts >= 500!),
    // wait after clearing 4 rows the board would have space. Instead, let's place an I1 that
    // triggers a 2-line clear? No: 1 row (8 cells) + 1 col (8 cells) = 15 cells -> 150*1.5 = 225.
    // To reach >= 500 AND have no remaining moves for slot 1 (O3 3x3), fill rows 4..7 with
    // checkerboard pattern leaving no 3x3 gap, and fill rows 0..3 cols 0..6 (7 cells each)
    // plus checkerboard in rows 0..3? Wait: if rows 0..3 clear, those 4 rows become empty so
    // O3 WOULD fit! So instead: reach score >= 500 FIRST via a 4-row clear, then place a piece
    // that fills the board so O3 can't fit!
    final board = BoardModel();
    final i1 = PieceCatalog.byId('I1').variants.first;
    // Rows 0..3: fill x = 0..6 (7 cells each) -> placing vertical I4 at (7,0) clears 4 rows = 800 pts!
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 7; x++) {
        board.place(i1, x, y, 1);
      }
    }
    // Rows 4..7: fill every 2nd cell in a grid so no 3x3 fits in rows 4..7
    for (var y = 4; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        if ((x + y).isEven) board.place(i1, x, y, 2);
      }
    }
    final i4Vertical = PieceCatalog.byId('I4').variants
        .firstWhere((v) => v.height == 4);
    final tray = <TraySlot>[
      TraySlot(
        piece: PieceCatalog.byId('I4'),
        variantIndex: i4Vertical.variantIndex,
        colorId: 1,
      ),
      TraySlot(piece: PieceCatalog.byId('O3'), variantIndex: 0, colorId: 2),
      TraySlot(piece: PieceCatalog.byId('O3'), variantIndex: 0, colorId: 3),
    ];
    controller.runEngine.startRun(
      seed: DeterministicRng.defaultSeed,
      mode: GameMode.classic,
      initialBoard: board,
      customInitialTray: tray,
    );
    // Step 1: Place I4 vertical at (7,0) -> clears 4 rows, score = 800 (>= 500)!
    final o1 = controller.runEngine.placePiece(0, 7, 0);
    expect(o1.accepted, isTrue);
    expect(controller.runEngine.score, greaterThanOrEqualTo(500));

    // Step 2: Fill every row 0..3 with alternating blockers except (0,0), (1,0), (2,0) etc.
    // Wait: let's place blockers on board directly via a single O3-blocking pattern in rows 0..3
    // by placing slot 1 (O3) at (0,0), then slot 2 (O3) at (3,0), wait we want RunEngine to
    // transition into RunPhase.rescueOffer! Let's start with rows 0..3 having columns 2 and 5
    // occupied? No, easier: place O3 at (0,0), then refill won't happen until all 3 placed.
    // Let's make rows 0..3 have only ONE 3x3 spot at (0,0) after the 4-row clear? Not possible
    // because clearing 4 rows empties all 4 rows.
    // Instead, clear 2 rows + 2 cols (4 lines = 28 cells -> 28*10*2.5 = 700 pts!) while keeping
    // the 4 remaining quadrants filled with blockers!
    final board2 = BoardModel();
    // Fill every cell except (2,2) and (5,5)? No: rows 2,5 and cols 2,5 full EXCEPT (2,2)?
    // If rows 0, 3 and cols 0, 3 are all filled except (0,0), and we place I1 at (0,0)?
    // Only row 0 and col 0 contain (0,0). What if we place O2 at (3,3) completing rows 3,4 and cols 3,4?
    // Yes!! Rows 3,4 and cols 3,4 have 4 lines -> 28 cells cleared -> 28 * 10 * 2.5 = 700 pts!
    // And all 4 corner 3x3 quadrants (0..2, 0..2), (5..7, 0..2), (0..2, 5..7), (5..7, 5..7)
    // can have a blocker in their center so NO O3 (3x3) can fit anywhere after the clear!
    for (var i = 0; i < 8; i++) {
      // Fill rows 3 & 4 except cols 3 & 4
      if (i != 3 && i != 4) {
        board2.place(i1, i, 3, 1);
        board2.place(i1, i, 4, 1);
        // Fill cols 3 & 4 except rows 3 & 4
        board2.place(i1, 3, i, 1);
        board2.place(i1, 4, i, 1);
      }
    }
    // Place blockers so no 3x3 fits anywhere on the board after rows 3,4 and cols 3,4 clear:
    // Block centers of every 3x3 region: (1,1), (1,6), (6,1), (6,6), plus (1,3)? No (1,3) is cleared.
    // Wait: after rows 3,4 and cols 3,4 clear, rows 3,4 and cols 3,4 are empty (width 2 only!).
    // Any 3x3 MUST touch at least one cell outside rows 3,4 AND outside cols 3,4.
    // Placing blockers at (1,1), (1,2), (2,1), (2,2), (5,1), (6,1), (5,2), (6,2),
    // (1,5), (2,5), (1,6), (2,6), (5,5), (6,5), (5,6), (6,6) guarantees ZERO 3x3 fits!
    for (final (bx, by) in const [
      (1, 1),
      (2, 1),
      (1, 2),
      (2, 2),
      (5, 1),
      (6, 1),
      (5, 2),
      (6, 2),
      (1, 5),
      (2, 5),
      (1, 6),
      (2, 6),
      (5, 5),
      (6, 5),
      (5, 6),
      (6, 6),
    ]) {
      board2.place(i1, bx, by, 3);
    }

    final rescueTray = <TraySlot>[
      TraySlot(piece: PieceCatalog.byId('O2'), variantIndex: 0, colorId: 1),
      TraySlot(piece: PieceCatalog.byId('O3'), variantIndex: 0, colorId: 2),
      TraySlot(piece: PieceCatalog.byId('O3'), variantIndex: 0, colorId: 3),
    ];

    controller.navigateTo(AppRoute.game);
    controller.runEngine.startRun(
      seed: DeterministicRng.defaultSeed,
      mode: GameMode.classic,
      initialBoard: board2,
      customInitialTray: rescueTray,
    );

    final outcome = controller.runEngine.placePiece(0, 3, 3);
    expect(outcome.accepted, isTrue);
    expect(controller.runEngine.score, greaterThanOrEqualTo(500));
    expect(controller.runEngine.phase, RunPhase.rescueOffer);

    await tester.pumpWidget(
      KuboSnapApp(controller: controller, splashDuration: Duration.zero),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Rescue offer shows BOTH Watch Ad (~30s) AND Use 250 Coins + Decline
    expect(find.byKey(const Key('rescue_offer_panel')), findsOneWidget);
    expect(find.byKey(const Key('rescue_watch_ad_button')), findsOneWidget);
    expect(find.text('Watch Ad (~30s)'), findsOneWidget);
    expect(find.byKey(const Key('rescue_use_coins_button')), findsOneWidget);
    expect(find.text('Use 250 Coins'), findsOneWidget);
    expect(find.byKey(const Key('rescue_decline_button')), findsOneWidget);

    controller.dispose();
  });

  testWidgets('League screen displays ZERO ads', (WidgetTester tester) async {
    final ads = FakeAdService();
    final save = SaveData.initial().copyWith(
      settings: const SettingsSaveData(language: 'en'),
      flags: const FlagsSaveData(consentGranted: true, ftueComplete: true),
    );
    final services = ServiceRegistry.fake(
      save: InMemorySaveService(initialData: save),
      ads: ads,
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);
    controller.navigateTo(AppRoute.league);
    await controller.loadLeaderboard(LeaderboardTab.league);

    await tester.pumpWidget(
      KuboSnapApp(controller: controller, splashDuration: Duration.zero),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('league_screen')), findsOneWidget);
    expect(find.byKey(const Key('menu_banner_ad')), findsNothing);
    expect(ads.menuBannerVisible, isFalse);
    expect(ads.interstitialShownCount, 0);

    controller.dispose();
  });
}
