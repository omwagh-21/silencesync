import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/meetings/presentation/meetings_page.dart';
import 'package:silencesync/features/places/presentation/places_page.dart';
import 'package:silencesync/features/protection/presentation/protection_page.dart';
import 'package:silencesync/features/rules/presentation/rule_engine_page.dart';
import 'package:silencesync/features/sound/presentation/widgets/sound_mode_toggle_group.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Redesigned QuiteTime UI Component Tests', () {
    testWidgets('renders SoundModeToggleGroup with 3 large buttons', (tester) async {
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

      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Vibrate'), findsOneWidget);
      expect(find.text('Silent'), findsOneWidget);

      await tester.tap(find.text('Vibrate'));
      expect(selectedMode, equals(SilenceMode.vibrate));

      await tester.tap(find.text('Normal'));
      expect(normalTapped, isTrue);
    });

    testWidgets('renders redesigned MeetingsPage with buffer, busy-only filter, and add meeting', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MeetingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Calendar Meeting Silencer'), findsOneWidget);
      expect(find.text('Pre-Meeting Buffer'), findsOneWidget);
      expect(find.text('Busy events only'), findsOneWidget);
      expect(find.text('Add Meeting'), findsOneWidget);
    });

    testWidgets('renders dedicated PlacesPage with status, map layers, and Add Place FAB', (tester) async {
      final locationRepo = LocationRepository();
      await locationRepo.initialize();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlacesPage(locationRepo: locationRepo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Places'), findsOneWidget);
      expect(find.text('Saved Places (0)'), findsOneWidget);
      expect(find.text('Add Place'), findsWidgets);
    });

    testWidgets('renders ProtectionPage without Test Lab and with VIP, Safety, and History sections', (tester) async {
      final callsRepo = EmergencyCallsRepository();
      await callsRepo.initialize();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProtectionPage(repository: callsRepo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Protection'), findsOneWidget);
      expect(find.text('Callers'), findsOneWidget);
      expect(find.text('Safety'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Test Lab'), findsNothing);
      expect(find.text('VIP Contacts (0)'), findsOneWidget);

      await tester.tap(find.text('Safety'));
      await tester.pumpAndSettle();
      expect(find.text('Repeat Caller Protection'), findsOneWidget);
      expect(find.text('Flip-to-Silence Settings'), findsOneWidget);
    });

    testWidgets('renders cleaned RuleEnginePage with Priority Hierarchy and no simulator controls', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RuleEnginePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Priority Hierarchy'), findsOneWidget);
      expect(find.textContaining('Competing Active Rules'), findsOneWidget);
      expect(find.text('+ Push Emergency Call (Level 1)'), findsNothing);
    });
  });
}
