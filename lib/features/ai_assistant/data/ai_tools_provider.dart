import 'package:flutter/material.dart';
import 'package:firebase_ai/firebase_ai.dart';

import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';
import 'package:silencesync/features/time_rules/data/schedule_repository.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/rules/domain/models/active_rule.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/meetings/data/meeting_repository.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/core/services/sound_scheduler_service.dart';

/// Defines all the function-calling tools that the Gemini model can invoke,
/// and dispatches those calls to the real application services.
class AiToolsProvider {
  final ScheduleRepository _scheduleRepo;
  final RuleEngineService _ruleEngine;
  final LocationRepository _locationRepo;
  final MeetingRepository _meetingRepo;
  final SoundSchedulerService _soundService;
  final EmergencyCallsRepository _callsRepo;

  AiToolsProvider({
    required ScheduleRepository scheduleRepo,
    required RuleEngineService ruleEngine,
    required LocationRepository locationRepo,
    required MeetingRepository meetingRepo,
    required SoundSchedulerService soundService,
    EmergencyCallsRepository? callsRepo,
  })  : _scheduleRepo = scheduleRepo,
        _ruleEngine = ruleEngine,
        _locationRepo = locationRepo,
        _meetingRepo = meetingRepo,
        _soundService = soundService,
        _callsRepo = callsRepo ?? EmergencyCallsRepository();

  /// Returns the list of Tool declarations the Gemini model is given.
  List<Tool> get tools => [
        Tool.functionDeclarations([
          // 1. Get current sound profile
          FunctionDeclaration(
            'getCurrentSoundProfile',
            'Returns the current device ringer mode (NORMAL, VIBRATE, SILENT, or DND) and whether any automation rule is currently active.',
            parameters: {},
          ),

          // 2. Set sound mode
          FunctionDeclaration(
            'setSoundMode',
            'Changes the device sound profile to the specified mode. Valid modes: normal, vibrate, silent, dnd. Returns success status.',
            parameters: {
              'mode': Schema.enumString(
                enumValues: ['normal', 'vibrate', 'silent', 'dnd'],
                description: 'The desired sound mode to set.',
              ),
            },
          ),

          // 3. Get active automation rules
          FunctionDeclaration(
            'getActiveRules',
            'Returns all currently active automation rules from the Smart Rule Engine, including their priority level, source (schedule/geofence/meeting/manual/emergency), requested mode, and expiration time.',
            parameters: {},
          ),

          // 4. Get all time schedules
          FunctionDeclaration(
            'getAllSchedules',
            'Returns all saved time-based schedules (routines), including their title, start/end times, repeat days, enabled/disabled status, and silence mode.',
            parameters: {},
          ),

          // 5. Create a new time schedule
          FunctionDeclaration(
            'createSchedule',
            'Creates a new time-based silence schedule. Requires title, start time, end time, repeat days, and silence mode. Returns the created schedule details.',
            parameters: {
              'title': Schema.string(
                description: 'Human-readable name for the schedule, e.g. "College Hours" or "Sleep Time".',
              ),
              'startHour': Schema.integer(
                description: 'Start hour in 24-hour format (0-23).',
              ),
              'startMinute': Schema.integer(
                description: 'Start minute (0-59).',
              ),
              'endHour': Schema.integer(
                description: 'End hour in 24-hour format (0-23).',
              ),
              'endMinute': Schema.integer(
                description: 'End minute (0-59).',
              ),
              'repeatDays': Schema.array(
                items: Schema.integer(description: 'Day of week: 1=Monday, 2=Tuesday, ..., 7=Sunday.'),
                description: 'List of days to repeat. Empty for one-time schedule. [1,2,3,4,5] for weekdays.',
              ),
              'mode': Schema.enumString(
                enumValues: ['normal', 'vibrate', 'silent', 'dnd'],
                description: 'Sound mode to apply during this schedule.',
              ),
            },
          ),

          // 6. Toggle (enable/disable) a schedule
          FunctionDeclaration(
            'toggleSchedule',
            'Enables or disables an existing schedule by its ID. Returns updated status.',
            parameters: {
              'scheduleId': Schema.string(
                description: 'The unique ID of the schedule to toggle.',
              ),
              'enabled': Schema.boolean(
                description: 'True to enable, false to disable the schedule.',
              ),
            },
          ),

          // 7. Delete a schedule
          FunctionDeclaration(
            'deleteSchedule',
            'Permanently deletes a schedule by its ID. This cannot be undone.',
            parameters: {
              'scheduleId': Schema.string(
                description: 'The unique ID of the schedule to delete.',
              ),
            },
          ),

          // 8. Get saved location geofences
          FunctionDeclaration(
            'getLocationGeofences',
            'Returns all saved location-based geofence rules, including name, address, coordinates, radius, silence mode, and whether the user is currently inside each zone.',
            parameters: {},
          ),

          // 9. Get upcoming meetings
          FunctionDeclaration(
            'getUpcomingMeetings',
            'Returns the list of upcoming calendar meetings/quiet zones that have been synced from the device calendar.',
            parameters: {},
          ),

          // 10. Check Android permissions status
          FunctionDeclaration(
            'checkPermissions',
            'Checks the status of all required Android permissions: DND access, exact alarms, battery optimization, notifications, location, background service, calendar, and phone/call permissions.',
            parameters: {},
          ),

          // 11. Explain why the phone is in its current state
          FunctionDeclaration(
            'explainCurrentState',
            'Returns a detailed explanation of why the phone is currently in its sound state, including the winning rule, all active rules in the priority stack, and any conflicts.',
            parameters: {},
          ),

          // 12. Batch import timetable schedules
          FunctionDeclaration(
            'importTimetableSchedules',
            'Batch creates multiple silence schedules from a parsed timetable, class syllabus, or lecture schedule in one operation.',
            parameters: {
              'schedules': Schema.array(
                description: 'List of timetable classes or lectures to create.',
                items: Schema.object(
                  properties: {
                    'title': Schema.string(description: 'Title or subject of the class (e.g. Mathematics Lecture).'),
                    'startHour': Schema.integer(description: 'Start hour in 24h format (0-23).'),
                    'startMinute': Schema.integer(description: 'Start minute (0-59).'),
                    'endHour': Schema.integer(description: 'End hour in 24h format (0-23).'),
                    'endMinute': Schema.integer(description: 'End minute (0-59).'),
                    'repeatDays': Schema.array(
                      description: 'Days of week (1=Mon ... 7=Sun).',
                      items: Schema.integer(),
                    ),
                    'mode': Schema.enumString(
                      enumValues: ['SILENT', 'VIBRATE', 'DND', 'NORMAL'],
                      description: 'Desired sound mode (defaults to SILENT).',
                    ),
                  },
                ),
              ),
            },
          ),

          // 13. Get Emergency Call and VIP Whitelist Settings
          FunctionDeclaration(
            'getEmergencyCallSettings',
            'Returns the current Priority Level 1 emergency call configuration, including repeat caller safeguard settings, interval window, threshold count, and all whitelisted VIP contacts.',
            parameters: {},
          ),

          // 14. Add VIP Emergency Contact Whitelist
          FunctionDeclaration(
            'addVipContact',
            'Adds a trusted emergency VIP contact who can bypass all quiet routines and silence modes.',
            parameters: {
              'name': Schema.string(
                description: 'Full name or alias of the VIP contact (e.g., Mom, Dr. Smith).',
              ),
              'phoneNumber': Schema.string(
                description: 'Phone number of the VIP contact.',
              ),
              'relationshipTag': Schema.string(
                description: 'Relationship category tag, e.g. Family, Spouse, Doctor, Work, School.',
              ),
              'behavior': Schema.enumString(
                enumValues: ['normalMaxVolume', 'normalStandard', 'vibrateOnly'],
                description: 'Sound behavior when this VIP calls: normalMaxVolume, normalStandard, or vibrateOnly.',
              ),
            },
          ),

          // 15. Toggle or Configure Repeat Call Detection
          FunctionDeclaration(
            'toggleRepeatCallDetection',
            'Enables or disables repeat call emergency override detection, and optionally configures the minute window and required call threshold count.',
            parameters: {
              'enabled': Schema.boolean(
                description: 'Whether repeat caller safeguard is enabled.',
              ),
              'windowMinutes': Schema.integer(
                description: 'Time window in minutes (e.g. 5) within which repeated calls trigger override.',
              ),
              'requiredCount': Schema.integer(
                description: 'Number of repeated calls (e.g. 2 or 3) required to trigger emergency ringer.',
              ),
            },
          ),

          // 16. Simulate Incoming Call for Testing
          FunctionDeclaration(
            'simulateEmergencyCall',
            'Simulates an incoming call from a phone number to test whether it triggers VIP bypass or repeat caller emergency override.',
            parameters: {
              'incomingNumber': Schema.string(
                description: 'Phone number to simulate incoming call from.',
              ),
            },
          ),

          // 17. Create Calendar Meeting
          FunctionDeclaration(
            'createMeeting',
            'Creates and schedules a calendar meeting or study sync in the app. Appears immediately on the Meetings tab and silences device during meeting time.',
            parameters: {
              'title': Schema.string(
                description: 'Title of the meeting (e.g. "Team Sync", "Client Discussion", "Physics Group Study").',
              ),
              'startHour': Schema.integer(
                description: 'Start hour in 24h format (0-23).',
              ),
              'startMinute': Schema.integer(
                description: 'Start minute (0-59).',
              ),
              'endHour': Schema.integer(
                description: 'End hour in 24h format (0-23).',
              ),
              'endMinute': Schema.integer(
                description: 'End minute (0-59).',
              ),
              'dayOffset': Schema.integer(
                description: 'Days from today: 0 for today, 1 for tomorrow, 2 for day after tomorrow, etc. Defaults to 0.',
              ),
              'location': Schema.string(
                description: 'Meeting location or meeting link (e.g. "Google Meet", "Room 402", "Online"). Defaults to "Online".',
              ),
              'mode': Schema.enumString(
                enumValues: ['silent', 'vibrate'],
                description: 'Silence profile to apply during meeting. Defaults to silent.',
              ),
            },
          ),

          // 18. Select or Activate Geofence Location
          FunctionDeclaration(
            'selectLocation',
            'Selects, sets, or activates a quiet location/geofence (e.g. "Library", "Office", "Hospital", "Classroom"). If saved, sets active geofence and applies sound mode; if not found, creates it at current coordinates.',
            parameters: {
              'locationName': Schema.string(
                description: 'Name of the place, e.g. "Library", "Office", "Hospital", "Classroom".',
              ),
              'mode': Schema.enumString(
                enumValues: ['silent', 'vibrate', 'normal'],
                description: 'Sound mode to apply when at this location. Defaults to silent.',
              ),
              'radiusMeters': Schema.number(
                description: 'Radius in meters. Defaults to 150.',
              ),
            },
          ),

          // 19. Create Location Geofence Zone
          FunctionDeclaration(
            'createLocationGeofence',
            'Creates and saves a new location-based geofence silence zone in the app.',
            parameters: {
              'name': Schema.string(
                description: 'Name of the geofence zone.',
              ),
              'address': Schema.string(
                description: 'Human readable address or description.',
              ),
              'latitude': Schema.number(
                description: 'GPS latitude coordinate.',
              ),
              'longitude': Schema.number(
                description: 'GPS longitude coordinate.',
              ),
              'radiusMeters': Schema.number(
                description: 'Geofence radius in meters.',
              ),
              'mode': Schema.enumString(
                enumValues: ['silent', 'vibrate', 'normal'],
                description: 'Sound mode to trigger inside zone.',
              ),
            },
          ),

          // 20. Get Emergency Call History
          FunctionDeclaration(
            'getEmergencyCallHistory',
            'Returns the call history log including missed, incoming, and emergency-override calls with status details.',
            parameters: {},
          ),
        ]),
      ];

  /// Dispatches a function call from Gemini to the real application service.
  /// Returns a Map result that will be sent back to the model.
  Future<Map<String, Object?>> handleFunctionCall(FunctionCall call) async {
    try {
      switch (call.name) {
        case 'getCurrentSoundProfile':
          return await _getCurrentSoundProfile();
        case 'setSoundMode':
          return await _setSoundMode(call.args);
        case 'getActiveRules':
          return _getActiveRules();
        case 'getAllSchedules':
          return _getAllSchedules();
        case 'createSchedule':
          return await _createSchedule(call.args);
        case 'toggleSchedule':
          return await _toggleSchedule(call.args);
        case 'deleteSchedule':
          return await _deleteSchedule(call.args);
        case 'getLocationGeofences':
          return _getLocationGeofences();
        case 'getUpcomingMeetings':
          return _getUpcomingMeetings();
        case 'checkPermissions':
          return await _checkPermissions();
        case 'explainCurrentState':
          return _explainCurrentState();
        case 'importTimetableSchedules':
          return await _importTimetableSchedules(call.args);
        case 'getEmergencyCallSettings':
          return _getEmergencyCallSettings();
        case 'addVipContact':
          return await _addVipContact(call.args);
        case 'toggleRepeatCallDetection':
          return await _toggleRepeatCallDetection(call.args);
        case 'simulateEmergencyCall':
          return await _simulateEmergencyCall(call.args);
        case 'createMeeting':
          return await _createMeeting(call.args);
        case 'selectLocation':
          return await _selectLocation(call.args);
        case 'createLocationGeofence':
          return await _createLocationGeofence(call.args);
        case 'getEmergencyCallHistory':
          return _getEmergencyCallHistory();
        default:
          return {'error': 'Unknown function: ${call.name}'};
      }
    } catch (e) {
      debugPrint('AI tool call error (${call.name}): $e');
      return {'error': 'Failed to execute ${call.name}: $e'};
    }
  }

  // ─── Tool Implementations ──────────────────────────────────────────────

  Future<Map<String, Object?>> _getCurrentSoundProfile() async {
    final ringerMode = await _soundService.getCurrentRingerMode();
    final nativeState = await _soundService.getActiveScheduleState();
    final decision = _ruleEngine.lastDecision;

    return {
      'currentRingerMode': ringerMode,
      'isScheduleActive': nativeState.isActive,
      'activeScheduleTitle': nativeState.activeTitle,
      'hasDndAccess': nativeState.hasDndAccess,
      'ruleEngineMode': decision?.appliedMode.label ?? 'Normal',
      'winningRule': decision?.winningRule?.title,
      'winningRuleSource': decision?.winningRule?.source.displayName,
    };
  }

  Future<Map<String, Object?>> _setSoundMode(Map<String, Object?> args) async {
    final modeStr = args['mode'] as String? ?? 'normal';
    final mode = SilenceMode.fromCode(modeStr);

    if (mode == SilenceMode.normal) {
      await _scheduleRepo.restoreSoundNow();
    } else {
      await _scheduleRepo.testSilenceMode(mode);
    }

    final newMode = await _soundService.getCurrentRingerMode();
    return {
      'success': true,
      'appliedMode': mode.label,
      'verifiedRingerMode': newMode,
    };
  }

  Map<String, Object?> _getActiveRules() {
    final rules = _ruleEngine.activeRules;
    final manual = _ruleEngine.manualOverride;
    final emergency = _ruleEngine.emergencyOverride;

    final List<Map<String, Object?>> ruleList = [];

    if (emergency != null && !emergency.isExpired) {
      ruleList.add(_ruleToMap(emergency));
    }
    if (manual != null && !manual.isExpired) {
      ruleList.add(_ruleToMap(manual));
    }
    for (final rule in rules) {
      if (!rule.isExpired) {
        ruleList.add(_ruleToMap(rule));
      }
    }

    return {
      'activeRuleCount': ruleList.length,
      'rules': ruleList,
      'currentEffectiveMode': _ruleEngine.currentEffectiveMode.label,
    };
  }

  Map<String, Object?> _ruleToMap(ActiveRule rule) => {
        'id': rule.id,
        'title': rule.title,
        'source': rule.source.displayName,
        'priority': rule.priority,
        'requestedMode': rule.requestedMode.label,
        'activatedAt': rule.activatedAt.toIso8601String(),
        'expiresAt': rule.expiresAt?.toIso8601String(),
        'details': rule.details,
      };

  Map<String, Object?> _getAllSchedules() {
    final schedules = _scheduleRepo.schedules;
    final List<Map<String, Object?>> list = schedules.map((s) => {
          'id': s.id,
          'title': s.title,
          'startTime': '${s.startHour.toString().padLeft(2, '0')}:${s.startMinute.toString().padLeft(2, '0')}',
          'endTime': '${s.endHour.toString().padLeft(2, '0')}:${s.endMinute.toString().padLeft(2, '0')}',
          'repeatDays': s.formattedDays,
          'repeatDayNumbers': s.repeatDays,
          'mode': s.mode.label,
          'isEnabled': s.isEnabled,
          'isCurrentlyActive': s.isCurrentlyActive(),
        }).toList();

    return {
      'totalSchedules': schedules.length,
      'enabledSchedules': schedules.where((s) => s.isEnabled).length,
      'currentlyActive': schedules.where((s) => s.isEnabled && s.isCurrentlyActive()).length,
      'schedules': list,
    };
  }

  Future<Map<String, Object?>> _createSchedule(Map<String, Object?> args) async {
    final title = args['title'] as String? ?? 'New Schedule';
    final startHour = (args['startHour'] as num?)?.toInt() ?? 9;
    final startMinute = (args['startMinute'] as num?)?.toInt() ?? 0;
    final endHour = (args['endHour'] as num?)?.toInt() ?? 17;
    final endMinute = (args['endMinute'] as num?)?.toInt() ?? 0;
    final repeatDaysRaw = args['repeatDays'] as List<Object?>? ?? [];
    final repeatDays = repeatDaysRaw.map((d) => (d as num).toInt()).toList();
    final modeStr = args['mode'] as String? ?? 'silent';
    final mode = SilenceMode.fromCode(modeStr);

    // Validate
    if (startHour < 0 || startHour > 23 || endHour < 0 || endHour > 23) {
      return {'error': 'Invalid hour values. Must be 0-23.'};
    }
    if (startMinute < 0 || startMinute > 59 || endMinute < 0 || endMinute > 59) {
      return {'error': 'Invalid minute values. Must be 0-59.'};
    }
    for (final d in repeatDays) {
      if (d < 1 || d > 7) {
        return {'error': 'Invalid day value $d. Must be 1 (Monday) to 7 (Sunday).'};
      }
    }

    final id = 'routine_${DateTime.now().millisecondsSinceEpoch}';
    final schedule = TimeSchedule(
      id: id,
      title: title,
      startHour: startHour,
      startMinute: startMinute,
      endHour: endHour,
      endMinute: endMinute,
      repeatDays: repeatDays,
      mode: mode,
      isEnabled: true,
      createdAt: DateTime.now(),
    );

    await _scheduleRepo.addSchedule(schedule);

    return {
      'success': true,
      'createdSchedule': {
        'id': schedule.id,
        'title': schedule.title,
        'timeRange': schedule.formattedTimeRange,
        'days': schedule.formattedDays,
        'mode': schedule.mode.label,
        'isEnabled': true,
      },
    };
  }

  Future<Map<String, Object?>> _toggleSchedule(Map<String, Object?> args) async {
    final scheduleId = args['scheduleId'] as String? ?? '';
    final enabled = args['enabled'] as bool? ?? true;

    final exists = _scheduleRepo.schedules.any((s) => s.id == scheduleId);
    if (!exists) {
      return {'error': 'Schedule with ID "$scheduleId" not found. Use getAllSchedules to see available schedule IDs.'};
    }

    await _scheduleRepo.toggleSchedule(scheduleId, enabled);

    final updated = _scheduleRepo.schedules.firstWhere((s) => s.id == scheduleId);
    return {
      'success': true,
      'scheduleId': scheduleId,
      'title': updated.title,
      'isEnabled': updated.isEnabled,
    };
  }

  Future<Map<String, Object?>> _deleteSchedule(Map<String, Object?> args) async {
    final scheduleId = args['scheduleId'] as String? ?? '';

    final exists = _scheduleRepo.schedules.any((s) => s.id == scheduleId);
    if (!exists) {
      return {'error': 'Schedule with ID "$scheduleId" not found. Use getAllSchedules to see available schedule IDs.'};
    }

    final target = _scheduleRepo.schedules.firstWhere((s) => s.id == scheduleId);
    final title = target.title;
    await _scheduleRepo.deleteSchedule(scheduleId);

    return {
      'success': true,
      'deletedScheduleId': scheduleId,
      'deletedTitle': title,
    };
  }

  Map<String, Object?> _getLocationGeofences() {
    final locations = _locationRepo.locations;
    final List<Map<String, Object?>> list = locations.map((l) => {
          'id': l.id,
          'name': l.name,
          'address': l.address,
          'latitude': l.latitude,
          'longitude': l.longitude,
          'radiusMeters': l.radiusMeters,
          'silenceMode': l.silenceMode.label,
          'isEnabled': l.isEnabled,
          'isCurrentlyInside': l.isInside,
        }).toList();

    return {
      'totalGeofences': locations.length,
      'enabledGeofences': locations.where((l) => l.isEnabled).length,
      'geofences': list,
    };
  }

  Map<String, Object?> _getUpcomingMeetings() {
    final meetings = _meetingRepo.meetings;
    final now = DateTime.now();
    final upcoming = meetings.where((m) => m.endTime.isAfter(now)).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final List<Map<String, Object?>> list = upcoming.take(10).map((m) => {
          'id': m.id,
          'title': m.title,
          'calendarName': m.calendarName,
          'location': m.location,
          'startTime': m.startTime.toIso8601String(),
          'endTime': m.endTime.toIso8601String(),
          'formattedDate': m.formattedDate,
          'formattedTime': m.formattedTime,
          'silenceMode': m.silenceMode.label,
          'isEnabled': m.isEnabled,
          'isCurrentlyActive': m.isCurrentlyActive(),
        }).toList();

    return {
      'totalUpcoming': upcoming.length,
      'meetings': list,
    };
  }

  Future<Map<String, Object?>> _checkPermissions() async {
    final status = await _soundService.getBackgroundReliabilityStatus();
    final calendarPerm = await _soundService.isCalendarPermissionGranted();
    final phonePerm = await _soundService.isPhoneStatePermissionGranted();

    return {
      'hasDndAccess': status.hasDndAccess,
      'isBatteryOptimizationIgnored': status.isBatteryOptimizationIgnored,
      'canScheduleExactAlarms': status.canScheduleExactAlarms,
      'hasNotificationPermission': status.hasNotificationPermission,
      'hasLocationPermission': status.hasLocationPermission,
      'isBackgroundServiceRunning': status.isBackgroundServiceRunning,
      'hasCalendarPermission': calendarPerm,
      'hasPhoneStatePermission': phonePerm,
      'isFullyConfigured': status.isFullyConfigured && calendarPerm,
    };
  }

  Map<String, Object?> _explainCurrentState() {
    final decision = _ruleEngine.lastDecision;
    if (decision == null) {
      return {
        'explanation': 'The rule engine has not evaluated any rules yet. The phone is likely in its default Normal mode.',
        'activeRuleCount': 0,
      };
    }

    final winning = decision.winningRule;
    final stack = decision.activeStack;

    final explanationParts = <String>[];
    explanationParts.add('Current applied mode: ${decision.appliedMode.label}');
    explanationParts.add('Rationale: ${decision.rationale}');

    if (winning != null) {
      explanationParts.add(
        'Winning rule: "${winning.title}" from ${winning.source.displayName} '
        '(Priority Level ${winning.priority}, requesting ${winning.requestedMode.label})',
      );
    }

    if (stack.length > 1) {
      explanationParts.add('Other active rules in the stack:');
      for (int i = 1; i < stack.length; i++) {
        final r = stack[i];
        explanationParts.add(
          '  - "${r.title}" (${r.source.displayName}, Level ${r.priority}, ${r.requestedMode.label})',
        );
      }
      explanationParts.add(
        'The winning rule takes precedence because it has the highest priority level '
        '(lower number = higher priority). If two rules share the same priority, '
        'the more restrictive mode wins (DND/Silent > Vibrate > Normal).',
      );
    }

    return {
      'explanation': explanationParts.join('\n'),
      'currentMode': decision.appliedMode.label,
      'winningRuleTitle': winning?.title,
      'winningRuleSource': winning?.source.displayName,
      'activeRuleCount': stack.length,
    };
  }

  Future<Map<String, Object?>> _importTimetableSchedules(Map<String, Object?> args) async {
    final list = args['schedules'] as List? ?? [];
    if (list.isEmpty) {
      return {'error': 'No schedules found in timetable import data.'};
    }

    int createdCount = 0;
    final List<Map<String, Object?>> createdList = [];

    for (final item in list) {
      if (item is! Map) continue;
      final map = Map<String, Object?>.from(item);
      final title = map['title'] as String? ?? 'Class Routine';
      final startH = (map['startHour'] as num?)?.toInt() ?? 9;
      final startM = (map['startMinute'] as num?)?.toInt() ?? 0;
      final endH = (map['endHour'] as num?)?.toInt() ?? 10;
      final endM = (map['endMinute'] as num?)?.toInt() ?? 0;
      final daysList = (map['repeatDays'] as List?)?.map((d) => (d as num).toInt()).toList() ?? [1, 2, 3, 4, 5];
      final modeStr = map['mode'] as String? ?? 'SILENT';
      final mode = SilenceMode.fromCode(modeStr);

      final newSchedule = TimeSchedule(
        id: 'tt_${DateTime.now().millisecondsSinceEpoch}_$createdCount',
        title: title,
        startHour: startH,
        startMinute: startM,
        endHour: endH,
        endMinute: endM,
        repeatDays: daysList,
        mode: mode,
        isEnabled: true,
        createdAt: DateTime.now(),
      );

      await _scheduleRepo.addSchedule(newSchedule);
      createdCount++;
      createdList.add({
        'id': newSchedule.id,
        'title': newSchedule.title,
        'time': newSchedule.formattedTimeRange,
        'days': newSchedule.formattedDays,
        'mode': newSchedule.mode.label,
      });
    }

    return {
      'success': true,
      'importedCount': createdCount,
      'schedules': createdList,
      'message': 'Successfully created $createdCount routines from timetable.',
    };
  }

  Map<String, Object?> _getEmergencyCallSettings() {
    final vips = _callsRepo.vipContacts;
    return {
      'priority': 'Level 1 (Highest priority override)',
      'repeatCallsEnabled': _callsRepo.repeatCallsEnabled,
      'repeatWindowMinutes': _callsRepo.repeatWindowMinutes,
      'requiredCallCount': _callsRepo.requiredCallCount,
      'maxVolumeOnEmergency': _callsRepo.maxVolumeOnEmergency,
      'vipBypassEnabled': _callsRepo.vipBypassEnabled,
      'vipContactsCount': vips.length,
      'vipContacts': vips.map((v) => {
        'id': v.id,
        'name': v.name,
        'phoneNumber': v.phoneNumber,
        'relationshipTag': v.relationshipTag,
        'behavior': v.behavior.label,
        'isEnabled': v.isEnabled,
      }).toList(),
    };
  }

  Future<Map<String, Object?>> _addVipContact(Map<String, Object?> args) async {
    final name = args['name'] as String? ?? 'VIP Contact';
    final phone = args['phoneNumber'] as String? ?? '';
    final tag = args['relationshipTag'] as String? ?? 'Family';
    final behaviorStr = args['behavior'] as String? ?? 'normalMaxVolume';

    final behavior = EmergencySoundBehavior.values.firstWhere(
      (b) => b.name.toLowerCase() == behaviorStr.toLowerCase() || b.name == behaviorStr,
      orElse: () => EmergencySoundBehavior.normalMaxVolume,
    );

    final contact = VipContact(
      id: 'vip_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      phoneNumber: phone,
      relationshipTag: tag,
      avatarColor: const Color(0xFFE11D48),
      isEnabled: true,
      behavior: behavior,
    );

    await _callsRepo.addVipContact(contact);
    return {
      'success': true,
      'message': 'Added "$name" ($phone) to VIP Emergency whitelist.',
      'contact': contact.toJson(),
    };
  }

  Future<Map<String, Object?>> _toggleRepeatCallDetection(Map<String, Object?> args) async {
    final enabled = args['enabled'] as bool? ?? true;
    final window = (args['windowMinutes'] as num?)?.toInt();
    final count = (args['requiredCount'] as num?)?.toInt();

    await _callsRepo.updateSettings(
      repeatCallsEnabled: enabled,
      repeatWindowMinutes: window,
      requiredCallCount: count,
    );

    return {
      'success': true,
      'repeatCallsEnabled': _callsRepo.repeatCallsEnabled,
      'repeatWindowMinutes': _callsRepo.repeatWindowMinutes,
      'requiredCallCount': _callsRepo.requiredCallCount,
      'message': enabled
          ? 'Repeat caller override enabled (${_callsRepo.requiredCallCount} calls in ${_callsRepo.repeatWindowMinutes} min).'
          : 'Repeat caller override disabled.',
    };
  }

  Future<Map<String, Object?>> _simulateEmergencyCall(Map<String, Object?> args) async {
    final number = args['incomingNumber'] as String? ?? '+1 (555) 234-5678';
    final result = await _callsRepo.processIncomingCall(number);
    final isBypass = result == 'VIP_BYPASS' || result == 'REPEAT_CALLER_OVERRIDE';
    return {
      'incomingNumber': number,
      'actionTaken': result,
      'isEmergencyBypass': isBypass,
      'message': isBypass
          ? 'Emergency Call Recognized ($result)! Ringer sounded even though phone was silent.'
          : 'Incoming call registered. Did not meet VIP or repeat caller threshold.',
    };
  }

  Future<Map<String, Object?>> _createMeeting(Map<String, Object?> args) async {
    final title = (args['title'] as String? ?? 'Scheduled Meeting').trim();
    final startH = (args['startHour'] as num?)?.toInt() ?? 10;
    final startM = (args['startMinute'] as num?)?.toInt() ?? 0;
    final endH = (args['endHour'] as num?)?.toInt() ?? ((startH + 1) % 24);
    final endM = (args['endMinute'] as num?)?.toInt() ?? startM;
    final location = (args['location'] as String? ?? 'Online').trim();
    final modeStr = args['mode'] as String? ?? 'silent';
    final mode = SilenceMode.fromCode(modeStr);

    DateTime startDt;
    DateTime endDt;

    if (args['startTimeIso'] != null && args['endTimeIso'] != null) {
      startDt = DateTime.tryParse(args['startTimeIso'] as String) ?? DateTime.now();
      endDt = DateTime.tryParse(args['endTimeIso'] as String) ?? startDt.add(const Duration(hours: 1));
    } else {
      final now = DateTime.now();
      int year = (args['year'] as num?)?.toInt() ?? now.year;
      int month = (args['month'] as num?)?.toInt() ?? now.month;
      int day = (args['day'] as num?)?.toInt() ?? now.day;
      final dayOffset = (args['dayOffset'] as num?)?.toInt();
      if (dayOffset != null && args['day'] == null && args['year'] == null) {
        final meetingDay = now.add(Duration(days: dayOffset));
        year = meetingDay.year;
        month = meetingDay.month;
        day = meetingDay.day;
      }

      startDt = DateTime(year, month, day, startH, startM);
      endDt = DateTime(year, month, day, endH, endM);
      if (endDt.isBefore(startDt)) {
        endDt = endDt.add(const Duration(days: 1));
      }
    }

    final newMeeting = MeetingEventItem(
      id: 'meet_${DateTime.now().millisecondsSinceEpoch}',
      title: title.isEmpty ? 'Scheduled Meeting' : title,
      calendarName: 'SilentSync AI',
      location: location.isEmpty ? 'Online' : location,
      startTime: startDt,
      endTime: endDt,
      isBusy: true,
      isEnabled: true,
      silenceMode: mode,
    );

    await _meetingRepo.addMeeting(newMeeting);

    return {
      'success': true,
      'meeting': {
        'id': newMeeting.id,
        'title': newMeeting.title,
        'date': newMeeting.formattedDate,
        'time': newMeeting.formattedTime,
        'location': newMeeting.location,
        'mode': newMeeting.silenceMode.label,
        'calendar': newMeeting.calendarName,
      },
      'message': 'Meeting "${newMeeting.title}" created successfully for ${newMeeting.formattedDate} (${newMeeting.formattedTime}).',
    };
  }

  Future<Map<String, Object?>> _selectLocation(Map<String, Object?> args) async {
    final name = (args['locationName'] as String? ?? 'Quiet Zone').trim();
    final modeStr = args['mode'] as String? ?? 'silent';
    final mode = SilenceMode.fromCode(modeStr);
    final radius = (args['radiusMeters'] as num?)?.toDouble() ?? 150.0;

    // 1. Search for existing saved location by name
    final existing = _locationRepo.locations.where(
      (l) => l.name.toLowerCase().contains(name.toLowerCase()) || name.toLowerCase().contains(l.name.toLowerCase()),
    ).toList();

    GeofenceLocationItem targetLocation;
    bool isNewlyCreated = false;

    if (existing.isNotEmpty) {
      targetLocation = existing.first;
      if (!targetLocation.isEnabled) {
        await _locationRepo.toggleLocation(targetLocation.id, true);
      }
    } else {
      isNewlyCreated = true;
      targetLocation = GeofenceLocationItem(
        id: 'geo_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        address: 'Saved via SilentSync AI',
        latitude: _locationRepo.deviceLatitude,
        longitude: _locationRepo.deviceLongitude,
        radiusMeters: radius,
        silenceMode: mode,
        isInside: true,
        isEnabled: true,
      );
      await _locationRepo.addLocation(targetLocation);
    }

    // 2. Activate this location in RuleEngine immediately
    await _ruleEngine.registerRule(
      ActiveRule(
        id: targetLocation.id,
        title: targetLocation.name,
        source: RuleSource.geofence,
        requestedMode: targetLocation.silenceMode,
        priority: RuleSource.geofence.defaultPriority,
        activatedAt: DateTime.now(),
        details: 'Geofence active (${targetLocation.radiusMeters.toInt()}m radius) · ${targetLocation.silenceMode.label} mode',
      ),
    );

    await _locationRepo.checkGeofencesAgainstCoordinates(
      targetLocation.latitude,
      targetLocation.longitude,
    );

    return {
      'success': true,
      'isNewlyCreated': isNewlyCreated,
      'location': {
        'id': targetLocation.id,
        'name': targetLocation.name,
        'radiusMeters': targetLocation.radiusMeters,
        'mode': targetLocation.silenceMode.label,
        'isInside': true,
      },
      'message': isNewlyCreated
          ? 'Created new geofence "${targetLocation.name}" and set sound mode to ${targetLocation.silenceMode.label}.'
          : 'Selected "${targetLocation.name}". Geofence active and sound profile set to ${targetLocation.silenceMode.label}.',
    };
  }

  Future<Map<String, Object?>> _createLocationGeofence(Map<String, Object?> args) async {
    final name = (args['name'] as String? ?? 'Quiet Zone').trim();
    final address = args['address'] as String? ?? 'Custom Geofence';
    final lat = (args['latitude'] as num?)?.toDouble() ?? _locationRepo.deviceLatitude;
    final lon = (args['longitude'] as num?)?.toDouble() ?? _locationRepo.deviceLongitude;
    final radius = (args['radiusMeters'] as num?)?.toDouble() ?? 150.0;
    final modeStr = args['mode'] as String? ?? 'silent';
    final mode = SilenceMode.fromCode(modeStr);

    final item = GeofenceLocationItem(
      id: 'geo_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      address: address,
      latitude: lat,
      longitude: lon,
      radiusMeters: radius,
      silenceMode: mode,
      isInside: false,
      isEnabled: true,
    );

    await _locationRepo.addLocation(item);

    return {
      'success': true,
      'geofence': {
        'id': item.id,
        'name': item.name,
        'radiusMeters': item.radiusMeters,
        'mode': item.silenceMode.label,
      },
      'message': 'Geofence "${item.name}" created successfully.',
    };
  }

  Map<String, Object?> _getEmergencyCallHistory() {
    final history = _callsRepo.callHistory;
    return {
      'totalCalls': history.length,
      'missedCalls': history.where((c) => c.type == CallType.missed).length,
      'emergencyOverrides': history.where((c) => c.type == CallType.emergencyOverride).length,
      'calls': history.take(15).map((c) => {
        'id': c.id,
        'callerName': c.callerName,
        'phoneNumber': c.phoneNumber,
        'type': c.type.label,
        'time': c.formattedTime,
        'date': c.relativeDate,
        'bypassedSilentMode': c.bypassedSilentMode,
        'overrideReason': c.overrideReason,
        'isImportant': c.isImportant,
      }).toList(),
    };
  }
}
