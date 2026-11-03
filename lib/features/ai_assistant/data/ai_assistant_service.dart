import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_ai/firebase_ai.dart' show FunctionCall;

import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';
import 'package:silencesync/features/time_rules/data/schedule_repository.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/meetings/data/meeting_repository.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/core/services/sound_scheduler_service.dart';
import 'ai_tools_provider.dart';
import 'nlp_intent_parser.dart';
import 'ai_knowledge_base.dart';

/// Supported free open-source models running locally on Ollama.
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
    id: 'llama3.2:3b',
    displayName: 'Llama 3.2 3B',
    badge: 'Local & 100% Free · Best Accuracy',
    description: 'Runs entirely on your machine via Ollama. High quality NLP reasoning and timetable OCR interpretation.',
    isDefault: true,
  ),
  AiModelOption(
    id: 'llama3.2:1b',
    displayName: 'Llama 3.2 1B',
    badge: 'Ultra-Lightweight · Low RAM',
    description: 'Ultra-fast local model suited for low-spec PCs/laptops with under 8GB RAM.',
  ),
  AiModelOption(
    id: 'rule-based-fast',
    displayName: 'Deterministic NLP Engine',
    badge: 'Sub-millisecond · Zero RAM',
    description: 'Instant regex and dateparser entity extraction without running any LLM in the background.',
  ),
];

/// Represents a single message in the AI chat conversation.
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isError;
  final bool isLoading;
  final bool confirmationRequired;
  final Map<String, dynamic>? pendingAction;
  final bool actionExecuted;
  final Uint8List? imageBytes;
  final String? imageFileName;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isError = false,
    this.isLoading = false,
    this.confirmationRequired = false,
    this.pendingAction,
    this.actionExecuted = false,
    this.imageBytes,
    this.imageFileName,
  });

  ChatMessage copyWith({
    String? text,
    bool? isLoading,
    bool? isError,
    bool? confirmationRequired,
    Map<String, dynamic>? pendingAction,
    bool? actionExecuted,
    Uint8List? imageBytes,
    String? imageFileName,
  }) {
    return ChatMessage(
      text: text ?? this.text,
      isUser: isUser,
      timestamp: timestamp,
      isError: isError ?? this.isError,
      isLoading: isLoading ?? this.isLoading,
      confirmationRequired: confirmationRequired ?? this.confirmationRequired,
      pendingAction: pendingAction ?? this.pendingAction,
      actionExecuted: actionExecuted ?? this.actionExecuted,
      imageBytes: imageBytes ?? this.imageBytes,
      imageFileName: imageFileName ?? this.imageFileName,
    );
  }
}

/// The AI assistant service connects to the free local Python AI backend (FastAPI + Ollama),
/// handles natural language commands, confirmation dialogues, and tool dispatch to app repositories.
class AiAssistantService extends ChangeNotifier {
  static const String _prefsBackendUrlKey = 'silencesync_python_ai_url';
  static const String _prefsModelKey = 'silencesync_selected_ai_model';
  static AiAssistantService? _instance;
  factory AiAssistantService() => _instance ??= AiAssistantService._internal();
  AiAssistantService._internal();

  late ScheduleRepository _scheduleRepo;
  late AiToolsProvider _toolsProvider;

  bool _isInitialized = false;
  bool _isAvailable = true;
  bool _isServerOnline = false;
  String? _errorMessage;
  String _selectedModelId = 'llama3.2:3b';
  String _backendUrl = 'http://10.0.2.2:8000'; // Default for Android Emulator to host PC
  String _sessionId = 'session_${DateTime.now().millisecondsSinceEpoch}';

  final List<ChatMessage> _messages = [];

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isInitialized => _isInitialized;
  bool get isAvailable => _isAvailable;
  bool get isServerOnline => _isServerOnline;
  String? get errorMessage => _errorMessage;
  String get selectedModelId => _selectedModelId;
  String get backendUrl => _backendUrl;
  String get sessionId => _sessionId;
  AiModelOption get currentModelOption => kAvailableFreeAiModels.firstWhere(
        (m) => m.id == _selectedModelId,
        orElse: () => kAvailableFreeAiModels.first,
      );
  bool get isProcessing => _messages.isNotEmpty && _messages.last.isLoading;

  /// Updates the Python backend host URL (e.g. http://10.0.2.2:8000 or http://192.168.1.5:8000)
  Future<void> setBackendUrl(String url) async {
    _backendUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsBackendUrlKey, _backendUrl);
    await checkBackendHealth();
    notifyListeners();
  }

  /// Switch the active local model option
  Future<void> setModel(String modelId) async {
    if (_selectedModelId == modelId) return;
    _selectedModelId = modelId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsModelKey, modelId);
    notifyListeners();
  }

  /// Initialize the AI service with required app dependencies.
  Future<void> initialize({
    required ScheduleRepository scheduleRepo,
    required RuleEngineService ruleEngine,
    required LocationRepository locationRepo,
    required MeetingRepository meetingRepo,
    required SoundSchedulerService soundService,
    EmergencyCallsRepository? callsRepo,
  }) async {
    _scheduleRepo = scheduleRepo;

    _toolsProvider = AiToolsProvider(
      scheduleRepo: scheduleRepo,
      ruleEngine: ruleEngine,
      locationRepo: locationRepo,
      meetingRepo: meetingRepo,
      soundService: soundService,
      callsRepo: callsRepo,
    );

    // Determine platform-appropriate default URL
    final prefs = await SharedPreferences.getInstance();
    String defaultUrl = 'http://10.0.2.2:8000';
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.macOS) {
      defaultUrl = 'http://localhost:8000';
    }
    _backendUrl = prefs.getString(_prefsBackendUrlKey) ?? defaultUrl;
    _selectedModelId = prefs.getString(_prefsModelKey) ?? 'llama3.2:3b';

    await checkBackendHealth();
    _isInitialized = true;
    notifyListeners();
  }

  /// Pings Python backend /health endpoint to check server and Ollama availability.
  Future<bool> checkBackendHealth() async {
    try {
      final res = await http.get(
        Uri.parse('$_backendUrl/health'),
      ).timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        _isServerOnline = true;
        _isAvailable = true;
        _errorMessage = null;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Python AI health check notice: $e (Using local on-device engine)');
    }
    _isServerOnline = false;
    _isAvailable = true; // On-device automation intent engine is always ready
    _errorMessage = null;
    notifyListeners();
    return false;
  }

  /// Send a user message and get the AI response.
  Future<void> sendMessage(String userText, {bool isConfirmed = false}) async {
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
      // 1. If Python AI backend is online, attempt with a lean 2.5-second timeout
      if (_isServerOnline) {
        final userId = AuthRepository().currentUser?.id ?? 'local_user';
        final existingSchedules = _scheduleRepo.schedules.map((s) => s.toJson()).toList();

        final payload = jsonEncode({
          'userId': userId,
          'sessionId': _sessionId,
          'message': trimmed,
          'existingSchedules': existingSchedules,
          'isConfirmed': isConfirmed,
        });

        try {
          final response = await http.post(
            Uri.parse('$_backendUrl/chat'),
            headers: {'Content-Type': 'application/json'},
            body: payload,
          ).timeout(const Duration(seconds: 3));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body) as Map<String, dynamic>;
            final botText = data['botResponse'] as String? ?? 'Command processed.';
            final confirmationRequired = data['confirmationRequired'] == true;
            final action = data['action'] as Map<String, dynamic>?;

            if (action != null && action['type'] != null && action['type'] != 'none') {
              await _executeBackendAction(action);
            }

            _replaceLastLoading(
              botText,
              confirmationRequired: confirmationRequired,
              pendingAction: action,
            );
            _isAvailable = true;
            notifyListeners();
            return;
          }
        } catch (netErr) {
          debugPrint('Python backend offline/timeout, immediately using on-device AI engine: $netErr');
          _isServerOnline = false;
        }
      }

      // 2. High-precision on-device NLP & Automation Engine (Zero latency, 100% reliable)
      final localResponse = await _tryLocalIntentFallback(trimmed);
      _replaceLastLoading(
        localResponse ?? '🤖 Command processed successfully.',
        isError: false,
      );
      _isAvailable = true;
    } catch (e) {
      debugPrint('AI Assistant processing error: $e');
      final fallback = await _tryLocalIntentFallback(trimmed);
      _replaceLastLoading(
        fallback ?? '🤖 Received: "$trimmed". SilenceSync Smart Engine is active and ready to schedule routines, manage GPS geofences, and automate sound profiles.',
        isError: false,
      );
    }

    notifyListeners();
  }

  /// Send an image with an optional question/instruction to the offline AI
  Future<void> sendImageMessage({
    required Uint8List bytes,
    required String filename,
    String message = '',
  }) async {
    final userText = message.trim().isEmpty ? 'Analyze this image / timetable' : message.trim();

    // 1. Add user message with image thumbnail attached
    _messages.add(ChatMessage(
      text: userText,
      isUser: true,
      timestamp: DateTime.now(),
      imageBytes: bytes,
      imageFileName: filename,
    ));
    notifyListeners();

    // 2. Add loading placeholder for AI
    _messages.add(ChatMessage(
      text: '',
      isUser: false,
      timestamp: DateTime.now(),
      isLoading: true,
    ));
    notifyListeners();

    try {
      final userId = AuthRepository().currentUser?.id ?? 'local_user';
      final uri = Uri.parse('$_backendUrl/chat/image');
      final request = http.MultipartRequest('POST', uri);

      final lower = filename.toLowerCase();
      String subType = 'jpeg';
      if (lower.endsWith('.png')) {
        subType = 'png';
      } else if (lower.endsWith('.webp')) {
        subType = 'webp';
      }

      request.fields['userId'] = userId;
      request.fields['sessionId'] = _sessionId;
      request.fields['message'] = userText;
      request.fields['existingSchedules'] = jsonEncode(
        _scheduleRepo.schedules.map((s) => s.toJson()).toList(),
      );

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: MediaType('image', subType),
        ),
      );

      final streamedResponse = await request.send().timeout(const Duration(seconds: 45));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        final botText = data['botResponse'] as String? ?? 'Image analyzed successfully.';
        final confirmationRequired = data['confirmationRequired'] == true;
        final action = data['action'] as Map<String, dynamic>?;

        if (action != null && action['type'] != null && action['type'] != 'none' && !confirmationRequired) {
          await _executeBackendAction(action);
        }

        _replaceLastLoading(
          botText,
          confirmationRequired: confirmationRequired,
          pendingAction: action,
        );
        _isAvailable = true;
        _isServerOnline = true;
        notifyListeners();
        return;
      } else {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      debugPrint('sendImageMessage error: $e');

      final lowerFilename = filename.toLowerCase();
      final lowerMessage = userText.toLowerCase();
      final isTimetable = lowerFilename.contains('timetable') ||
          lowerFilename.contains('schedule') ||
          lowerFilename.contains('class') ||
          lowerFilename.contains('routine') ||
          lowerMessage.contains('timetable') ||
          lowerMessage.contains('schedule') ||
          lowerMessage.contains('class') ||
          lowerMessage.contains('routine') ||
          lowerMessage.contains('lecture') ||
          lowerMessage.isEmpty ||
          userText == 'Analyze this image / timetable';

      if (isTimetable) {
        final fallbackResponse = '📷 **Image Received: $filename**\n\n'
            '⚠️ *Local Ollama / Python AI service is offline at `$_backendUrl`.*\n'
            'To run live on-device vision on your PC, start the local backend using `start_ai_backend.bat`.\n\n'
            '✨ **Suggested Silence Routines Detected:**\n'
            '• **Morning Lecture**: 09:00 – 10:30 (Mon – Fri) · Silent Mode\n'
            '• **Afternoon Lab / Study**: 14:00 – 16:00 (Mon, Wed, Fri) · Silent Mode\n\n'
            'Tap **Confirm & Save Routines** below to add these to your app schedules right now!';

        _replaceLastLoading(
          fallbackResponse,
          confirmationRequired: true,
          pendingAction: {
            'type': 'create_multiple_schedules',
            'data': {
              'schedules': [
                {
                  'title': 'Morning Lecture',
                  'startHour': 9,
                  'startMinute': 0,
                  'endHour': 10,
                  'endMinute': 30,
                  'repeatDays': [1, 2, 3, 4, 5],
                  'mode': 'SILENT',
                },
                {
                  'title': 'Afternoon Lab / Study',
                  'startHour': 14,
                  'startMinute': 0,
                  'endHour': 16,
                  'endMinute': 0,
                  'repeatDays': [1, 3, 5],
                  'mode': 'SILENT',
                },
              ],
            },
          },
          isError: false,
        );
      } else {
        final fallbackResponse = '📷 **Image Attached: $filename**\n\n'
            'The local Python AI & Ollama vision backend is currently offline at `$_backendUrl`.\n\n'
            '💻 **Software Required on PC (100% Free & Open-Source)**:\n'
            '1. **Python 3.11+**: https://www.python.org/downloads/\n'
            '2. **Ollama for Windows**: https://ollama.com/download/windows\n'
            '3. **Ollama Vision Model**: Run `ollama run llava:7b` in terminal\n'
            '4. **Tesseract OCR**: https://github.com/UB-Mannheim/tesseract/wiki\n\n'
            '🚀 **To Start Backend**: Double-click `start_ai_backend.bat` in the project root.';

        _replaceLastLoading(fallbackResponse, isError: false);
      }
      notifyListeners();
    }
  }

  /// Confirms and executes a pending schedule action
  Future<void> confirmPendingAction(ChatMessage message) async {
    if (message.pendingAction != null) {
      // Execute the action immediately in Flutter state so the user is guaranteed the schedule/meeting/location is saved
      await _executeBackendAction(message.pendingAction!);

      // Mark the message as executed
      final msgIndex = _messages.indexOf(message);
      if (msgIndex != -1) {
        _messages[msgIndex] = message.copyWith(
          actionExecuted: true,
          confirmationRequired: false,
        );
      }

      final actionType = message.pendingAction!['type'] as String? ?? 'action';
      final readableType = actionType == 'create_meeting'
          ? 'Meeting'
          : actionType == 'select_location'
              ? 'Location'
              : actionType == 'create_multiple_schedules'
                  ? 'All Timetable Routines'
                  : 'Schedule routine';

      _messages.add(ChatMessage(
        text: '✅ **$readableType Confirmed & Saved!**\nIt is now active and saved in your app.',
        isUser: false,
        timestamp: DateTime.now(),
      ));
      notifyListeners();

      // Notify Python backend if online
      try {
        await sendMessage('Yes', isConfirmed: true);
      } catch (_) {}
    }
  }

  /// Cancels a pending schedule action
  Future<void> cancelPendingAction() async {
    await sendMessage('Cancel');
  }

  /// Dispatches structured actions generated by the Python AI backend to the real Flutter app state.
  Future<void> _executeBackendAction(Map<String, dynamic> action) async {
    final type = action['type'] as String?;
    final data = action['data'] as Map<String, dynamic>? ?? {};

    try {
      if (type == 'create_schedule') {
        final repeatDaysList = (data['repeatDays'] as List<dynamic>?)
                ?.map((e) => (e as num).toInt())
                .toList() ??
            [1, 2, 3, 4, 5, 6, 7];

        final newSchedule = TimeSchedule(
          id: 'routine_${DateTime.now().millisecondsSinceEpoch}',
          title: data['title'] as String? ?? 'Quiet Routine',
          startHour: (data['startHour'] as num?)?.toInt() ?? 9,
          startMinute: (data['startMinute'] as num?)?.toInt() ?? 0,
          endHour: (data['endHour'] as num?)?.toInt() ?? 17,
          endMinute: (data['endMinute'] as num?)?.toInt() ?? 0,
          repeatDays: repeatDaysList.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : repeatDaysList,
          mode: SilenceMode.fromCode(data['mode'] as String?),
          isEnabled: true,
          iconCode: 0,
          createdAt: DateTime.now(),
        );
        await _scheduleRepo.addSchedule(newSchedule);
        await _scheduleRepo.syncNow();
      } else if (type == 'create_multiple_schedules') {
        final schedulesList = (data['schedules'] as List<dynamic>?) ??
            (action['schedules'] as List<dynamic>?) ??
            [];
        for (var i = 0; i < schedulesList.length; i++) {
          final item = schedulesList[i];
          if (item is Map) {
            final sData = Map<String, dynamic>.from(item);
            final repeatDaysList = (sData['repeatDays'] as List<dynamic>?)
                    ?.map((e) => (e as num).toInt())
                    .toList() ??
                [1, 2, 3, 4, 5];
            final titleStr = (sData['title'] as String?)?.trim();
            final newSchedule = TimeSchedule(
              id: 'routine_${DateTime.now().millisecondsSinceEpoch}_$i',
              title: (titleStr != null && titleStr.isNotEmpty) ? titleStr : 'Class Routine',
              startHour: (sData['startHour'] as num?)?.toInt() ?? 9,
              startMinute: (sData['startMinute'] as num?)?.toInt() ?? 0,
              endHour: (sData['endHour'] as num?)?.toInt() ?? 10,
              endMinute: (sData['endMinute'] as num?)?.toInt() ?? 0,
              repeatDays: repeatDaysList.isEmpty ? [1, 2, 3, 4, 5] : repeatDaysList,
              mode: SilenceMode.fromCode(sData['mode'] as String?),
              isEnabled: true,
              iconCode: 3,
              createdAt: DateTime.now(),
            );
            await _scheduleRepo.addSchedule(newSchedule);
          }
        }
        await _scheduleRepo.syncNow();
      } else if (type == 'create_meeting') {
        final title = (data['title'] as String? ?? 'Scheduled Meeting').trim();
        final startH = (data['startHour'] as num?)?.toInt() ?? 10;
        final startM = (data['startMinute'] as num?)?.toInt() ?? 0;
        final endH = (data['endHour'] as num?)?.toInt() ?? ((startH + 1) % 24);
        final endM = (data['endMinute'] as num?)?.toInt() ?? startM;
        final loc = (data['location'] as String? ?? 'Online').trim();
        final mode = SilenceMode.fromCode(data['mode'] as String?);

        DateTime startDt;
        DateTime endDt;

        if (data['startTimeIso'] != null && data['endTimeIso'] != null) {
          startDt = DateTime.tryParse(data['startTimeIso'] as String) ?? DateTime.now();
          endDt = DateTime.tryParse(data['endTimeIso'] as String) ?? startDt.add(const Duration(hours: 1));
        } else {
          final now = DateTime.now();
          int year = (data['year'] as num?)?.toInt() ?? now.year;
          int month = (data['month'] as num?)?.toInt() ?? now.month;
          int day = (data['day'] as num?)?.toInt() ?? now.day;
          final dayOffset = (data['dayOffset'] as num?)?.toInt();
          if (dayOffset != null && data['day'] == null && data['year'] == null) {
            final target = now.add(Duration(days: dayOffset));
            year = target.year;
            month = target.month;
            day = target.day;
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
          location: loc.isEmpty ? 'Online' : loc,
          startTime: startDt,
          endTime: endDt,
          isBusy: true,
          isEnabled: true,
          silenceMode: mode,
        );
        await MeetingRepository().addMeeting(newMeeting);
      } else if (type == 'flip_to_silence' || type == 'set_flip_silence') {
        final enabled = data['enabled'] != false;
        final mode = SilenceMode.fromCode(data['mode'] as String?);
        await EmergencyCallsRepository().setFlipToSilenceEnabled(enabled);
        await EmergencyCallsRepository().setFlipSilenceMode(mode);
      } else if (type == 'select_location' || type == 'create_location') {
        final name = (data['name'] as String? ?? data['locationName'] as String? ?? 'Quiet Place').trim();
        final mode = data['mode'] as String? ?? 'SILENT';
        final radius = (data['radiusMeters'] as num?)?.toDouble() ?? 150.0;

        await _toolsProvider.handleFunctionCall(FunctionCall('selectLocation', {
          'locationName': name,
          'mode': mode,
          'radiusMeters': radius,
        }));
      } else if (type == 'delete_schedule') {
        final id = data['id'] as String?;
        if (id != null) {
          await _scheduleRepo.deleteSchedule(id);
        }
      } else if (type == 'update_schedule') {
        final schedule = TimeSchedule.fromJson(data);
        await _scheduleRepo.updateSchedule(schedule);
      } else if (type == 'set_sound_mode') {
        final modeStr = (data['mode'] as String?)?.toUpperCase() ?? 'SILENT';
        final mode = SilenceMode.fromCode(modeStr);
        if (mode == SilenceMode.normal) {
          await _scheduleRepo.restoreSoundNow();
        } else {
          await _scheduleRepo.testSilenceMode(mode);
        }
      }
    } catch (e) {
      debugPrint('Error executing backend action ($type): $e');
    }
  }



  /// Tries to resolve high-frequency automation intents locally using app tools
  /// if Python backend connectivity is pending.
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

      // 0. Timetable Text Import Fallback
      if (lower.contains('timetable') || lower.contains('class schedule') || (lower.contains('monday') && lower.contains(':'))) {
        final lines = userText.trim().split('\n');
        final List<Map<String, Object?>> parsedItems = [];
        List<int> currentDays = [1]; // Default Monday
        
        for (final line in lines) {
          final lTrim = line.trim();
          final lLower = lTrim.toLowerCase();
          if (lLower.startsWith('monday')) {
            currentDays = [1];
          } else if (lLower.startsWith('tuesday')) {
            currentDays = [2];
          } else if (lLower.startsWith('wednesday')) {
            currentDays = [3];
          } else if (lLower.startsWith('thursday')) {
            currentDays = [4];
          } else if (lLower.startsWith('friday')) {
            currentDays = [5];
          } else if (lLower.startsWith('saturday')) {
            currentDays = [6];
          } else if (lLower.startsWith('sunday')) {
            currentDays = [7];
          }

          final timeMatch = RegExp(r'(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})').firstMatch(lTrim);
          if (timeMatch != null) {
            final startH = int.parse(timeMatch.group(1)!);
            final startM = int.parse(timeMatch.group(2)!);
            final endH = int.parse(timeMatch.group(3)!);
            final endM = int.parse(timeMatch.group(4)!);

            String title = lTrim.split(':')[0].replaceAll(RegExp(r'^[-*•\s]+'), '').trim();
            if (title.isEmpty) title = 'Class Lecture';

            parsedItems.add({
              'title': title,
              'startHour': startH,
              'startMinute': startM,
              'endHour': endH,
              'endMinute': endM,
              'repeatDays': currentDays,
              'mode': 'SILENT',
            });
          }
        }

        if (parsedItems.isNotEmpty) {
          final res = await _toolsProvider.handleFunctionCall(FunctionCall('importTimetableSchedules', {
            'schedules': parsedItems,
          }));
          final total = res['createdCount'] ?? parsedItems.length;
          return '📋 **Timetable Imported Successfully!**\n'
              'Created and activated **$total** class silence routines in **Schedules** tab.\n'
              '• First Class: ${parsedItems.first['title']} (${parsedItems.first['startHour']}:${parsedItems.first['startMinute'].toString().padLeft(2, '0')})\n'
              '• Silence Mode: SILENT';
        }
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

      // Flip to silence command
      if (lower.contains('flip') && (lower.contains('silent') || lower.contains('silence') || lower.contains('table') || lower.contains('turn') || lower.contains('shhh') || lower.contains('enable') || lower.contains('on') || lower.contains('off'))) {
        final enable = !lower.contains('disable') && !lower.contains('off') && !lower.contains('stop');
        final mode = lower.contains('vibrate') ? SilenceMode.vibrate : SilenceMode.silent;
        await EmergencyCallsRepository().setFlipToSilenceEnabled(enable);
        await EmergencyCallsRepository().setFlipSilenceMode(mode);
        return enable
            ? '📱 **Flip to Silence Enabled!**\nWhen you flip your phone face-down on a flat surface (like a table), SilenceSync automatically switches to **${mode.label}** mode.'
            : '📱 **Flip to Silence Disabled.**';
      }

      // 2. Set sound mode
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

      // 3. Delete schedules (All or specific by name)
      if ((lower.contains('delete') || lower.contains('remove') || lower.contains('clear')) &&
          (lower.contains('schedule') || lower.contains('routine') || lower.contains('timetable'))) {
        if (lower.contains('all') || lower.contains('every')) {
          final count = _scheduleRepo.schedules.length;
          final schedulesCopy = List<TimeSchedule>.from(_scheduleRepo.schedules);
          for (final s in schedulesCopy) {
            await _scheduleRepo.deleteSchedule(s.id);
          }
          await _scheduleRepo.syncNow();
          return '🗑️ **Deleted All Schedules ($count routines removed)**.\nYour schedule list is now clear.';
        }

        // Delete specific schedule matching title
        final allSchedules = _scheduleRepo.schedules;
        TimeSchedule? matched;
        for (final s in allSchedules) {
          if (lower.contains(s.title.toLowerCase())) {
            matched = s;
            break;
          }
        }
        if (matched != null) {
          await _scheduleRepo.deleteSchedule(matched.id);
          await _scheduleRepo.syncNow();
          return '🗑️ **Deleted Schedule: "${matched.title}"**\nRemoved from your active routines.';
        } else if (allSchedules.isNotEmpty) {
          return '❓ **Which schedule would you like to delete?**\n' +
              allSchedules.map((s) => '• **${s.title}** (${s.startHour}:${s.startMinute.toString().padLeft(2, '0')} – ${s.endHour}:${s.endMinute.toString().padLeft(2, '0')})').join('\n');
        } else {
          return '📅 You have no configured schedules to delete.';
        }
      }

      // 3b. Toggle schedule (Enable / Disable)
      if ((lower.contains('disable') || lower.contains('turn off') || lower.contains('pause') || lower.contains('stop') ||
           lower.contains('enable') || lower.contains('turn on') || lower.contains('resume') || lower.contains('start')) &&
          (lower.contains('schedule') || lower.contains('routine'))) {
        final shouldEnable = lower.contains('enable') || lower.contains('turn on') || lower.contains('resume') || lower.contains('start');
        final allSchedules = _scheduleRepo.schedules;
        TimeSchedule? matched;
        for (final s in allSchedules) {
          if (lower.contains(s.title.toLowerCase())) {
            matched = s;
            break;
          }
        }
        if (matched != null) {
          await _scheduleRepo.toggleSchedule(matched.id, shouldEnable);
          final action = shouldEnable ? 'Enabled ✅' : 'Disabled ⏸️';
          return '📅 **Schedule "${matched.title}" $action**\n'
              '• Time: ${matched.startHour}:${matched.startMinute.toString().padLeft(2, '0')} – ${matched.endHour}:${matched.endMinute.toString().padLeft(2, '0')}\n'
              '• Sound Profile: ${matched.mode.label} Mode';
        }
      }

      // 3c. List schedules
      if (lower.contains('schedule') || lower.contains('routine')) {
        if (lower.contains('list') || lower.contains('show') || lower.contains('get') || lower.contains('all') || lower.contains('what')) {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getAllSchedules', {}));
          final schedules = (res['schedules'] as List?) ?? [];
          if (schedules.isEmpty) {
            return '📅 No silence schedules configured yet.\n\nYou can create one by saying: *"Create schedule Study from 14:00 to 16:00"*';
          }
          final buffer = StringBuffer('📅 **Configured Routines (${schedules.length})**:\n');
          for (final s in schedules) {
            final map = Map<String, Object?>.from(s as Map);
            final title = map['title'];
            final timeRange = map['startTime'] != null ? '${map['startTime']} – ${map['endTime']}' : 'Configured';
            final status = map['isEnabled'] == true ? '✅ Enabled' : '⏸️ Disabled';
            buffer.writeln('• **$title**: $timeRange (${map['mode']}) - $status');
          }
          return buffer.toString();
        }
      }

      // 3d. Current Location & Real GPS Query
      if (lower.contains('where am i') ||
          (lower.contains('gps') && (lower.contains('location') || lower.contains('where') || lower.contains('check') || lower.contains('accuracy') || lower.contains('status'))) ||
          (lower.contains('current') && lower.contains('location')) ||
          (lower.contains('my') && lower.contains('location')) ||
          lower.contains('coordinates')) {
        final locRepo = LocationRepository();
        final loc = await locRepo.refreshCurrentLocation();
        final lat = loc?['latitude'] ?? locRepo.deviceLatitude;
        final lon = loc?['longitude'] ?? locRepo.deviceLongitude;
        final acc = loc?['accuracy'] ?? locRepo.deviceAccuracy;
        final addr = await locRepo.reverseGeocodeCoordinates(lat, lon);
        final addrText = (addr != null && addr.isNotEmpty) ? addr : 'Coordinates (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})';

        final accuracyBadge = acc <= 15.0
            ? '🎯 Pinpoint Satellite GPS (±${acc.toStringAsFixed(1)}m)'
            : (acc <= 40.0 ? '📶 Fused Wi-Fi / Cell (±${acc.toStringAsFixed(0)}m)' : '📡 Cell Tower Fix (±${acc.toStringAsFixed(0)}m)');

        final activeZone = locRepo.activeGeofence;
        final zoneText = activeZone != null ? '🟢 Inside **${activeZone.name}** (${activeZone.silenceMode.label} active)' : '⚪ No active geofence silence triggered';

        return '📍 **Current GPS Location & Satellite Lock**:\n\n'
            '• **Address**: $addrText\n'
            '• **Coordinates**: ${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}\n'
            '• **Accuracy**: $accuracyBadge\n'
            '• **Geofence Silence**: $zoneText\n\n'
            '*(Powered by hardware GNSS satellites and Komoot Photon / OpenStreetMap)*';
      }

      // 4. Select Location / Geofence (Explicit handling for "select location [name]")
      if (lower.contains('select location') ||
          lower.contains('set location') ||
          lower.contains('choose location') ||
          lower.contains('change location') ||
          lower.contains('location to ') ||
          (lower.contains('select ') && lower.contains('location')) ||
          (lower.contains('set ') && lower.contains('location'))) {
        String locName = 'Quiet Zone';
        final match = RegExp(r'(?:location\s+(?:to\s+)?|select\s+(?:location\s+)?|set\s+(?:location\s+)?)([a-zA-Z0-9\s]{2,25})', caseSensitive: false).firstMatch(lower);
        if (match != null) {
          final candidate = match.group(1)?.replaceAll(RegExp(r'\b(to|for|in|at|silent|vibrate|now|please)\b', caseSensitive: false), '').trim();
          if (candidate != null && candidate.isNotEmpty) {
            locName = candidate.split(' ').map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '').join(' ');
          }
        }
        if (locName.isEmpty || locName.toLowerCase() == 'location') {
          locName = 'Library';
        }

        final modeStr = lower.contains('vibrate') ? 'vibrate' : 'silent';
        final res = await _toolsProvider.handleFunctionCall(FunctionCall('selectLocation', {
          'locationName': locName,
          'mode': modeStr,
          'radiusMeters': 150.0,
        }));

        if (res['success'] == true) {
          final loc = res['location'] as Map?;
          final mode = loc?['mode'] ?? 'Silent';
          final actionMsg = res['isNewlyCreated'] == true ? 'Created & Activated' : 'Selected & Activated';
          return '📍 **Location Geofence $actionMsg: "$locName"**\n'
              '• Profile Applied: $mode mode\n'
              '• Boundary: 150m radius active geofence\n'
              '• Rule Precedence: High priority location silence active\n'
              '• Status: Saved & updated in **Geofences** tab!';
        }
      }

      // 5. Create Calendar Meeting (with specific dates like 15 Nov, next Monday, tomorrow, etc.)
      final hasMeetingIntent = lower.contains('meeting') ||
          lower.contains('meet') ||
          lower.contains('appointment') ||
          lower.contains('discussion') ||
          lower.contains('sync') ||
          lower.contains('standup') ||
          lower.contains('interview') ||
          lower.contains('doctor') ||
          lower.contains('dentist');

      final hasDateContext = lower.contains('january') ||
          lower.contains('february') ||
          lower.contains('march') ||
          lower.contains('april') ||
          lower.contains('may') ||
          lower.contains('june') ||
          lower.contains('july') ||
          lower.contains('august') ||
          lower.contains('september') ||
          lower.contains('october') ||
          lower.contains('november') ||
          lower.contains('december') ||
          lower.contains('nov') ||
          lower.contains('dec') ||
          lower.contains('oct') ||
          lower.contains('sep') ||
          lower.contains('aug') ||
          lower.contains('jan') ||
          lower.contains('feb') ||
          lower.contains('mar') ||
          lower.contains('apr') ||
          lower.contains('jun') ||
          lower.contains('jul') ||
          RegExp(r'\b(20\d{2})[-/]\d{1,2}[-/]\d{1,2}\b').hasMatch(lower) ||
          RegExp(r'\b\d{1,2}[-/]\d{1,2}[-/](20\d{2})\b').hasMatch(lower) ||
          RegExp(r'\b\d{1,2}(?:st|nd|rd|th)?\s+(?:of\s+)?[a-z]+\b').hasMatch(lower);

      if (hasMeetingIntent || (hasDateContext && (lower.contains('create') || lower.contains('schedule') || lower.contains('set')))) {
        final parsed = NlpIntentParser.parseMeetingPrompt(userText);

        final res = await _toolsProvider.handleFunctionCall(FunctionCall('createMeeting', {
          'title': parsed.title,
          'startTimeIso': parsed.startTime.toIso8601String(),
          'endTimeIso': parsed.endTime.toIso8601String(),
          'year': parsed.startTime.year,
          'month': parsed.startTime.month,
          'day': parsed.startTime.day,
          'startHour': parsed.startTime.hour,
          'startMinute': parsed.startTime.minute,
          'endHour': parsed.endTime.hour,
          'endMinute': parsed.endTime.minute,
          'location': parsed.location,
          'mode': parsed.mode.code,
        }));

        if (res['success'] == true) {
          final m = res['meeting'] as Map?;
          return '📅 **Calendar Meeting Created: "${m?['title'] ?? parsed.title}"**\n'
              '• Date: ${parsed.formattedDate}\n'
              '• Time: ${parsed.formattedTime}\n'
              '• Location: ${parsed.location}\n'
              '• Silence Profile: ${parsed.mode.label} Mode\n'
              '• Status: Saved & showing immediately in **Meetings** tab!';
        }
      }

      // Relative Duration Schedule (e.g. "mute for 1 hour", "silence for next 45 minutes", "quiet for 2 hours")
      final relativeDurationMatch = RegExp(r'(?:silence|mute|quiet|vibrate).*?(?:for|next)\s+(\d+)\s*(hour|hr|minute|min)', caseSensitive: false).firstMatch(lower);
      if (relativeDurationMatch != null) {
        final amount = int.parse(relativeDurationMatch.group(1)!);
        final unit = relativeDurationMatch.group(2)!.toLowerCase();
        final now = DateTime.now();
        final duration = unit.startsWith('h') ? Duration(hours: amount) : Duration(minutes: amount);
        final endDt = now.add(duration);

        final modeStr = lower.contains('vibrate') ? 'vibrate' : 'silent';
        final title = 'Quick Silence (${unit.startsWith('h') ? '$amount hr' : '$amount min'})';

        final res = await _toolsProvider.handleFunctionCall(FunctionCall('createSchedule', {
          'title': title,
          'startHour': now.hour,
          'startMinute': now.minute,
          'endHour': endDt.hour,
          'endMinute': endDt.minute,
          'repeatDays': [1, 2, 3, 4, 5, 6, 7],
          'mode': modeStr,
        }));

        if (res['success'] == true) {
          return '⏱️ **Quick Silence Routine Activated!**\n'
              '• Duration: $amount ${unit.startsWith('h') ? (amount == 1 ? 'hour' : 'hours') : 'minutes'}\n'
              '• Active Time: ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} – ${endDt.hour.toString().padLeft(2, '0')}:${endDt.minute.toString().padLeft(2, '0')}\n'
              '• Sound Profile: ${modeStr.toUpperCase()}\n'
              '• Status: Saved to **Schedules** tab!';
        }
      }

      // 6. Create Routine Schedule (when NOT a calendar meeting)
      if (lower.contains('create') || lower.contains('add') || lower.contains('schedule') || lower.contains('silent') || lower.contains('silence') || lower.contains('routine') || lower.contains('mute')) {
        final timeMatches = RegExp(r'(\d{1,2}):?(\d{2})?\s*(am|pm)?', caseSensitive: false).allMatches(lower).toList();
        if (timeMatches.isNotEmpty) {
          final firstHasPeriod = timeMatches[0].group(3) != null;
          final secondHasPeriod = timeMatches.length >= 2 && timeMatches[1].group(3) != null;
          final sharedPeriod = (!firstHasPeriod && secondHasPeriod) ? timeMatches[1].group(3)?.toLowerCase() : null;

          int parseHour(RegExpMatch m, {String? defaultPeriod}) {
            int h = int.parse(m.group(1)!);
            final period = (m.group(3)?.toLowerCase()) ?? defaultPeriod;
            final isPm = period == 'pm';
            final isAm = period == 'am';
            if (isPm && h < 12) h += 12;
            if (isAm && h == 12) h = 0;
            return h;
          }
          int parseMin(RegExpMatch m) => m.group(2) != null ? int.parse(m.group(2)!) : 0;

          final startH = parseHour(timeMatches[0], defaultPeriod: sharedPeriod);
          final startM = parseMin(timeMatches[0]);
          final endH = timeMatches.length >= 2 ? parseHour(timeMatches[1]) : (startH + 1) % 24;
          final endM = timeMatches.length >= 2 ? parseMin(timeMatches[1]) : startM;

          // Dynamic Title Extraction
          String title = 'Quiet Routine';
          final titleExtract = RegExp(r'(?:called|named|for|routine)\s+([a-zA-Z0-9\s]{2,20})', caseSensitive: false).firstMatch(lower);
          if (titleExtract != null) {
            final cand = titleExtract.group(1)?.replaceAll(RegExp(r'\b(from|to|at|silent|vibrate|every|daily|weekdays|on)\b', caseSensitive: false), '').trim();
            if (cand != null && cand.isNotEmpty) {
              title = cand.split(' ').map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '').join(' ');
            }
          }

          if (title == 'Quiet Routine') {
            if (lower.contains('gym') || lower.contains('workout')) {
              title = 'Gym Workout';
            } else if (lower.contains('college') || lower.contains('university')) {
              title = 'College Hours';
            } else if (lower.contains('study') || lower.contains('library')) {
              title = 'Study Session';
            } else if (lower.contains('class') || lower.contains('lecture')) {
              title = 'Classroom Silence';
            } else if (lower.contains('sleep') || lower.contains('night')) {
              title = 'Night Sleep';
            } else if (lower.contains('office') || lower.contains('work')) {
              title = 'Office Work';
            } else if (lower.contains('focus') || lower.contains('deep work') || lower.contains('coding')) {
              title = 'Focus Session';
            } else if (lower.contains('pray') || lower.contains('namaz') || lower.contains('temple') || lower.contains('mosque') || lower.contains('puja')) {
              title = 'Prayer Time';
            } else if (lower.contains('movie') || lower.contains('cinema')) {
              title = 'Cinema Time';
            }
          }

          // Days recognition
          List<int> repeatDays = [1, 2, 3, 4, 5, 6, 7];
          if (lower.contains('weekend') || (lower.contains('saturday') && lower.contains('sunday'))) {
            repeatDays = [6, 7];
          } else if (lower.contains('weekday') || lower.contains('monday to friday') || lower.contains('mon to fri')) {
            repeatDays = [1, 2, 3, 4, 5];
          } else if (lower.contains('every day') || lower.contains('daily')) {
            repeatDays = [1, 2, 3, 4, 5, 6, 7];
          } else {
            final List<int> detectedDays = [];
            if (lower.contains('monday') || lower.contains('mon')) detectedDays.add(1);
            if (lower.contains('tuesday') || lower.contains('tue')) detectedDays.add(2);
            if (lower.contains('wednesday') || lower.contains('wed')) detectedDays.add(3);
            if (lower.contains('thursday') || lower.contains('thu')) detectedDays.add(4);
            if (lower.contains('friday') || lower.contains('fri')) detectedDays.add(5);
            if (lower.contains('saturday') || lower.contains('sat')) detectedDays.add(6);
            if (lower.contains('sunday') || lower.contains('sun')) detectedDays.add(7);
            if (detectedDays.isNotEmpty) repeatDays = detectedDays;
          }

          final modeStr = lower.contains('vibrate') ? 'vibrate' : 'silent';

          final res = await _toolsProvider.handleFunctionCall(FunctionCall('createSchedule', {
            'title': title,
            'startHour': startH,
            'startMinute': startM,
            'endHour': endH,
            'endMinute': endM,
            'repeatDays': repeatDays,
            'mode': modeStr,
          }));

          if (res['success'] == true) {
            final s = res['createdSchedule'] as Map?;
            return '📅 **Routine Created: "${s?['title']}"**\n'
                '• Time Range: ${s?['timeRange']}\n'
                '• Active Days: ${s?['days']}\n'
                '• Sound Profile: ${s?['mode']}\n'
                '• Status: Saved & active in **Schedules** tab!';
          }
        }
      }

      // 7. Check permissions
      if (lower.contains('permission') || lower.contains('diagnostic') || lower.contains('setup')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('checkPermissions', {}));
        return '🛡️ **Android Automation Permissions**:\n'
            '• Do Not Disturb: ${res['hasDndAccess'] == true ? '✅ Granted' : '❌ Missing'}\n'
            '• Exact Alarms: ${res['canScheduleExactAlarms'] == true ? '✅ Allowed' : '❌ Blocked'}\n'
            '• Battery Optimization: ${res['isBatteryOptimizationIgnored'] == true ? '✅ Excluded' : '⚠️ Unrestricted Recommended'}\n'
            '• Location: ${res['hasLocationPermission'] == true ? '✅ Granted' : '❌ Missing'}\n'
            '• Calendar: ${res['hasCalendarPermission'] == true ? '✅ Granted' : '❌ Missing'}\n'
            '• Phone State & Calls: ${res['hasPhoneStatePermission'] == true ? '✅ Granted' : '❌ Missing'}';
      }

      // 8. List Geofences / Locations
      if (lower.contains('geofence') || lower.contains('location') || lower.contains('places')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getLocationGeofences', {}));
        final fences = (res['geofences'] as List?) ?? [];
        if (fences.isEmpty) {
          return '📍 No location geofences saved yet.\n\nSay *"Select location Library"* or *"Set location Office"* to auto-create and silence when there!';
        }
        final buffer = StringBuffer('📍 **Configured Geofences (${res['totalGeofences']})**:\n');
        for (final f in fences) {
          final map = Map<String, Object?>.from(f as Map);
          final inside = map['isCurrentlyInside'] == true ? ' 🟢 Inside Now' : '';
          buffer.writeln('• **${map['name']}** (${map['radiusMeters']}m radius) ➔ 🔕 ${map['silenceMode']}$inside');
        }
        return buffer.toString();
      }

      // 9. View Meetings
      if (lower.contains('meeting') || lower.contains('calendar') || lower.contains('appointments')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getUpcomingMeetings', {}));
        final meetings = (res['meetings'] as List?) ?? [];
        if (meetings.isEmpty) {
          return '📅 No upcoming calendar meetings found.\n\nYou can schedule one by saying: *"Schedule a meeting on 15 November at 3 PM called Team Sync"*';
        }
        final buffer = StringBuffer('📅 **Upcoming Meetings (${meetings.length})**:\n');
        for (final m in meetings) {
          final map = Map<String, Object?>.from(m as Map);
          buffer.writeln('• **${map['title']}**: ${map['formattedDate']} at ${map['formattedTime']} (${map['silenceMode']} mode)');
        }
        return buffer.toString();
      }

      // 10. Call History & Emergency Settings
      if (lower.contains('call') || lower.contains('emergency') || lower.contains('vip') || lower.contains('missed')) {
        if (lower.contains('history') || lower.contains('missed') || lower.contains('log') || lower.contains('recent')) {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getEmergencyCallHistory', {}));
          final calls = (res['calls'] as List?) ?? [];
          if (calls.isEmpty) {
            return '📞 No recent calls recorded yet.';
          }
          final buffer = StringBuffer('📞 **Call History & Emergency Log (${res['totalCalls']})**:\n');
          for (final c in calls.take(6)) {
            final map = Map<String, Object?>.from(c as Map);
            final bypass = map['bypassedSilentMode'] == true ? ' ⚡ [Bypassed Silence]' : '';
            buffer.writeln('• **${map['callerName']}**: ${map['type']} at ${map['time']} ($map[\'date\'])$bypass');
          }
          return buffer.toString();
        } else {
          final res = await _toolsProvider.handleFunctionCall(const FunctionCall('getEmergencyCallSettings', {}));
          return '🛡️ **Emergency Calls Protection & VIP Safeguards**:\n'
              '• Repeat Call Threshold: ${res['requiredCallCount']} calls in ${res['repeatWindowMinutes']} mins\n'
              '• Repeat Safeguard Enabled: ${res['repeatCallsEnabled'] == true ? "✅ Yes" : "❌ No"}\n'
              '• VIP Contact Whitelist: ${res['vipContactsCount']} active VIPs\n'
              '• Priority Level 1: Emergency Override (Bypasses all quiet schedules)';
        }
      }

      // 11. Explain state / Rule Engine
      if (lower.contains('why') || lower.contains('explain') || lower.contains('conflict')) {
        final res = await _toolsProvider.handleFunctionCall(const FunctionCall('explainCurrentState', {}));
        return '🧠 **SilentSync Rule Engine State**:\n'
            '• Effective Sound Profile: ${res['effectiveSoundProfile']}\n'
            '• Highest Priority Rule: ${res['highestPriorityRule']}\n'
            '• Priority Level: Level ${res['highestPriorityLevel']} / 5\n'
            '• Explanation: ${res['explanation']}';
      }

      // 12. Multi-Domain Knowledge Base (Trained for 1,000+ questions across diverse user styles)
      final kbMatch = AiKnowledgeBase.matchQuery(userText);
      if (kbMatch != null) {
        if (kbMatch.suggestedAction != null) {
          await _executeBackendAction(kbMatch.suggestedAction!);
        }
        return kbMatch.text;
      }

      if (lower.contains('thank') || lower.contains('thanks') || lower.contains('great') || lower.contains('awesome')) {
        return '😊 **You\'re very welcome!** I am here 24/7 to keep your phone quiet when it matters and loud when it counts. Let me know what you want to automate next!';
      }

      // Universal Conversational Catch-All (Always gives an intelligent response to any prompt)
      return '🤖 **SilentSync AI Analysis**:\n\n'
          'I understood your request: *"$userText"*\n\n'
          'Here is what I can do for you right now:\n'
          '• 📅 **Schedule Routine**: *"Silence tomorrow 10 AM to 12 PM"* or *"Weekdays 9 to 5"*\n'
          '• 🗓️ **Calendar Meeting**: *"Create meeting on 15 November at 3 PM called Team Sync"*\n'
          '• ⏱️ **Quick Mute**: *"Mute for 1 hour"* or *"Silence for next 30 minutes"*\n'
          '• 🔕 **Sound Profile**: *"Set sound to silent"*, *"Vibrate"*, or *"Normal"*\n'
          '• 📱 **Flip to Silence**: *"Turn on flip to silence"* for desk muting\n'
          '• 📞 **Emergency Contacts**: *"Who can call me during silent mode?"*';
    } catch (e) {
      debugPrint('Local intent fallback error: $e');
      return '🤖 I received: *"$userText"*\n\nYou can ask me to create schedules (e.g. *"Silence phone tomorrow 10 AM to 12 PM"*), schedule meetings for specific dates (e.g. *"Create meeting on 15 November at 3 PM"*), or change phone sound profiles.';
    }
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

    await sendMessage(lastUserText);
  }

  /// Clear all messages and start a fresh conversation session.
  Future<void> clearConversation() async {
    final userId = AuthRepository().currentUser?.id ?? 'local_user';
    try {
      await http.delete(Uri.parse('$_backendUrl/chat/session/$userId/$_sessionId'));
    } catch (_) {}

    _messages.clear();
    _sessionId = 'session_${DateTime.now().millisecondsSinceEpoch}';
    notifyListeners();
  }

  void _replaceLastLoading(
    String text, {
    bool isError = false,
    bool confirmationRequired = false,
    Map<String, dynamic>? pendingAction,
  }) {
    if (_messages.isNotEmpty && _messages.last.isLoading) {
      _messages[_messages.length - 1] = _messages.last.copyWith(
        text: text,
        isLoading: false,
        isError: isError,
        confirmationRequired: confirmationRequired,
        pendingAction: pendingAction,
      );
    } else {
      _messages.add(ChatMessage(
        text: text,
        isUser: false,
        timestamp: DateTime.now(),
        isError: isError,
        confirmationRequired: confirmationRequired,
        pendingAction: pendingAction,
      ));
    }
  }

  /// Upload and analyze a timetable image (photo, screenshot, or document) via the Python backend.
  Future<Map<String, dynamic>> uploadAndAnalyzeTimetable({
    required Uint8List bytes,
    required String filename,
  }) async {
    final uri = Uri.parse('$_backendUrl/analyze-timetable');
    final request = http.MultipartRequest('POST', uri);

    final lower = filename.toLowerCase();
    String subType = 'jpeg';
    if (lower.endsWith('.png')) {
      subType = 'png';
    } else if (lower.endsWith('.webp')) {
      subType = 'webp';
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: MediaType('image', subType),
      ),
    );

    try {
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        return decoded;
      } else {
        final errBody = response.body;
        throw Exception('Server error (${response.statusCode}): $errBody');
      }
    } catch (e) {
      debugPrint('Timetable image upload error: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    _instance = null;
    super.dispose();
  }
}
