import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/json_utils.dart';

enum ActivityType { sound, schedule, location, meeting, call }

class ActivityItem {
  final String id;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final ActivityType type;
  final String? statusLabel;

  const ActivityItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.type,
    this.statusLabel,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'timestamp': timestamp.toIso8601String(),
    'type': type.name,
    'statusLabel': statusLabel,
  };

  factory ActivityItem.fromJson(Map<String, dynamic> json) => ActivityItem(
    id: json['id'] as String,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    type: ActivityType.values.firstWhere(
      (e) => e.name == json['type'],
      orElse: () => ActivityType.sound,
    ),
    statusLabel: json['statusLabel'] as String?,
  );

  String get relativeTime {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays}d ago';
  }

  IconData get icon {
    switch (type) {
      case ActivityType.sound:
        return Icons.volume_up_rounded;
      case ActivityType.schedule:
        return Icons.alarm_rounded;
      case ActivityType.location:
        return Icons.place_rounded;
      case ActivityType.meeting:
        return Icons.calendar_today_rounded;
      case ActivityType.call:
        return Icons.phone_in_talk_rounded;
    }
  }

  Color get color {
    switch (type) {
      case ActivityType.sound:
        return const Color(0xFF2563EB);
      case ActivityType.schedule:
        return const Color(0xFF2563EB);
      case ActivityType.location:
        return const Color(0xFF16A34A);
      case ActivityType.meeting:
        return const Color(0xFF64748B);
      case ActivityType.call:
        return const Color(0xFFDC2626);
    }
  }
}

class ActivityService extends ChangeNotifier {
  static const String _prefsKey = 'silencesync_activity_history';
  static final ActivityService _instance = ActivityService._internal();
  factory ActivityService() => _instance;
  static ActivityService get instance => _instance;
  ActivityService._internal();

  List<ActivityItem> _activities = [];
  bool _initialized = false;

  List<ActivityItem> get activities => List.unmodifiable(_activities);

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_prefsKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<dynamic> list = await decodeJsonAsync(jsonStr) as List<dynamic>;
        final loaded = list.map((e) => ActivityItem.fromJson(e as Map<String, dynamic>)).toList();
        // Remove legacy sample activities
        _activities = loaded.where((a) => !const {'act_1', 'act_2', 'act_3', 'act_4', 'act_5'}.contains(a.id)).toList();
        notifyListeners();
        if (_activities.length != loaded.length) {
          await _persist();
        }
      } else {
        _activities = [];
        await _persist();
      }
    } catch (_) {
      _activities = [];
    }
    _initialized = true;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_activities.map((e) => e.toJson()).toList());
      await prefs.setString(_prefsKey, jsonStr);
    } catch (_) {}
  }

  Future<void> logActivity({
    required String title,
    required String subtitle,
    required ActivityType type,
    String? statusLabel,
  }) async {
    final item = ActivityItem(
      id: 'act_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      subtitle: subtitle,
      timestamp: DateTime.now(),
      type: type,
      statusLabel: statusLabel,
    );
    _activities.insert(0, item);
    if (_activities.length > 50) {
      _activities = _activities.sublist(0, 50);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> clearAll() async {
    _activities.clear();
    notifyListeners();
    await _persist();
  }
}
