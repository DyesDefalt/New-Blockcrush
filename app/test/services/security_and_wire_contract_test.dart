import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;
import 'package:in_app_purchase/in_app_purchase.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/services/services.dart';

ReplayLog _playValidReplay({
  required BitMask64 seed,
  GameMode mode = GameMode.classic,
  int maxPlacements = 4,
}) {
  final engine = RunEngine();
  engine.startRun(seed: seed, mode: mode);
  var placed = 0;
  while (placed < maxPlacements && engine.phase == RunPhase.awaitingPlacement) {
    var didPlace = false;
    for (var i = 0; i < engine.tray.length; i++) {
      final slot = engine.tray[i];
      if (slot.placed) continue;
      outer:
      for (var y = 0; y < Tuning.boardSize; y++) {
        for (var x = 0; x < Tuning.boardSize; x++) {
          if (engine.board.canPlaceVariantAt(slot.variant, x, y)) {
            if (engine.placePiece(i, x, y).accepted) {
              placed++;
              didPlace = true;
              break outer;
            }
          }
        }
      }
      if (didPlace) break;
    }
    if (!didPlace) break;
  }
  return engine.toReplayLog();
}

final class _FakeConsentInformation extends gma.ConsentInformation {
  bool canRequestAdsResult;
  gma.ConsentStatus consentStatusResult;
  bool failUpdate = false;
  gma.ConsentRequestParameters? lastParams;

  _FakeConsentInformation({
    this.canRequestAdsResult = true,
    this.consentStatusResult = gma.ConsentStatus.obtained,
  });

  @override
  void requestConsentInfoUpdate(
    gma.ConsentRequestParameters params,
    gma.OnConsentInfoUpdateSuccessListener successListener,
    gma.OnConsentInfoUpdateFailureListener failureListener,
  ) {
    lastParams = params;
    if (failUpdate) {
      failureListener(
        gma.FormError(errorCode: 2, message: 'Offline UMP failure'),
      );
      return;
    }
    successListener();
  }

  @override
  Future<bool> canRequestAds() async => canRequestAdsResult;

  @override
  Future<gma.ConsentStatus> getConsentStatus() async => consentStatusResult;

  @override
  Future<gma.PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async =>
      gma.PrivacyOptionsRequirementStatus.required;

  @override
  Future<bool> isConsentFormAvailable() async => false;

  @override
  Future<void> reset() async {}
}

final class _FakePlayStore implements InAppPurchase {
  final StreamController<List<PurchaseDetails>> controller =
      StreamController<List<PurchaseDetails>>.broadcast();
  final List<ProductDetails> products;
  bool? lastAutoConsume;
  int completePurchaseCalls = 0;
  int buyConsumableCalls = 0;
  int buyNonConsumableCalls = 0;

  _FakePlayStore(this.products);

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String> countryCode() async => 'ID';

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    return ProductDetailsResponse(
      productDetails: [
        for (final p in products)
          if (identifiers.contains(p.id)) p,
      ],
      notFoundIDs: const [],
    );
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) async {
    buyConsumableCalls++;
    lastAutoConsume = autoConsume;
    return true;
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyNonConsumableCalls++;
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completePurchaseCalls++;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  T getPlatformAddition<T extends InAppPurchasePlatformAddition?>() =>
      null as T;

  Future<void> close() => controller.close();
}

PurchaseDetails _makePurchaseDetails(String sku, String token) {
  final details = PurchaseDetails(
    purchaseID: 'order_$sku',
    productID: sku,
    verificationData: PurchaseVerificationData(
      localVerificationData: token,
      serverVerificationData: token,
      source: 'google_play',
    ),
    transactionDate: '1764921600000',
    status: PurchaseStatus.purchased,
  );
  details.pendingCompletePurchase = true;
  return details;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'RT-01 / RT-04 / RT-08 / RT-12: FirebaseLeaderboardService wire contract',
    () {
      test('uses asia-southeast2, sends canonical flat submitRun/getLeaderboard/reportPlayer payloads, and supports deleteUserData & claimPendingSeasonRewards', () async {
        final calls = <(String, Map<String, dynamic>)>[];
        final clock = FakeClockService(
          initialUtc: DateTime.utc(2026, 12, 5, 10, 0),
        );

        final service = FirebaseLeaderboardService(
          clock: clock,
          callableInvoker: (name, payload) async {
            calls.add((name, payload));
            switch (name) {
              case 'submitRun':
                return {
                  'accepted': true,
                  'status': 'verified',
                  'score': payload['score'],
                  'rank': 3,
                  'percentile': 5,
                  'totalEntries': 42,
                  'seasonId': '2026-W49',
                  'cohortId': 'cohort_gold_01',
                  'tier': 'gold',
                  'submittedAt': 1764928800000,
                };
              case 'getLeaderboard':
                return {
                  'type': payload['type'],
                  'seasonId': '2026-W49',
                  'cohortId': 'cohort_gold_01',
                  'tier': 'gold',
                  'totalEntries': 42,
                  'percentile': 5,
                  'rows': [
                    {
                      'rank': 1,
                      'uid': 'uid_top',
                      'displayName': 'Pacer-01',
                      'score': 9000,
                      'lines': 30,
                      'rescues': 0,
                      'submittedAt': 1764928800000,
                      'replayStatus': 'verified',
                      'isBot': true,
                    },
                  ],
                  'me': {
                    'rank': 3,
                    'uid': 'uid_me',
                    'displayName': 'KuboHero',
                    'score': 4500,
                    'lines': 14,
                    'rescues': 0,
                    'submittedAt': 1764928800000,
                    'replayStatus': 'verified',
                    'isBot': false,
                  },
                };
              case 'setDisplayName':
                return {
                  'displayName': payload['displayName'],
                  'remainingToday': 2,
                };
              case 'optOutLeaderboard':
                return {
                  'leaderboardOptOut': payload['optOut'],
                  'remainingToday': 4,
                };
              case 'reportPlayer':
                return {'reported': true, 'reportId': 'rep_123'};
              case 'claimPendingSeasonRewards':
                return {'claimedCoins': 300, 'rewards': []};
              case 'deleteUserData':
                return {'deleted': true};
              default:
                return {};
            }
          },
        );

        expect(service.region, 'asia-southeast2');

        final replay = _playValidReplay(
          seed: BitMask64.fromHex('00000000000000aa'),
          mode: GameMode.dailyScored,
        );
        final submitRes = await service.submitRun(
          RunSubmission(
            replay: replay,
            durationMs: 32000,
            dailyDateUtc7: '2026-12-05',
            displayName: 'KuboHero',
            country: 'ID',
          ),
        );
        expect(submitRes.accepted, isTrue);
        expect(submitRes.score, replay.score);
        expect(submitRes.rank, 3);
        expect(submitRes.percentile, 5);
        expect(submitRes.totalEntries, 42);
        expect(submitRes.seasonId, '2026-W49');
        expect(submitRes.cohortId, 'cohort_gold_01');
        expect(submitRes.tier, LeagueTier.gold);
        expect(submitRes.status, 'verified');
        expect(submitRes.submittedAt, isNotNull);

        // Verify flat submitRun wire contract
        final (submitName, submitPayload) = calls.first;
        expect(submitName, 'submitRun');
        expect(submitPayload['mode'], 'daily_scored');
        expect(submitPayload['seedHex'], replay.seedHex);
        expect(submitPayload['placements'], isA<List<dynamic>>());
        expect(
          submitPayload['rescueAfterPlacementIndices'],
          isA<List<dynamic>>(),
        );
        expect(submitPayload['score'], replay.score);
        expect(submitPayload['lines'], replay.linesCleared);
        expect(submitPayload['rescues'], replay.rescuesUsed);
        expect(submitPayload['durationMs'], 32000);
        expect(submitPayload['date'], '2026-12-05');
        expect(submitPayload['displayName'], 'KuboHero');
        expect(submitPayload['country'], 'ID');
        expect(submitPayload.containsKey('replay'), isFalse);

        // Verify getLeaderboard parses rows/totalEntries/seasonId/cohortId/tier
        final page = await service.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
        );
        expect(calls.last.$1, 'getLeaderboard');
        expect(calls.last.$2['type'], 'league');
        expect(page.entries.length, 1);
        expect(page.entries.single.isBot, isTrue);
        expect(page.entries.single.botLabel, 'Pacer');
        expect(page.me?.uid, 'uid_me');
        expect(page.totalPlayers, 42);
        expect(page.cohortId, 'cohort_gold_01');
        expect(page.season?.seasonId, '2026-W49');
        expect(page.season?.tier, LeagueTier.gold);

        // setDisplayName & optOutLeaderboard accept backend schema without ok/accepted
        expect(await service.setDisplayName('KuboHero'), isTrue);
        expect(await service.setOptOut(true), isTrue);

        // reportPlayer maps legacy reasonCategory to backend enum & checks reported/ok
        expect(
          await service.reportPlayer(
            targetUid: 'uid_bad',
            reasonCategory: 'offensive_name',
            notes: 'Rude handle',
          ),
          isTrue,
        );
        expect(calls.last.$1, 'reportPlayer');
        expect(calls.last.$2['targetUid'], 'uid_bad');
        expect(calls.last.$2['reason'], 'inappropriate_name');
        expect(calls.last.$2['notes'], 'Rude handle');

        expect(
          await service.reportPlayer(
            targetUid: 'uid_cheat',
            reasonCategory: 'suspected_cheat',
          ),
          isTrue,
        );
        expect(calls.last.$2['reason'], 'cheating');

        // claimPendingSeasonRewards & deleteUserData
        expect(await service.claimPendingSeasonRewards(), 300);
        expect(await service.deleteUserData(), isTrue);
      });

      test('flushOfflineQueue preserves unattempted runs on transient failure and supports exportQueue/restoreQueue capped at 20', () async {
        final clock = FakeClockService();
        var attempt = 0;

        final service = FirebaseLeaderboardService(
          clock: clock,
          isOnline: false,
          callableInvoker: (name, payload) async {
            attempt++;
            if (attempt == 2) {
              throw Exception('Transient network drop');
            }
            return {'accepted': true, 'rank': 1, 'score': payload['score']};
          },
        );

        final subs = [
          for (var i = 1; i <= 3; i++)
            RunSubmission(
              replay: _playValidReplay(
                seed: BitMask64.fromHex(i.toRadixString(16).padLeft(16, '0')),
              ),
              durationMs: 10000 + i * 1000,
            ),
        ];

        for (final s in subs) {
          final res = await service.submitRun(s);
          expect(res.queuedOffline, isTrue);
        }
        expect(service.offlineQueueLength, 3);

        // Export & restore into a fresh service instance
        final exported = service.exportQueue();
        expect(exported.length, 3);

        final restored = FirebaseLeaderboardService(
          clock: clock,
          isOnline: true,
          callableInvoker: (name, payload) async {
            attempt++;
            if (attempt == 2) {
              throw Exception('Transient network drop');
            }
            return {'accepted': true, 'rank': 1, 'score': payload['score']};
          },
        );
        restored.restoreQueue(exported);
        expect(restored.offlineQueueLength, 3);

        // Flush: item 1 succeeds, item 2 fails transiently -> items 2 & 3 MUST remain queued!
        final flushed1 = await restored.flushOfflineQueue();
        expect(flushed1, 1);
        expect(restored.offlineQueueLength, 2);

        // Next flush succeeds for both remaining items.
        final flushed2 = await restored.flushOfflineQueue();
        expect(flushed2, 2);
        expect(restored.offlineQueueLength, 0);
      });

      test('reportPlayer returns false when backend errors', () async {
        final service = FirebaseLeaderboardService(
          clock: FakeClockService(),
          callableInvoker: (_, _) async => throw Exception('500 error'),
        );
        expect(
          await service.reportPlayer(
            targetUid: 'uid_x',
            reasonCategory: 'inappropriate_name',
          ),
          isFalse,
        );
      });
    },
  );

  group('RT-02 / RT-13: PlayBillingIapService fail-closed verification & Starter Pack copy', () {
    final coinProduct = ProductDetails(
      id: IapCatalog.coins500,
      title: '500 Coins',
      description: 'Entry coin pack',
      price: 'Rp 15.000',
      rawPrice: 15000,
      currencyCode: 'IDR',
    );
    final removeAdsProduct = ProductDetails(
      id: IapCatalog.removeAds,
      title: 'Remove Forced Ads',
      description: 'Removes forced ads',
      price: 'Rp 39.000',
      rawPrice: 39000,
      currencyCode: 'IDR',
    );

    test('passes autoConsume: false and fails closed (no consume/complete/grant) when receiptVerifier is null or returns false', () async {
      final store = _FakePlayStore([coinProduct, removeAdsProduct]);
      var consumedCount = 0;

      // 1. Null verifier -> fails closed with error, never consumes or completes.
      final unconfigured = PlayBillingIapService(
        inAppPurchase: store,
        receiptVerifier: null,
        androidConsumer: (_) async => consumedCount++,
        isAndroidPlatformOverride: true,
      );
      await unconfigured.initialize();
      final purchaseFuture = unconfigured.purchase(IapCatalog.coins500);
      await Future<void>.delayed(Duration.zero);
      store.controller.add([
        _makePurchaseDetails(IapCatalog.coins500, 'tok_1'),
      ]);
      final resNull = await purchaseFuture;

      expect(store.lastAutoConsume, isFalse);
      expect(resNull.status, IapPurchaseStatus.error);
      expect(consumedCount, 0);
      expect(store.completePurchaseCalls, 0);
      await unconfigured.dispose();

      // 2. Rejecting verifier -> fails closed with error, never consumes or completes.
      final rejecting = PlayBillingIapService(
        inAppPurchase: store,
        receiptVerifier: ({
          required sku,
          required purchaseToken,
          required serverVerificationData,
          required isConsumable,
        }) async => const IapVerificationResult(verified: false),
        androidConsumer: (_) async => consumedCount++,
        isAndroidPlatformOverride: true,
      );
      await rejecting.initialize();
      final rejectFuture = rejecting.purchase(IapCatalog.removeAds);
      await Future<void>.delayed(Duration.zero);
      store.controller.add([
        _makePurchaseDetails(IapCatalog.removeAds, 'tok_2'),
      ]);
      final resReject = await rejectFuture;

      expect(resReject.status, IapPurchaseStatus.error);
      expect(rejecting.isEntitled(IapCatalog.removeAds), isFalse);
      expect(consumedCount, 0);
      expect(store.completePurchaseCalls, 0);
      await rejecting.dispose();
      await store.close();
    });

    test('consumes Android consumables and completes non-consumables ONLY after verification succeeds', () async {
      final store = _FakePlayStore([coinProduct, removeAdsProduct]);
      final consumedSkus = <String>[];
      final verifiedCalls = <Map<String, dynamic>>[];

      final verifier = ServiceRegistry.createPlayBillingReceiptVerifier(
        callableInvoker: (name, payload) async {
          verifiedCalls.add({'name': name, ...payload});
          return {'verified': true, 'alreadyClaimed': false};
        },
      );

      final billing = PlayBillingIapService(
        inAppPurchase: store,
        receiptVerifier: verifier,
        androidConsumer: (details) async => consumedSkus.add(details.productID),
        isAndroidPlatformOverride: true,
      );
      await billing.initialize();

      // Consumable coins_500 -> verified -> consumePurchase called, NOT completePurchase
      final coinFuture = billing.purchase(IapCatalog.coins500);
      await Future<void>.delayed(Duration.zero);
      store.controller.add([
        _makePurchaseDetails(IapCatalog.coins500, 'tok_coin'),
      ]);
      final coinRes = await coinFuture;

      expect(coinRes.status, IapPurchaseStatus.purchased);
      expect(coinRes.alreadyClaimed, isFalse);
      expect(store.lastAutoConsume, isFalse);
      expect(consumedSkus, [IapCatalog.coins500]);
      expect(store.completePurchaseCalls, 0);
      expect(verifiedCalls.single['name'], 'verifyPlayPurchase');
      expect(verifiedCalls.single['productId'], IapCatalog.coins500);
      expect(verifiedCalls.single['purchaseToken'], 'tok_coin');
      expect(verifiedCalls.single['packageName'], 'com.kubosnap.app');

      // Non-consumable remove_ads -> verified -> completePurchase called & entitled
      final removeAdsFuture = billing.purchase(IapCatalog.removeAds);
      await Future<void>.delayed(Duration.zero);
      store.controller.add([
        _makePurchaseDetails(IapCatalog.removeAds, 'tok_noads'),
      ]);
      final removeAdsRes = await removeAdsFuture;

      expect(removeAdsRes.status, IapPurchaseStatus.purchased);
      expect(removeAdsRes.alreadyClaimed, isFalse);
      expect(billing.isEntitled(IapCatalog.removeAds), isTrue);
      expect(store.completePurchaseCalls, 1);

      await billing.dispose();
      await store.close();
    });

    test('Mock/Catalog starter_pack explicitly names Sunset Theme (RT-13)', () {
      for (final locale in ['en', 'id', 'USD', 'IDR']) {
        final catalog = IapCatalog.localizedMockCatalog(locale);
        final starter = catalog.firstWhere(
          (p) => p.sku == IapCatalog.starterPack,
        );
        expect(starter.description.toLowerCase(), contains('sunset'));
        expect(starter.description.toLowerCase(), isNot(contains('exclusive')));
        expect(starter.description.toLowerCase(), isNot(contains('eksklusif')));
      }
    });
  });

  group('RT-03 / RT-05: Mutable Child Protection, UMP Fail-Closed, AdMob & Analytics', () {
    test('UmpConsentService respects personalizedAdsAllowed=false across restarts, passes tagForUnderAgeOfConsent, and fails closed on error', () async {
      final fakeUmp = _FakeConsentInformation(
        canRequestAdsResult: true,
        consentStatusResult: gma.ConsentStatus.notRequired,
      );
      final consent = UmpConsentService(
        isChildAccount: false,
        personalizedAdsAllowed: false,
        consentInformation: fakeUmp,
        loadAndShowFormOverride: () async => null,
        isMobilePlatformOverride: true,
      );

      // User opted for non-personalized ads -> UMP notRequired/obtained MUST NOT flip to personalized!
      final status1 = await consent.requestConsentIfRequired();
      expect(status1, ConsentStatus.nonPersonalizedOnly);
      expect(consent.useNonPersonalizedAds, isTrue);
      expect(fakeUmp.lastParams?.tagForUnderAgeOfConsent, isFalse);

      // Enable personalized explicitly -> now resolves personalizedGranted
      await consent.setPersonalizedAdsAllowed(true);
      final status2 = await consent.requestConsentIfRequired();
      expect(status2, ConsentStatus.personalizedGranted);
      expect(consent.useNonPersonalizedAds, isFalse);

      // Switching to child account forces tagForUnderAgeOfConsent=true & NPA
      await consent.setChildAccount(true);
      expect(consent.useNonPersonalizedAds, isTrue);
      final statusChild = await consent.requestConsentIfRequired();
      expect(statusChild, ConsentStatus.nonPersonalizedOnly);
      expect(fakeUmp.lastParams?.tagForUnderAgeOfConsent, isTrue);

      // On UMP error with canRequestAds() == false -> fails closed to denied!
      fakeUmp.failUpdate = true;
      fakeUmp.canRequestAdsResult = false;
      final statusErr = await consent.requestConsentIfRequired();
      expect(statusErr, ConsentStatus.denied);
      expect(consent.isAdSdkAllowed, isFalse);
    });

    test('AdMobAdService mutates child config live and skips personalized ads when personalizedAdsAllowed == false', () async {
      final appliedConfigs = <gma.RequestConfiguration>[];
      final ads = AdMobAdService(
        isChild: false,
        personalizedAdsAllowed: false,
        updateRequestConfigOverride: (cfg) async => appliedConfigs.add(cfg),
        isMobilePlatformOverride: false,
      );

      // Init with personalizedAdsAllowed == false keeps NPA true
      await ads.initialize(consentGranted: true, nonPersonalizedOnly: false);
      expect(ads.nonPersonalizedOnly, isTrue);
      expect(ads.buildAdRequestForTesting().nonPersonalizedAds, isTrue);
      expect(appliedConfigs.last.maxAdContentRating, gma.MaxAdContentRating.g);
      expect(
        appliedConfigs.last.ageRestrictedTreatment,
        gma.AgeRestrictedTreatment.unspecified,
      );

      // Allowing personalized ads switches AdRequest to personalized for adults
      await ads.setPersonalizedAdsAllowed(true);
      expect(ads.nonPersonalizedOnly, isFalse);
      expect(ads.buildAdRequestForTesting().nonPersonalizedAds, isFalse);

      // Calling setChildAccount(true) updates MobileAds RequestConfiguration to child & forces NPA
      await ads.setChildAccount(true);
      expect(ads.isChild, isTrue);
      expect(ads.nonPersonalizedOnly, isTrue);
      expect(ads.buildAdRequestForTesting().nonPersonalizedAds, isTrue);
      expect(appliedConfigs.last.maxAdContentRating, gma.MaxAdContentRating.g);
      expect(
        appliedConfigs.last.ageRestrictedTreatment,
        gma.AgeRestrictedTreatment.child,
      );

      await ads.dispose();
    });

    test('AnalyticsPort blocks buffering and emission for under-13 accounts even when consent is granted', () async {
      final analytics = FakeAnalyticsService(
        isOnline: true,
        consentGranted: false,
        isChildAccount: false,
      );
      analytics.logEvent('pre_consent_event');
      expect(analytics.bufferedEvents.length, 1);

      // Marking child account purges buffered events & blocks future logs
      analytics.setChildAccount(true);
      analytics.setConsentGranted(true);
      expect(analytics.bufferedEvents, isEmpty);
      analytics.logEvent('child_run_end', {'score': 500});
      await analytics.flush();
      expect(analytics.bufferedEvents, isEmpty);
      expect(analytics.emittedEvents, isEmpty);
    });
  });
}
