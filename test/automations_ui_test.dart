import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/calls/presentation/emergency_calls_page.dart';
import 'package:silencesync/features/calls/presentation/widgets/safeguards_settings_section.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/features/location/presentation/geofences_page.dart';
import 'package:silencesync/features/meetings/presentation/meetings_page.dart';
import 'package:silencesync/features/rules/presentation/rule_engine_page.dart';
import 'package:silencesync/features/sound/presentation/widgets/sound_mode_toggle_group.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';
import 'package:silencesync/features/time_rules/presentation/ai_timetable_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Master Plan UI Component Tests', () {
    testWidgets('renders Phase 2 SoundModeToggleGroup with 3 large buttons', (tester) async {
      SilenceMode? selectedMode;
      bool normalTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SoundModeToggleGroup(
              currentMode: 'NORMAL',
              isDndGranted: true,
              onSelectSilenceMode: (mode) => selectedMode = mode,
              onSelectNormalMode: () => normalTapped = true,
              onRequestDnd: () {},
            ),
          ),
        ),
      );

      expect(find.text('Manual Sound Control'), findsOneWidget);
      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Vibrate'), findsOneWidget);
      expect(find.text('Silent'), findsOneWidget);

      await tester.tap(find.text('Vibrate'));
      expect(selectedMode, equals(SilenceMode.vibrate));

      await tester.tap(find.text('Normal'));
      expect(normalTapped, isTrue);
    });

    testWidgets('renders Phase 3 MeetingsPage with calendar controls and events', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MeetingsPage(),
          ),
        ),
      );

      expect(find.text('Calendar Meeting Silencer'), findsOneWidget);
      expect(find.text('Add Meeting'), findsOneWidget);
      expect(find.text('Pre-Meeting Buffer'), findsOneWidget);
    });

    testWidgets('renders Phase 4 GeofencesPage with radar banner and saved locations', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GeofencesPage(),
          ),
        ),
      );

      expect(find.text('Monitored Locations'), findsOneWidget);
      expect(find.text('No geofences created yet'), findsOneWidget);
      expect(find.text('Add Location'), findsOneWidget);
    });

    testWidgets('renders Phase 5 EmergencyCallsPage with repeat callers and VIP contacts', (tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmergencyCallsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Priority Level 1: Emergency & Priority Bypass'), findsOneWidget);
      expect(find.text('Whitelisted Contacts (0)'), findsOneWidget);
      expect(find.text('No Emergency Contacts Yet'), findsOneWidget);
      expect(find.text('Contacts'), findsOneWidget);
      expect(find.text('Call History'), findsOneWidget);
      expect(find.text('Test Lab'), findsOneWidget);
    });

    testWidgets('renders Phase 6 RuleEnginePage and allows pushing rules to stack', (tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RuleEnginePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Active Rule State Stack'), findsOneWidget);
      expect(find.text('Master Rule Priority Hierarchy'), findsOneWidget);
      expect(find.text('+ Push Emergency Call (Level 1)'), findsOneWidget);

      await tester.tap(find.text('+ Push Emergency Call (Level 1)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Mom (Repeat Caller 2nd ring)'), findsWidgets);
    });

    testWidgets('renders AI Timetable & Schedule Generator page with upload options and demo presets', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AiTimetablePage(),
          ),
        ),
      );

      expect(find.text('AI TIMETABLE PARSER'), findsOneWidget);
      expect(find.text('Import Your Class Schedule'), findsOneWidget);
      expect(find.text('Scan Timetable Image'), findsOneWidget);
      expect(find.text('Paste Text'), findsOneWidget);
      expect(find.text('Sample Timetable Presets'), findsOneWidget);
      expect(find.text('University CS'), findsOneWidget);
    });

    testWidgets('renders SafeguardsSettingsSection in Settings with single time window and selective recovery notice', (tester) async {
      final repo = EmergencyCallsRepository();
      repo.initialize();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SafeguardsSettingsSection(repository: repo),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PRIORITY CALL SAFEGUARDS & SENSORS'), findsOneWidget);
      expect(find.text('Emergency Repeat Calls'), findsOneWidget);
      expect(find.text('Repeat Call Time Window'), findsOneWidget);
      expect(find.text('Within 5 min'), findsOneWidget);
      expect(find.text('Flip to Silence (Face-Down)'), findsOneWidget);
      expect(find.textContaining('Smart Recovery: Audio will recover when kept straight ONLY if it was silenced due to flip'), findsOneWidget);
    });
  });
}

