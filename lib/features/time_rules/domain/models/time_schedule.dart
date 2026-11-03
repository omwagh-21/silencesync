import 'package:flutter/material.dart';

enum SilenceMode {
  normal('NORMAL', 'Normal', 'Audible ringtone and alerts active', Icons.volume_up_rounded),
  silent('SILENT', 'Silent', 'Mutes all calls and alert sounds', Icons.volume_off_rounded),
  vibrate('VIBRATE', 'Vibrate', 'Vibrates for calls and notifications', Icons.vibration_rounded),
  dnd('DND', 'Do Not Disturb', 'Priority alerts only, silences others', Icons.do_not_disturb_on_rounded);

  const SilenceMode(this.code, this.label, this.description, this.icon);

  final String code;
  final String label;
  final String description;
  final IconData icon;

  static SilenceMode fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'NORMAL':
        return SilenceMode.normal;
      case 'VIBRATE':
        return SilenceMode.vibrate;
      case 'DND':
        return SilenceMode.dnd;
      case 'SILENT':
      default:
        return SilenceMode.silent;
    }
  }

  Color get color {
    switch (this) {
      case SilenceMode.normal:
        return const Color(0xFF22C55E);
      case SilenceMode.vibrate:
        return const Color(0xFF38BDF8);
      case SilenceMode.silent:
        return const Color(0xFF7865F7);
      case SilenceMode.dnd:
        return const Color(0xFFEF4444);
    }
  }
}

class TimeSchedule {
  final String id;
  final String title;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final List<int> repeatDays; // 1 = Mon, 2 = Tue, ..., 7 = Sun
  final SilenceMode mode;
  final bool isEnabled;
  final int iconCode;
  final DateTime createdAt;

  const TimeSchedule({
    required this.id,
    required this.title,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.repeatDays,
    this.mode = SilenceMode.silent,
    this.isEnabled = true,
    this.iconCode = 0,
    required this.createdAt,
  });

  TimeOfDay get startTime => TimeOfDay(hour: startHour, minute: startMinute);
  TimeOfDay get endTime => TimeOfDay(hour: endHour, minute: endMinute);

  bool get crossesMidnight => (startHour * 60 + startMinute) >= (endHour * 60 + endMinute);

  int get durationMinutes {
    final start = startHour * 60 + startMinute;
    final end = endHour * 60 + endMinute;
    if (end > start) return end - start;
    return (24 * 60 - start) + end;
  }

  bool isCurrentlyActive([DateTime? referenceTime]) {
    if (!isEnabled) return false;
    final now = referenceTime ?? DateTime.now();
    final currentDay = now.weekday; // 1 = Monday ... 7 = Sunday
    final currentMinutes = now.hour * 60 + now.minute;
    final startMinutes = startHour * 60 + startMinute;
    final endMinutes = endHour * 60 + endMinute;

    if (!crossesMidnight) {
      // Same-day interval, e.g. 09:00 - 17:00
      final dayMatches = repeatDays.isEmpty || repeatDays.contains(currentDay);
      return dayMatches && currentMinutes >= startMinutes && currentMinutes < endMinutes;
    } else {
      // Crosses midnight, e.g. 22:00 - 07:00
      // Case 1: Started today after start time
      final dayMatchesToday = repeatDays.isEmpty || repeatDays.contains(currentDay);
      if (dayMatchesToday && currentMinutes >= startMinutes) return true;

      // Case 2: Started yesterday and still running before end time today
      final yesterday = currentDay == 1 ? 7 : currentDay - 1;
      final dayMatchesYesterday = repeatDays.isEmpty || repeatDays.contains(yesterday);
      if (dayMatchesYesterday && currentMinutes < endMinutes) return true;

      return false;
    }
  }

  String formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final standardHour = hour % 12 == 0 ? 12 : hour % 12;
    final formattedMinute = minute.toString().padLeft(2, '0');
    return '$standardHour:$formattedMinute $period';
  }

  String get formattedTimeRange {
    return '${formatTime(startHour, startMinute)} – ${formatTime(endHour, endMinute)}';
  }

  String get formattedDays {
    if (repeatDays.isEmpty) return 'One-time';
    if (repeatDays.length == 7) return 'Every day';
    if (repeatDays.length == 5 &&
        repeatDays.contains(1) &&
        repeatDays.contains(2) &&
        repeatDays.contains(3) &&
        repeatDays.contains(4) &&
        repeatDays.contains(5)) {
      return 'Weekdays';
    }
    if (repeatDays.length == 2 && repeatDays.contains(6) && repeatDays.contains(7)) {
      return 'Weekends';
    }

    const dayNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };

    final sorted = List<int>.from(repeatDays)..sort();
    return sorted.map((d) => dayNames[d] ?? '').join(', ');
  }

  String get statusSummary {
    if (!isEnabled) return 'Paused';
    if (isCurrentlyActive()) {
      return 'Active now · Ends at ${formatTime(endHour, endMinute)}';
    }
    return '$formattedDays · Starts at ${formatTime(startHour, startMinute)}';
  }

  IconData get iconData {
    switch (iconCode) {
      case 1:
        return Icons.work_outline_rounded;
      case 2:
        return Icons.bedtime_outlined;
      case 3:
        return Icons.menu_book_rounded;
      case 4:
        return Icons.fitness_center_rounded;
      case 5:
        return Icons.meeting_room_outlined;
      case 6:
        return Icons.self_improvement_rounded;
      default:
        return Icons.schedule_rounded;
    }
  }

  Color get accentColor {
    switch (iconCode) {
      case 1:
        return const Color(0xFF4765E8); // Work blue
      case 2:
        return const Color(0xFF9A67D5); // Bedtime purple
      case 3:
        return const Color(0xFF009688); // Study teal
      case 4:
        return const Color(0xFFFF7043); // Gym orange
      case 5:
        return const Color(0xFFE91E63); // Meeting pink
      case 6:
        return const Color(0xFF26A69A); // Zen emerald
      default:
        return const Color(0xFF4765E8);
    }
  }

  TimeSchedule copyWith({
    String? id,
    String? title,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    List<int>? repeatDays,
    SilenceMode? mode,
    bool? isEnabled,
    int? iconCode,
    DateTime? createdAt,
  }) {
    return TimeSchedule(
      id: id ?? this.id,
      title: title ?? this.title,
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      repeatDays: repeatDays ?? this.repeatDays,
      mode: mode ?? this.mode,
      isEnabled: isEnabled ?? this.isEnabled,
      iconCode: iconCode ?? this.iconCode,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'startHour': startHour,
      'startMinute': startMinute,
      'endHour': endHour,
      'endMinute': endMinute,
      'repeatDays': repeatDays,
      'mode': mode.code,
      'isEnabled': isEnabled,
      'iconCode': iconCode,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory TimeSchedule.fromJson(Map<String, dynamic> json) {
    return TimeSchedule(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Routine',
      startHour: (json['startHour'] as num?)?.toInt() ?? 9,
      startMinute: (json['startMinute'] as num?)?.toInt() ?? 0,
      endHour: (json['endHour'] as num?)?.toInt() ?? 17,
      endMinute: (json['endMinute'] as num?)?.toInt() ?? 0,
      repeatDays: (json['repeatDays'] as List<dynamic>?)?.map((e) => (e as num).toInt()).toList() ?? [1, 2, 3, 4, 5],
      mode: SilenceMode.fromCode(json['mode'] as String?),
      isEnabled: json['isEnabled'] as bool? ?? true,
      iconCode: (json['iconCode'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt'] as String) : DateTime.now(),
    );
  }
}
