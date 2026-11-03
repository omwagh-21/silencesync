import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/home/presentation/home_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository().resetForTesting();
  });

  tearDown(() {
    AuthRepository().resetForTesting();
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

  testWidgets('guest user can access schedules & meetings, but restricted modules show login prompt', (tester) async {
    // 1. Sign in as guest
    final authRepo = AuthRepository();
    await authRepo.signInAsGuest();
    expect(authRepo.isGuest, isTrue);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Verify guest banner appears on home dashboard
    expect(find.textContaining('Guest Mode: Schedules & Meetings active'), findsOneWidget);

    // 2. Guest can access Schedules
    await tester.tap(find.text('Schedules').first);
    await tester.pumpAndSettle();
    expect(find.text('Automated quiet time & ringer control'), findsOneWidget);

    // 3. Guest can access Meetings tab in Schedules
    await tester.tap(find.text('Meetings'));
    await tester.pumpAndSettle();
    expect(find.text('Calendar Meeting Silencer'), findsOneWidget);

    // 4. Guest tries to tap Geofences tab -> blocked by login prompt!
    await tester.tap(find.text('Geofences'));
    await tester.pumpAndSettle();

    expect(find.text('Log In Required'), findsOneWidget);
    expect(find.textContaining('Guest access is limited to Schedules and Meetings'), findsOneWidget);
    expect(find.textContaining('Geofences & Monitored Locations'), findsWidgets);

    // Dismiss dialog with Not Now
    await tester.tap(find.text('Not Now'));
    await tester.pumpAndSettle();
    expect(find.text('Log In Required'), findsNothing);

    // 5. Guest tries to navigate to Calls tab via BottomNavigationBar -> blocked!
    await tester.tap(find.text('Calls'));
    await tester.pumpAndSettle();

    expect(find.text('Log In Required'), findsOneWidget);
    expect(find.textContaining('Emergency Calls & Safeguards'), findsWidgets);

    // Dismiss dialog
    await tester.tap(find.text('Not Now'));
    await tester.pumpAndSettle();
    expect(find.text('Log In Required'), findsNothing);

    // 6. Guest tries to navigate to Assistant tab -> blocked!
    await tester.tap(find.text('Assistant'));
    await tester.pumpAndSettle();

    expect(find.text('Log In Required'), findsOneWidget);
    expect(find.textContaining('AI Assistant'), findsWidgets);

    await tester.tap(find.text('Not Now'));
    await tester.pumpAndSettle();
    expect(find.text('Log In Required'), findsNothing);
  });
}
