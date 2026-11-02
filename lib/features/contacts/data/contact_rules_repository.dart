import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../calls/data/emergency_calls_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../domain/models/contact_rule.dart';

class ContactRulesRepository extends ChangeNotifier {
  static const String _prefsKey = 'silencesync_contact_rules';
  static final ContactRulesRepository _instance = ContactRulesRepository._internal();
  factory ContactRulesRepository() => _instance;
  ContactRulesRepository._internal();

  final ActivityService _activityService = ActivityService();
  final SoundSchedulerService _soundService = SoundSchedulerService();
  List<ContactRule> _rules = [];
  bool _isInitialized = false;

  List<ContactRule> get rules => List.unmodifiable(_rules);

  Future<bool> isContactsPermissionGranted() => _soundService.isContactsPermissionGranted();
  Future<bool> requestContactsPermission() => _soundService.requestContactsPermission();
  Future<Map<String, String>?> pickContactFromDevice() => _soundService.pickContactFromDevice();

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_prefsKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<dynamic> list = jsonDecode(jsonStr);
        _rules = list.map((e) => ContactRule.fromJson(e as Map<String, dynamic>)).toList();
      } else {
        _rules = _defaultContactRules();
        await _persist();
      }
    } catch (e) {
      debugPrint('Error initializing ContactRulesRepository: $e');
      _rules = _defaultContactRules();
    }

    notifyListeners();
  }

  List<ContactRule> _defaultContactRules() {
    return [
      const ContactRule(
        id: 'contact_rule_1',
        contactName: 'Alex Turner (Work)',
        phoneNumber: '+1 (555) 678-1234',
        soundMode: SilenceMode.vibrate,
        activeDays: [1, 2, 3, 4, 5],
        startHour: 9,
        startMinute: 0,
        endHour: 18,
        endMinute: 0,
        isAllDay: false,
        isEnabled: true,
        note: 'Vibrate during office hours only',
      ),
      const ContactRule(
        id: 'contact_rule_2',
        contactName: 'Study Group Lead',
        phoneNumber: '+1 (555) 321-4321',
        soundMode: SilenceMode.silent,
        activeDays: [],
        isAllDay: true,
        isEnabled: true,
        note: 'Always mute incoming calls from study group lead',
      ),
    ];
  }

  ContactRule? findMatchingRule(String incomingNumber) {
    final normalizedIncoming = EmergencyCallsRepository.normalizeNumber(incomingNumber);
    if (normalizedIncoming.isEmpty) return null;

    for (final rule in _rules) {
      if (!rule.isEnabled) continue;
      final normalizedRuleNumber = EmergencyCallsRepository.normalizeNumber(rule.phoneNumber);
      if (normalizedRuleNumber.isEmpty) continue;

      final isMatch = normalizedIncoming == normalizedRuleNumber ||
          (normalizedIncoming.length >= 7 && normalizedRuleNumber.endsWith(normalizedIncoming)) ||
          (normalizedRuleNumber.length >= 7 && normalizedIncoming.endsWith(normalizedRuleNumber));

      if (isMatch && rule.isCurrentlyActive()) {
        return rule;
      }
    }
    return null;
  }

  Future<void> addRule(ContactRule rule) async {
    _rules.insert(0, rule);
    notifyListeners();
    await _persist();
    await _activityService.logActivity(
      title: 'Contact Rule Added: ${rule.contactName}',
      subtitle: '${rule.soundMode.label} mode · ${rule.formattedTimeRange}',
      type: ActivityType.call,
      statusLabel: rule.soundMode.label.toUpperCase(),
    );
  }

  Future<void> updateRule(ContactRule rule) async {
    final index = _rules.indexWhere((r) => r.id == rule.id);
    if (index != -1) {
      _rules[index] = rule;
      notifyListeners();
      await _persist();
      await _activityService.logActivity(
        title: 'Contact Rule Updated: ${rule.contactName}',
        subtitle: '${rule.soundMode.label} mode · ${rule.formattedTimeRange}',
        type: ActivityType.call,
        statusLabel: 'UPDATED',
      );
    }
  }

  Future<void> toggleRule(String id, bool enabled) async {
    final index = _rules.indexWhere((r) => r.id == id);
    if (index != -1) {
      final updated = _rules[index].copyWith(isEnabled: enabled);
      _rules[index] = updated;
      notifyListeners();
      await _persist();
      await _activityService.logActivity(
        title: '${enabled ? "Enabled" : "Disabled"} Contact Rule: ${updated.contactName}',
        subtitle: enabled ? 'Active: ${updated.formattedTimeRange}' : 'Rule paused.',
        type: ActivityType.call,
        statusLabel: enabled ? 'ACTIVE' : 'MUTED',
      );
    }
  }

  Future<void> deleteRule(String id) async {
    final target = _rules.firstWhere(
      (r) => r.id == id,
      orElse: () => const ContactRule(id: '', contactName: 'Rule', phoneNumber: ''),
    );
    _rules.removeWhere((r) => r.id == id);
    notifyListeners();
    await _persist();
    await _activityService.logActivity(
      title: 'Contact Rule Removed: ${target.contactName}',
      subtitle: 'Rule removed from custom contact behavior list.',
      type: ActivityType.call,
      statusLabel: 'REMOVED',
    );
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_rules.map((r) => r.toJson()).toList());
      await prefs.setString(_prefsKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving contact rules: $e');
    }
  }
}
