import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;
import 'package:in_app_purchase/in_app_purchase.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/services/services.dart';

/// Controllable fake [AudioPlayer] for verifying Web autoplay recovery,
/// permanent-error gating, and 4-player round-robin SFX pooling without
/// touching platform channels.
final class _StubAudioPlayer extends Fake implements AudioPlayer {
  final String id;
  final List<String> playedSources = [];
  int playCalls = 0;
  int stopCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int disposeCalls = 0;
  double? lastVolume;
  ReleaseMode? lastReleaseMode;
  PlayerMode? lastPlayerMode;

  Object? nextPlayError;
  Object? nextSetReleaseModeError;

  _StubAudioPlayer(this.id);

  @override
  String get playerId => id;

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {
    if (nextSetReleaseModeError != null) {
      final err = nextSetReleaseModeError!;
      nextSetReleaseModeError = null;
      throw err;
    }
    lastReleaseMode = releaseMode;
  }

  @override
  Future<void> setPlayerMode(PlayerMode mode) async {
    lastPlayerMode = mode;
  }

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    playCalls++;
    if (nextPlayError != null) {
      final err = nextPlayError!;
      nextPlayError = null;
      throw err;
    }
    lastVolume = volume;
    if (source is AssetSource) {
      playedSources.add(source.path);
    } else {
      playedSources.add(source.toString());
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

final class _FakeInterstitialAd extends Fake implements gma.InterstitialAd {
  int disposeCalls = 0;

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

final class _FakeRewardedAd extends Fake implements gma.RewardedAd {
  int disposeCalls = 0;

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

final class _FakeBannerAd extends Fake implements gma.BannerAd {
  int disposeCalls = 0;

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

final class _FakeUmpConsentInfo extends gma.ConsentInformation {
  int resetCalls = 0;
  bool canRequest = true;
  gma.ConsentStatus status = gma.ConsentStatus.obtained;

  @override
  void requestConsentInfoUpdate(
    gma.ConsentRequestParameters params,
    gma.OnConsentInfoUpdateSuccessListener successListener,
    gma.OnConsentInfoUpdateFailureListener failureListener,
  ) {
    successListener();
  }

  @override
  Future<bool> canRequestAds() async => canRequest;

  @override
  Future<gma.ConsentStatus> getConsentStatus() async => status;

  @override
  Future<gma.PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async =>
      gma.PrivacyOptionsRequirementStatus.required;

  @override
  Future<bool> isConsentFormAvailable() async => false;

  @override
  Future<void> reset() async {
    resetCalls++;
  }
}

final class _FakeKeyValueStorage implements KeyValueStorage {
  final Map<String, String> data = {};
  bool throwOnSet = false;
  bool throwOnGet = false;
  bool throwOnRemove = false;

  @override
  String? getItem(String key) {
    if (throwOnGet) throw StateError('SecurityError: localStorage blocked');
    return data[key];
  }

  @override
  void setItem(String key, String value) {
    if (throwOnSet) {
      throw StateError('QuotaExceededError: Safari private mode');
    }
    data[key] = value;
  }

  @override
  void removeItem(String key) {
    if (throwOnRemove) throw StateError('SecurityError: removeItem blocked');
    data.remove(key);
  }
}

final class _SlowRestorePlayStore implements InAppPurchase {
  final StreamController<List<PurchaseDetails>> controller =
      StreamController<List<PurchaseDetails>>.broadcast();
  final List<ProductDetails> products;
  final void Function()? onRestoreCalled;
  int completePurchaseCalls = 0;

  _SlowRestorePlayStore(this.products, {this.onRestoreCalled});

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String> countryCode() async => 'US';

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
  }) async => true;

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async =>
      true;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completePurchaseCalls++;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    onRestoreCalled?.call();
  }

  @override
  T getPlatformAddition<T extends InAppPurchasePlatformAddition?>() =>
      null as T;

  Future<void> close() => controller.close();
}

PurchaseDetails _purchaseDetail(
  String sku,
  String token, {
  PurchaseStatus status = PurchaseStatus.purchased,
}) {
  final d = PurchaseDetails(
    purchaseID: 'order_$sku',
    productID: sku,
    verificationData: PurchaseVerificationData(
      localVerificationData: token,
      serverVerificationData: token,
      source: 'google_play',
    ),
    transactionDate: '1764921600000',
    status: status,
  );
  d.pendingCompletePurchase = true;
  return d;
}

final class _Bounded16BitRandom implements Random {
  final List<int> observedMaxValues = [];
  int _seq = 0x1a2b;

  @override
  int nextInt(int max) {
    observedMaxValues.add(max);
    if (max <= 0 || max > (1 << 16)) {
      throw RangeError('dart2js-unsafe nextInt max: $max');
    }
    _seq = (_seq + 0x1111) & 0xffff;
    return _seq % max;
  }

  @override
  double nextDouble() => 0.0;

  @override
  bool nextBool() => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Critical #1 & Minor #5: AudioPlayersAudioService Web recovery & 4-player pool', () {
    test('defers Web BGM until user gesture, recovers from NotAllowedError without disabling backend, and unlocks on playSfx/setMusicEnabled/resumeMusic', () async {
      final players = <String, _StubAudioPlayer>{};
      final errors = <Object>[];

      final audio = AudioPlayersAudioService(
        isWebOverride: true,
        playerFactory: (id) =>
            players.putIfAbsent(id, () => _StubAudioPlayer(id)),
        onError: (err, _) => errors.add(err),
      );

      await audio.initialize();
      final bgmBase = players['kubosnap_bgm_base']!;
      final bgmIntense = players['kubosnap_bgm_intense']!;

      // On Web, initialize() must NOT auto-start BGM before a user gesture.
      expect(audio.isInitialized, isTrue);
      expect(audio.isBackendAvailable, isTrue);
      expect(audio.bgmStarted, isFalse);
      expect(audio.pendingWebBgm, isTrue);
      expect(bgmBase.playCalls, 0);
      expect(bgmIntense.playCalls, 0);

      // Simulate browser NotAllowedError on first attempt (e.g. Safari after async gap).
      bgmBase.nextPlayError = StateError('NotAllowedError: play() blocked');
      await audio.playSfx(SfxId.snap);

      // CRITICAL: backend MUST remain available and retryable on next gesture!
      expect(audio.isBackendAvailable, isTrue);
      expect(audio.bgmStarted, isFalse);
      expect(audio.pendingWebBgm, isTrue);
      expect(errors, isNotEmpty);

      // Second user gesture succeeds -> BGM starts AND SFX plays!
      await audio.playSfx(SfxId.clear1);
      expect(audio.isBackendAvailable, isTrue);
      expect(audio.bgmStarted, isTrue);
      expect(audio.pendingWebBgm, isFalse);
      expect(bgmBase.playedSources, [AudioAssetCatalog.bgmBase]);
      expect(bgmIntense.playedSources, [AudioAssetCatalog.bgmIntense]);

      // Transient SFX decode error must NOT disable backend either.
      players['kubosnap_sfx_2']!.nextPlayError = Exception(
        'Transient decode error',
      );
      await audio.playSfx(SfxId.comboImpact);
      expect(audio.isBackendAvailable, isTrue);

      await audio.dispose();
    });

    test(
      'unlocks deferred Web BGM via setMusicEnabled(true) and resumeMusic()',
      () async {
        final players = <String, _StubAudioPlayer>{};
        final audio = AudioPlayersAudioService(
          isWebOverride: true,
          playerFactory: (id) =>
              players.putIfAbsent(id, () => _StubAudioPlayer(id)),
        );

        await audio.initialize();
        expect(audio.bgmStarted, isFalse);
        expect(audio.pendingWebBgm, isTrue);

        audio.setMusicEnabled(true);
        await Future<void>.delayed(Duration.zero);
        expect(audio.bgmStarted, isTrue);
        expect(audio.pendingWebBgm, isFalse);

        await audio.pauseMusic();
        expect(players['kubosnap_bgm_base']!.pauseCalls, 1);

        await audio.resumeMusic();
        expect(players['kubosnap_bgm_base']!.resumeCalls, 1);

        await audio.dispose();
      },
    );

    test(
      'disables backend ONLY on MissingPluginException or UnsupportedError',
      () async {
        final missingPluginAudio = AudioPlayersAudioService(
          isWebOverride: false,
          playerFactory: (id) {
            final p = _StubAudioPlayer(id);
            if (id == 'kubosnap_sfx_0') {
              p.nextPlayError = MissingPluginException('No audio plugin');
            }
            return p;
          },
        );
        await missingPluginAudio.initialize();
        expect(missingPluginAudio.isBackendAvailable, isTrue);
        await missingPluginAudio.playSfx(SfxId.snap);
        expect(missingPluginAudio.isBackendAvailable, isFalse);
        await missingPluginAudio.dispose();

        final unsupportedAudio = AudioPlayersAudioService(
          isWebOverride: false,
          playerFactory: (id) {
            final p = _StubAudioPlayer(id);
            if (id == 'kubosnap_bgm_base') {
              p.nextSetReleaseModeError = UnsupportedError(
                'Unsupported platform',
              );
            }
            return p;
          },
        );
        await unsupportedAudio.initialize();
        expect(unsupportedAudio.isBackendAvailable, isFalse);
        await unsupportedAudio.dispose();
      },
    );

    test('uses a 4-player round-robin SFX pool so 4 simultaneous sounds never clip each other', () async {
      final players = <String, _StubAudioPlayer>{};
      final audio = AudioPlayersAudioService(
        isWebOverride: false,
        playerFactory: (id) =>
            players.putIfAbsent(id, () => _StubAudioPlayer(id)),
      );
      await audio.initialize();
      expect(audio.sfxPoolSize, 4);

      await Future.wait([
        audio.playSfx(SfxId.snap),
        audio.playSfx(SfxId.clear4),
        audio.playSfx(SfxId.comboImpact),
        audio.playSfx(SfxId.newBest),
      ]);

      expect(players['kubosnap_sfx_0']!.playedSources, [
        AudioAssetCatalog.sfxPath(SfxId.snap),
      ]);
      expect(players['kubosnap_sfx_1']!.playedSources, [
        AudioAssetCatalog.sfxPath(SfxId.clear4),
      ]);
      expect(players['kubosnap_sfx_2']!.playedSources, [
        AudioAssetCatalog.sfxPath(SfxId.comboImpact),
      ]);
      expect(players['kubosnap_sfx_3']!.playedSources, [
        AudioAssetCatalog.sfxPath(SfxId.newBest),
      ]);

      // 5th SFX wraps round-robin back to slot 0 without touching slots 1-3.
      await audio.playSfx(SfxId.pick);
      expect(players['kubosnap_sfx_0']!.playedSources.length, 2);
      expect(players['kubosnap_sfx_1']!.playedSources.length, 1);

      await audio.dispose();
    });
  });

  group('Critical #3a,c,d: IAP starter_pack, slow restore, purchaseResultsStream, alreadyClaimed & locale catalog', () {
    final starterProduct = ProductDetails(
      id: IapCatalog.starterPack,
      title: 'Starter Pack',
      description: '800 Coins + Sunset Theme',
      price: r'$1.99',
      rawPrice: 1.99,
      currencyCode: 'USD',
    );
    final coinsProduct = ProductDetails(
      id: IapCatalog.coins500,
      title: '500 Coins',
      description: 'Entry coin pack',
      price: r'$0.99',
      rawPrice: 0.99,
      currencyCode: 'USD',
    );

    test('starter_pack is NEVER in androidConsumeAfterVerifySkus and uses completePurchase, not consumePurchase', () async {
      expect(
        IapCatalog.androidConsumeAfterVerifySkus,
        equals({
          IapCatalog.coins500,
          IapCatalog.coins1500,
          IapCatalog.coins4000,
        }),
      );
      expect(
        IapCatalog.androidConsumeAfterVerifySkus.contains(
          IapCatalog.starterPack,
        ),
        isFalse,
      );

      final store = _SlowRestorePlayStore([starterProduct]);
      final consumed = <String>[];
      final billing = PlayBillingIapService(
        inAppPurchase: store,
        receiptVerifier: ({
          required sku,
          required purchaseToken,
          required serverVerificationData,
          required isConsumable,
        }) async => const IapVerificationResult(verified: true),
        androidConsumer: (d) async => consumed.add(d.productID),
        isAndroidPlatformOverride: true,
      );
      await billing.initialize();

      final buyFuture = billing.purchase(IapCatalog.starterPack);
      await Future<void>.delayed(Duration.zero);
      store.controller.add([
        _purchaseDetail(IapCatalog.starterPack, 'tok_starter_1'),
      ]);
      final res = await buyFuture;

      expect(res.status, IapPurchaseStatus.purchased);
      expect(res.alreadyClaimed, isFalse);
      expect(billing.isEntitled(IapCatalog.starterPack), isTrue);
      expect(consumed, isEmpty);
      expect(store.completePurchaseCalls, 1);

      await billing.dispose();
      await store.close();
    });

    test('restorePurchases awaits slow in-flight verifier beyond grace window and purchaseResultsStream emits late verified restores', () async {
      late _SlowRestorePlayStore store;
      store = _SlowRestorePlayStore(
        [starterProduct],
        onRestoreCalled: () {
          // Emit restored item after 20ms, while verifier takes 120ms (> 40ms grace period).
          Future<void>.delayed(const Duration(milliseconds: 20), () {
            store.controller.add([
              _purchaseDetail(
                IapCatalog.removeAdsBundle,
                'tok_restore_slow',
                status: PurchaseStatus.restored,
              ),
            ]);
          });
        },
      );

      final verifier = ServiceRegistry.createPlayBillingReceiptVerifier(
        callableInvoker: (name, payload) async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return {'verified': true, 'alreadyClaimed': true};
        },
      );

      final billing = PlayBillingIapService(
        inAppPurchase: store,
        receiptVerifier: verifier,
        restoreStreamGracePeriod: const Duration(milliseconds: 40),
        isAndroidPlatformOverride: true,
      );
      await billing.initialize();

      final streamed = <IapPurchaseResult>[];
      final sub = billing.purchaseResultsStream.listen(streamed.add);

      final restored = await billing.restorePurchases();
      expect(restored.length, 1);
      expect(restored.single.sku, IapCatalog.removeAdsBundle);
      expect(restored.single.status, IapPurchaseStatus.purchased);
      expect(restored.single.alreadyClaimed, isTrue);
      expect(billing.isEntitled(IapCatalog.removeAds), isTrue);

      // Late-arriving verified restore emitted after restorePurchases() returned
      // MUST still arrive via purchaseResultsStream!
      store.controller.add([
        _purchaseDetail(
          IapCatalog.themeNeon,
          'tok_late_restore',
          status: PurchaseStatus.restored,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 180));

      expect(
        streamed.map((r) => r.sku),
        containsAll([IapCatalog.removeAdsBundle, IapCatalog.themeNeon]),
      );
      expect(billing.isEntitled(IapCatalog.themeNeon), isTrue);

      await sub.cancel();
      await billing.dispose();
      await store.close();
    });

    test('createPlayBillingReceiptVerifier rejects alreadyClaimed consumables while allowing non-consumable restores', () async {
      final verifier = ServiceRegistry.createPlayBillingReceiptVerifier(
        callableInvoker: (name, payload) async {
          return {'verified': true, 'alreadyClaimed': true};
        },
      );

      // Consumable replay MUST be rejected (verified: false, alreadyClaimed: true).
      for (final consumableSku in IapCatalog.consumableSkus) {
        final res = await verifier(
          sku: consumableSku,
          purchaseToken: 'tok_replay',
          serverVerificationData: 'tok_replay',
          isConsumable: true,
        );
        expect(res.verified, isFalse);
        expect(res.alreadyClaimed, isTrue);
      }

      // Non-consumable reinstall restore MUST be accepted (verified: true, alreadyClaimed: true).
      final nonConsumableRes = await verifier(
        sku: IapCatalog.removeAds,
        purchaseToken: 'tok_noads',
        serverVerificationData: 'tok_noads',
        isConsumable: false,
      );
      expect(nonConsumableRes.verified, isTrue);
      expect(nonConsumableRes.alreadyClaimed, isTrue);

      // End-to-end PlayBillingIapService rejects already-claimed consumable without consuming!
      final store = _SlowRestorePlayStore([coinsProduct]);
      var consumedCount = 0;
      final billing = PlayBillingIapService(
        inAppPurchase: store,
        receiptVerifier: verifier,
        androidConsumer: (_) async => consumedCount++,
        isAndroidPlatformOverride: true,
      );
      await billing.initialize();

      final buyFuture = billing.purchase(IapCatalog.coins500);
      await Future<void>.delayed(Duration.zero);
      store.controller.add([
        _purchaseDetail(IapCatalog.coins500, 'tok_replayed_coins'),
      ]);
      final buyRes = await buyFuture;

      expect(buyRes.status, IapPurchaseStatus.error);
      expect(buyRes.alreadyClaimed, isTrue);
      expect(consumedCount, 0);
      expect(store.completePurchaseCalls, 0);

      await billing.dispose();
      await store.close();
    });

    test('localizedMockCatalog maps en -> USD and id -> IDR cleanly for Web Preview', () async {
      final enCatalog = IapCatalog.localizedMockCatalog('en');
      expect(
        enCatalog
            .firstWhere((p) => p.sku == IapCatalog.removeAds)
            .formattedPrice,
        r'$2.99',
      );
      expect(
        enCatalog
            .firstWhere((p) => p.sku == IapCatalog.removeAdsBundle)
            .formattedPrice,
        r'$4.99',
      );

      final idCatalog = IapCatalog.localizedMockCatalog('id');
      expect(
        idCatalog
            .firstWhere((p) => p.sku == IapCatalog.removeAds)
            .formattedPrice,
        'Rp 39.000',
      );
      expect(
        idCatalog
            .firstWhere((p) => p.sku == IapCatalog.removeAdsBundle)
            .formattedPrice,
        'Rp 59.000',
      );

      final fakeIap = FakeIapService(localeCode: 'id');
      expect(
        (await fakeIap.queryProducts({IapCatalog.removeAds}))
            .single
            .formattedPrice,
        'Rp 39.000',
      );
      fakeIap.setLocale('en');
      expect(
        (await fakeIap.queryProducts({IapCatalog.removeAds}))
            .single
            .formattedPrice,
        r'$2.99',
      );
      expect(await fakeIap.purchaseResultsStream.isEmpty, isTrue);
    });
  });

  group(
    'Important #4 & #7: Leaderboard forceRefresh & detailed season rewards',
    () {
      test('FirebaseLeaderboardService bypasses 30s cache when forceRefresh == true and parses detailed season rewards', () async {
        var getCalls = 0;
        final clock = FakeClockService(
          initialUtc: DateTime.utc(2026, 12, 5, 10, 0),
        );

        final service = FirebaseLeaderboardService(
          clock: clock,
          callableInvoker: (name, payload) async {
            if (name == 'getLeaderboard') {
              getCalls++;
              return {
                'type': 'league',
                'seasonId': '2026-W49',
                'tier': 'gold',
                'totalEntries': getCalls,
                'rows': const [],
              };
            }
            if (name == 'claimPendingSeasonRewards') {
              return {
                'claimedCoins': 450,
                'rewards': [
                  {
                    'seasonId': '2026-W48',
                    'tier': 'bronze',
                    'newTier': 'silver',
                    'coins': 150,
                    'seasonTop3Badge': false,
                    'seasonTop10Particles': true,
                  },
                  {
                    'seasonId': '2026-W49',
                    'tier': 'silver',
                    'newTier': 'gold',
                    'coins': 300,
                    'seasonTop3Badge': true,
                    'seasonTop10Particles': true,
                  },
                ],
              };
            }
            return {};
          },
        );

        final first = await service.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
        );
        expect(first.fromCache, isFalse);
        expect(first.totalPlayers, 1);
        expect(getCalls, 1);

        // Within 30s without forceRefresh -> cached.
        clock.advance(const Duration(seconds: 5));
        final cached = await service.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
        );
        expect(cached.fromCache, isTrue);
        expect(cached.totalPlayers, 1);
        expect(getCalls, 1);

        // Within 30s WITH forceRefresh: true -> bypasses 30s cache!
        final refreshed = await service.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
          forceRefresh: true,
        );
        expect(refreshed.fromCache, isFalse);
        expect(refreshed.totalPlayers, 2);
        expect(getCalls, 2);

        // Detailed season reward claim parses coins, badge, particles, and latest newTier.
        final detailed = await service.claimPendingSeasonRewardsDetailed();
        expect(detailed.claimedCoins, 450);
        expect(detailed.seasonTop3Badge, isTrue);
        expect(detailed.seasonTop10Particles, isTrue);
        expect(detailed.newTier, LeagueTier.gold);
        expect(detailed.seasonIds, ['2026-W48', '2026-W49']);
        expect(detailed.hasRewards, isTrue);
      });

      test('FakeLeaderboardService bypasses 30s cache on forceRefresh and supports claimPendingSeasonRewardsDetailed', () async {
        final clock = FakeClockService(
          initialUtc: DateTime.utc(2026, 12, 5, 10, 0),
        );
        final fake = FakeLeaderboardService(
          clock: clock,
          initialTier: LeagueTier.bronze,
        );

        final page1 = await fake.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
        );
        expect(page1.fromCache, isFalse);

        clock.advance(const Duration(seconds: 10));
        final cached = await fake.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
        );
        expect(cached.fromCache, isTrue);

        final forced = await fake.getLeaderboard(
          const LeaderboardQuery(tab: LeaderboardTab.league),
          forceRefresh: true,
        );
        expect(forced.fromCache, isFalse);

        fake.setPendingSeasonRewards(
          coins: 250,
          seasonTop3Badge: true,
          seasonTop10Particles: true,
          newTier: LeagueTier.silver,
          seasonIds: const ['2026-W48'],
        );
        final detailed = await fake.claimPendingSeasonRewardsDetailed();
        expect(detailed.claimedCoins, 250);
        expect(detailed.seasonTop3Badge, isTrue);
        expect(detailed.seasonTop10Particles, isTrue);
        expect(detailed.newTier, LeagueTier.silver);
        expect(fake.tier, LeagueTier.silver);

        // Claiming again returns empty.
        final second = await fake.claimPendingSeasonRewardsDetailed();
        expect(second.claimedCoins, 0);
        expect(second.hasRewards, isFalse);
      });
    },
  );

  group('Important #6: AdMob revocation disposal, ConsentPort.resetConsent(), & WebSaveService safe fallback', () {
    test('AdMobAdService immediately disposes cached interstitial, rewarded, and menuBanner on setPersonalizedAdsAllowed(false) and setChildAccount(true)', () async {
      final ads = AdMobAdService(
        isChild: false,
        personalizedAdsAllowed: true,
        isMobilePlatformOverride: false,
      );
      await ads.initialize(consentGranted: true, nonPersonalizedOnly: false);

      // Case 1: setPersonalizedAdsAllowed(false) disposes all cached ads immediately.
      final int1 = _FakeInterstitialAd();
      final rew1 = _FakeRewardedAd();
      final ban1 = _FakeBannerAd();
      ads.seedCachedAdsForTesting(
        interstitial: int1,
        rewarded: rew1,
        menuBanner: ban1,
      );
      expect(ads.isInterstitialReady, isTrue);
      expect(ads.isRewardedReady, isTrue);
      expect(ads.menuBannerAd.value, isNotNull);

      await ads.setPersonalizedAdsAllowed(false);

      expect(int1.disposeCalls, 1);
      expect(rew1.disposeCalls, 1);
      expect(ban1.disposeCalls, 1);
      expect(ads.isInterstitialReady, isFalse);
      expect(ads.isRewardedReady, isFalse);
      expect(ads.menuBannerAd.value, isNull);
      expect(ads.nonPersonalizedOnly, isTrue);

      // Case 2: setChildAccount(true) also disposes all cached ads immediately.
      await ads.setPersonalizedAdsAllowed(true);
      final int2 = _FakeInterstitialAd();
      final rew2 = _FakeRewardedAd();
      final ban2 = _FakeBannerAd();
      ads.seedCachedAdsForTesting(
        interstitial: int2,
        rewarded: rew2,
        menuBanner: ban2,
      );

      await ads.setChildAccount(true);

      expect(int2.disposeCalls, 1);
      expect(rew2.disposeCalls, 1);
      expect(ban2.disposeCalls, 1);
      expect(ads.isInterstitialReady, isFalse);
      expect(ads.isRewardedReady, isFalse);
      expect(ads.menuBannerAd.value, isNull);
      expect(ads.nonPersonalizedOnly, isTrue);

      await ads.dispose();
    });

    test('ConsentPort.resetConsent() resets status to unknown and personalizedAdsAllowed to false on UMP and Fake', () async {
      final umpInfo = _FakeUmpConsentInfo();
      final ump = UmpConsentService(
        personalizedAdsAllowed: true,
        consentInformation: umpInfo,
        loadAndShowFormOverride: () async => null,
        isMobilePlatformOverride: true,
      );
      expect(
        await ump.requestConsentIfRequired(),
        ConsentStatus.personalizedGranted,
      );
      expect(ump.personalizedAdsAllowed, isTrue);
      expect(ump.isAdSdkAllowed, isTrue);

      await ump.resetConsent();

      expect(ump.status, ConsentStatus.unknown);
      expect(ump.personalizedAdsAllowed, isFalse);
      expect(ump.isAdSdkAllowed, isFalse);
      expect(ump.useNonPersonalizedAds, isTrue);
      expect(umpInfo.resetCalls, 1);

      final fake = FakeConsentService(
        initialStatus: ConsentStatus.personalizedGranted,
        personalizedAdsAllowed: true,
      );
      await fake.resetConsent();
      expect(fake.status, ConsentStatus.unknown);
      expect(fake.personalizedAdsAllowed, isFalse);
      expect(fake.isAdSdkAllowed, isFalse);
      expect(fake.resetCount, 1);
    });

    test('KeyValueSaveService (WebSaveService backend) catches localStorage.setItem errors and preserves in-memory fallback', () async {
      final storage = _FakeKeyValueStorage()..throwOnSet = true;
      final errors = <Object>[];

      final saveService = KeyValueSaveService(
        storage: storage,
        onError: (err, _) => errors.add(err),
      );

      final data = SaveData.initial().copyWith(
        player: const PlayerSaveData(coins: 777, bestScore: 4200),
        flags: const FlagsSaveData(ageVerified: true, consentGranted: true),
      );

      // Must NOT throw even when localStorage.setItem throws QuotaExceededError!
      await saveService.save(data);
      expect(saveService.lastSaveUsedMemoryFallback, isTrue);
      expect(errors, isNotEmpty);

      // Subsequent load() reads the preserved in-memory copy cleanly.
      final loaded = await saveService.load();
      expect(loaded.player.coins, 777);
      expect(loaded.player.bestScore, 4200);
      expect(loaded.flags.ageVerified, isTrue);
      expect(loaded.flags.consentGranted, isTrue);

      // Once storage recovers, saving writes through and clears fallback flag.
      storage.throwOnSet = false;
      await saveService.save(
        data.copyWith(player: data.player.copyWith(coins: 999)),
      );
      expect(saveService.lastSaveUsedMemoryFallback, isFalse);
      expect(storage.data[saveService.primaryKey], isNotNull);

      // Delete clears both storage and in-memory fallback.
      await saveService.delete();
      final afterDelete = await saveService.load();
      expect(afterDelete.player.coins, 0);
      expect(saveService.lastLoadFellBackToInitial, isTrue);
    });
  });

  group('Minor #4: dart2js-safe 16-bit Analytics session ID generation', () {
    test('generateSessionId uses only 16-bit chunks (<= 1 << 16) and emits valid sess_<16 hex>', () {
      final stubRng = _Bounded16BitRandom();
      final id = BufferedAnalyticsService.generateSessionId(stubRng);

      expect(id, matches(RegExp(r'^sess_[0-9a-f]{16}$')));
      expect(stubRng.observedMaxValues, [65536, 65536, 65536, 65536]);

      // Default constructor also produces a valid 16-hex session ID without throwing.
      final service = FirebaseAnalyticsService();
      expect(service.sessionId, matches(RegExp(r'^sess_[0-9a-f]{16}$')));
    });
  });
}
