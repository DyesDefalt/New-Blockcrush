import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/iap_service.dart';
import '../app_controller.dart';
import '../widgets/kubo_shell_widgets.dart';
import '../widgets/quick_a11y_sheet.dart';

/// Ethical Shop screen (`docs/02` §3):
/// - Prices ALWAYS sourced from store SDK (`IapProductInfo.formattedPrice`),
///   never hardcoded.
/// - Explicit `AlertDialog` confirmation showing exact SDK price before EVERY
///   purchase.
/// - Classic & Monochrome board themes are ALWAYS Free.
/// - Honest "Remove Ads" copy stating rewarded ads remain optional.
class ShopScreen extends StatefulWidget {
  final AppController controller;

  const ShopScreen({super.key, required this.controller});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  bool _isBusy = false;

  Future<void> _runGuarded(Future<void> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final save = controller.save;

    return Scaffold(
      key: const Key('shop_screen'),
      body: KuboPageContainer(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('shop_back_button'),
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: l10n.back,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => controller.navigateTo(AppRoute.home),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.shopTitle,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                // M1 & H4: Flexible coin pill avoids overflow at 320dp @ 1.5x and reads full units.
                Flexible(
                  child: KuboStatPill(
                    key: const Key('shop_coin_balance_pill'),
                    icon: Icons.monetization_on_rounded,
                    label: l10n.coinsCount(save.player.coins),
                    semanticsLabel: l10n.coinsWithLabel(save.player.coins),
                    color: controller.palette.comboGold,
                  ),
                ),
                const SizedBox(width: 4),
                QuickA11yIconButton(controller: controller),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  if (controller.isWebDemoMode)
                    Card(
                      key: const Key('shop_web_demo_notice'),
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.info_outline_rounded,
                                size: 20,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.shopWebDemoNotice,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (controller.pendingSkus.isNotEmpty)
                    Card(
                      key: const Key('shop_pending_banner'),
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(l10n.shopPendingPurchaseNotice),
                      ),
                    ),

                  if (controller.isShopLoading &&
                      controller.shopProducts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Flexible(child: Text(l10n.loading)),
                        ],
                      ),
                    )
                  else if (controller.shopProducts.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(l10n.shopPurchaseFailed),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: () => controller.loadShopProducts(),
                              child: Text(l10n.retry),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Featured IAP section
                  _SectionHeader(title: l10n.shopSectionFeatured),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.removeAds,
                    title: l10n.shopRemoveAdsTitle,
                    description: l10n.shopRemoveAdsSubtitle,
                    icon: Icons.block_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.removeAdsBundle,
                    title: l10n.skuRemoveAdsBundleTitle,
                    description: l10n.skuRemoveAdsBundleDesc,
                    icon: Icons.workspace_premium_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.starterPack,
                    title: l10n.skuStarterPackTitle,
                    description: l10n.skuStarterPackDesc,
                    icon: Icons.rocket_launch_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),

                  // Coin Packs section
                  _SectionHeader(title: l10n.shopSectionCoins),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.coins500,
                    title: l10n.skuCoins500Title,
                    description: l10n.skuCoins500Desc,
                    icon: Icons.monetization_on_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.coins1500,
                    title: l10n.skuCoins1500Title,
                    description: l10n.skuCoins1500Desc,
                    icon: Icons.monetization_on_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.coins4000,
                    title: l10n.skuCoins4000Title,
                    description: l10n.skuCoins4000Desc,
                    icon: Icons.monetization_on_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),

                  // Board Themes section (Classic & Monochrome ALWAYS Free)
                  _SectionHeader(title: l10n.shopSectionThemes),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      l10n.shopFreeAccessibilityThemesNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  _ThemeCard(
                    controller: controller,
                    themeId: 'classic',
                    title: l10n.themeClassicTitle,
                    isFree: true,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _ThemeCard(
                    controller: controller,
                    themeId: 'monochrome',
                    title: l10n.themeMonochromeTitle,
                    isFree: true,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _ThemeCard(
                    controller: controller,
                    themeId: 'sunset',
                    title: l10n.themeSunsetTitle,
                    isFree: false,
                    coinCost: Tuning.themeSunsetCoinCost,
                    sku: IapCatalog.themeSunset,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _ThemeCard(
                    controller: controller,
                    themeId: 'neon',
                    title: l10n.themeNeonTitle,
                    isFree: false,
                    coinCost: Tuning.themeNeonCoinCost,
                    sku: IapCatalog.themeNeon,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  _IapSkuCard(
                    controller: controller,
                    sku: IapCatalog.themeBundle,
                    title: l10n.skuThemeBundleTitle,
                    description: l10n.skuThemeBundleDesc,
                    icon: Icons.palette_rounded,
                    isBusy: _isBusy,
                    runGuarded: _runGuarded,
                  ),
                  const SizedBox(height: 12),

                  // Restore Purchases button with honest count feedback (RT-13)
                  OutlinedButton.icon(
                    key: const Key('shop_restore_button'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.restore_rounded),
                    label: Text(l10n.shopRestorePurchases),
                    onPressed: _isBusy
                        ? null
                        : () => _runGuarded(() async {
                            final restored = await controller
                                .restorePurchases();
                            if (!context.mounted) return;
                            final count = restored
                                .where(
                                  (r) =>
                                      r.status == IapPurchaseStatus.purchased,
                                )
                                .length;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    count > 0
                                        ? l10n.shopRestoreCount(count)
                                        : l10n.shopRestoreNoneFound,
                                  ),
                                ),
                              );
                          }),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            MenuBannerSlot(controller: controller),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _IapSkuCard extends StatelessWidget {
  final AppController controller;
  final String sku;
  final String title;
  final String description;
  final IconData icon;
  final bool isBusy;
  final Future<void> Function(Future<void> Function() action) runGuarded;

  const _IapSkuCard({
    required this.controller,
    required this.sku,
    required this.title,
    required this.description,
    required this.icon,
    required this.isBusy,
    required this.runGuarded,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final product = controller.productForSku(sku);
    final isOwned = !IapCatalog.isConsumable(sku) && controller.isSkuOwned(sku);
    final isPending = controller.pendingSkus.contains(sku);

    return Card(
      key: Key('shop_sku_card_$sku'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: Key('shop_buy_$sku'),
                style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                onPressed: isOwned || isPending || isBusy || product == null
                    ? null
                    : () => runGuarded(
                        () => _confirmAndPurchase(
                          context,
                          controller: controller,
                          title: title,
                          product: product,
                        ),
                      ),
                child: Text(
                  isOwned
                      ? l10n.owned
                      : isPending
                      ? l10n.loading
                      : product?.formattedPrice ?? l10n.loading,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final AppController controller;
  final String themeId;
  final String title;
  final bool isFree;
  final int? coinCost;
  final String? sku;
  final bool isBusy;
  final Future<void> Function(Future<void> Function() action) runGuarded;

  const _ThemeCard({
    required this.controller,
    required this.themeId,
    required this.title,
    required this.isFree,
    this.coinCost,
    this.sku,
    required this.isBusy,
    required this.runGuarded,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final owned =
        isFree || controller.save.entitlements.themes.contains(themeId);
    final equipped = controller.save.settings.activeTheme == themeId;
    final product = sku != null ? controller.productForSku(sku!) : null;

    return Card(
      key: Key('shop_theme_card_$themeId'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (isFree)
                  Chip(
                    key: Key('shop_theme_free_$themeId'),
                    visualDensity: VisualDensity.compact,
                    label: Text(l10n.free),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (owned)
                  FilledButton.tonal(
                    key: Key('shop_equip_theme_$themeId'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, 48),
                    ),
                    onPressed: equipped || isBusy
                        ? null
                        : () => controller.equipTheme(themeId),
                    child: Text(equipped ? l10n.equipped : l10n.equip),
                  )
                else ...[
                  if (coinCost != null)
                    OutlinedButton(
                      key: Key('shop_unlock_coins_$themeId'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(96, 48),
                      ),
                      onPressed: isBusy
                          ? null
                          : () => runGuarded(() async {
                              final res = await controller
                                  .purchaseThemeWithCoins(themeId);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      res.applied
                                          ? l10n.shopPurchaseSuccess(title)
                                          : l10n.shopInsufficientCoins,
                                    ),
                                  ),
                                );
                            }),
                      child: Text(l10n.shopUnlockWithCoins(coinCost!)),
                    ),
                  if (product != null)
                    FilledButton(
                      key: Key('shop_buy_theme_$themeId'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(96, 48),
                      ),
                      onPressed: isBusy
                          ? null
                          : () => runGuarded(
                              () => _confirmAndPurchase(
                                context,
                                controller: controller,
                                title: title,
                                product: product,
                              ),
                            ),
                      child: Text(product.formattedPrice),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _confirmAndPurchase(
  BuildContext context, {
  required AppController controller,
  required String title,
  required IapProductInfo product,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      key: const Key('shop_confirm_purchase_dialog'),
      title: Text(l10n.shopConfirmPurchaseTitle),
      content: Text(
        l10n.shopConfirmPurchaseBody(title, product.formattedPrice),
      ),
      actions: [
        TextButton(
          key: const Key('shop_confirm_cancel_button'),
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(dialogCtx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('shop_confirm_ok_button'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(dialogCtx).pop(true),
          child: Text(l10n.confirm),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  final result = await controller.purchaseSku(product.sku);
  if (!context.mounted) return;

  final message = switch (result.status) {
    IapPurchaseStatus.purchased => l10n.shopPurchaseSuccess(title),
    IapPurchaseStatus.pending => l10n.shopPendingPurchaseNotice,
    IapPurchaseStatus.canceled => l10n.cancel,
    IapPurchaseStatus.error ||
    IapPurchaseStatus.unavailable => l10n.shopPurchaseFailed,
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
