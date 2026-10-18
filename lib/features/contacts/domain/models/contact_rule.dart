import '../../../time_rules/domain/models/time_schedule.dart';

class ContactRule {
  final String id;
  final String contactName;
  final String phoneNumber;
  final SilenceMode soundMode;
  final List<int> activeDays; // 1 = Mon, 7 = Sun (empty means every day)
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final bool isAllDay;
  final bool isEnabled;
  final String note;

  const ContactRule({
    required this.id,
    required this.contactName,
    required this.phoneNumber,
    this.soundMode = SilenceMode.normal,
    this.activeDays = const [],
    this.startHour = 9,
    this.startMinute = 0,
    this.endHour = 18,
    this.endMinute = 0,
    this.isAllDay = true,
    this.isEnabled = true,
    this.note = '',
  });

  String get initials {
    final parts = contactName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return contactName.isNotEmpty ? contactName[0].toUpperCase() : 'C';
  }

  String get formattedTimeRange {
    if (isAllDay) return 'All Day';
    final sHour = startHour % 12 == 0 ? 12 : startHour % 12;
    final sMin = startMinute.toString().padLeft(2, '0');
    final sPeriod = startHour >= 12 ? 'PM' : 'AM';

    final eHour = endHour % 12 == 0 ? 12 : endHour % 12;
    final eMin = endMinute.toString().padLeft(2, '0');
    final ePeriod = endHour >= 12 ? 'PM' : 'AM';

    return '$sHour:$sMin $sPeriod – $eHour:$eMin $ePeriod';
  }

  String get formattedDays {
    if (activeDays.isEmpty || activeDays.length == 7) return 'Every Day';
    const dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return activeDays.map((d) => dayLabels[d - 1]).join(', ');
  }

  bool isCurrentlyActive([DateTime? nowTime]) {
    if (!isEnabled) return false;
    final now = nowTime ?? DateTime.now();
    if (activeDays.isNotEmpty && !activeDays.contains(now.weekday)) {
      return false;
    }
    if (isAllDay) return true;

    final currentMin = now.hour * 60 + now.minute;
    final startMin = startHour * 60 + startMinute;
    final endMin = endHour * 60 + endMinute;

    if (startMin <= endMin) {
      return currentMin >= startMin && currentMin < endMin;
    } else {
      // Overnight
      return currentMin >= startMin || currentMin < endMin;
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'contactName': contactName,
        'phoneNumber': phoneNumber,
        'soundMode': soundMode.name,
        'activeDays': activeDays,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
        'isAllDay': isAllDay,
        'isEnabled': isEnabled,
        'note': note,
      };

  factory ContactRule.fromJson(Map<String, dynamic> json) => ContactRule(
        id: json['id'] as String,
        contactName: json['contactName'] as String,
        phoneNumber: json['phoneNumber'] as String,
        soundMode: SilenceMode.values.firstWhere(
          (m) => m.name == json['soundMode'],
          orElse: () => SilenceMode.normal,
        ),
        activeDays: (json['activeDays'] as List<dynamic>?)?.map((e) => e as int).toList() ?? [],
        startHour: json['startHour'] as int? ?? 9,
        startMinute: json['startMinute'] as int? ?? 0,
        endHour: json['endHour'] as int? ?? 18,
        endMinute: json['endMinute'] as int? ?? 0,
        isAllDay: json['isAllDay'] as bool? ?? true,
        isEnabled: json['isEnabled'] as bool? ?? true,
        note: json['note'] as String? ?? '',
      );

  ContactRule copyWith({
    String? id,
    String? contactName,
    String? phoneNumber,
    SilenceMode? soundMode,
    List<int>? activeDays,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    bool? isAllDay,
    bool? isEnabled,
    String? note,
  }) {
    return ContactRule(
      id: id ?? this.id,
      contactName: contactName ?? this.contactName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      soundMode: soundMode ?? this.soundMode,
      activeDays: activeDays ?? this.activeDays,
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      isAllDay: isAllDay ?? this.isAllDay,
      isEnabled: isEnabled ?? this.isEnabled,
      note: note ?? this.note,
    );
  }
}
