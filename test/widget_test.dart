import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_66/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('calculates paint and saves it to history', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('room-field')),
      'Living room',
    );
    await tester.enterText(find.byKey(const ValueKey('width-field')), '4');
    await tester.enterText(find.byKey(const ValueKey('height-field')), '3');

    await tester.ensureVisible(find.byKey(const ValueKey('calculate-button')));
    await tester.tap(find.byKey(const ValueKey('calculate-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('2.4'), findsAtLeastNWidgets(1));

    await tester.ensureVisible(find.byKey(const ValueKey('save-button')));
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Saved calculations'), findsOneWidget);
    expect(find.text('Living room'), findsOneWidget);
    expect(find.text('2.4 L'), findsNWidgets(2));
  });

  testWidgets('history page offers calculator navigation when empty', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('A fresh coat starts here.'), findsOneWidget);
    expect(find.text('Calculate your first wall'), findsOneWidget);
  });
}
