import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/geo/geo_point.dart';
import 'package:kinetrax/features/route_planner/application/route_planner_controller.dart';
import 'package:kinetrax/features/route_planner/presentation/route_planner_panel.dart';

void main() {
  testWidgets('Reset appears once a start is set and clears it when tapped', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: RoutePlannerPanel()),
          ),
        ),
      ),
    );

    expect(find.text('Reset'), findsNothing);

    container
        .read(routePlannerProvider.notifier)
        .tapMap(const GeoPoint(-6.2, 106.8));
    await tester.pump();

    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pump();

    expect(container.read(routePlannerProvider).start, isNull);
    expect(find.text('Reset'), findsNothing);
    expect(
      find.textContaining('Tap peta untuk menandai titik awal'),
      findsOneWidget,
    );
  });
}
