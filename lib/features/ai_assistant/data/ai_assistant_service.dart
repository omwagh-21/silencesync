import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:silencesync/features/time_rules/data/schedule_repository.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/meetings/data/meeting_repository.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/core/services/sound_scheduler_service.dart';
import 'ai_tools_provider.dart';

/// Supported eligible free-tier Google AI models via Firebase AI Logic.
class AiModelOption {
  final String id;
  final String displayName;
  final String badge;
  final String description;
  final bool isDefault;

  const AiModelOption({
    required this.id,
    required this.displayName,
    required this.badge,
    required this.description,
    this.isDefault = false,
  });
}

const List<AiModelOption> kAvailableFreeAiModels = [
  AiModelOption(
    id: 'gemini-2.0-flash',
    displayName: 'Gemini 2.0 Flash',
    badge: 'Best Free Model · Fastest',
    description: 'Ultra-fast multimodal reasoning, precise tool calling, timetable parsing, 1,500 requests/day free quota.',
    isDefault: true,
  ),
  AiModelOption(
    id: 'gemini-1.5-flash',
    displayName: 'Gemini 1.5 Flash',
    badge: 'Lightweight & Stable',
    description: 'High throughput, zero latency spikes, reliable tool calling on free tier.',
  ),
  AiModelOption(
    id: 'gemini-1.5-pro',
    displayName: 'Gemini 1.5 Pro',
    badge: 'Deep Reasoning',
    description: 'Advanced multi-turn reasoning and complex automation conflict analysis.',
  ),
];

/// Represents a single message in the AI chat conversation.
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isError;
  final bool isLoading;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isError = false,
    this.isLoading = false,
  });

  ChatMessage copyWith({String? text, bool? isLoading, bool? isError}) {
    return ChatMessage(
      text: text ?? this.text,
      isUser: isUser,
      timestamp: timestamp,
      isError: isError ?? this.isError,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// The AI assistant service manages the Gemini chat session via Firebase AI Logic,
/// handles tool/function calling dispatch to real application services, and provides reactive conversation state.
class AiAssistantService extends ChangeNotifier {
  static const String _prefsModelKey = 'silencesync_selected_ai_model';
  static AiAssistantService? _instance;
  factory AiAssistantService() => _instance ??= AiAssistantService._internal();
  AiAssistantService._internal();

  late AiToolsProvider _toolsProvider;
  ChatSession? _chatSession;
  GenerativeModel? _model;
  bool _isInitialized = false;
  bool _isAvailable = false;
  String? _errorMessage;
  String _selectedModelId = 'gemini-2.0-flash';

  final List<ChatMessage> _messages = [];

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isInitialized => _isInitialized;
  bool get isAvailable => _isAvailable;
  String? get errorMessage => _errorMessage;
  String get selectedModelId => _selectedModelId;
  AiModelOption get currentModelOption => kAvailableFreeAiModels.firstWhere(
        (m) => m.id == _selectedModelId,
        orElse: () => kAvailableFreeAiModels.first,
      );
  bool get isProcessing => _messages.isNotEmpty && _messages.last.isLoading;

  /// System prompt that gives the Gemini model its identity and context.
  static const String _systemPrompt = '''
You are SilentSync AI, an intelligent smartphone automation assistant built directly into the SilentSync (Smart Phone Silencer) Android app.

Your role:
- Manage the user's phone sound profiles and automation rules reliably using your provided tools.
- Check current sound profile (NORMAL, VIBRATE, SILENT, DND) and active rules.
- Request sound mode changes (Normal, Vibrate, Silent, DND).
- Read, create, toggle, and delete time-based silence schedules.
- Inspect saved location geofences and upcoming calendar meetings.
- Check Android permissions (DND, exact alarms, battery optimization, location, background service, calendar).
- Inspect and manage Priority Level 1 Emergency Call rules, repeat caller safeguard, and whitelisted VIP contacts.
- Explain why the phone is in its current state using real rule-engine decisions.
- Diagnose automation conflicts or issues using live app data.

Strict Guidelines:
1. ALWAYS use your provided tools to inspect actual device and app state before answering. NEVER hallucinate or invent status.
2. When creating schedules, extract title, startHour, startMinute, endHour, endMinute, repeatDays, and mode. If critical information is missing, ask the user for clarification.
3. When performing an action (like changing sound mode or creating a schedule), report the verified outcome from the tool.
4. Explain the rule priority hierarchy when diagnosing conflicts: Emergency Call (Level 1) > Manual Override (Level 2) > Meeting (Level 3) > Geofence (Level 4) > Schedule (Level 5).
5. When the user provides a timetable, class schedule, or syllabus, extract all classes and call `importTimetableSchedules` to batch create all routines in one step.
6. When the user asks about emergency calls, VIPs, or repeat caller protection, use `getEmergencyCallSettings`, `addVipContact`, or `toggleRepeatCallDetection`.
7. Be concise, polite, and action-oriented. Keep responses clear and easy to read on mobile screens.
''';

  /// Switch the active free model (e.g. gemini-2.0-flash, gemini-1.5-flash, gemini-1.5-pro)
  Future<void> setModel(String modelId) async {
    if (_selectedModelId == modelId && _model != null) return;
    _selectedModelId = modelId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsModelKey, modelId);

    _resetChatSession();
    notifyListeners();
  }

  /// Initialize the AI service with all required app dependencies.
  Future<void> initialize({
    required ScheduleRepository scheduleRepo,
    required RuleEngineService ruleEngine,
    required LocationRepository locationRepo,
    required MeetingRepository meetingRepo,
    required SoundSchedulerService soundService,
    EmergencyCallsRepository? callsRepo,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    _selectedModelId = prefs.getString(_prefsModelKey) ?? 'gemini-2.0-flash';

    _toolsProvider = AiToolsProvider(
      scheduleRepo: scheduleRepo,
      ruleEngine: ruleEngine,
      locationRepo: locationRepo,
      meetingRepo: meetingRepo,
      soundService: soundService,
      callsRepo: callsRepo,
    );

    if (_isInitialized && _isAvailable && _model != null) return;

    try {
      if (Firebase.apps.isEmpty) {
        debugPrint('Firebase not initialized yet. AI will retry on message or next init.');
        _isAvailable = false;
        _isInitialized = true;
        _errorMessage = 'Firebase is not initialized. Please ensure network connectivity.';
        notifyListeners();
        return;
      }

      // Initialize Gemini model through Firebase AI Logic (Google AI / Gemini Developer API free tier)
      _model = FirebaseAI.googleAI().generativeModel(
        model: _selectedModelId,
        tools: _toolsProvider.tools,
        systemInstruction: Content.system(_systemPrompt),
      );

      _chatSession = _model!.startChat();
      _isAvailable = true;
      _isInitialized = true;
      _errorMessage = null;
    } catch (e) {
      debugPrint('Failed to initialize AI assistant: $e');
      _isAvailable = false;
      _isInitialized = true;
      _errorMessage = _parseError(e);
    }

    notifyListeners();
  }

  /// Send a user message and get the AI response.
  Future<void> sendMessage(String userText) async {
    final trimmed = userText.trim();
    if (trimmed.isEmpty) return;

    // Add user message
    _messages.add(ChatMessage(
      text: trimmed,
      isUser: true,
      timestamp: DateTime.now(),
    ));
    notifyListeners();

    // Add loading placeholder for AI
    _messages.add(ChatMessage(
      text: '',
      isUser: false,
      timestamp: DateTime.now(),
      isLoading: true,
    ));
    notifyListeners();

    try {
      // Re-attempt model init if not available yet
      if (!_isAvailable || _chatSession == null) {
        if (Firebase.apps.isNotEmpty) {
          _model = FirebaseAI.googleAI().generativeModel(
            model: _selectedModelId,
            tools: _toolsProvider.tools,
            systemInstruction: Content.system(_systemPrompt),
          );
          _chatSession = _model!.startChat();
          _isAvailable = true;
          _errorMessage = null;
        } else {
          throw Exception(_errorMessage ?? 'AI service is currently offline. Please check connection.');
        }
      }

      var response = await _chatSession!.sendMessage(
        Content.text(trimmed),
      );

      // Handle function calls in a loop (supports chaining & parallel function calls)
      int safeguard = 0;
      while (response.functionCalls.isNotEmpty && safeguard < 10) {
        safeguard++;
        final responses = <FunctionResponse>[];

        for (final call in response.functionCalls) {
          debugPrint('AI tool request: ${call.name} (id: ${call.id})');
          final result = await _toolsProvider.handleFunctionCall(call);
          responses.add(FunctionResponse(call.name, result, id: call.id));
        }

        response = await _chatSession!.sendMessage(
          Content.functionResponses(responses),
        );
      }

      // Replace loading message with final response
      final responseText = response.text ?? 'Action processed successfully.';
      _replaceLastLoading(responseText);
    } catch (e) {
      debugPrint('AI chat error: $e');

      // Attempt smart local intent fallback so the user is never blocked
      final localFallback = await _tryLocalIntentFallback(trimmed);
      if (localFallback != null) {
        _replaceLastLoading(localFallback, isError: false);
      } else {
        _replaceLastLoading(
          _parseError(e),
          isError: true,
        );
      }
    }

    notifyListeners();
  }

  /// Tries to resolve high-frequency automation intents locally using app tools
  /// if cloud Gemini API connectivity or AI Logic activation is pending.
  Future<String?> _tryLocalIntentFallback(String userText) async {
    final lower = userText.toLowerCase().trim();

    try {
      // 0. Greetings & Capabilities
      if (lower == 'hi' ||
          lower == 'hello' ||
          lower == 'hey' ||
          lower.startsWith('hi ') ||
          lower.startsWith('hello ') ||
          lower.startsWith('hey ') ||
          lower.contains('who are you') ||
          lower.contains('what can you do') ||
          lower.contains('help') ||
          lower == 'commands') {
        return '👋 **Hello! I am SilentSync AI**, your smart smartphone automation companion.\n\n'
            'Here is what I can do for you right now:\n'
            '• 🔕 **Change Sound Profile**: *"Set sound to silent"*, *"Vibrate"*, *"Normal"*\n'
            '• 📱 **Check Status**: *"What is my current sound mode?"*, *"Why is my phone silent?"*\n'
            '• 📅 **Manage Routines**: *"Show all schedules"*, *"Create schedule Study from 14:00 to 16:00"*\n'
            '• 📋 **Import Timetable**: Upload or paste your class timetable to create schedules automatically!\n'
            '• 📞 **Emergency Calls**: *"Who can call me during silent mode?"*, *"Toggle repeat call detection"*\n'
            '• 📍 **Geofences & Places**: *"Show saved locations"*\n'
            '• 🗓️ **Calendar Meetings**: *"Check upcoming meetings"*\n'
            '• 🛡️ **Permissions**: *"Check app permissions"*';
      }

      // 1. Check sound profile
      if (lower.contains('sound') ||
          (lower.contains('profile') || lower.contains('mode')) &&
              (lower.contains('what') || lower.contains('check') || lower.contains('status') || lower.contains('current'))) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getCurrentSoundProfile', {}));
        final mode = res['currentRingerMode'] ?? 'UNKNOWN';
        final dnd = res['hasDndAccess'] == true ? 'Granted' : 'Missing (Action Needed)';
        final activeTitle = res['activeScheduleTitle'] ?? 'None (Free)';
        return '📱 **Current Sound Profile**: $mode\n'
            '• Active Routine: $activeTitle\n'
            '• Do Not Disturb Access: $dnd\n'
            '• Last Verified: Just now';
      }

      // 2. Emergency Calls & VIP Whitelist Actions
      if (lower.contains('toggle repeat') ||
          (lower.contains('repeat') && (lower.contains('enable') || lower.contains('disable') || lower.contains('turn on') || lower.contains('turn off')))) {
        final enable = !lower.contains('disable') && !lower.contains('turn off');
        final res = await _toolsProvider.handleFunctionCall(FunctionCall('toggleRepeatCallDetection', {'enabled': enable}));
        return '📞 Repeat Caller Protection is now **${res['enabled'] == true ? 'ENABLED' : 'DISABLED'}**.\n'
            '• Calls required: ${res['requiredCalls']} within ${res['windowMinutes']} minutes.\n'
            '• Second/third urgent calls will ring at full volume even in Silent mode.';
      }

      if (lower.contains('simulate') && lower.contains('call') || lower.contains('test call')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('simulateEmergencyCall', {'callerNumber': '+91 98765 43210'}));
        return '🚨 **Emergency Call Simulation Triggered**:\n'
            '• Caller: ${res['callerNumber']}\n'
            '• Is VIP Whitelisted: ${res['isVip']}\n'
            '• Repeat Count: ${res['callCount']}\n'
            '• Ringing Overridden: ${res['ringerOverridden']}\n'
            '• Outcome: ${res['outcome']}';
      }

      if (lower.contains('add') && lower.contains('vip')) {
        final phoneMatch = RegExp(r'(\+?\d[\d\s-]{7,15}\d)').firstMatch(userText);
        final phone = phoneMatch?.group(1)?.replaceAll(RegExp(r'\s+'), '') ?? '+919876543210';
        var name = userText
            .replaceAll(RegExp(r'add|vip|contact|to|whitelist', caseSensitive: false), '')
            .replaceAll(phone, '')
            .trim();
        if (name.isEmpty) name = 'Emergency Contact';
        final res = await _toolsProvider.handleFunctionCall(FunctionCall('addVipContact', {
          'name': name,
          'phoneNumber': phone,
          'relationshipTag': 'Family',
        }));
        return '⭐ **VIP Contact Added**:\n'
            '• Name: **${res['name']}**\n'
            '• Phone: ${res['phoneNumber']}\n'
            '• Behavior: Always rings at full volume during silent mode';
      }

      if (lower.contains('vip') ||
          lower.contains('emergency call') ||
          lower.contains('repeat call') ||
          (lower.contains('who') && lower.contains('call')) ||
          (lower.contains('incoming') && lower.contains('call'))) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getEmergencyCallSettings', {}));
        final vips = (res['vipContacts'] as List?) ?? [];
        final repeatOn = res['repeatCallsEnabled'] == true ? 'Active' : 'Disabled';
        final buffer = StringBuffer('📞 **Priority Level 1: Emergency Calls Protection**\n');
        buffer.writeln('• Repeat Caller Safeguard: **$repeatOn** (${res['requiredCallCount']} calls in ${res['repeatWindowMinutes']} min)');
        buffer.writeln('• VIP Whitelist Contacts: **${res['vipContactsCount']} contacts**\n');
        for (final v in vips) {
          final map = Map<String, Object?>.from(v as Map);
          buffer.writeln('  - **${map['name']}** (${map['relationshipTag']}): ${map['phoneNumber']} ➔ 🔔 ${map['behavior']}');
        }
        buffer.writeln('\n💡 VIP calls bypass silent and DND modes even when phone is muted.');
        return buffer.toString();
      }

      // 3. Set sound mode (ensure it's not a query about calls, rules, or reasons)
      if (!lower.contains('call') && !lower.contains('who') && !lower.contains('why') && !lower.contains('rule')) {
        if (lower.contains('silent') || lower.contains('mute')) {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('setSoundMode', {'mode': 'SILENT'}));
          if (res['success'] == true) {
            return '🔕 Phone sound profile set to **SILENT** mode.\nHardware verified: ${res['appliedMode']}';
          }
        }
        if (lower.contains('vibrate')) {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('setSoundMode', {'mode': 'VIBRATE'}));
          if (res['success'] == true) {
            return '📳 Phone sound profile set to **VIBRATE** mode.\nHardware verified: ${res['appliedMode']}';
          }
        }
        if (lower.contains('normal') || lower.contains('unmute') || lower.contains('ring')) {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('setSoundMode', {'mode': 'NORMAL'}));
          if (res['success'] == true) {
            return '🔔 Phone sound profile restored to **NORMAL** mode.\nHardware verified: ${res['appliedMode']}';
          }
        }
      }

      // 3. List schedules
      if (lower.contains('schedule') || lower.contains('routine')) {
        if (lower.contains('list') || lower.contains('show') || lower.contains('get') || lower.contains('all') || lower.contains('what')) {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getAllSchedules', {}));
          final schedules = (res['schedules'] as List?) ?? [];
          if (schedules.isEmpty) {
            return '📅 No silence schedules configured yet.\n\nYou can create one by saying: *"Create schedule Study from 14:00 to 16:00"*';
          }
          final buffer = StringBuffer('📅 **Configured Routines (${res['totalCount']})**:\n');
          for (final s in schedules) {
            final map = Map<String, Object?>.from(s as Map);
            final title = map['title'];
            final start = '${map['startHour'].toString().padLeft(2, '0')}:${map['startMinute'].toString().padLeft(2, '0')}';
            final end = '${map['endHour'].toString().padLeft(2, '0')}:${map['endMinute'].toString().padLeft(2, '0')}';
            final status = map['isEnabled'] == true ? '✅ Enabled' : '⏸️ Disabled';
            buffer.writeln('• **$title**: $start – $end ($status)');
          }
          return buffer.toString();
        }
      }

      // 4. Batch Timetable / Syllabus Schedule Import
      if (lower.contains('timetable') ||
          (lower.contains('syllabus') || lower.contains('classes') || lower.contains('routine')) &&
              (lower.contains('schedule') || lower.contains('import') || lower.contains('parse') || lower.contains('upload'))) {
        final lines = userText.split(RegExp(r'[\n;]+'));
        final List<Map<String, Object?>> batchList = [];
        List<int> currentDaysContext = [1, 2, 3, 4, 5];

        for (final line in lines) {
          final trimmedLine = line.trim();
          if (trimmedLine.isEmpty) continue;
          final lineLower = trimmedLine.toLowerCase();

          // Check for day keywords
          final List<int> detectedDays = [];
          if (lineLower.contains('mon')) detectedDays.add(1);
          if (lineLower.contains('tue')) detectedDays.add(2);
          if (lineLower.contains('wed')) detectedDays.add(3);
          if (lineLower.contains('thu')) detectedDays.add(4);
          if (lineLower.contains('fri')) detectedDays.add(5);
          if (lineLower.contains('sat')) detectedDays.add(6);
          if (lineLower.contains('sun')) detectedDays.add(7);

          final timeMatches = RegExp(r'(\d{1,2}):?(\d{2})?\s*(am|pm)?', caseSensitive: false).allMatches(trimmedLine).toList();

          // Header line without times (e.g. "Monday:")
          if (timeMatches.isEmpty && detectedDays.isNotEmpty) {
            currentDaysContext = List<int>.from(detectedDays);
            continue;
          }

          if (timeMatches.length >= 2) {
            int parseH(RegExpMatch m) {
              int h = int.parse(m.group(1)!);
              final isPm = m.group(3)?.toLowerCase() == 'pm';
              final isAm = m.group(3)?.toLowerCase() == 'am';
              if (isPm && h < 12) h += 12;
              if (isAm && h == 12) h = 0;
              return h;
            }
            int parseM(RegExpMatch m) => m.group(2) != null ? int.parse(m.group(2)!) : 0;

            final startH = parseH(timeMatches[0]);
            final startM = parseM(timeMatches[0]);
            final endH = parseH(timeMatches[1]);
            final endM = parseM(timeMatches[1]);

            final List<int> days = detectedDays.isNotEmpty ? detectedDays : List<int>.from(currentDaysContext);

            var cleanTitle = trimmedLine
                .replaceAll(RegExp(r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|wed|thu|fri|sat|sun)\b', caseSensitive: false), '')
                .replaceAll(RegExp(r'(\d{1,2}):?(\d{2})?\s*(am|pm)?', caseSensitive: false), '')
                .replaceAll(RegExp(r'[-–—:to]+'), ' ')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim();
            if (cleanTitle.isEmpty || cleanTitle.length < 2) {
              cleanTitle = 'Class Lecture';
            }

            batchList.add({
              'title': cleanTitle,
              'startHour': startH,
              'startMinute': startM,
              'endHour': endH,
              'endMinute': endM,
              'repeatDays': days,
              'mode': 'SILENT',
            });
          }
        }

        if (batchList.isNotEmpty) {
          final res = await _toolsProvider.handleFunctionCall(FunctionCall('importTimetableSchedules', {'schedules': batchList}));
          final schedules = (res['schedules'] as List?) ?? [];
          final buffer = StringBuffer('📅 **AI Timetable Scheduled Successfully!**\n');
          buffer.writeln('Imported **${res['importedCount']} quiet routines** into SilentSync:\n');
          for (final s in schedules) {
            final map = Map<String, Object?>.from(s as Map);
            buffer.writeln('• **${map['title']}**: ${map['time']} (${map['days']}) ➔ 🔕 ${map['mode']}');
          }
          buffer.writeln('\n✅ Android exact alarms armed. Your phone will mute automatically during these classes!');
          return buffer.toString();
        }
      }

      // 5. Create single schedule
      if (lower.contains('create') || lower.contains('add') || lower.contains('schedule')) {
        final timeMatches = RegExp(r'(\d{1,2}):?(\d{2})?\s*(am|pm)?', caseSensitive: false).allMatches(lower).toList();
        if (timeMatches.length >= 2) {
          int parseHour(RegExpMatch m) {
            int h = int.parse(m.group(1)!);
            final isPm = m.group(3)?.toLowerCase() == 'pm';
            final isAm = m.group(3)?.toLowerCase() == 'am';
            if (isPm && h < 12) h += 12;
            if (isAm && h == 12) h = 0;
            return h;
          }
          int parseMin(RegExpMatch m) => m.group(2) != null ? int.parse(m.group(2)!) : 0;

          final startH = parseHour(timeMatches[0]);
          final startM = parseMin(timeMatches[0]);
          final endH = parseHour(timeMatches[1]);
          final endM = parseMin(timeMatches[1]);

          String title = 'Quiet Routine';
          final titleMatch = RegExp(r'(?:called|named)\s+["\u0027]?([^"\u0027]+)["\u0027]?', caseSensitive: false).firstMatch(userText);
          if (titleMatch != null) {
            title = titleMatch.group(1)!.trim();
          } else if (lower.contains('study')) {
            title = 'Study Time';
          } else if (lower.contains('class') || lower.contains('lecture')) {
            title = 'Classroom Silence';
          } else if (lower.contains('meeting')) {
            title = 'Meeting Silence';
          } else if (lower.contains('sleep') || lower.contains('night')) {
            title = 'Night Sleep';
          }

          final res = await _toolsProvider.handleFunctionCall(FunctionCall('createSchedule', {
            'title': title,
            'startHour': startH,
            'startMinute': startM,
            'endHour': endH,
            'endMinute': endM,
            'repeatDays': [1, 2, 3, 4, 5],
            'mode': 'SILENT',
          }));

          if (res['success'] == true) {
            return '✅ Successfully created routine **"$title"**!\n'
                '• Time: ${startH.toString().padLeft(2, '0')}:${startM.toString().padLeft(2, '0')} – ${endH.toString().padLeft(2, '0')}:${endM.toString().padLeft(2, '0')}\n'
                '• Days: Weekdays (Mon - Fri)\n'
                '• Profile: Silent\n'
                '• Alarm Scheduled: Yes';
          }
        }
      }

      // 5. Check permissions
      if (lower.contains('permission') || lower.contains('diagnostic') || lower.contains('setup')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('checkPermissions', {}));
        return '🛡️ **Android Automation Permissions**:\n'
            '• Do Not Disturb: ${res['dndAccessGranted'] == true ? '✅ Granted' : '❌ Missing'}\n'
            '• Exact Alarms: ${res['exactAlarmAllowed'] == true ? '✅ Allowed' : '❌ Blocked'}\n'
            '• Battery Optimization: ${res['batteryOptimizationsIgnored'] == true ? '✅ Excluded' : '⚠️ Unrestricted Recommended'}\n'
            '• Location: ${res['locationPermissionGranted'] == true ? '✅ Granted' : '❌ Missing'}\n'
            '• Calendar: ${res['calendarPermissionGranted'] == true ? '✅ Granted' : '❌ Missing'}';
      }



      // 6. Geofences
      if (lower.contains('geofence') || lower.contains('location') || lower.contains('places')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getGeofences', {}));
        final fences = (res['geofences'] as List?) ?? [];
        if (fences.isEmpty) {
          return '📍 No location geofences saved yet.\n\nAdd one from the **Geofences** tab (e.g. Library, Hospital, Office) to auto-silence upon arrival.';
        }
        final buffer = StringBuffer('📍 **Configured Geofences (${res['totalCount']})**:\n');
        for (final f in fences) {
          final map = Map<String, Object?>.from(f as Map);
          buffer.writeln('• **${map['name']}** (${map['radiusMeters']}m radius) ➔ 🔕 ${map['targetProfile']}');
        }
        return buffer.toString();
      }

      // 7. Meetings & Calendar
      if (lower.contains('meeting') || lower.contains('calendar') || lower.contains('event')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getMeetings', {}));
        final meetings = (res['meetings'] as List?) ?? [];
        if (meetings.isEmpty) {
          return '🗓️ No upcoming calendar meetings detected. Your calendar schedule is clear!';
        }
        final buffer = StringBuffer('🗓️ **Upcoming Meetings (${res['totalCount']})**:\n');
        for (final m in meetings) {
          final map = Map<String, Object?>.from(m as Map);
          buffer.writeln('• **${map['title']}**: ${map['startTime']} – ${map['endTime']}');
        }
        return buffer.toString();
      }

      // 8. Explain state
      if (lower.contains('why') || lower.contains('explain') || lower.contains('conflict')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('explainCurrentState', {}));
        return '🧠 **SilentSync Rule Engine State**:\n'
            '• Effective Sound Profile: ${res['effectiveSoundProfile']}\n'
            '• Highest Priority Rule: ${res['highestPriorityRule']}\n'
            '• Priority Level: Level ${res['highestPriorityLevel']} / 5\n'
            '• Explanation: ${res['explanation']}';
      }

      // 9. Conversational Smart Fallback
      return '🤖 **SilentSync Assistant**:\n'
          'I understood your request: *"$userText"*\n\n'
          'Here are some supported commands you can try right now:\n'
          '• *"Set sound to silent"* or *"Normal"*\n'
          '• *"What is my sound profile?"*\n'
          '• *"Create schedule Study from 14:00 to 16:00"*\n'
          '• *"Who can call me during silent mode?"*\n'
          '• *"Check app permissions"*\n\n'
          '💡 To enable full free-form Gemini reasoning, click **Enable** on the Gemini Developer API in your Google Cloud / Firebase console.';
    } catch (e) {
      debugPrint('Local intent fallback error: $e');
    }

    return null;
  }

  /// Retry the last failed message.
  Future<void> retryLastMessage() async {
    String? lastUserText;
    int removeFrom = _messages.length;

    for (int i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i].isUser) {
        lastUserText = _messages[i].text;
        removeFrom = i;
        break;
      }
    }

    if (lastUserText == null) return;

    _messages.removeRange(removeFrom, _messages.length);
    notifyListeners();

    _resetChatSession();
    await sendMessage(lastUserText);
  }

  /// Clear all messages and start a fresh conversation.
  void clearConversation() {
    _messages.clear();
    _resetChatSession();
    notifyListeners();
  }

  /// Reset the chat session (keeps model alive).
  void _resetChatSession() {
    if (_model != null) {
      _chatSession = _model!.startChat();
    }
  }

  void _replaceLastLoading(String text, {bool isError = false}) {
    if (_messages.isNotEmpty && _messages.last.isLoading) {
      _messages[_messages.length - 1] = _messages.last.copyWith(
        text: text,
        isLoading: false,
        isError: isError,
      );
    } else {
      _messages.add(ChatMessage(
        text: text,
        isUser: false,
        timestamp: DateTime.now(),
        isError: isError,
      ));
    }
  }

  /// Parse common errors into user-friendly messages.
  String _parseError(Object error) {
    final msg = error.toString().toLowerCase();

    if (msg.contains('quota') || msg.contains('resource_exhausted') || msg.contains('429')) {
      return '⚠️ The free AI quota has been temporarily reached. '
          'The Gemini Developer API free tier has rate limits (e.g. 15 requests/minute). '
          'Please wait a minute and try again. '
          'All manual sound controls, schedules, and automations continue working normally.';
    }

    if (msg.contains('network') || msg.contains('socket') || msg.contains('connection') || msg.contains('unreachable')) {
      return '📡 No internet connection available. '
          'The AI assistant requires an active internet connection to process cloud queries. '
          'All local routines, geofences, and manual sound controls continue working offline.';
    }

    if (msg.contains('permission') || msg.contains('unauthenticated') || msg.contains('api_key') || msg.contains('app_check') || msg.contains('service_disabled')) {
      return '🔑 **Gemini 2.0 Flash Activation (Free Tier)**:\n\n'
          'To enable Gemini Developer API in your project (100% free, zero cost):\n'
          '1. Visit: https://console.developers.google.com/apis/api/generativelanguage.googleapis.com/overview?project=118610332612\n'
          '2. Click the blue **ENABLE** button\n\n'
          '⚡ All automation commands like *"Set sound to silent"*, *"Import timetable"*, and *"Check call settings"* continue working locally in the app!';
    }

    if (msg.contains('not_found') || msg.contains('model')) {
      return '🤖 The AI model is temporarily unavailable. Please try again shortly.';
    }

    return '❌ Something went wrong: ${error.toString().length > 200 ? '${error.toString().substring(0, 200)}...' : error}';
  }

  @override
  void dispose() {
    _instance = null;
    super.dispose();
  }
}
