import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../core/service_ports.dart';

/// Canonical KuboSnap IAP catalog matching `docs/02` §3.
abstract final class IapCatalog {
  static const String removeAds = 'remove_ads';
  static const String removeAdsBundle = 'remove_ads_bundle';
  static const String coins500 = 'coins_500';
  static const String coins1500 = 'coins_1500';
  static const String coins4000 = 'coins_4000';
  static const String themeSunset = 'theme_sunset';
  static const String themeNeon = 'theme_neon';
  static const String themeBundle = 'theme_bundle';
  static const String starterPack = 'starter_pack';

  static const Set<String> consumableSkus = {coins500, coins1500, coins4000};

  /// SKUs that must be explicitly consumed on Android Play Billing ONLY after
  /// server receipt verification succeeds (`RT-02`).
  static const Set<String> androidConsumeAfterVerifySkus = {
    coins500,
    coins1500,
    coins4000,
    starterPack,
  };

  static const Set<String> nonConsumableSkus = {
    removeAds,
    removeAdsBundle,
    themeSunset,
    themeNeon,
    themeBundle,
    starterPack,
  };

  static const Set<String> allSkus = {...consumableSkus, ...nonConsumableSkus};

  static bool isConsumable(String sku) => consumableSkus.contains(sku);

  /// Coin grant per SKU (`docs/02` §3):
  /// - `coins_500`: 500
  /// - `coins_1500`: 1,650 (+10%)
  /// - `coins_4000`: 5,000 (+25%)
  /// - `remove_ads_bundle`: 1,000
  /// - `starter_pack`: 800
  static int coinGrantForSku(String sku) {
    return switch (sku) {
      coins500 => 500,
      coins1500 => 1650,
      coins4000 => 5000,
      removeAdsBundle => 1000,
      starterPack => 800,
      _ => 0,
    };
  }

  /// Checks whether [ownedSkus] grants effective entitlement to [sku],
  /// accounting for bundles (`remove_ads_bundle` -> `remove_ads`,
  /// `theme_bundle` -> `theme_sunset` & `theme_neon`).
  static bool satisfiesEntitlement(Set<String> ownedSkus, String sku) {
    if (ownedSkus.contains(sku)) return true;
    if (sku == removeAds && ownedSkus.contains(removeAdsBundle)) return true;
    if ((sku == themeSunset || sku == themeNeon) &&
        ownedSkus.contains(themeBundle)) {
      return true;
    }
    return false;
  }

  /// Localized mock catalog for [FakeIapService] (prices NEVER hardcoded in UI).
  static List<IapProductInfo> localizedMockCatalog({String currency = 'IDR'}) {
    final isUsd = currency.toUpperCase() == 'USD';
    return [
      IapProductInfo(
        sku: removeAds,
        title: isUsd ? 'Remove Forced Ads' : 'Hapus Iklan Paksa',
        description: isUsd
            ? 'Removes interstitial and banner ads. Rewarded ads remain optional.'
            : 'Hilangkan iklan paksa. Iklan berhadiah tetap opsional.',
        formattedPrice: isUsd ? r'$2.99' : 'Rp 39.000',
        isConsumable: false,
      ),
      IapProductInfo(
        sku: removeAdsBundle,
        title: isUsd ? 'Remove Ads Bundle' : 'Paket Hapus Iklan',
        description: isUsd
            ? 'Remove forced ads + 1,000 coins + 1 theme.'
            : 'Hapus iklan paksa + 1.000 koin + 1 tema.',
        formattedPrice: isUsd ? r'$4.99' : 'Rp 59.000',
        isConsumable: false,
      ),
      IapProductInfo(
        sku: coins500,
        title: isUsd ? '500 Coins' : '500 Koin',
        description: isUsd ? 'Entry coin pack.' : 'Paket koin awal.',
        formattedPrice: isUsd ? r'$0.99' : 'Rp 15.000',
        isConsumable: true,
      ),
      IapProductInfo(
        sku: coins1500,
        title: isUsd ? '1,650 Coins' : '1.650 Koin',
        description: isUsd
            ? '1,500 + 10% bonus coins.'
            : '1.500 + bonus 10% koin.',
        formattedPrice: isUsd ? r'$2.99' : 'Rp 39.000',
        isConsumable: true,
      ),
      IapProductInfo(
        sku: coins4000,
        title: isUsd ? '5,000 Coins' : '5.000 Koin',
        description: isUsd
            ? '4,000 + 25% bonus coins.'
            : '4.000 + bonus 25% koin.',
        formattedPrice: isUsd ? r'$6.99' : 'Rp 89.000',
        isConsumable: true,
      ),
      IapProductInfo(
        sku: themeSunset,
        title: isUsd ? 'Sunset Theme' : 'Tema Sunset',
        description: isUsd
            ? 'Warm sunset cosmetic board theme.'
            : 'Tema kosmetik papan bernuansa senja.',
        formattedPrice: isUsd ? r'$1.99' : 'Rp 29.000',
        isConsumable: false,
      ),
      IapProductInfo(
        sku: themeNeon,
        title: isUsd ? 'Neon Theme' : 'Tema Neon',
        description: isUsd
            ? 'Crisp dark-contrast neon board theme.'
            : 'Tema kosmetik papan neon kontras tinggi.',
        formattedPrice: isUsd ? r'$1.99' : 'Rp 29.000',
        isConsumable: false,
      ),
      IapProductInfo(
        sku: themeBundle,
        title: isUsd ? 'All Themes Bundle' : 'Paket Semua Tema',
        description: isUsd
            ? 'Unlocks all paid cosmetic board themes.'
            : 'Buka semua tema kosmetik berbayar.',
        formattedPrice: isUsd ? r'$4.99' : 'Rp 69.000',
        isConsumable: false,
      ),
      IapProductInfo(
        sku: starterPack,
        title: isUsd ? 'Starter Pack' : 'Paket Pemula',
        description: isUsd
            ? 'One-time bundle: 800 Coins + Sunset Theme.'
            : 'Paket sekali beli: 800 Koin + Tema Sunset.',
        formattedPrice: isUsd ? r'$1.99' : 'Rp 29.000',
        isConsumable: false,
      ),
    ];
  }
}

/// Server-side receipt verifier callback (e.g. Cloud Function calling Google
/// Play Developer API).
typedef ReceiptVerifier = Future<bool> Function({
  required String sku,
  required String? purchaseToken,
  required String serverVerificationData,
  required bool isConsumable,
});

/// Production Google Play Billing adapter implementing [IapPort] (`in_app_purchase ^3.3.1`).
///
/// **Compliance (Phase 5.5 / `RT-02`):**
/// - Always passes `autoConsume: false` to `buyConsumable`.
/// - NEVER calls `completePurchase` or Android `consumePurchase` unless
///   [receiptVerifier] is configured and returns `true`.
/// - Fails closed with [IapPurchaseStatus.error] when verification is missing,
///   throws, or returns `false` so Google Play auto-refunds unacknowledged items.
final class PlayBillingIapService implements IapPort {
  static const String unverifiedLogMessage =
      'Receipt validation server unavailable — purchase failed closed without consuming';

  final InAppPurchase? _injectedIap;
  final ReceiptVerifier? receiptVerifier;
  final Future<void> Function(PurchaseDetails purchase)? _androidConsumer;
  final bool? _isAndroidPlatformOverride;
  final void Function(String message)? logger;
  final Duration purchaseTimeout;

  InAppPurchase? _iap;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  bool _initialized = false;
  bool _available = false;

  final Map<String, ProductDetails> _productCache = {};
  final Set<String> _entitledSkus = {};
  final Map<String, Completer<IapPurchaseResult>> _pendingPurchases = {};
  List<IapPurchaseResult>? _activeRestoreBuffer;

  PlayBillingIapService({
    InAppPurchase? inAppPurchase,
    this.receiptVerifier,
    this._androidConsumer,
    this._isAndroidPlatformOverride,
    this.logger,
    this.purchaseTimeout = const Duration(seconds: 60),
    Set<String> initialEntitlements = const {},
  }) : _injectedIap = inAppPurchase {
    _entitledSkus.addAll(initialEntitlements);
  }

  bool get isAvailable => _available;
  bool get isInitialized => _initialized;

  bool get _isAndroidPlatform =>
      _isAndroidPlatformOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (!_isSupportedPlatform && _injectedIap == null) {
      _available = false;
      return;
    }

    try {
      final client = _injectedIap ?? InAppPurchase.instance;
      _iap = client;
      _available = await client.isAvailable();
      if (!_available) return;

      _subscription = client.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object error) {
          logger?.call('IAP purchase stream error: $error');
        },
      );
    } catch (error) {
      _available = false;
      logger?.call('IAP initialization unavailable: $error');
    }
  }

  @override
  Future<List<IapProductInfo>> queryProducts(Set<String> skus) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_available || _iap == null || skus.isEmpty) {
      return const [];
    }

    try {
      final response = await _iap!.queryProductDetails(skus);
      final results = <IapProductInfo>[];
      for (final details in response.productDetails) {
        _productCache[details.id] = details;
        results.add(
          IapProductInfo(
            sku: details.id,
            title: details.title,
            description: details.description,
            formattedPrice: details.price,
            isConsumable: IapCatalog.isConsumable(details.id),
          ),
        );
      }
      return List<IapProductInfo>.unmodifiable(results);
    } catch (error) {
      logger?.call('IAP queryProductDetails failed: $error');
      return const [];
    }
  }

  @override
  Future<IapPurchaseResult> purchase(String sku) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_available || _iap == null) {
      return IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.unavailable,
        errorMessage: 'Store billing is unavailable on this device.',
      );
    }

    var product = _productCache[sku];
    if (product == null) {
      await queryProducts({sku});
      product = _productCache[sku];
    }
    if (product == null) {
      return IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.error,
        errorMessage: 'SKU not found in Play Billing catalog.',
      );
    }

    final completer = Completer<IapPurchaseResult>();
    _pendingPurchases[sku] = completer;

    final param = PurchaseParam(productDetails: product);
    try {
      final started = IapCatalog.isConsumable(sku)
          ? await _iap!.buyConsumable(purchaseParam: param, autoConsume: false)
          : await _iap!.buyNonConsumable(purchaseParam: param);
      if (!started) {
        _pendingPurchases.remove(sku);
        return IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.error,
          errorMessage: 'Failed to launch billing flow.',
        );
      }
    } catch (error) {
      _pendingPurchases.remove(sku);
      return IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.error,
        errorMessage: error.toString(),
      );
    }

    return completer.future.timeout(
      purchaseTimeout,
      onTimeout: () {
        _pendingPurchases.remove(sku);
        return IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.pending,
          errorMessage: 'Purchase timed out awaiting store confirmation.',
        );
      },
    );
  }

  @override
  Future<List<IapPurchaseResult>> restorePurchases() async {
    if (!_initialized) {
      await initialize();
    }
    if (!_available || _iap == null) {
      return const [];
    }

    final buffer = <IapPurchaseResult>[];
    _activeRestoreBuffer = buffer;
    try {
      await _iap!.restorePurchases();
      // Give the broadcast purchaseStream a brief window to deliver restored items.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      return List<IapPurchaseResult>.unmodifiable(buffer);
    } catch (error) {
      logger?.call('IAP restorePurchases failed: $error');
      return const [];
    } finally {
      _activeRestoreBuffer = null;
    }
  }

  @override
  bool isEntitled(String sku) =>
      IapCatalog.satisfiesEntitlement(_entitledSkus, sku);

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final details in purchases) {
      final sku = details.productID;
      final isConsumable = IapCatalog.isConsumable(sku);
      IapPurchaseResult result;

      switch (details.status) {
        case PurchaseStatus.pending:
          result = IapPurchaseResult(
            sku: sku,
            status: IapPurchaseStatus.pending,
            purchaseToken: details.purchaseID,
          );
        case PurchaseStatus.canceled:
          result = IapPurchaseResult(
            sku: sku,
            status: IapPurchaseStatus.canceled,
          );
        case PurchaseStatus.error:
          result = IapPurchaseResult(
            sku: sku,
            status: IapPurchaseStatus.error,
            errorMessage: details.error?.message ?? 'Store purchase failed.',
          );
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          result = await _verifyAndComplete(
            details: details,
            isConsumable: isConsumable,
          );
      }

      if (details.status == PurchaseStatus.restored) {
        _activeRestoreBuffer?.add(result);
      }
      final completer = _pendingPurchases.remove(sku);
      if (completer != null && !completer.isCompleted) {
        completer.complete(result);
      }
    }
  }

  Future<IapPurchaseResult> _verifyAndComplete({
    required PurchaseDetails details,
    required bool isConsumable,
  }) async {
    final sku = details.productID;
    final token = details.verificationData.serverVerificationData.isNotEmpty
        ? details.verificationData.serverVerificationData
        : details.purchaseID;

    // RT-02: Fail closed — NEVER consume, complete, or grant without verified receipt.
    if (receiptVerifier == null) {
      logger?.call(unverifiedLogMessage);
      return IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.error,
        purchaseToken: token,
        errorMessage: unverifiedLogMessage,
      );
    }

    var verified = false;
    try {
      verified = await receiptVerifier!(
        sku: sku,
        purchaseToken: token,
        serverVerificationData: details.verificationData.serverVerificationData,
        isConsumable: isConsumable,
      );
    } catch (error) {
      logger?.call('Receipt verification error for $sku: $error');
      return IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.error,
        purchaseToken: token,
        errorMessage: 'Receipt verification failed.',
      );
    }

    if (!verified) {
      logger?.call('Receipt verification rejected for $sku');
      return IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.error,
        purchaseToken: token,
        errorMessage: 'Receipt verification rejected.',
      );
    }

    if (!isConsumable) {
      _entitledSkus.add(sku);
    }

    final shouldConsumeAndroid =
        IapCatalog.androidConsumeAfterVerifySkus.contains(sku) &&
        (_androidConsumer != null || _isAndroidPlatform);

    if (shouldConsumeAndroid) {
      try {
        if (_androidConsumer != null) {
          await _androidConsumer(details);
        } else if (_iap != null) {
          final androidAddition = _iap!
              .getPlatformAddition<InAppPurchaseAndroidPlatformAddition?>();
          if (androidAddition != null) {
            await androidAddition.consumePurchase(details);
          } else if (details.pendingCompletePurchase) {
            await _iap!.completePurchase(details);
          }
        }
      } catch (error) {
        logger?.call('consumePurchase failed for $sku: $error');
      }
    } else if (details.pendingCompletePurchase && _iap != null) {
      try {
        await _iap!.completePurchase(details);
      } catch (error) {
        logger?.call('completePurchase failed for $sku: $error');
      }
    }

    return IapPurchaseResult(
      sku: sku,
      status: IapPurchaseStatus.purchased,
      purchaseToken: token,
    );
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}

/// Deterministic [IapPort] returning localized store metadata and supporting
/// programmable purchase/pending/cancel/error/restore flows.
final class FakeIapService implements IapPort {
  final List<IapProductInfo> _catalog;
  final Set<String> _entitledSkus = {};
  final Set<String> _restorableSkus = {};
  final Map<String, IapPurchaseStatus> _perSkuOutcome = {};

  bool available;
  bool initializeCalled = false;
  IapPurchaseStatus defaultOutcome;
  int restoreCallCount = 0;
  int _tokenSeq = 0;

  final List<IapPurchaseResult> purchaseHistory = [];

  FakeIapService({
    String currency = 'IDR',
    List<IapProductInfo>? customProducts,
    Set<String> initialEntitlements = const {},
    Set<String> restorableSkus = const {},
    this.available = true,
    this.defaultOutcome = IapPurchaseStatus.purchased,
  }) : _catalog =
           customProducts ??
           IapCatalog.localizedMockCatalog(currency: currency) {
    _entitledSkus.addAll(initialEntitlements);
    _restorableSkus.addAll(restorableSkus);
  }

  void setNextOutcomeForSku(String sku, IapPurchaseStatus status) {
    _perSkuOutcome[sku] = status;
  }

  void setRestorableSkus(Set<String> skus) {
    _restorableSkus
      ..clear()
      ..addAll(skus);
  }

  void grantEntitlementForTesting(String sku) {
    _entitledSkus.add(sku);
  }

  @override
  Future<void> initialize() async {
    initializeCalled = true;
  }

  @override
  Future<List<IapProductInfo>> queryProducts(Set<String> skus) async {
    if (!available) return const [];
    return List<IapProductInfo>.unmodifiable([
      for (final p in _catalog)
        if (skus.contains(p.sku)) p,
    ]);
  }

  @override
  Future<IapPurchaseResult> purchase(String sku) async {
    if (!available) {
      final res = IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.unavailable,
        errorMessage: 'Billing unavailable',
      );
      purchaseHistory.add(res);
      return res;
    }

    final known = _catalog.any((p) => p.sku == sku);
    if (!known) {
      final res = IapPurchaseResult(
        sku: sku,
        status: IapPurchaseStatus.error,
        errorMessage: 'Unknown SKU: $sku',
      );
      purchaseHistory.add(res);
      return res;
    }

    final outcome = _perSkuOutcome.remove(sku) ?? defaultOutcome;
    _tokenSeq++;

    switch (outcome) {
      case IapPurchaseStatus.purchased:
        if (!IapCatalog.isConsumable(sku)) {
          _entitledSkus.add(sku);
          _restorableSkus.add(sku);
        }
        final res = IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.purchased,
          purchaseToken: 'fake_tok_${sku}_$_tokenSeq',
        );
        purchaseHistory.add(res);
        return res;
      case IapPurchaseStatus.pending:
        final res = IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.pending,
          purchaseToken: 'fake_pending_${sku}_$_tokenSeq',
          errorMessage: PlayBillingIapService.unverifiedLogMessage,
        );
        purchaseHistory.add(res);
        return res;
      case IapPurchaseStatus.canceled:
        final res = IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.canceled,
        );
        purchaseHistory.add(res);
        return res;
      case IapPurchaseStatus.error:
        final res = IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.error,
          errorMessage: 'Simulated billing error',
        );
        purchaseHistory.add(res);
        return res;
      case IapPurchaseStatus.unavailable:
        final res = IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.unavailable,
          errorMessage: 'Billing unavailable',
        );
        purchaseHistory.add(res);
        return res;
    }
  }

  @override
  Future<List<IapPurchaseResult>> restorePurchases() async {
    restoreCallCount++;
    if (!available) return const [];

    final toRestore = <String>{
      ..._restorableSkus.where((s) => !IapCatalog.isConsumable(s)),
      ..._entitledSkus.where((s) => !IapCatalog.isConsumable(s)),
    };

    final results = <IapPurchaseResult>[];
    for (final sku in toRestore) {
      _entitledSkus.add(sku);
      _tokenSeq++;
      results.add(
        IapPurchaseResult(
          sku: sku,
          status: IapPurchaseStatus.purchased,
          purchaseToken: 'fake_restore_${sku}_$_tokenSeq',
        ),
      );
    }
    return List<IapPurchaseResult>.unmodifiable(results);
  }

  @override
  bool isEntitled(String sku) =>
      IapCatalog.satisfiesEntitlement(_entitledSkus, sku);
}
