import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/services/services.dart';

/// Plays a short deterministic valid run using [RunEngine] so [ReplayValidator]
/// accepts the resulting [ReplayLog].
ReplayLog _buildValidReplayLog({
  required BitMask64 seed,
  GameMode mode = GameMode.classic,
  int maxPlacements = 6,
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
            final res = engine.placePiece(i, x, y);
            if (res.accepted) {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Consent & Ad SDK initialization invariants', () {
    test(
      'Ad SDK never initializes or serves ads before consent check',
      () async {
        final ads = FakeAdService(interstitialReady: true, rewardedReady: true);
        final consent = FakeConsentService(
          initialStatus: ConsentStatus.unknown,
          nextRequestResult: ConsentStatus.personalizedGranted,
        );

        // Before consent check: ads must remain disabled.
        expect(consent.status, ConsentStatus.unknown);
        expect(consent.isAdSdkAllowed, isFalse);
        expect(consent.useNonPersonalizedAds, isTrue);
        expect(ads.initializeCalled, isFalse);
        expect(ads.isInterstitialReady, isFalse);
        expect(await ads.showInterstitial(), isFalse);
        expect(
          await ads.showRewarded(placement: 'rescue'),
          AdRewardOutcome.disabled,
        );

        // Registry enforces consent FIRST, then ad SDK init.
        final registry = ServiceRegistry.fake(consent: consent, ads: ads);
        final resolved = await registry.initializeAll();

        expect(resolved, ConsentStatus.personalizedGranted);
        expect(consent.requestCount, 1);
        expect(ads.initializeCalled, isTrue);
        expect(ads.consentGranted, isTrue);
        expect(ads.nonPersonalizedOnly, isFalse);
      },
    );

    test('denial and child accounts enforce NPA fallback and never allow personalized ads', () async {
      // Case 1: Consent denied -> useNonPersonalizedAds is true, personalized disallowed.
      final deniedConsent = FakeConsentService(
        nextRequestResult: ConsentStatus.denied,
      );
      final deniedAds = FakeAdService(
        interstitialReady: true,
        rewardedReady: true,
      );
      final deniedRegistry = ServiceRegistry.fake(
        consent: deniedConsent,
        ads: deniedAds,
      );
      await deniedRegistry.initializeAll();

      expect(deniedConsent.status, ConsentStatus.denied);
      expect(deniedConsent.useNonPersonalizedAds, isTrue);
      expect(deniedConsent.isAdSdkAllowed, isFalse);
      expect(deniedAds.nonPersonalizedOnly, isTrue);
      expect(await deniedAds.showInterstitial(), isFalse);
      expect(
        await deniedAds.showRewarded(placement: 'rescue'),
        AdRewardOutcome.disabled,
      );

      // Case 2: NPA fallback (ConsentStatus.nonPersonalizedOnly) allows NPA requests only.
      final npaConsent = FakeConsentService(
        nextRequestResult: ConsentStatus.nonPersonalizedOnly,
      );
      final npaAds = FakeAdService(
        interstitialReady: true,
        rewardedReady: true,
      );
      final npaRegistry = ServiceRegistry.fake(
        consent: npaConsent,
        ads: npaAds,
      );
      await npaRegistry.initializeAll();

      expect(npaConsent.isAdSdkAllowed, isTrue);
      expect(npaConsent.useNonPersonalizedAds, isTrue);
      expect(npaAds.consentGranted, isTrue);
      expect(npaAds.nonPersonalizedOnly, isTrue);
      expect(await npaAds.showInterstitial(), isTrue);

      // Case 3: Child account forces nonPersonalizedOnly even if UMP returns personalized.
      final childConsent = FakeConsentService(
        isChildAccount: true,
        nextRequestResult: ConsentStatus.personalizedGranted,
      );
      final childStatus = await childConsent.requestConsentIfRequired();
      expect(childStatus, ConsentStatus.nonPersonalizedOnly);
      expect(childConsent.useNonPersonalizedAds, isTrue);

      // Case 4: Production UMP fails closed to denied when UMP cannot verify canRequestAds().
      final ump = UmpConsentService();
      final umpStatus = await ump.requestConsentIfRequired();
      expect(umpStatus, ConsentStatus.denied);
      expect(ump.isAdSdkAllowed, isFalse);
      expect(ump.useNonPersonalizedAds, isTrue);

      final admob = AdMobAdService(isChild: true);
      expect(admob.bannerUnitId, AdUnitIds.defaultTestBanner);
      expect(admob.interstitialUnitId, AdUnitIds.defaultTestInterstitial);
      expect(admob.rewardedUnitId, AdUnitIds.defaultTestRewarded);
      await admob.initialize(consentGranted: true, nonPersonalizedOnly: false);
      expect(admob.nonPersonalizedOnly, isTrue);
      await admob.setMenuBannerVisible(true);
      expect(admob.menuBannerAd.value, isNull);
      await admob.dispose();
    });
  });

  group('Complete 11-row Interstitial Cap Matrix + FTUE & Daily protection', () {
    late FakeClockService clock;
    late FakeRemoteConfigService remoteConfig;
    late FakeAdService ads;

    setUp(() async {
      clock = FakeClockService(initialUtc: DateTime.utc(2026, 12, 5, 10, 0));
      remoteConfig = FakeRemoteConfigService();
      ads = FakeAdService(interstitialReady: true);
      await ads.initialize(consentGranted: true, nonPersonalizedOnly: false);
    });

    InterstitialContext baseEligibleContext({
      bool consentGranted = true,
      bool removeAdsEntitled = false,
      bool? interstitialEnabled,
      int sessionIndex = 1,
      int runsCompleted = 3,
      GameMode mode = GameMode.classic,
      DateTime? lastInterstitialAt,
      DateTime? lastRewardedAt,
      DateTime? lastPurchaseAt,
      int interstitialsThisSession = 0,
      int interstitialsToday = 0,
      bool? interstitialLoaded,
    }) {
      return InterstitialContext(
        consentGranted: consentGranted,
        removeAdsEntitled: removeAdsEntitled,
        interstitialEnabled:
            interstitialEnabled ??
            remoteConfig.getBool(RemoteConfigKeys.interstitialEnabled, true),
        sessionIndex: sessionIndex,
        runsCompleted: runsCompleted,
        mode: mode,
        now: clock.utcNow,
        lastInterstitialAt: lastInterstitialAt,
        lastRewardedAt: lastRewardedAt,
        lastPurchaseAt: lastPurchaseAt,
        interstitialsThisSession: interstitialsThisSession,
        interstitialsToday: interstitialsToday,
        interstitialLoaded: interstitialLoaded ?? ads.isInterstitialReady,
        ftueAdFreeRuns: remoteConfig.getInt(
          RemoteConfigKeys.ftueAdFreeRuns,
          Tuning.ftueAdFreeRuns,
        ),
        cooldownSeconds: remoteConfig.getInt(
          RemoteConfigKeys.interstitialCooldownSec,
          Tuning.interstitialCooldownSeconds,
        ),
        sessionCap: remoteConfig.getInt(
          RemoteConfigKeys.interstitialSessionCap,
          Tuning.interstitialSessionCap,
        ),
        dailyCap: remoteConfig.getInt(
          RemoteConfigKeys.interstitialDailyCap,
          Tuning.interstitialDailyCap,
        ),
      );
    }

    test(
      'verifies all 11 policy gates + kill switch + allowed impression',
      () async {
        // 1. Consent not granted
        expect(
          evaluateInterstitial(baseEligibleContext(consentGranted: false))
              .blockReason,
          InterstitialBlockReason.consentNotGranted,
        );

        // 2. Remove Ads entitled
        expect(
          evaluateInterstitial(baseEligibleContext(removeAdsEntitled: true))
              .blockReason,
          InterstitialBlockReason.removeAdsEntitled,
        );

        // 3. Remote Config kill switch disabled
        remoteConfig.setOverride(RemoteConfigKeys.interstitialEnabled, false);
        expect(
          evaluateInterstitial(baseEligibleContext()).blockReason,
          InterstitialBlockReason.killSwitchDisabled,
        );
        remoteConfig.clearOverrides();

        // 4. First session (sessionIndex == 0)
        expect(
          evaluateInterstitial(baseEligibleContext(sessionIndex: 0))
              .blockReason,
          InterstitialBlockReason.firstSession,
        );

        // 5. FTUE 3-run protection (runs 0, 1, 2 blocked; run 3 allowed)
        for (final runs in [0, 1, 2]) {
          expect(
            evaluateInterstitial(baseEligibleContext(runsCompleted: runs))
                .blockReason,
            InterstitialBlockReason.ftueRunsNotMet,
          );
        }

        // 6. Disallowed modes: Daily Challenge & FTUE NEVER show interstitials
        for (final mode in [
          GameMode.dailyScored,
          GameMode.dailyPractice,
          GameMode.ftue,
        ]) {
          expect(
            evaluateInterstitial(baseEligibleContext(mode: mode)).blockReason,
            InterstitialBlockReason.disallowedMode,
          );
        }

        // 7. Interstitial 180s cooldown
        final lastInt = clock.utcNow;
        clock.advance(const Duration(seconds: 179));
        expect(
          evaluateInterstitial(baseEligibleContext(lastInterstitialAt: lastInt))
              .blockReason,
          InterstitialBlockReason.interstitialCooldown,
        );
        clock.advance(const Duration(seconds: 1));
        expect(
          canShowInterstitial(baseEligibleContext(lastInterstitialAt: lastInt)),
          isTrue,
        );

        // 8. Rewarded 90s cooldown
        final lastRew = clock.utcNow;
        clock.advance(const Duration(seconds: 89));
        expect(
          evaluateInterstitial(baseEligibleContext(lastRewardedAt: lastRew))
              .blockReason,
          InterstitialBlockReason.rewardedCooldown,
        );
        clock.advance(const Duration(seconds: 1));
        expect(
          canShowInterstitial(baseEligibleContext(lastRewardedAt: lastRew)),
          isTrue,
        );

        // 9. Post-IAP 24h cooldown
        final lastBuy = clock.utcNow;
        clock.advance(const Duration(hours: 23, minutes: 59));
        expect(
          evaluateInterstitial(baseEligibleContext(lastPurchaseAt: lastBuy))
              .blockReason,
          InterstitialBlockReason.purchaseCooldown,
        );
        clock.advance(const Duration(minutes: 1));
        expect(
          canShowInterstitial(baseEligibleContext(lastPurchaseAt: lastBuy)),
          isTrue,
        );

        // 10. Session cap (2/session)
        expect(
          evaluateInterstitial(baseEligibleContext(interstitialsThisSession: 2))
              .blockReason,
          InterstitialBlockReason.sessionCapReached,
        );

        // 11. Daily cap (6/day)
        expect(
          evaluateInterstitial(baseEligibleContext(interstitialsToday: 6))
              .blockReason,
          InterstitialBlockReason.dailyCapReached,
        );

        // 12. Not loaded
        ads.setInterstitialReady(false);
        expect(
          evaluateInterstitial(baseEligibleContext()).blockReason,
          InterstitialBlockReason.notLoaded,
        );

        // Allowed path shows via FakeAdService and increments counter.
        await ads.preloadInterstitial();
        expect(canShowInterstitial(baseEligibleContext()), isTrue);
        expect(await ads.showInterstitial(), isTrue);
        expect(ads.interstitialShownCount, 1);

        // Menu-only banner visibility toggle
        await ads.setMenuBannerVisible(true);
        expect(ads.menuBannerVisible, isTrue);
        await ads.setMenuBannerVisible(false);
        expect(ads.menuBannerVisible, isFalse);
      },
    );
  });

  group('Rewarded ads (rescue + 250-coin alt, double coins, daily gift 3/day & 12/day cap)', () {
    test('handles earned/dismissed/failed outcomes and enforces 250-coin rescue + daily caps', () async {
      final clock = FakeClockService(
        initialUtc: DateTime.utc(2026, 12, 5, 5, 0),
      );
      final ads = FakeAdService(rewardedReady: true);
      await ads.initialize(consentGranted: true, nonPersonalizedOnly: false);

      var save = SaveData.initial().copyWith(
        player: const PlayerSaveData(coins: 300),
      );

      // 1. Rewarded rescue outcomes: dismissed, failedToLoad, earned.
      ads.enqueueRewardedOutcome(AdRewardOutcome.dismissedWithoutReward);
      expect(
        await ads.showRewarded(placement: 'rescue'),
        AdRewardOutcome.dismissedWithoutReward,
      );

      ads.failNextRewardedLoad = true;
      expect(
        await ads.showRewarded(placement: 'rescue'),
        AdRewardOutcome.failedToLoad,
      );

      ads.enqueueRewardedOutcome(AdRewardOutcome.earned);
      expect(
        await ads.showRewarded(placement: 'rescue'),
        AdRewardOutcome.earned,
      );
      expect(ads.rewardedPlacements, ['rescue', 'rescue', 'rescue']);

      // 2. Ethical 250-coin rescue alternative (idempotent + non-negative balance).
      final spend1 = RewardService.spendRescueCoins(
        save,
        runId: 'run_rescue_1',
      );
      expect(spend1.applied, isTrue);
      expect(spend1.coinsDelta, -250);
      expect(spend1.save.player.coins, 50);
      save = spend1.save;

      final dupSpend = RewardService.spendRescueCoins(
        save,
        runId: 'run_rescue_1',
      );
      expect(dupSpend.applied, isFalse);
      expect(dupSpend.reason, 'ALREADY_SPENT');

      final insufficient = RewardService.spendRescueCoins(
        save,
        runId: 'run_rescue_2',
      );
      expect(insufficient.applied, isFalse);
      expect(insufficient.reason, 'INSUFFICIENT_COINS');
      expect(insufficient.save.player.coins, 50);

      // 3. Daily Gift: +50 coins, max 3/day cap.
      for (var i = 1; i <= 3; i++) {
        ads.enqueueRewardedOutcome(AdRewardOutcome.earned);
        final outcome = await ads.showRewarded(placement: 'daily_gift');
        expect(outcome, AdRewardOutcome.earned);
        final gift = RewardService.grantDailyGift(
          save,
          giftId: 'gift_$i',
          localDate: clock.localDateString,
          rewardedEpochMs: clock.utcNow.millisecondsSinceEpoch,
        );
        expect(gift.applied, isTrue);
        expect(gift.coinsDelta, 50);
        save = gift.save;
      }
      expect(save.economy.dailyGiftsToday, 3);
      expect(save.economy.rewardedToday, 3);

      // 4th daily gift blocked by DAILY_GIFT_CAP.
      final fourthGift = RewardService.grantDailyGift(
        save,
        giftId: 'gift_4',
        localDate: clock.localDateString,
      );
      expect(fourthGift.applied, isFalse);
      expect(fourthGift.reason, 'DAILY_GIFT_CAP');

      // 4. Double run coins up to 12/day total rewarded cap (9 more after 3 gifts).
      for (var i = 1; i <= 9; i++) {
        final dbl = RewardService.grantDoubleRunCoins(
          save,
          runId: 'dbl_$i',
          baseRunCoins: 60, // capped at +50
          localDate: clock.localDateString,
          rewardedEpochMs: clock.utcNow.millisecondsSinceEpoch,
        );
        expect(dbl.applied, isTrue);
        expect(dbl.coinsDelta, Tuning.runCoinsCap);
        save = dbl.save;
      }
      expect(save.economy.rewardedToday, Tuning.rewardedDailyCap); // 12

      // 13th rewarded attempt blocked by REWARDED_DAILY_CAP.
      final overCap = RewardService.grantDoubleRunCoins(
        save,
        runId: 'dbl_10',
        baseRunCoins: 30,
        localDate: clock.localDateString,
      );
      expect(overCap.applied, isFalse);
      expect(overCap.reason, 'REWARDED_DAILY_CAP');

      // Advancing to next local day resets caps cleanly.
      clock.advance(const Duration(days: 1));
      final nextDayGift = RewardService.grantDailyGift(
        save,
        giftId: 'gift_next_1',
        localDate: clock.localDateString,
      );
      expect(nextDayGift.applied, isTrue);
      expect(nextDayGift.save.economy.dailyGiftsToday, 1);
      expect(nextDayGift.save.economy.rewardedToday, 1);
    });
  });

  group('IAP flows & Phase 5.5 receipt validation compliance', () {
    test('FakeIapService serves localized IDR/USD metadata and handles purchased/pending/cancel/error/restore', () async {
      final iapIdr = FakeIapService(currency: 'IDR');
      await iapIdr.initialize();
      final idrProducts = await iapIdr.queryProducts(IapCatalog.allSkus);
      expect(idrProducts.length, IapCatalog.allSkus.length);
      expect(
        idrProducts
            .firstWhere((p) => p.sku == IapCatalog.removeAds)
            .formattedPrice,
        'Rp 39.000',
      );

      final iapUsd = FakeIapService(currency: 'USD');
      final usdProducts = await iapUsd.queryProducts({IapCatalog.removeAds});
      expect(usdProducts.single.formattedPrice, r'$2.99');

      // Pending purchase does NOT grant entitlement.
      iapIdr.setNextOutcomeForSku(
        IapCatalog.removeAds,
        IapPurchaseStatus.pending,
      );
      final pendingRes = await iapIdr.purchase(IapCatalog.removeAds);
      expect(pendingRes.status, IapPurchaseStatus.pending);
      expect(iapIdr.isEntitled(IapCatalog.removeAds), isFalse);

      // Canceled purchase does NOT grant entitlement.
      iapIdr.setNextOutcomeForSku(
        IapCatalog.themeSunset,
        IapPurchaseStatus.canceled,
      );
      final cancelRes = await iapIdr.purchase(IapCatalog.themeSunset);
      expect(cancelRes.status, IapPurchaseStatus.canceled);
      expect(iapIdr.isEntitled(IapCatalog.themeSunset), isFalse);

      // Error purchase does NOT grant entitlement.
      iapIdr.setNextOutcomeForSku(
        IapCatalog.themeNeon,
        IapPurchaseStatus.error,
      );
      final errRes = await iapIdr.purchase(IapCatalog.themeNeon);
      expect(errRes.status, IapPurchaseStatus.error);
      expect(iapIdr.isEntitled(IapCatalog.themeNeon), isFalse);

      // Verified bundle purchase grants underlying entitlements.
      final bundleRes = await iapIdr.purchase(IapCatalog.removeAdsBundle);
      expect(bundleRes.status, IapPurchaseStatus.purchased);
      expect(iapIdr.isEntitled(IapCatalog.removeAdsBundle), isTrue);
      expect(iapIdr.isEntitled(IapCatalog.removeAds), isTrue);

      final themeBundleRes = await iapIdr.purchase(IapCatalog.themeBundle);
      expect(themeBundleRes.status, IapPurchaseStatus.purchased);
      expect(iapIdr.isEntitled(IapCatalog.themeSunset), isTrue);
      expect(iapIdr.isEntitled(IapCatalog.themeNeon), isTrue);

      // Consumable coin pack integrates idempotently with RewardService.grantIapCoins.
      final coinBuy = await iapIdr.purchase(IapCatalog.coins1500);
      expect(coinBuy.status, IapPurchaseStatus.purchased);
      expect(coinBuy.purchaseToken, isNotNull);
      var save = SaveData.initial();
      final grant1 = RewardService.grantIapCoins(
        save,
        purchaseToken: coinBuy.purchaseToken!,
        coins: IapCatalog.coinGrantForSku(IapCatalog.coins1500),
      );
      expect(grant1.applied, isTrue);
      expect(grant1.coinsDelta, 1650);
      save = grant1.save;

      final dupGrant = RewardService.grantIapCoins(
        save,
        purchaseToken: coinBuy.purchaseToken!,
        coins: IapCatalog.coinGrantForSku(IapCatalog.coins1500),
      );
      expect(dupGrant.applied, isFalse);
      expect(dupGrant.reason, 'ALREADY_CLAIMED');

      // Restore purchases on a fresh device restores non-consumables only.
      final freshDeviceIap = FakeIapService(
        restorableSkus: {IapCatalog.removeAds, IapCatalog.coins500},
      );
      expect(freshDeviceIap.isEntitled(IapCatalog.removeAds), isFalse);
      final restored = await freshDeviceIap.restorePurchases();
      expect(restored.map((r) => r.sku), [IapCatalog.removeAds]);
      expect(freshDeviceIap.isEntitled(IapCatalog.removeAds), isTrue);
    });

    test('PlayBillingIapService safely reports unavailable on headless desktop without crashing', () async {
      final logs = <String>[];
      final billing = PlayBillingIapService(logger: logs.add);
      await billing.initialize();
      expect(billing.isAvailable, isFalse);

      final res = await billing.purchase(IapCatalog.removeAds);
      expect(res.status, IapPurchaseStatus.unavailable);
      expect(billing.isEntitled(IapCatalog.removeAds), isFalse);
      expect(await billing.restorePurchases(), isEmpty);
      await billing.dispose();
    });
  });

  group('Analytics PII scrubber & 50-event offline ring buffer', () {
    test('strips all PII keys and PII-shaped values while attaching required context', () async {
      final analytics = FakeAnalyticsService(
        sessionId: 'sess_abc123',
        appVersion: '1.0.0',
        platform: 'android',
        locale: 'id',
        isOnline: true,
        consentGranted: true,
      );

      analytics.logEvent('run_end', {
        'score': 4200,
        'lines': 15,
        'email': 'player@example.com',
        'phone': '+628123456789',
        'name': 'Budi Santoso',
        'displayName': 'Budi99',
        'display_name': 'Budi99',
        'advertisingId': 'gaid-1234-5678',
        'adId': 'ad-9999',
        'ip': '192.168.1.42',
        'innocent_email_field': 'hidden@domain.co.id',
        'innocent_ip_field': '10.0.0.1',
      });
      await analytics.flush();

      expect(analytics.emittedEvents.length, 1);
      final params = analytics.emittedEvents.single.parameters;

      // Legitimate gameplay fields preserved.
      expect(params['score'], 4200);
      expect(params['lines'], 15);

      // Required context metadata attached.
      expect(params['session_id'], 'sess_abc123');
      expect(params['app_version'], '1.0.0');
      expect(params['platform'], 'android');
      expect(params['locale'], 'id');
      expect(params['is_online'], isTrue);
      expect(params['consent_state'], 'granted');

      // Every PII key & PII-shaped value strictly dropped.
      for (final forbidden in [
        'email',
        'phone',
        'name',
        'displayName',
        'display_name',
        'advertisingId',
        'adId',
        'ip',
        'innocent_email_field',
        'innocent_ip_field',
      ]) {
        expect(
          params.containsKey(forbidden),
          isFalse,
          reason: '$forbidden leaked',
        );
      }
    });

    test('caps offline ring buffer at 50 events, drops oldest, and flushes when online + consent', () async {
      final analytics = FakeAnalyticsService(
        isOnline: false,
        consentGranted: false,
      );

      for (var i = 0; i < 65; i++) {
        analytics.logEvent('piece_placed', {'seq': i});
      }

      expect(analytics.emittedEvents, isEmpty);
      expect(analytics.bufferedEvents.length, Tuning.analyticsOfflineBufferMax);
      expect(analytics.droppedEventCount, 15);
      expect(analytics.bufferedEvents.first.parameters['seq'], 15);
      expect(analytics.bufferedEvents.last.parameters['seq'], 64);

      // Online without consent must NOT flush.
      analytics.setOnline(true);
      await analytics.flush();
      expect(analytics.emittedEvents, isEmpty);
      expect(analytics.bufferedEvents.length, 50);

      // Granting consent & flushing drains all 50 buffered events in FIFO order.
      analytics.setConsentGranted(true);
      await analytics.flush();
      expect(analytics.bufferedEvents, isEmpty);
      expect(analytics.emittedEvents.length, 50);
      expect(analytics.emittedEvents.first.parameters['seq'], 15);
      expect(analytics.emittedEvents.last.parameters['seq'], 64);
    });
  });

  group('FakeLeaderboardService (offline queue, cache, Pacer invariants, moderation)', () {
    test('queues offline submissions without duplicates, flushes online, and enforces Pacer & cache invariants', () async {
      final clock = FakeClockService(
        initialUtc: DateTime.utc(2026, 12, 5, 10, 0),
      );
      final leaderboard = FakeLeaderboardService(
        clock: clock,
        currentUserUid: 'uid_me',
        initialDisplayName: 'Player-2026',
        globalDau: 5, // cold_start mode
        isOnline: false,
      );

      final validReplay = _buildValidReplayLog(
        seed: BitMask64.fromHex('0000000012345678'),
        mode: GameMode.classic,
      );
      final submission = RunSubmission(replay: validReplay, durationMs: 45000);

      // Submit while offline -> queued; submitting identical replay again deduplicates.
      final off1 = await leaderboard.submitRun(submission);
      final off2 = await leaderboard.submitRun(submission);
      expect(off1.accepted, isFalse);
      expect(off1.queuedOffline, isTrue);
      expect(off2.queuedOffline, isTrue);
      expect(leaderboard.offlineQueueLength, 1);

      // Come back online and flush queue.
      leaderboard.setOnline(true);
      final flushed = await leaderboard.flushOfflineQueue();
      expect(flushed, 1);
      expect(leaderboard.offlineQueueLength, 0);

      // Fetch League leaderboard and verify Pacer invariants.
      final page1 = await leaderboard.getLeaderboard(
        const LeaderboardQuery(tab: LeaderboardTab.league),
      );
      expect(page1.fromCache, isFalse);
      expect(page1.entries, isNotEmpty);
      expect(page1.me?.uid, 'uid_me');

      final bots = page1.entries.where((e) => e.isBot).toList();
      expect(bots, isNotEmpty);
      for (final bot in bots) {
        expect(bot.botLabel, Tuning.pacerLabel);
        expect(bot.displayName.startsWith('Pacer-'), isTrue);
      }

      final top3Bots = page1.entries
          .where((e) => (e.rank ?? 99) <= 3 && e.isBot)
          .length;
      final top10Bots = page1.entries
          .where((e) => (e.rank ?? 99) <= 10 && e.isBot)
          .length;
      expect(top3Bots, lessThanOrEqualTo(Tuning.pacerMaxTop3));
      expect(top10Bots, lessThanOrEqualTo(Tuning.pacerMaxTop10));

      // Within 30s -> served from cache.
      clock.advance(const Duration(seconds: 15));
      final pageCached = await leaderboard.getLeaderboard(
        const LeaderboardQuery(tab: LeaderboardTab.league),
      );
      expect(pageCached.fromCache, isTrue);

      // After 30s -> fresh fetch.
      clock.advance(const Duration(seconds: 20));
      final pageFresh = await leaderboard.getLeaderboard(
        const LeaderboardQuery(tab: LeaderboardTab.league),
      );
      expect(pageFresh.fromCache, isFalse);

      // Display name validation blocks profanity/impersonation/URLs and accepts clean name.
      expect(await leaderboard.setDisplayName('Pacer-99'), isFalse);
      expect(await leaderboard.setDisplayName('https://bad.io'), isFalse);
      expect(await leaderboard.setDisplayName('KuboMaster'), isTrue);
      expect(leaderboard.displayName, 'KuboMaster');

      // Opt-out hides player from public list and `me` row.
      expect(await leaderboard.setOptOut(true), isTrue);
      final afterOptOut = await leaderboard.getLeaderboard(
        const LeaderboardQuery(tab: LeaderboardTab.league),
      );
      expect(afterOptOut.me, isNull);
      expect(afterOptOut.entries.any((e) => e.uid == 'uid_me'), isFalse);

      // Report player logs moderation record.
      expect(
        await leaderboard.reportPlayer(
          targetUid: 'uid_other',
          reasonCategory: 'offensive_name',
        ),
        isTrue,
      );
      expect(leaderboard.reports.length, 1);
      expect(leaderboard.reports.single.targetUid, 'uid_other');
    });

    test('rejects forged replay score deterministically', () async {
      final clock = FakeClockService();
      final leaderboard = FakeLeaderboardService(clock: clock);
      final realLog = _buildValidReplayLog(
        seed: BitMask64.fromHex('00000000000003e7'),
      );
      final forged = ReplayLog(
        seedHex: realLog.seedHex,
        mode: realLog.mode,
        placements: realLog.placements,
        rescueAfterPlacementIndices: realLog.rescueAfterPlacementIndices,
        score: realLog.score + 99999,
        linesCleared: realLog.linesCleared,
        rescuesUsed: realLog.rescuesUsed,
      );

      final res = await leaderboard.submitRun(
        RunSubmission(replay: forged, durationMs: 12000),
      );
      expect(res.accepted, isFalse);
      expect(res.reason, 'SCORE_MISMATCH');
    });
  });

  group('Audio, Haptics, and RemoteConfig defaults', () {
    test('respects independent audio/haptic toggles and docs/06 §10 RemoteConfig defaults', () async {
      final audio = FakeAudioService();
      await audio.initialize();
      expect(audio.initialized, isTrue);

      await audio.playSfx(SfxId.snap);
      audio.setSfxEnabled(false);
      await audio.playSfx(SfxId.clear4);
      expect(audio.playedSfx, [SfxId.snap]);

      await audio.setMusicIntensity(highIntensity: true);
      expect(audio.highIntensity, isTrue);
      await audio.pauseMusic();
      expect(audio.musicPaused, isTrue);
      await audio.resumeMusic();
      expect(audio.musicPaused, isFalse);

      final haptics = FakeHapticService();
      await haptics.trigger(HapticPattern.light);
      haptics.setEnabled(false);
      await haptics.trigger(HapticPattern.heavy);
      expect(haptics.triggeredPatterns, [HapticPattern.light]);

      // Verify docs/06 §10 safe defaults on both Fake and offline Firebase Remote Config.
      final rc = FakeRemoteConfigService();
      await rc.fetchAndActivate();
      expect(rc.getInt(RemoteConfigKeys.interstitialCooldownSec, 0), 180);
      expect(rc.getInt(RemoteConfigKeys.interstitialSessionCap, 0), 2);
      expect(rc.getInt(RemoteConfigKeys.interstitialDailyCap, 0), 6);
      expect(rc.getInt(RemoteConfigKeys.ftueAdFreeRuns, 0), 3);
      expect(rc.getInt(RemoteConfigKeys.rewardedDailyCap, 0), 12);
      expect(rc.getInt(RemoteConfigKeys.rescueCoinCost, 0), 250);
      expect(rc.getBool(RemoteConfigKeys.bannerMenuEnabled, false), isTrue);
      expect(rc.getBool(RemoteConfigKeys.interstitialEnabled, false), isTrue);
      expect(rc.getBool(RemoteConfigKeys.leaderboardEnabled, false), isTrue);
      expect(rc.getString(RemoteConfigKeys.pacerMode, ''), 'cold_start');
      expect(rc.getString(RemoteConfigKeys.dailySeedSalt, ''), 'kubosnap-v1');

      final offlineFirebaseRc = FirebaseRemoteConfigService();
      await offlineFirebaseRc.fetchAndActivate();
      expect(
        offlineFirebaseRc.getInt(RemoteConfigKeys.interstitialCooldownSec, 0),
        180,
      );
      expect(
        offlineFirebaseRc.getString(RemoteConfigKeys.pacerMode, ''),
        'cold_start',
      );
      expect(
        offlineFirebaseRc.getString(RemoteConfigKeys.dailySeedSalt, ''),
        'kubosnap-v1',
      );
    });
  });
}
