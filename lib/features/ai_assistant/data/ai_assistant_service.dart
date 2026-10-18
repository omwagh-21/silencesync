import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_ai/firebase_ai.dart';

import 'package:silencesync/features/time_rules/data/schedule_repository.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/location/data/location_repository.dart';
import 'package:silencesync/features/meetings/data/meeting_repository.dart';
import 'package:silencesync/core/services/sound_scheduler_service.dart';
import 'ai_tools_provider.dart';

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
  static AiAssistantService? _instance;
  factory AiAssistantService() => _instance ??= AiAssistantService._internal();
  AiAssistantService._internal();

  late AiToolsProvider _toolsProvider;
  ChatSession? _chatSession;
  GenerativeModel? _model;
  bool _isInitialized = false;
  bool _isAvailable = false;
  String? _errorMessage;

  final List<ChatMessage> _messages = [];

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isInitialized => _isInitialized;
  bool get isAvailable => _isAvailable;
  String? get errorMessage => _errorMessage;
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
- Explain why the phone is in its current state using real rule-engine decisions.
- Diagnose automation conflicts or issues using live app data.

Strict Guidelines:
1. ALWAYS use your provided tools to inspect actual device and app state before answering. NEVER hallucinate or invent status.
2. When creating schedules, extract title, startHour, startMinute, endHour, endMinute, repeatDays, and mode. If critical information is missing, ask the user for clarification.
3. When performing an action (like changing sound mode or creating a schedule), report the verified outcome from the tool.
4. Explain the rule priority hierarchy when diagnosing conflicts: Emergency Call (Level 1) > Manual Override (Level 2) > Meeting (Level 3) > Geofence (Level 4) > Schedule (Level 5).
5. Be concise, polite, and action-oriented. Keep responses clear and easy to read on mobile screens.
''';

  /// Initialize the AI service with all required app dependencies.
  Future<void> initialize({
    required ScheduleRepository scheduleRepo,
    required RuleEngineService ruleEngine,
    required LocationRepository locationRepo,
    required MeetingRepository meetingRepo,
    required SoundSchedulerService soundService,
  }) async {
    if (_isInitialized) return;

    _toolsProvider = AiToolsProvider(
      scheduleRepo: scheduleRepo,
      ruleEngine: ruleEngine,
      locationRepo: locationRepo,
      meetingRepo: meetingRepo,
      soundService: soundService,
    );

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
        model: 'gemini-2.0-flash',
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
            model: 'gemini-2.0-flash',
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
      _replaceLastLoading(
        _parseError(e),
        isError: true,
      );
    }

    notifyListeners();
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
          'The AI assistant requires an active internet connection to process queries. '
          'All local routines, geofences, and manual sound controls continue working offline.';
    }

    if (msg.contains('permission') || msg.contains('unauthenticated') || msg.contains('api_key') || msg.contains('app_check')) {
      return '🔑 Firebase AI Logic configuration check: '
          'Ensure the Gemini Developer API is enabled in your Firebase console under AI Logic. '
          'No paid billing plan is required.';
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
