import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/home/presentation/home_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('navigates to Schedules page and displays routine cards', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Verify Home page renders with routines and NavigationBar
    expect(find.text('Stay in control of your sound'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Your routines'), 150);
    expect(find.text('Your routines'), findsOneWidget);

    // Tap on Schedules navigation destination
    final schedulesNav = find.text('Schedules');
    expect(schedulesNav, findsWidgets);
    await tester.tap(schedulesNav.first);
    await tester.pumpAndSettle();

    // Verify Schedules Page contents
    expect(find.text('New Routine'), findsOneWidget);
    expect(find.text('Automated quiet time & ringer control'), findsOneWidget);
  });
}
