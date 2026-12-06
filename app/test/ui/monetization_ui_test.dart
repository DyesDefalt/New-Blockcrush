import 'dart:async';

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

    // Rescue offer shows BOTH Watch Ad (~30s) AND Use 250 Coins + Decline, with ZERO fake countdown pill (R2/S3).
    expect(find.byKey(const Key('rescue_offer_panel')), findsOneWidget);
    expect(find.byKey(const Key('rescue_watch_ad_button')), findsOneWidget);
    expect(find.text('Watch Ad (~30s)'), findsOneWidget);
    expect(find.byKey(const Key('rescue_use_coins_button')), findsOneWidget);
    expect(find.text('Use 250 Coins'), findsOneWidget);
    expect(find.byKey(const Key('rescue_decline_button')), findsOneWidget);
    expect(find.text('10s left'), findsNothing);
    expect(find.byIcon(Icons.timer_outlined), findsNothing);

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

  test('Critical #4: Day-2 Daily Gift rolls over cleanly with zero idempotency collision and pre-checks cap before showRewarded', () async {
    final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15, 10));
    final ads = FakeAdService();
    final save = SaveData.initial().copyWith(
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
    );
    final services = ServiceRegistry.fake(
      clock: clock,
      ads: ads,
      save: InMemorySaveService(initialData: save),
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);

    // Day 1: Claim 1 daily gift -> dailyGiftsToday == 1.
    final day1Gift1 = await controller.claimDailyGift();
    expect(day1Gift1.applied, isTrue);
    expect(controller.save.economy.dailyGiftsToday, 1);
    expect(ads.rewardedPlacements.length, 1);

    // Advance to Day 2: ALL 3 gifts succeed with zero Day-2 collision!
    clock.advance(const Duration(days: 1));
    expect(controller.dailyGiftsRemainingToday, Tuning.dailyGiftCap);

    final day2Gift1 = await controller.claimDailyGift();
    final day2Gift2 = await controller.claimDailyGift();
    final day2Gift3 = await controller.claimDailyGift();
    expect(day2Gift1.applied, isTrue);
    expect(day2Gift2.applied, isTrue);
    expect(day2Gift3.applied, isTrue);
    expect(controller.save.economy.dailyGiftsToday, 3);
    expect(controller.save.player.coins, 4 * Tuning.dailyGiftCoins);
    expect(ads.rewardedPlacements.length, 4);

    // 4th attempt on Day 2 is blocked BEFORE showing an ad!
    final day2Gift4 = await controller.claimDailyGift();
    expect(day2Gift4.applied, isFalse);
    expect(day2Gift4.reason, 'DAILY_GIFT_CAP');
    expect(ads.rewardedPlacements.length, 4);

    controller.dispose();
  });

  testWidgets(
    'Important #5: Rewarded 12/day cap pre-checks before showRewarded across Rescue, Double Coins, and Daily Gift, and spends Remote Config rescueCoinCost',
    (WidgetTester tester) async {
      final clock = FakeClockService(initialUtc: DateTime.utc(2026, 6, 15, 12));
      final ads = FakeAdService();
      final remoteConfig = FakeRemoteConfigService(
        overrides: {RemoteConfigKeys.rescueCoinCost: 400},
      );
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(
          ageVerified: true,
          consentGranted: true,
          ftueComplete: true,
        ),
        player: const PlayerSaveData(coins: 500),
        economy: const EconomySaveData(
          dailyResetDate: '2026-06-15',
          rewardedToday: 12,
        ),
      );
      final services = ServiceRegistry.fake(
        clock: clock,
        ads: ads,
        remoteConfig: remoteConfig,
        save: InMemorySaveService(initialData: save),
      );
      final controller = AppController(services: services);
      await controller.boot(splashDelay: Duration.zero);

      // HomeScreen hides Daily Gift button and displays rewardedDailyCapReached.
      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_daily_gift_button')), findsNothing);
      expect(find.byKey(const Key('home_rewarded_cap_notice')), findsOneWidget);

      // Daily Gift pre-check returns cap error WITHOUT showing an ad.
      final giftRes = await controller.claimDailyGift();
      expect(giftRes.applied, isFalse);
      expect(giftRes.reason, 'REWARDED_DAILY_CAP');
      expect(ads.rewardedPlacements.length, 0);

      // Trigger Rescue Offer (score >= 500) to test Rescue cap + Remote rescueCoinCost (400).
      final i1 = PieceCatalog.byId('I1').variants.first;
      final board = BoardModel();
      for (var i = 0; i < 8; i++) {
        if (i != 3 && i != 4) {
          board.place(i1, i, 3, 1);
          board.place(i1, i, 4, 1);
          board.place(i1, 3, i, 1);
          board.place(i1, 4, i, 1);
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
        board.place(i1, bx, by, 3);
      }
      controller.startClassicRun();
      controller.runEngine.startRun(
        seed: DeterministicRng.defaultSeed,
        mode: GameMode.classic,
        initialBoard: board,
        customInitialTray: [
          TraySlot(piece: PieceCatalog.byId('O2'), variantIndex: 0, colorId: 1),
          TraySlot(piece: PieceCatalog.byId('O3'), variantIndex: 0, colorId: 2),
          TraySlot(piece: PieceCatalog.byId('O3'), variantIndex: 0, colorId: 3),
        ],
      );
      controller.runEngine.placePiece(0, 3, 3);
      expect(controller.runEngine.phase, RunPhase.rescueOffer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Rescue UI hides Watch Ad button, shows cap notice, and shows Remote Config cost (400).
      expect(find.byKey(const Key('rescue_watch_ad_button')), findsNothing);
      expect(
        find.byKey(const Key('rescue_rewarded_cap_notice')),
        findsOneWidget,
      );
      expect(find.text('Use 400 Coins'), findsOneWidget);

      // Rescue via ad rejected pre-ad!
      expect(await controller.rescueWithAd(), isFalse);
      expect(ads.rewardedPlacements.length, 0);

      // Rescue via coins deducts exact Remote Config cost (500 - 400 = 100).
      expect(await controller.rescueWithCoins(), isTrue);
      expect(controller.save.player.coins, 100);

      // Finish run -> ResultScreen hides Double Coins button & shows cap notice.
      controller.runEngine.quitRun();
      await controller.onGameOverOrResult();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('result_double_coins_button')), findsNothing);
      expect(
        find.byKey(const Key('result_rewarded_cap_notice')),
        findsOneWidget,
      );
      expect(await controller.claimDoubleCoins(), isFalse);
      expect(ads.rewardedPlacements.length, 0);

      controller.dispose();
    },
  );

  test('Critical #3a: AppController subscribes to late purchaseResultsStream and restores alreadyClaimed bundles without re-granting coins', () async {
    final streamController = StreamController<IapPurchaseResult>.broadcast();
    addTearDown(streamController.close);

    final iap = FakeIapService(purchaseResultsStream: streamController.stream);
    final save = SaveData.initial().copyWith(
      flags: const FlagsSaveData(
        ageVerified: true,
        consentGranted: true,
        ftueComplete: true,
      ),
    );
    final services = ServiceRegistry.fake(
      save: InMemorySaveService(initialData: save),
      iap: iap,
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);

    // 1. Late-arriving verified restore with alreadyClaimed == true restores
    //    permanent entitlements (removeAds + sunset) WITHOUT re-granting 1,000 coins!
    streamController.add(
      const IapPurchaseResult(
        sku: IapCatalog.removeAdsBundle,
        status: IapPurchaseStatus.purchased,
        purchaseToken: 'late_restore_bundle_1',
        alreadyClaimed: true,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.save.entitlements.removeAds, isTrue);
    expect(controller.save.entitlements.themes, contains('sunset'));
    expect(controller.save.entitlements.themes, isNot(contains('neon')));
    expect(controller.save.player.coins, 0);

    // 2. Late-arriving starter_pack with alreadyClaimed == true marks owned
    //    without re-granting 800 coins!
    streamController.add(
      const IapPurchaseResult(
        sku: IapCatalog.starterPack,
        status: IapPurchaseStatus.purchased,
        purchaseToken: 'late_restore_starter_1',
        alreadyClaimed: true,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.isSkuOwned(IapCatalog.starterPack), isTrue);
    expect(controller.save.player.coins, 0);

    // 3. Late-arriving fresh purchase (alreadyClaimed == false) grants coins cleanly!
    streamController.add(
      const IapPurchaseResult(
        sku: IapCatalog.coins500,
        status: IapPurchaseStatus.purchased,
        purchaseToken: 'late_fresh_coins_1',
        alreadyClaimed: false,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.save.player.coins, 500);

    // Re-emitting the exact same token is deduplicated!
    streamController.add(
      const IapPurchaseResult(
        sku: IapCatalog.coins500,
        status: IapPurchaseStatus.purchased,
        purchaseToken: 'late_fresh_coins_1',
        alreadyClaimed: false,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.save.player.coins, 500);

    controller.dispose();
  });

  testWidgets(
    'Important #8: Non-Web fallback fails IAP closed; Web Preview shows demo notices and syncs EN/ID currency',
    (WidgetTester tester) async {
      // Non-Web fallback registry must fail IAP closed (available == false).
      final defaultServices = buildDefaultServiceRegistry();
      expect(
        await defaultServices.iap.queryProducts(IapCatalog.allSkus),
        isEmpty,
      );
      final unavailablePurchase = await defaultServices.iap.purchase(
        IapCatalog.removeAds,
      );
      expect(unavailablePurchase.status, IapPurchaseStatus.unavailable);
      await defaultServices.dispose();

      // Web Preview mode shows webStagingDemoBanner & shopWebDemoNotice and switches USD/IDR on locale change.
      final iap = FakeIapService(localeCode: 'id');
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
      );
      final controller = AppController(
        services: services,
        isWebDemoOverride: true,
      );
      await controller.boot(splashDelay: Duration.zero);
      await controller.loadShopProducts();
      controller.navigateTo(AppRoute.shop);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shop_web_demo_notice')), findsOneWidget);
      expect(find.textContaining('Web Preview'), findsWidgets);
      // English locale on Web Preview synced FakeIapService to USD ($2.99).
      expect(find.text(r'$2.99'), findsWidgets);

      // Switching to Indonesian refreshes Web Preview mock prices to IDR (Rp 39.000).
      await controller.setLanguage('id');
      await tester.pumpAndSettle();
      expect(find.text('Rp 39.000'), findsWidgets);

      controller.dispose();
    },
  );
}
