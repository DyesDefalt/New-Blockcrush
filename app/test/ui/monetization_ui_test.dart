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
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
        ),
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

      // 6. RT-13: Restore Purchases reports exact restored count (1 purchased).
      final restoreFinder = find.byKey(const Key('shop_restore_button'));
      await tester.scrollUntilVisible(
        restoreFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(restoreFinder);
      await tester.pumpAndSettle();
      expect(find.text('Restored 1 purchase(s).'), findsOneWidget);

      controller.dispose();
    },
  );

  testWidgets(
    'RT-13: Restore reports none found when empty, and remove_ads_bundle grants neon if sunset already owned',
    (WidgetTester tester) async {
      final iap = FakeIapService(currency: 'USD');
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
        ),
        entitlements: const EntitlementsSaveData(
          themes: ['classic', 'monochrome', 'sunset'],
        ),
      );
      final services = ServiceRegistry.fake(
        save: InMemorySaveService(initialData: save),
        iap: iap,
      );
      final controller = AppController(services: services);
      await controller.boot(splashDelay: Duration.zero);
      await controller.loadShopProducts();
      controller.navigateTo(AppRoute.shop);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      final restoreFinder = find.byKey(const Key('shop_restore_button'));
      await tester.scrollUntilVisible(
        restoreFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(restoreFinder);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No previous non-consumable purchases were found for this account.',
        ),
        findsOneWidget,
      );

      // Purchasing remove_ads_bundle when sunset is already owned unlocks neon!
      final res = await controller.purchaseSku(IapCatalog.removeAdsBundle);
      expect(res.status, IapPurchaseStatus.purchased);
      expect(controller.save.entitlements.removeAds, isTrue);
      expect(controller.save.entitlements.themes, contains('neon'));

      controller.dispose();
    },
  );

  testWidgets('Rescue offer displays BOTH Watch Ad and 250-coin buttons', (
    WidgetTester tester,
  ) async {
    final save = SaveData.initial().copyWith(
      settings: const SettingsSaveData(language: 'en'),
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
      player: const PlayerSaveData(coins: 500),
    );
    final services = ServiceRegistry.fake(
      save: InMemorySaveService(initialData: save),
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);

    final i1 = PieceCatalog.byId('I1').variants.first;
    final board2 = BoardModel();
    for (var i = 0; i < 8; i++) {
      if (i != 3 && i != 4) {
        board2.place(i1, i, 3, 1);
        board2.place(i1, i, 4, 1);
        board2.place(i1, 3, i, 1);
        board2.place(i1, 4, i, 1);
      }
    }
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
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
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
