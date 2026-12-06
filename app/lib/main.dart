import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'game/theme_palette.dart';
import 'l10n/generated/app_localizations.dart';
import 'services/services.dart';
import 'ui/app_controller.dart';
import 'ui/screens/age_gate_screen.dart';
import 'ui/screens/consent_screen.dart';
import 'ui/screens/daily_screen.dart';
import 'ui/screens/ftue_overlay.dart';
import 'ui/screens/game_screen.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/league_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/shop_screen.dart';
import 'ui/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      await activateFirebaseAppCheck();
    } catch (_) {
      // Offline / unconfigured Firebase builds fall back cleanly to local adapters.
    }
  }

  final services = buildDefaultServiceRegistry();
  runApp(KuboSnapApp(services: services));
}

/// Resolves production Firebase/AdMob/Play Billing adapters on configured mobile
/// builds, or a full-featured local fallback (real platform save, audio, haptics,
/// and cold-start labeled Pacers) on Web or unconfigured environments.
ServiceRegistry buildDefaultServiceRegistry() {
  final isMobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (isMobile && Firebase.apps.isNotEmpty) {
    return ServiceRegistry.production();
  }

  const clock = SystemClockService();
  return ServiceRegistry(
    save: createSaveService(),
    analytics: FakeAnalyticsService(),
    ads: FakeAdService(),
    iap: FakeIapService(),
    remoteConfig: FakeRemoteConfigService(),
    consent: FakeConsentService(),
    audio: AudioPlayersAudioService(),
    haptics: PlatformHapticService(),
    clock: clock,
    leaderboard: FakeLeaderboardService(clock: clock),
  );
}

/// Root Flutter application shell for KuboSnap.
class KuboSnapApp extends StatefulWidget {
  final ServiceRegistry? services;
  final AppController? controller;
  final Duration splashDuration;
  final int sessionIndex;
  final bool isOnline;

  const KuboSnapApp({
    super.key,
    this.services,
    this.controller,
    this.splashDuration = const Duration(milliseconds: 500),
    this.sessionIndex = 0,
    this.isOnline = true,
  });

  @override
  State<KuboSnapApp> createState() => _KuboSnapAppState();
}

class _KuboSnapAppState extends State<KuboSnapApp> {
  late final AppController _controller;
  late final bool _ownsController;
  late final ServiceRegistry? _ownedServices;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
      _ownedServices = null;
    } else {
      final resolvedServices = widget.services ?? buildDefaultServiceRegistry();
      _ownedServices = widget.services == null ? resolvedServices : null;
      _controller = AppController(
        services: resolvedServices,
        sessionIndex: widget.sessionIndex,
        isOnline: widget.isOnline,
      );
      _ownsController = true;
    }

    if (!_controller.isBooted) {
      unawaited(_controller.boot(splashDelay: widget.splashDuration));
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    if (_ownedServices != null) {
      unawaited(_ownedServices.dispose());
    }
    super.dispose();
  }

  ThemeData _buildTheme(KuboThemePalette palette) {
    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: palette.uiAccent,
      onPrimary: palette.uiOnAccent,
      primaryContainer: palette.uiSurfaceElevated,
      onPrimaryContainer: palette.uiTextPrimary,
      secondary: palette.comboGold,
      onSecondary: const Color(0xFF090D16),
      secondaryContainer: palette.uiSurfaceElevated,
      onSecondaryContainer: palette.uiTextPrimary,
      error: const Color(0xFFF87171),
      onError: const Color(0xFF1F0909),
      surface: palette.uiSurface,
      onSurface: palette.uiTextPrimary,
      surfaceContainerHighest: palette.uiSurfaceElevated,
      surfaceContainerHigh: palette.uiSurfaceElevated,
      onSurfaceVariant: palette.uiTextSecondary,
      outline: palette.boardBorder,
    );

    return ThemeData(
      useMaterial3: true,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvasBackground,
      cardTheme: CardThemeData(
        color: palette.uiSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.boardBorder.withValues(alpha: 0.9)),
        ),
      ),
      chipTheme: ChipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        side: BorderSide(color: palette.boardBorder),
        labelStyle: TextStyle(color: palette.uiTextPrimary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.uiSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.uiSurface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.uiSurfaceElevated,
        contentTextStyle: TextStyle(color: palette.uiTextPrimary),
      ),
    );
  }

  Widget _buildActiveScreen() {
    return switch (_controller.activeRoute) {
      AppRoute.splash => const SplashScreen(),
      AppRoute.ageGate => AgeGateScreen(controller: _controller),
      AppRoute.consent => ConsentScreen(controller: _controller),
      AppRoute.ftue => FtueOverlay(controller: _controller),
      AppRoute.home => HomeScreen(controller: _controller),
      AppRoute.game => GameScreen(controller: _controller),
      AppRoute.daily => DailyScreen(controller: _controller),
      AppRoute.league => LeagueScreen(controller: _controller),
      AppRoute.shop => ShopScreen(controller: _controller),
      AppRoute.settings => SettingsScreen(controller: _controller),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appTitle,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: _controller.locale,
          theme: _buildTheme(_controller.palette),
          builder: (context, child) {
            _controller.syncSystemDisableAnimations(
              MediaQuery.disableAnimationsOf(context),
            );
            return child ?? const SizedBox.shrink();
          },
          home: _buildActiveScreen(),
        );
      },
    );
  }
}
