import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/leaderboard_models.dart';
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
/// Renders ZERO height on Gameplay, League, Daily, Consent, Splash, and FTUE
/// screens, or whenever `removeAds` is owned.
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

    // Compact menu banner placeholder in non-mobile/test preview when ads are active.
    return Container(
      key: const Key('menu_banner_ad'),
      height: 50,
      margin: const EdgeInsets.only(top: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        'Ad',
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Compact pill badge with guaranteed readability at up to 150% text scaling.
class KuboStatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const KuboStatPill({
    super.key,
    required this.icon,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: accent),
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
  }
}

/// Formats a [Duration] into a clean `Xd HH:MM:SS` or `HH:MM:SS` countdown.
String formatCountdown(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  final days = safe.inDays;
  final hours = (safe.inHours % 24).toString().padLeft(2, '0');
  final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
  if (days > 0) {
    return '${days}d $hours:$minutes:$seconds';
  }
  return '$hours:$minutes:$seconds';
}

/// Formats integer scores with subtle thousands separators for readability.
String formatScore(int value) {
  final str = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < str.length; i++) {
    final remaining = str.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(str[i]);
  }
  return buffer.toString();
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

/// Distinct icon color for each league tier.
Color tierAccentColor(LeagueTier tier) {
  return switch (tier) {
    LeagueTier.bronze => const Color(0xFFCD7F32),
    LeagueTier.silver => const Color(0xFFCBD5E1),
    LeagueTier.gold => const Color(0xFFFACC15),
    LeagueTier.platinum => const Color(0xFF38BDF8),
    LeagueTier.diamond => const Color(0xFFC084FC),
  };
}

/// Shared modal dialog for Privacy Policy or Terms of Service summary.
Future<void> showLegalDialog(
  BuildContext context, {
  required String title,
  required String body,
}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}
