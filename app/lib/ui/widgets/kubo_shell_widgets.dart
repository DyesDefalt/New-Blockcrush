import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/daily_seed.dart';
import '../../core/leaderboard_models.dart';
import '../../core/run_state.dart';
import '../../game/kubosnap_game.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/ad_service.dart';
import '../app_controller.dart';

/// Responsive centered shell container (`maxWidth: 480`) wrapped in [SafeArea].
class KuboPageContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const KuboPageContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(padding: padding, child: child),
            ),
          );
        },
      ),
    );
  }
}

/// Non-intrusive menu-only banner slot (`Home` / `Shop` / `Settings`).
///
/// Renders ZERO height on Gameplay, League, Daily, AgeGate, Consent, Splash,
/// and FTUE screens, or whenever `removeAds` is owned.
class MenuBannerSlot extends StatelessWidget {
  final AppController controller;

  const MenuBannerSlot({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (!controller.canShowMenuBanner) {
      return const SizedBox.shrink();
    }

    final ads = controller.services.ads;
    if (ads is AdMobAdService) {
      return ValueListenableBuilder<BannerAd?>(
        valueListenable: ads.menuBannerAd,
        builder: (context, bannerAd, _) {
          if (bannerAd == null) return const SizedBox.shrink();
          return Container(
            key: const Key('menu_banner_ad'),
            alignment: Alignment.center,
            width: bannerAd.size.width.toDouble(),
            height: bannerAd.size.height.toDouble(),
            child: AdWidget(ad: bannerAd),
          );
        },
      );
    }

    final l10n = AppLocalizations.of(context);
    final isWebDemo = controller.isWebDemoMode;

    // Compact menu banner placeholder in non-mobile/test preview when ads are active.
    return Container(
      key: const Key('menu_banner_ad'),
      constraints: const BoxConstraints(minHeight: 50),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.6),
        ),
      ),
      child: Text(
        isWebDemo ? l10n.webStagingDemoBanner : 'Ad',
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Compact pill badge with guaranteed readability at up to 150% text scaling
/// and single-label screen reader polish (`H4`).
class KuboStatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final String? semanticsLabel;

  const KuboStatPill({
    super.key,
    required this.icon,
    required this.label,
    this.color,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 16, color: accent)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (semanticsLabel != null) {
      return Semantics(
        label: semanticsLabel,
        child: ExcludeSemantics(child: pill),
      );
    }
    return pill;
  }
}

/// Formats a [Duration] into a clean localized countdown (`Xd HH:MM:SS` in EN,
/// `Xh HH:MM:SS` in ID, or `HH:MM:SS`, `RT-16`).
String formatCountdown(Duration duration, {String? locale}) {
  final safe = duration.isNegative ? Duration.zero : duration;
  final days = safe.inDays;
  final hours = (safe.inHours % 24).toString().padLeft(2, '0');
  final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
  if (days > 0) {
    final daySuffix = (locale != null && locale.toLowerCase().startsWith('id'))
        ? 'h'
        : 'd';
    return '$days$daySuffix $hours:$minutes:$seconds';
  }
  return '$hours:$minutes:$seconds';
}

/// Formats integer scores using locale-aware thousands separators (`RT-16`).
String formatScore(int value, {String? locale}) {
  final effectiveLocale = (locale != null && locale.isNotEmpty) ? locale : 'en';
  try {
    return NumberFormat.decimalPattern(effectiveLocale).format(value);
  } catch (_) {
    return NumberFormat.decimalPattern('en').format(value);
  }
}

/// Formats a UTC timestamp into `HH:MM WIB` (`UTC+7`) for offline cache notices (`RT-16`).
String formatUtcPlus7Time(DateTime utcTime) {
  final wib = utcTime.toUtc().add(DailySeed.utcPlus7Offset);
  final hh = wib.hour.toString().padLeft(2, '0');
  final mm = wib.minute.toString().padLeft(2, '0');
  return '$hh:$mm WIB';
}

/// Maps all 21 piece IDs (`I1`..`T5`) to human-friendly localized shape names
/// so internal piece codes like `R23` are NEVER leaked to TalkBack (`H2`).
String localizedPieceShapeName(AppLocalizations l10n, String pieceId) {
  return switch (pieceId) {
    'I1' => l10n.a11yShapeI1,
    'I2' => l10n.a11yShapeI2,
    'I3' => l10n.a11yShapeI3,
    'I4' => l10n.a11yShapeI4,
    'I5' => l10n.a11yShapeI5,
    'O2' => l10n.a11yShapeO2,
    'O3' => l10n.a11yShapeO3,
    'L3' => l10n.a11yShapeL3,
    'L4' => l10n.a11yShapeL4,
    'J4' => l10n.a11yShapeJ4,
    'T4' => l10n.a11yShapeT4,
    'S4' => l10n.a11yShapeS4,
    'Z4' => l10n.a11yShapeZ4,
    'R23' => l10n.a11yShapeR23,
    'P5' => l10n.a11yShapeP5,
    'C5' => l10n.a11yShapeC5,
    'U5' => l10n.a11yShapeU5,
    'V5' => l10n.a11yShapeV5,
    'W5' => l10n.a11yShapeW5,
    'L5' => l10n.a11yShapeL5,
    'T5' => l10n.a11yShapeT5,
    _ => l10n.a11yShapeI1,
  };
}

/// Builds the localized TalkBack summary for the 8x8 board and 3 tray slots (`H2`).
String buildAccessibleBoardAndTrayLabel(
  AppLocalizations l10n,
  RunEngine engine,
) {
  final summary = engine.board.boardSummary;
  var availableCount = 0;
  final trayDescriptions = <String>[];

  for (var i = 0; i < engine.tray.length; i++) {
    final slot = engine.tray[i];
    if (slot.placed) {
      trayDescriptions.add(
        '${l10n.semanticsTraySlotEmpty(i + 1)} (${l10n.a11yPiecePlaced})',
      );
    } else {
      final placeable = engine.board.anyPlacementForVariant(slot.variant);
      if (placeable) availableCount++;
      final shapeName = localizedPieceShapeName(l10n, slot.piece.id);
      final status = placeable
          ? l10n.a11yPieceStatusPlaceable
          : l10n.a11yPieceStatusBlocked;
      trayDescriptions.add(
        l10n.a11yPieceSummary(shapeName, slot.piece.cellCount, status),
      );
    }
  }

  final boardSummary = l10n.a11yBoardSummary(
    summary.occupiedCount,
    summary.fullestRow + 1,
    availableCount,
  );
  if (trayDescriptions.isEmpty) {
    return boardSummary;
  }
  return '$boardSummary. ${trayDescriptions.join('. ')}';
}

/// Builds localized Flame canvas popup strings from [AppLocalizations] (`RT-16`).
KuboGamePopupStrings buildLocalizedPopupStrings(AppLocalizations l10n) {
  return KuboGamePopupStrings(
    comboLabel: l10n.gameComboLabel,
    streakLabel: l10n.gameStreakLabel,
    perfectClearPopup: l10n.gamePerfectClearPopup,
    newBestPopup: l10n.newBestBadge.toUpperCase(),
  );
}

/// Localized display label for a [LeagueTier].
String localizedTierName(AppLocalizations l10n, LeagueTier tier) {
  return switch (tier) {
    LeagueTier.bronze => l10n.tierBronze,
    LeagueTier.silver => l10n.tierSilver,
    LeagueTier.gold => l10n.tierGold,
    LeagueTier.platinum => l10n.tierPlatinum,
    LeagueTier.diamond => l10n.tierDiamond,
  };
}

/// Distinct contrast-safe icon color for each league tier (`H3`).
Color tierAccentColor(LeagueTier tier) {
  return switch (tier) {
    LeagueTier.bronze => const Color(0xFFE5A058),
    LeagueTier.silver => const Color(0xFFCBD5E1),
    LeagueTier.gold => const Color(0xFFFACC15),
    LeagueTier.platinum => const Color(0xFF38BDF8),
    LeagueTier.diamond => const Color(0xFFC084FC),
  };
}

/// Shared modal dialog for Privacy Policy or Terms of Service summary (`RT-09`).
Future<void> showLegalDialog(
  BuildContext context, {
  required String title,
  required String body,
  String? urlLabel,
}) {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Semantics(header: true, child: Text(title)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body),
            if (urlLabel != null && urlLabel.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SelectableText(
                    urlLabel,
                    style: Theme.of(dialogContext).textTheme.labelMedium
                        ?.copyWith(
                          color: Theme.of(dialogContext).colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('legal_copy_url_button'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(l10n.settingsCopyUrl),
                    onPressed: () {
                      unawaited(
                        Clipboard.setData(ClipboardData(text: urlLabel))
                            .catchError((Object _) {}),
                      );
                      messenger
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text('${l10n.settingsCopyUrl}: $urlLabel'),
                          ),
                        );
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}
