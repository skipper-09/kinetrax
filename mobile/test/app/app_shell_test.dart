import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/app/app.dart';

void main() {
  testWidgets('shows five destinations and switches pages', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: KineTraxApp()));

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.widgetWithText(AppBar, 'Home'), findsOneWidget);

    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Record'), findsOneWidget);
  });
}
