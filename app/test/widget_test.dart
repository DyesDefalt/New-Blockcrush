import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/main.dart';
import 'package:kubosnap/services/services.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('KuboSnapApp boots cleanly with ServiceRegistry.fake()', (
    WidgetTester tester,
  ) async {
    final ads = FakeAdService();
    final services = ServiceRegistry.fake(ads: ads);

    await tester.pumpWidget(
      KuboSnapApp(services: services, splashDuration: Duration.zero),
    );
    await tester.pumpAndSettle();

    // First launch routes to privacy-first ConsentScreen before Ad SDK init.
    expect(find.byKey(const Key('consent_screen')), findsOneWidget);
    expect(ads.initializeCalled, isFalse);

    // Granting consent initializes Ad SDK and advances to 3-step FTUE.
    await tester.tap(find.byKey(const Key('consent_non_personalized_button')));
    await tester.pumpAndSettle();

    expect(ads.initializeCalled, isTrue);
    expect(ads.nonPersonalizedOnly, isTrue);
    expect(find.byKey(const Key('ftue_overlay')), findsOneWidget);
  });
}
