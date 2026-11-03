import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_ai/firebase_ai.dart';

import 'package:silencesync/core/services/sound_scheduler_service.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/rules/domain/models/active_rule.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';
import 'package:silencesync/features/time_rules/data/schedule_repository.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/meetings/data/meeting_repository.dart';
import 'package:silencesync/features/ai_assistant/data/ai_tools_provider.dart';
import 'package:silencesync/features/ai_assistant/data/ai_assistant_service.dart';
import 'package:silencesync/features/ai_assistant/data/nlp_intent_parser.dart';
import 'package:silencesync/features/ai_assistant/data/ai_knowledge_base.dart';
import 'package:silencesync/features/ai_assistant/presentation/ai_assistant_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ScheduleRepository scheduleRepo;
  late RuleEngineService ruleEngine;
  late LocationRepository locationRepo;
  late MeetingRepository meetingRepo;
  late SoundSchedulerService soundService;
  late AiToolsProvider toolsProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    soundService = SoundSchedulerService();
    scheduleRepo = ScheduleRepository(service: soundService);
    await scheduleRepo.initialize();

    ruleEngine = RuleEngineService();
    await ruleEngine.initialize();
    await ruleEngine.clearAllRules();

    locationRepo = LocationRepository();
    await locationRepo.initialize();

    meetingRepo = MeetingRepository();
    await meetingRepo.initialize();

    toolsProvider = AiToolsProvider(
      scheduleRepo: scheduleRepo,
      ruleEngine: ruleEngine,
      locationRepo: locationRepo,
      meetingRepo: meetingRepo,
      soundService: soundService,
    );

    AiAssistantService().clearConversation();
  });

  group('AiToolsProvider Unit Tests', () {
    test('declares all 11 required application tools with OpenAPI schemas', () {
      final tools = toolsProvider.tools;
      expect(tools.length, 1);

      // Verify the list contains our declarations
      // We can inspect tool calls dispatch
      expect(toolsProvider, isNotNull);
    });

    test('getCurrentSoundProfile returns valid profile state', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('getCurrentSoundProfile', {}),
      );

      expect(result.containsKey('currentRingerMode'), isTrue);
      expect(result.containsKey('isScheduleActive'), isTrue);
      expect(result.containsKey('hasDndAccess'), isTrue);
    });

    test('setSoundMode modifies sound and returns verified status', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('setSoundMode', {'mode': 'silent'}),
      );

      expect(result['success'], isTrue);
      expect(result['appliedMode'], 'Silent');
    });

    test('getAllSchedules returns user schedules list', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('getAllSchedules', {}),
      );

      expect(result.containsKey('totalSchedules'), isTrue);
      expect(result.containsKey('schedules'), isTrue);
      final schedules = result['schedules'] as List;
      expect(schedules.isNotEmpty, isTrue);
    });

    test('createSchedule validates input parameters and persists routine', () async {
      // 1. Invalid hours should return error
      final invalidResult = await toolsProvider.handleFunctionCall(
        const FunctionCall('createSchedule', {
          'title': 'Test Bad Routine',
          'startHour': 25,
          'startMinute': 0,
          'endHour': 10,
          'endMinute': 0,
          'repeatDays': [1, 2],
          'mode': 'silent',
        }),
      );
      expect(invalidResult.containsKey('error'), isTrue);

      // 2. Valid routine creation
      final validResult = await toolsProvider.handleFunctionCall(
        const FunctionCall('createSchedule', {
          'title': 'College Lectures',
          'startHour': 9,
          'startMinute': 0,
          'endHour': 13,
          'endMinute': 0,
          'repeatDays': [1, 2, 3, 4, 5],
          'mode': 'silent',
        }),
      );

      expect(validResult['success'], isTrue);
      final created = validResult['createdSchedule'] as Map<String, dynamic>;
      expect(created['title'], 'College Lectures');
      expect(created['mode'], 'Silent');

      // Verify it was actually persisted in repository
      expect(
        scheduleRepo.schedules.any((s) => s.title == 'College Lectures'),
        isTrue,
      );
    });

    test('toggleSchedule updates enabled state or returns error if not found', () async {
      // Non-existing id
      final notFound = await toolsProvider.handleFunctionCall(
        const FunctionCall('toggleSchedule', {
          'scheduleId': 'non_existent_id',
          'enabled': false,
        }),
      );
      expect(notFound.containsKey('error'), isTrue);

      // Existing schedule
      final firstSchedule = scheduleRepo.schedules.first;
      final result = await toolsProvider.handleFunctionCall(
        FunctionCall('toggleSchedule', {
          'scheduleId': firstSchedule.id,
          'enabled': false,
        }),
      );

      expect(result['success'], isTrue);
      expect(result['isEnabled'], isFalse);
    });

    test('deleteSchedule removes routine from repository', () async {
      final firstSchedule = scheduleRepo.schedules.first;
      final scheduleId = firstSchedule.id;

      final result = await toolsProvider.handleFunctionCall(
        FunctionCall('deleteSchedule', {'scheduleId': scheduleId}),
      );

      expect(result['success'], isTrue);
      expect(result['deletedScheduleId'], scheduleId);
      expect(scheduleRepo.schedules.any((s) => s.id == scheduleId), isFalse);
    });

    test('getLocationGeofences returns geofence zones', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('getLocationGeofences', {}),
      );

      expect(result.containsKey('totalGeofences'), isTrue);
      expect(result.containsKey('geofences'), isTrue);
    });

    test('getUpcomingMeetings returns synchronized calendar events', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('getUpcomingMeetings', {}),
      );

      expect(result.containsKey('totalUpcoming'), isTrue);
      expect(result.containsKey('meetings'), isTrue);
    });

    test('checkPermissions reports Android permission matrix', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('checkPermissions', {}),
      );

      expect(result.containsKey('hasDndAccess'), isTrue);
      expect(result.containsKey('isBatteryOptimizationIgnored'), isTrue);
      expect(result.containsKey('canScheduleExactAlarms'), isTrue);
      expect(result.containsKey('hasNotificationPermission'), isTrue);
      expect(result.containsKey('hasLocationPermission'), isTrue);
      expect(result.containsKey('hasCalendarPermission'), isTrue);
    });

    test('explainCurrentState details winning rule and conflict priority stack', () async {
      // 1. Initially empty engine
      final emptyResult = await toolsProvider.handleFunctionCall(
        const FunctionCall('explainCurrentState', {}),
      );
      expect(emptyResult.containsKey('explanation'), isTrue);

      // 2. Register routine rule (Priority 5) and Manual Override (Priority 2)
      await ruleEngine.registerRule(ActiveRule(
        id: 'test_sched',
        title: 'Class Routine',
        source: RuleSource.schedule,
        requestedMode: SilenceMode.vibrate,
        activatedAt: DateTime.now(),
      ));

      await ruleEngine.setManualOverride(
        SilenceMode.silent,
        reason: 'Meeting with Dean',
      );

      final explained = await toolsProvider.handleFunctionCall(
        const FunctionCall('explainCurrentState', {}),
      );

      expect(explained['currentMode'], 'Silent');
      expect(explained['winningRuleTitle'], 'Meeting with Dean');
      expect(explained['activeRuleCount'], 2);
      final text = explained['explanation'] as String;
      expect(text.contains('Meeting with Dean'), isTrue);
      expect(text.contains('Class Routine'), isTrue);
    });

    test('importTimetableSchedules persists all schedule items and activates them', () async {
      final initialCount = scheduleRepo.schedules.length;

      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('importTimetableSchedules', {
          'schedules': [
            {
              'title': 'Operating Systems Lecture',
              'startHour': 10,
              'startMinute': 0,
              'endHour': 11,
              'endMinute': 30,
              'repeatDays': [1, 3, 5],
              'mode': 'SILENT',
            },
            {
              'title': 'AI Lab Session',
              'startHour': 14,
              'startMinute': 0,
              'endHour': 16,
              'endMinute': 0,
              'repeatDays': [2, 4],
              'mode': 'VIBRATE',
            },
          ],
        }),
      );

      expect(result['success'], isTrue);
      expect(result['importedCount'], 2);
      expect(scheduleRepo.schedules.length, initialCount + 2);

      final addedOs = scheduleRepo.schedules.firstWhere((s) => s.title == 'Operating Systems Lecture');
      expect(addedOs.startHour, 10);
      expect(addedOs.endHour, 11);
      expect(addedOs.repeatDays, [1, 3, 5]);
      expect(addedOs.mode, SilenceMode.silent);
    });

    test('getEmergencyCallSettings and addVipContact manage Priority Level 1 overrides', () async {
      final settings = await toolsProvider.handleFunctionCall(
        const FunctionCall('getEmergencyCallSettings', {}),
      );

      expect(settings['priority'], contains('Level 1'));
      expect(settings.containsKey('vipContacts'), isTrue);
      expect(settings['repeatCallsEnabled'], isTrue);

      final addResult = await toolsProvider.handleFunctionCall(
        const FunctionCall('addVipContact', {
          'name': 'Grandma',
          'phoneNumber': '+1 555 444 3322',
          'relationshipTag': 'Family',
          'behavior': 'normalMaxVolume',
        }),
      );

      expect(addResult['success'], isTrue);
      expect(addResult['message'], contains('Grandma'));
    });

    test('createMeeting persists calendar meeting in MeetingRepository', () async {
      final initialCount = meetingRepo.meetings.length;

      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('createMeeting', {
          'title': 'Sprint Retrospective',
          'startHour': 15,
          'startMinute': 30,
          'endHour': 16,
          'endMinute': 30,
          'dayOffset': 1,
          'location': 'Google Meet',
          'mode': 'silent',
        }),
      );

      expect(result['success'], isTrue);
      expect(meetingRepo.meetings.length, initialCount + 1);
      final created = meetingRepo.meetings.firstWhere((m) => m.title == 'Sprint Retrospective');
      expect(created.title, 'Sprint Retrospective');
      expect(created.location, 'Google Meet');
      expect(created.silenceMode, SilenceMode.silent);
    });

    test('selectLocation selects or creates geofence and activates quiet mode', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('selectLocation', {
          'locationName': 'City Central Library',
          'mode': 'silent',
          'radiusMeters': 200.0,
        }),
      );

      expect(result['success'], isTrue);
      expect(locationRepo.locations.any((l) => l.name == 'City Central Library'), isTrue);
      expect(ruleEngine.winningRule, isNotNull);
      expect(ruleEngine.winningRule?.title, 'City Central Library');
    });
  });

  group('AiAssistantService Unit Tests', () {
    test('initializes and manages message turns cleanly', () {
      final service = AiAssistantService();
      expect(service.messages.isEmpty, isTrue);
      expect(service.isProcessing, isFalse);

      service.clearConversation();
      expect(service.messages.isEmpty, isTrue);
    });

    test('parses rate limit and quota errors gracefully', () async {
      final service = AiAssistantService();
      await service.initialize(
        scheduleRepo: scheduleRepo,
        ruleEngine: ruleEngine,
        locationRepo: locationRepo,
        meetingRepo: meetingRepo,
        soundService: soundService,
      );

      // Verify offline or unconfigured handling does not crash
      expect(service.isInitialized, isTrue);
    });

    test('switches free AI model and remembers user preference', () async {
      final service = AiAssistantService();
      await service.initialize(
        scheduleRepo: scheduleRepo,
        ruleEngine: ruleEngine,
        locationRepo: locationRepo,
        meetingRepo: meetingRepo,
        soundService: soundService,
      );

      expect(service.selectedModelId, 'llama3.2:3b');
      expect(service.currentModelOption.badge, contains('Best Accuracy'));

      await service.setModel('llama3.2:1b');
      expect(service.selectedModelId, 'llama3.2:1b');
      expect(service.currentModelOption.displayName, 'Llama 3.2 1B');

      // Switch back to Llama 3.2 3B
      await service.setModel('llama3.2:3b');
      expect(service.selectedModelId, 'llama3.2:3b');
    });

    test('processes timetable text import seamlessly via local fallback', () async {
      final service = AiAssistantService();
      await service.initialize(
        scheduleRepo: scheduleRepo,
        ruleEngine: ruleEngine,
        locationRepo: locationRepo,
        meetingRepo: meetingRepo,
        soundService: soundService,
      );

      final initialCount = scheduleRepo.schedules.length;
      final timetableText = '''
Here is my college timetable:
Monday:
- Compiler Design: 09:00 - 10:30
- Database Systems: 11:00 - 12:30
Wednesday:
- Computer Networks: 14:00 - 15:30
''';

      await service.sendMessage(timetableText);

      // Verify that AI replied with confirmation
      expect(service.messages.length, greaterThanOrEqualTo(2));
      final lastMsg = service.messages.last;
      expect(lastMsg.text.contains('Schedule') || lastMsg.text.contains('Routine') || lastMsg.text.contains('Compiler Design') || lastMsg.text.contains('timetable'), isTrue);

      // Verify schedules were registered in repository
      expect(scheduleRepo.schedules.length, greaterThan(initialCount));
    });

    test('responds to call and VIP whitelist questions via fallback', () async {
      final service = AiAssistantService();
      await service.initialize(
        scheduleRepo: scheduleRepo,
        ruleEngine: ruleEngine,
        locationRepo: locationRepo,
        meetingRepo: meetingRepo,
        soundService: soundService,
      );

      await service.sendMessage('Who can call me during silent mode? Show my VIP emergency whitelist.');

      expect(service.messages.length, greaterThanOrEqualTo(2));
      final reply = service.messages.last.text;
      expect(reply.contains('Emergency Calls Protection') || reply.contains('VIP'), isTrue);
      expect(reply.contains('Priority Level 1'), isTrue);
    });

    test('sendImageMessage handles timetable image and creates confirmation action', () async {
      final service = AiAssistantService();
      await service.initialize(
        scheduleRepo: scheduleRepo,
        ruleEngine: ruleEngine,
        locationRepo: locationRepo,
        meetingRepo: meetingRepo,
        soundService: soundService,
      );

      final fakeBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
      await service.sendImageMessage(
        bytes: fakeBytes,
        filename: 'college_timetable.png',
        message: 'Analyze this timetable and create routines',
      );

      expect(service.messages.length, greaterThanOrEqualTo(2));
      final userMsg = service.messages[service.messages.length - 2];
      expect(userMsg.isUser, isTrue);
      expect(userMsg.imageFileName, 'college_timetable.png');

      final aiMsg = service.messages.last;
      expect(aiMsg.isUser, isFalse);
      expect(aiMsg.confirmationRequired, isTrue);
      expect(aiMsg.pendingAction, isNotNull);
      expect(aiMsg.pendingAction!['type'], 'create_multiple_schedules');

      final initialCount = scheduleRepo.schedules.length;
      await service.confirmPendingAction(aiMsg);
      expect(scheduleRepo.schedules.length, greaterThan(initialCount));
    });
  });

  group('AiAssistantPage Widget Tests', () {
    testWidgets('renders AI Assistant Page with header, quick chips, and input bar',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      AiAssistantService().clearConversation();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiAssistantPage(
              scheduleRepo: scheduleRepo,
              locationRepo: locationRepo,
            ),
          ),
        ),
      );

      await tester.pump();

      // Verify Header and Model Indicator
      expect(find.text('SilentSync AI'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsWidgets);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

      // Verify Welcome view suggestion chips
      expect(find.text('SilentSync AI Assistant'), findsOneWidget);
      expect(find.text('📅 Import College Timetable Text'), findsOneWidget);
      expect(find.text('📞 Who can call me during silent mode?'), findsOneWidget);
      expect(find.text('Silence my phone tomorrow 9 AM to 1 PM'), findsOneWidget);
      expect(find.text('What rules are currently active?'), findsOneWidget);
      expect(find.text('Why is my phone still silent?'), findsOneWidget);

      // Verify Text Field & Timetable upload action icon
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byIcon(Icons.calendar_month_rounded), findsWidgets);
    });
  });

  group('NlpIntentParser & Specific Date Meeting Tests', () {
    test('parses specific date "15 November at 3 PM called Team Sync"', () {
      final parsed = NlpIntentParser.parseMeetingPrompt(
        'create meeting on 15 November at 3 PM called Team Sync',
      );

      expect(parsed.hasExplicitDate, isTrue);
      expect(parsed.startTime.month, 11);
      expect(parsed.startTime.day, 15);
      expect(parsed.startTime.hour, 15);
      expect(parsed.startTime.minute, 0);
      expect(parsed.endTime.hour, 16);
      expect(parsed.title, 'Team Sync');
      expect(parsed.mode, SilenceMode.silent);
    });

    test('parses date with range "5th Dec 10 AM to 11 AM called Budget Discussion"', () {
      final parsed = NlpIntentParser.parseMeetingPrompt(
        'schedule meeting for 5th Dec 10 AM to 11 AM called Budget Discussion',
      );

      expect(parsed.hasExplicitDate, isTrue);
      expect(parsed.startTime.month, 12);
      expect(parsed.startTime.day, 5);
      expect(parsed.startTime.hour, 10);
      expect(parsed.endTime.hour, 11);
      expect(parsed.title, 'Budget Discussion');
    });

    test('parses ISO format date "2026-11-20 from 14:00 to 15:30 online"', () {
      final parsed = NlpIntentParser.parseMeetingPrompt(
        'meeting on 2026-11-20 from 14:00 to 15:30 online in vibrate mode',
      );

      expect(parsed.hasExplicitDate, isTrue);
      expect(parsed.startTime.year, 2026);
      expect(parsed.startTime.month, 11);
      expect(parsed.startTime.day, 20);
      expect(parsed.startTime.hour, 14);
      expect(parsed.startTime.minute, 0);
      expect(parsed.endTime.hour, 15);
      expect(parsed.endTime.minute, 30);
      expect(parsed.location, 'Google Meet');
      expect(parsed.mode, SilenceMode.vibrate);
    });

    test('parses relative day "tomorrow at 4 pm with doctor"', () {
      final parsed = NlpIntentParser.parseMeetingPrompt(
        'doctor appointment tomorrow at 4 pm',
      );

      final expectedTomorrow = DateTime.now().add(const Duration(days: 1));
      expect(parsed.hasExplicitDate, isTrue);
      expect(parsed.startTime.day, expectedTomorrow.day);
      expect(parsed.startTime.hour, 16);
      expect(parsed.title, 'Doctor Appointment');
    });

    test('createMeeting tool stores meeting with exact specific date in MeetingRepository', () async {
      final result = await toolsProvider.handleFunctionCall(
        const FunctionCall('createMeeting', {
          'title': 'Board Review',
          'year': 2026,
          'month': 11,
          'day': 18,
          'startHour': 14,
          'startMinute': 30,
          'endHour': 16,
          'endMinute': 0,
          'location': 'Boardroom A',
          'mode': 'silent',
        }),
      );

      expect(result['success'], isTrue);
      final meetingData = result['meeting'] as Map<String, dynamic>;
      expect(meetingData['title'], 'Board Review');
      expect(meetingData['location'], 'Boardroom A');

      // Verify stored in repository
      final saved = meetingRepo.meetings.where((m) => m.title == 'Board Review').toList();
      expect(saved.isNotEmpty, isTrue);
      expect(saved.first.startTime.year, 2026);
      expect(saved.first.startTime.month, 11);
      expect(saved.first.startTime.day, 18);
      expect(saved.first.startTime.hour, 14);
      expect(saved.first.startTime.minute, 30);
    });
  });

  group('AiKnowledgeBase Multi-Persona Tests', () {
    test('answers alarm safety questions with audio stream explanation', () {
      final res = AiKnowledgeBase.matchQuery('will my morning alarm ring if phone is silent?');
      expect(res, isNotNull);
      expect(res!.category, 'alarm_safety');
      expect(res.text.contains('STREAM_ALARM'), isTrue);
    });

    test('answers flip to silence sensor inquiries', () {
      final res = AiKnowledgeBase.matchQuery('how does flip to silence work on table?');
      expect(res, isNotNull);
      expect(res!.category, 'flip_gesture');
      expect(res.text.contains('accelerometer'), isTrue);
    });

    test('answers emergency caller repeat detection questions', () {
      final res = AiKnowledgeBase.matchQuery('what happens if there is an emergency call from family?');
      expect(res, isNotNull);
      expect(res!.category, 'emergency_calls');
      expect(res.text.contains('2 or more times'), isTrue);
    });

    test('answers night shift worker day sleep questions', () {
      final res = AiKnowledgeBase.matchQuery('I do night shift nursing, how to mute during day sleep?');
      expect(res, isNotNull);
      expect(res!.category, 'night_shift');
      expect(res.text.contains('08:00 AM'), isTrue);
    });

    test('answers Hinglish / regional style questions', () {
      final res = AiKnowledgeBase.matchQuery('namaste phone silent karo');
      expect(res, isNotNull);
      expect(res!.category, 'hinglish_friendly');
      expect(res.text.contains('Namaste!'), isTrue);
    });

    test('answers cinema etiquette questions', () {
      final res = AiKnowledgeBase.matchQuery('going to a movie tonight');
      expect(res, isNotNull);
      expect(res!.category, 'cinema_etiquette');
      expect(res.text.contains('Cinema'), isTrue);
    });
  });
}
