import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/l10n/generated/app_localizations.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:kubosnap/ui/app_controller.dart';
import 'package:kubosnap/ui/widgets/pacer_badge.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('PacerBadge always renders bot icon and Pacer label', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(body: Center(child: PacerBadge())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.smart_toy_outlined), findsOneWidget);
    expect(find.text('Pacer'), findsOneWidget);
  });

  testWidgets('LeagueScreen renders PacerBadge on every visible bot row', (
    WidgetTester tester,
  ) async {
    final save = SaveData.initial().copyWith(
      settings: const SettingsSaveData(language: 'en'),
      flags: const FlagsSaveData(consentGranted: true, ftueComplete: true),
    );
    final services = ServiceRegistry.fake(
      save: InMemorySaveService(initialData: save),
    );
    final controller = AppController(services: services);
    await controller.boot(splashDelay: Duration.zero);
    controller.navigateTo(AppRoute.league);
    await controller.loadLeaderboard(LeaderboardTab.league);

    await tester.pumpWidget(
      KuboSnapApp(controller: controller, splashDuration: Duration.zero),
    );
    await tester.pumpAndSettle();

    final entries = controller.cachedLeaguePage?.entries ?? const [];
    final botEntries = entries.where((e) => e.isBot).toList();
    expect(botEntries, isNotEmpty);

    // Verify PacerBadge renders bot icon + "Pacer" across the league view.
    expect(find.byType(PacerBadge), findsWidgets);
    expect(find.byIcon(Icons.smart_toy_outlined), findsWidgets);
    expect(find.text('Pacer'), findsWidgets);

    // Every bot row present in the rendered widget tree carries a PacerBadge.
    for (final bot in botEntries.take(3)) {
      final rowFinder = find.byKey(Key('league_row_${bot.uid}'));
      if (rowFinder.evaluate().isNotEmpty) {
        expect(
          find.descendant(of: rowFinder, matching: find.byType(PacerBadge)),
          findsOneWidget,
        );
      }
    }

    controller.dispose();
  });

  testWidgets(
    'LeagueFailClosedGuard hides leaderboard and renders maintenance notice when forceAuditFailure is true',
    (WidgetTester tester) async {
      final save = SaveData.initial().copyWith(
        settings: const SettingsSaveData(language: 'en'),
        flags: const FlagsSaveData(consentGranted: true, ftueComplete: true),
      );
      final services = ServiceRegistry.fake(
        save: InMemorySaveService(initialData: save),
      );
      final controller = AppController(
        services: services,
        forceLeaderboardAuditFailure: true,
      );
      await controller.boot(splashDelay: Duration.zero);
      controller.navigateTo(AppRoute.league);
      await controller.loadLeaderboard(LeaderboardTab.league);

      await tester.pumpWidget(
        KuboSnapApp(controller: controller, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      final entries = controller.cachedLeaguePage?.entries ?? const [];
      expect(entries, isNotEmpty);
      expect(
        LeagueFailClosedGuard.verifyAllBotsLabeled(
          entries,
          forceAuditFailure: true,
        ),
        isFalse,
      );

      // Fail-closed guard hides all league rows and shows maintenance notice.
      expect(
        find.byKey(const Key('league_fail_closed_notice')),
        findsOneWidget,
      );
      expect(
        find.text(
          'League is temporarily unavailable for maintenance. Core gameplay continues normally.',
        ),
        findsOneWidget,
      );
      for (final entry in entries) {
        expect(find.byKey(Key('league_row_${entry.uid}')), findsNothing);
      }
      expect(find.byKey(const Key('league_pinned_you_row')), findsNothing);

      controller.dispose();
    },
  );

  test('LeagueFailClosedGuard rejects mislabeled bots', () {
    final mislabeled = [
      LeaderboardEntry(
        uid: 'bot_bad',
        displayName: 'FakeHuman99',
        score: 9000,
        submittedAtUtc: DateTime.utc(2026, 12, 5),
        isBot: true,
      ),
    ];
    expect(LeagueFailClosedGuard.verifyAllBotsLabeled(mislabeled), isFalse);
  });
}
