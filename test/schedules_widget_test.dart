import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/core/widgets/app_section_tabs.dart';
import 'package:silencesync/core/widgets/common_controls.dart';
import 'package:silencesync/core/widgets/profile_avatar.dart';
import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/features/home/presentation/home_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository().resetForTesting();
  });

  tearDown(() {
    AuthRepository().resetForTesting();
  });

  testWidgets('navigates across all 4 tabs and opens Settings slidebar from Home avatar', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Flip-to-Silence is directly on Home
    expect(find.text('Flip-to-Silence'), findsOneWidget);

    // Navigate to Routines tab
    await tester.tap(find.text('Routines').last);
    await tester.pumpAndSettle();
    expect(find.text('New Schedule'), findsOneWidget);
    expect(find.text('Schedules'), findsOneWidget);
    expect(find.text('Meetings'), findsOneWidget);
    expect(find.text('Contacts'), findsNothing);
    expect(find.byType(AppSectionTabs<int>), findsOneWidget);
    expect(find.byType(SegmentedButton<int>), findsNothing);

    // Navigate to Places tab (dedicated destination)
    await tester.tap(find.text('Places').last);
    await tester.pumpAndSettle();
    expect(find.text('Add Place'), findsWidgets);
    expect(find.text('Saved Places (0)'), findsOneWidget);

    // Navigate to Protection tab
    await tester.tap(find.text('Protection').last);
    await tester.pumpAndSettle();
    expect(find.text('Callers'), findsOneWidget);
    expect(find.text('Safety'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Test Lab'), findsNothing);
    expect(find.byType(AppSectionTabs<int>), findsOneWidget);
    expect(find.byType(SegmentedButton<int>), findsNothing);

    // Back to Home and open Settings slidebar via avatar
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_profile_settings_button')));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('ACCOUNT'), findsOneWidget);
    final drawerScrollable = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(
      find.text('PERMISSIONS'),
      200,
      scrollable: drawerScrollable,
    );
    expect(find.text('PERMISSIONS'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('APPEARANCE'),
      200,
      scrollable: drawerScrollable,
    );
    expect(find.text('APPEARANCE'), findsOneWidget);
  });

  testWidgets('Home and Protection Flip-to-Silence switches share the same preference state', (tester) async {
    final callsRepo = EmergencyCallsRepository();
    await callsRepo.initialize();
    await callsRepo.setFlipToSilenceEnabled(true);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    final homeSwitch = find.byKey(const Key('home_flip_to_silence_switch'));
    expect(homeSwitch, findsOneWidget);
    expect(tester.widget<Switch>(homeSwitch).value, isTrue);

    // Toggle OFF on Home
    await tester.tap(homeSwitch);
    await tester.pumpAndSettle();
    expect(callsRepo.flipToSilenceEnabled, isFalse);

    // Switch to Protection -> Safety and verify the exact same state is OFF
    await tester.tap(find.text('Protection').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Safety'));
    await tester.pumpAndSettle();

    final protectionSwitch = find.byKey(const Key('protection_flip_to_silence_switch'));
    await tester.ensureVisible(protectionSwitch);
    await tester.pumpAndSettle();
    expect(protectionSwitch, findsOneWidget);
    expect(tester.widget<CommonSwitch>(protectionSwitch).value, isFalse);

    // Toggle back ON in Protection
    await tester.tap(protectionSwitch);
    await tester.pumpAndSettle();
    expect(callsRepo.flipToSilenceEnabled, isTrue);

    // Verify Home reflects ON
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(homeSwitch).value, isTrue);
  });

  testWidgets('guest user can access Routines (Schedules/Meetings) but Places & Protection prompt login', (tester) async {
    final authRepo = AuthRepository();
    await authRepo.signInAsGuest();
    expect(authRepo.isGuest, isTrue);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Guest can access Routines -> Schedules & Meetings
    await tester.tap(find.text('Routines').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meetings'));
    await tester.pumpAndSettle();
    expect(find.text('Calendar Meeting Silencer'), findsOneWidget);

    // Guest blocked from Places
    await tester.tap(find.text('Places').last);
    await tester.pumpAndSettle();
    expect(find.text('Sign In Required'), findsWidgets);
    await tester.tap(find.text('Not Now'));
    await tester.pumpAndSettle();

    // Guest blocked from Protection
    await tester.tap(find.text('Protection').last);
    await tester.pumpAndSettle();
    expect(find.text('Sign In Required'), findsWidgets);
    await tester.tap(find.text('Not Now'));
    await tester.pumpAndSettle();
  });

  testWidgets('profile picture defaults to Night Sky, shows 4 options, and persists selection', (tester) async {
    final authRepo = AuthRepository();

    expect(authRepo.selectedAvatarAsset, equals(ProfileAvatars.defaultAvatarAsset));

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pumpAndSettle();

    // Default avatar image is shown right away on Home
    final homeAvatarBtn = find.byKey(const Key('home_profile_settings_button'));
    expect(
      find.descendant(of: homeAvatarBtn, matching: find.byType(Image)),
      findsOneWidget,
    );

    // Open Settings slidebar via Home header avatar
    await tester.tap(homeAvatarBtn);
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);

    // Open Profile Picture picker
    await tester.tap(find.byKey(const Key('settings_choose_avatar_button')));
    await tester.pumpAndSettle();

    expect(find.text('Pick one of 4 avatars for your profile.'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);
    expect(find.text('Calm'), findsOneWidget);
    expect(find.text('Quiet Owl'), findsOneWidget);
    expect(find.text('Night Sky'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);

    // Pick avatar 3 (Quiet Owl)
    await tester.tap(find.byKey(const Key('avatar_option_3')));
    await tester.pumpAndSettle();

    expect(authRepo.selectedAvatarAsset, equals('assets/images/avatar_3.jpg'));

    // Reopen picker and confirm Use initials instead clears to null
    await tester.tap(find.byKey(const Key('settings_profile_avatar_button')));
    await tester.pumpAndSettle();
    expect(find.text('Use initials instead'), findsOneWidget);
    await tester.tap(find.text('Use initials instead'));
    await tester.pumpAndSettle();
    expect(authRepo.selectedAvatarAsset, isNull);

    // Reopen picker and restore default avatar
    await tester.tap(find.byKey(const Key('settings_profile_avatar_button')));
    await tester.pumpAndSettle();
    expect(find.text('Use default avatar'), findsOneWidget);
    await tester.tap(find.text('Use default avatar'));
    await tester.pumpAndSettle();
    expect(authRepo.selectedAvatarAsset, equals(ProfileAvatars.defaultAvatarAsset));

    // Close slidebar and verify avatar stays displayed on Home
    await tester.tap(find.byKey(const Key('settings_sidebar_close_button')));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);

    expect(
      find.descendant(of: homeAvatarBtn, matching: find.byType(Image)),
      findsOneWidget,
    );
  });
}
