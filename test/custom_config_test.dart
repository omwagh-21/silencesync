import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/app/app.dart';
import 'package:silencesync/core/theme/app_theme.dart';
import 'package:silencesync/custom_config.dart';
import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/contacts/domain/models/contact_rule.dart';
import 'package:silencesync/features/home/presentation/home_page.dart';
import 'package:silencesync/features/meetings/data/meeting_repository.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository().resetForTesting();
  });

  group('CustomConfig Theme, Typography & Spacing Connections', () {
    test('AppColors, AppTypography, Spacing and ThemeController read from CustomConfig', () async {
      expect(CustomConfig.appName, 'QuiteTime');
      expect(CustomConfig.appTagline, 'Smart Sound Automation.');

      expect(AppColors.primary.toARGB32(), CustomConfig.primaryColor.toARGB32());
      expect(AppColors.darkPrimary.toARGB32(), CustomConfig.darkPrimaryColor.toARGB32());
      expect(AppColors.secondary.toARGB32(), CustomConfig.secondaryColor.toARGB32());
      expect(AppColors.soundNormal.toARGB32(), CustomConfig.soundNormalColor.toARGB32());
      expect(AppColors.soundVibrate.toARGB32(), CustomConfig.soundVibrateColor.toARGB32());
      expect(AppColors.soundSilent.toARGB32(), CustomConfig.soundSilentColor.toARGB32());
      expect(AppColors.lightBackground.toARGB32(), CustomConfig.lightBackgroundColor.toARGB32());
      expect(AppColors.darkBackground.toARGB32(), CustomConfig.darkBackgroundColor.toARGB32());

      expect(AppTypography.fontFamily, CustomConfig.fontFamily);
      expect(AppTypography.displayLarge.fontSize, CustomConfig.displayFontSize);
      expect(AppTypography.bodyLarge.fontSize, CustomConfig.bodyFontSize);

      expect(Spacing.radiusSm, 10.0);
      expect(Spacing.radiusLg, 16.0);
      expect(Spacing.radiusXl, 22.0);

      await ThemeController.instance.initialize();
      expect(ThemeController.instance.themeMode, CustomConfig.defaultThemeMode);
    });

    test('Date, time and notification template helpers work accurately', () {
      final schedule = TimeSchedule(
        id: 'cfg_1',
        title: 'Study',
        startHour: 9,
        startMinute: 5,
        endHour: 17,
        endMinute: 30,
        repeatDays: const [1, 2, 3, 4, 5],
        createdAt: DateTime(2026, 12, 9),
      );
      expect(schedule.formatTime(9, 5), CustomConfig.formatTime(9, 5));
      expect(schedule.formattedTimeRange, CustomConfig.formatTimeRange(9, 5, 17, 30));

      final contactRule = ContactRule(
        id: 'cr_1',
        contactName: 'Alex',
        phoneNumber: '1234567890',
        isAllDay: false,
        startHour: 10,
        startMinute: 0,
        endHour: 14,
        endMinute: 15,
      );
      expect(contactRule.formattedTimeRange, CustomConfig.formatTimeRange(10, 0, 14, 15));

      final meeting = MeetingEventItem(
        id: 'm_1',
        title: 'Sync',
        calendarName: 'Work',
        location: 'Room 1',
        startTime: DateTime(2026, 12, 9, 13, 0),
        endTime: DateTime(2026, 12, 9, 14, 30),
      );
      expect(meeting.formattedTime, CustomConfig.formatTimeRange(13, 0, 14, 30));

      final msg = CustomConfig.formatMessage(
        CustomConfig.notifRoutineStartedTitle,
        {'title': 'Focus'},
      );
      expect(msg, 'Routine Started: Focus');
    });
  });

  group('CustomConfig UI Integration Tests', () {
    testWidgets('SilenceSyncApp and SplashScreen use CustomConfig branding & locale', (tester) async {
      await tester.pumpWidget(const SilenceSyncApp());
      await tester.pump(const Duration(milliseconds: 500));

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.title, CustomConfig.appName);
      expect(materialApp.locale, CustomConfig.defaultLocale);

      expect(find.text(CustomConfig.appName), findsOneWidget);
      expect(find.text(CustomConfig.appTagline), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('HomePage displays 4-tab navigation, Flip-to-Silence, and core dashboard sections', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const MaterialApp(home: HomePage()));
      await tester.pumpAndSettle();

      // Exact 4 bottom tabs
      expect(find.text(CustomConfig.navHomeLabel), findsOneWidget);
      expect(find.text(CustomConfig.navRoutinesLabel), findsOneWidget);
      expect(find.text(CustomConfig.navPlacesLabel), findsOneWidget);
      expect(find.text(CustomConfig.navProtectionLabel), findsOneWidget);

      // Home sections
      expect(find.text(CustomConfig.formatDate(DateTime.now())), findsOneWidget);
      expect(find.text(CustomConfig.flipToSilenceTitle), findsOneWidget);
      expect(find.byKey(const Key('home_flip_to_silence_switch')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(CustomConfig.dashboardTodaysRoutinesTitle),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(CustomConfig.dashboardTodaysRoutinesTitle), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(CustomConfig.dashboardRecentActivityTitle),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(CustomConfig.dashboardRecentActivityTitle), findsOneWidget);
    });
  });
}
