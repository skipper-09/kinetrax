import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/app/app.dart';

import '../helpers/fakes.dart';

void main() {
  testWidgets('shows five destinations and switches pages', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: signedInOverrides(), child: const KineTraxApp()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Mulai Bersepeda'), findsOneWidget);

    await tester.tap(find.text('Record').last);
    await tester.pumpAndSettle();

    expect(find.text('Mulai'), findsOneWidget);
  });

  testWidgets('Home record button opens the Record tab', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: signedInOverrides(), child: const KineTraxApp()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Record'));
    await tester.pumpAndSettle();

    expect(find.text('Mulai'), findsOneWidget);
  });

  testWidgets('Home shows honest empty states for a new user', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(overrides: signedInOverrides(), child: const KineTraxApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum ada aktivitas'), findsOneWidget);
    expect(find.text('Belum ada rute tersimpan'), findsOneWidget);
    expect(find.textContaining('0.0', findRichText: true), findsOneWidget);
  });

  testWidgets('picking a sport updates the Home call to action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(overrides: signedInOverrides(), child: const KineTraxApp()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lari'));
    await tester.pumpAndSettle();

    expect(find.text('Mulai Lari'), findsOneWidget);
    expect(find.text('Mulai Bersepeda'), findsNothing);
  });

  testWidgets('smartwatch card is honest when nothing is connected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(overrides: signedInOverrides(), child: const KineTraxApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum terhubung'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));

    await tester.tap(find.text('Hubungkan'));
    await tester.pumpAndSettle();

    expect(find.text('Hubungkan smartwatch'), findsOneWidget);
    expect(find.textContaining('HR Data Broadcasts'), findsWidgets);
  });
}
