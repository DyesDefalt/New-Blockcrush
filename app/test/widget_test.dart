import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'KuboSnapApp boots cleanly via AgeGate -> Consent -> FTUE with zero ads before consent',
    (WidgetTester tester) async {
      final ads = FakeAdService();
      final services = ServiceRegistry.fake(ads: ads);

      await tester.pumpWidget(
        KuboSnapApp(services: services, splashDuration: Duration.zero),
      );
      await tester.pumpAndSettle();

      // 1. First launch routes to neutral AgeGateScreen before Consent or Ad SDK init.
      expect(find.byKey(const Key('age_gate_screen')), findsOneWidget);
      expect(ads.initializeCalled, isFalse);

      // System Back cannot bypass AgeGateScreen.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('age_gate_screen')), findsOneWidget);

      // Select an eligible adult birth year (2000) and confirm.
      await tester.tap(find.byKey(const Key('age_gate_year_dropdown')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('2000'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('2000').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('age_gate_confirm_button')),
      );
      await tester.tap(find.byKey(const Key('age_gate_confirm_button')));
      await tester.pumpAndSettle();

      // 2. Routes to privacy-first ConsentScreen before Ad SDK init (non-bypassable via Back).
      expect(find.byKey(const Key('consent_screen')), findsOneWidget);
      expect(ads.initializeCalled, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('consent_screen')), findsOneWidget);

      // 3. Granting non-personalized consent initializes Ad SDK and advances to 3-step FTUE.
      await tester.tap(
        find.byKey(const Key('consent_non_personalized_button')),
      );
      await tester.pumpAndSettle();

      expect(ads.initializeCalled, isTrue);
      expect(ads.nonPersonalizedOnly, isTrue);
      expect(find.byKey(const Key('ftue_overlay')), findsOneWidget);
    },
  );
}
