import 'package:flutter/material.dart';
import '../../../time_rules/domain/models/time_schedule.dart';

enum RuleSource {
  emergencyCall,
  flipToSilence,
  manualOverride,
  meeting,
  geofence,
  schedule,
}

extension RuleSourceExtension on RuleSource {
  int get defaultPriority {
    switch (this) {
      case RuleSource.emergencyCall:
        return 1;
      case RuleSource.flipToSilence:
      case RuleSource.manualOverride:
        return 2;
      case RuleSource.meeting:
        return 3;
      case RuleSource.geofence:
        return 4;
      case RuleSource.schedule:
        return 5;
    }
  }

  String get displayName {
    switch (this) {
      case RuleSource.emergencyCall:
        return 'Emergency / VIP Call';
      case RuleSource.flipToSilence:
        return 'Flip to Silence (Face Down)';
      case RuleSource.manualOverride:
        return 'Manual Override';
      case RuleSource.meeting:
        return 'Calendar Meeting';
      case RuleSource.geofence:
        return 'Location Geofence';
      case RuleSource.schedule:
        return 'Time Schedule';
    }
  }

  IconData get icon {
    switch (this) {
      case RuleSource.emergencyCall:
        return Icons.phone_in_talk_rounded;
      case RuleSource.flipToSilence:
        return Icons.screen_rotation_rounded;
      case RuleSource.manualOverride:
        return Icons.touch_app_rounded;
      case RuleSource.meeting:
        return Icons.calendar_month_rounded;
      case RuleSource.geofence:
        return Icons.location_on_rounded;
      case RuleSource.schedule:
        return Icons.schedule_rounded;
    }
  }

  Color get color {
    switch (this) {
      case RuleSource.emergencyCall:
        return const Color(0xFFE11D48); // Rose / Red
      case RuleSource.flipToSilence:
        return const Color(0xFF0284C7); // Sky Blue
      case RuleSource.manualOverride:
        return const Color(0xFF2563EB); // Blue
      case RuleSource.meeting:
        return const Color(0xFF7C3AED); // Violet
      case RuleSource.geofence:
        return const Color(0xFF0D9488); // Teal
      case RuleSource.schedule:
        return const Color(0xFF4F46E5); // Indigo
    }
  }
}

class ActiveRule {
  final String id;
  final String title;
  final RuleSource source;
  final SilenceMode requestedMode;
  final int priority; // 1 = highest, 5 = lowest
  final DateTime activatedAt;
  final DateTime? expiresAt;
  final String details;

  ActiveRule({
    required this.id,
    required this.title,
    required this.source,
    required this.requestedMode,
    int? priority,
    required this.activatedAt,
    this.expiresAt,
    this.details = '',
  }) : priority = priority ?? source.defaultPriority;

  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  Color get color => source.color;
  IconData get icon => source.icon;
  String get sourceName => source.displayName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'source': source.name,
        'requestedMode': requestedMode.name,
        'priority': priority,
        'activatedAt': activatedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'details': details,
      };

  factory ActiveRule.fromJson(Map<String, dynamic> json) => ActiveRule(
        id: json['id'] as String,
        title: json['title'] as String,
        source: RuleSource.values.firstWhere(
          (s) => s.name == json['source'],
          orElse: () => RuleSource.schedule,
        ),
        requestedMode: SilenceMode.values.firstWhere(
          (m) => m.name == json['requestedMode'],
          orElse: () => SilenceMode.silent,
        ),
        priority: json['priority'] as int?,
        activatedAt: DateTime.parse(json['activatedAt'] as String),
        expiresAt: json['expiresAt'] != null
            ? DateTime.parse(json['expiresAt'] as String)
            : null,
        details: json['details'] as String? ?? '',
      );

  ActiveRule copyWith({
    String? id,
    String? title,
    RuleSource? source,
    SilenceMode? requestedMode,
    int? priority,
    DateTime? activatedAt,
    DateTime? expiresAt,
    String? details,
  }) {
    return ActiveRule(
      id: id ?? this.id,
      title: title ?? this.title,
      source: source ?? this.source,
      requestedMode: requestedMode ?? this.requestedMode,
      priority: priority ?? this.priority,
      activatedAt: activatedAt ?? this.activatedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      details: details ?? this.details,
    );
  }
}
