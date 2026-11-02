import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

/// Structured result of parsing a meeting prompt from natural language.
class ParsedMeetingInfo {
  final String title;
  final DateTime startTime;
  final DateTime endTime;
  final String location;
  final SilenceMode mode;
  final bool hasExplicitDate;
  final bool hasExplicitTime;

  const ParsedMeetingInfo({
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.location,
    required this.mode,
    required this.hasExplicitDate,
    required this.hasExplicitTime,
  });

  String get formattedDate {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final meetingDay = DateTime(startTime.year, startTime.month, startTime.day);
    final diff = meetingDay.difference(today).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final weekday = weekdays[startTime.weekday - 1];
    final month = months[startTime.month - 1];
    return '$weekday, $month ${startTime.day}, ${startTime.year}';
  }

  String get formattedTime {
    final startH = startTime.hour % 12 == 0 ? 12 : startTime.hour % 12;
    final startM = startTime.minute.toString().padLeft(2, '0');
    final startPeriod = startTime.hour >= 12 ? 'PM' : 'AM';

    final endH = endTime.hour % 12 == 0 ? 12 : endTime.hour % 12;
    final endM = endTime.minute.toString().padLeft(2, '0');
    final endPeriod = endTime.hour >= 12 ? 'PM' : 'AM';

    return '$startH:$startM $startPeriod – $endH:$endM $endPeriod';
  }
}

/// Advanced date, time, and intent parser for SilentSync AI.
/// Extracts meetings with specific dates (e.g. "15 November", "Nov 15th", "2026-11-20"),
/// relative times, durations, silence modes, and contextual intent.
class NlpIntentParser {
  static const Map<String, int> _monthMap = {
    'january': 1, 'jan': 1,
    'february': 2, 'feb': 2,
    'march': 3, 'mar': 3,
    'april': 4, 'apr': 4,
    'may': 5,
    'june': 6, 'jun': 6,
    'july': 7, 'jul': 7,
    'august': 8, 'aug': 8,
    'september': 9, 'sep': 9, 'sept': 9,
    'october': 10, 'oct': 10,
    'november': 11, 'nov': 11,
    'december': 12, 'dec': 12,
  };

  static const Map<String, int> _weekdayMap = {
    'monday': DateTime.monday, 'mon': DateTime.monday,
    'tuesday': DateTime.tuesday, 'tue': DateTime.tuesday,
    'wednesday': DateTime.wednesday, 'wed': DateTime.wednesday,
    'thursday': DateTime.thursday, 'thu': DateTime.thursday,
    'friday': DateTime.friday, 'fri': DateTime.friday,
    'saturday': DateTime.saturday, 'sat': DateTime.saturday,
    'sunday': DateTime.sunday, 'sun': DateTime.sunday,
  };

  /// Parses natural language meeting prompts including specific dates, times, titles, locations.
  static ParsedMeetingInfo parseMeetingPrompt(String text) {
    final lower = text.toLowerCase().trim();
    final now = DateTime.now();

    // 1. Extract Target Date
    DateTime targetDate = DateTime(now.year, now.month, now.day);
    bool hasExplicitDate = false;

    // A) Numeric date: YYYY-MM-DD or YYYY/MM/DD
    final isoMatch = RegExp(r'\b(20\d{2})[-/](\d{1,2})[-/](\d{1,2})\b').firstMatch(lower);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final m = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        targetDate = DateTime(y, m, d);
        hasExplicitDate = true;
      }
    }

    // B) Numeric date: DD/MM/YYYY or DD-MM-YYYY
    if (!hasExplicitDate) {
      final dmyMatch = RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](20\d{2})\b').firstMatch(lower);
      if (dmyMatch != null) {
        final d = int.parse(dmyMatch.group(1)!);
        final m = int.parse(dmyMatch.group(2)!);
        final y = int.parse(dmyMatch.group(3)!);
        if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          targetDate = DateTime(y, m, d);
          hasExplicitDate = true;
        }
      }
    }

    // C) Day + Month Name: e.g. "15 November", "15th Nov", "5th of Dec 2026"
    if (!hasExplicitDate) {
      final dayMonthMatch = RegExp(
        r'\b(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)(?:\s*,?\s*(20\d{2}))?\b',
      ).firstMatch(lower);

      if (dayMonthMatch != null) {
        final d = int.parse(dayMonthMatch.group(1)!);
        final monthStr = dayMonthMatch.group(2)!;
        final y = dayMonthMatch.group(3) != null
            ? int.parse(dayMonthMatch.group(3)!)
            : now.year;
        final m = _monthMap[monthStr] ?? now.month;

        var candidate = DateTime(y, m, d);
        if (dayMonthMatch.group(3) == null && candidate.isBefore(DateTime(now.year, now.month, now.day))) {
          candidate = DateTime(now.year + 1, m, d);
        }
        targetDate = candidate;
        hasExplicitDate = true;
      }
    }

    // D) Month Name + Day: e.g. "November 15", "Nov 15th", "Nov 15 2026" (excluding times like "Dec 10 AM")
    if (!hasExplicitDate) {
      final monthDayMatch = RegExp(
        r'\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\s+(\d{1,2})(?:st|nd|rd|th)?(?!\s*(?:am|pm|\:))(?:\s*,?\s*(20\d{2}))?\b',
      ).firstMatch(lower);

      if (monthDayMatch != null) {
        final monthStr = monthDayMatch.group(1)!;
        final d = int.parse(monthDayMatch.group(2)!);
        final y = monthDayMatch.group(3) != null
            ? int.parse(monthDayMatch.group(3)!)
            : now.year;
        final m = _monthMap[monthStr] ?? now.month;

        // If date has already passed this year and no year specified, assume next year
        var candidate = DateTime(y, m, d);
        if (monthDayMatch.group(3) == null && candidate.isBefore(DateTime(now.year, now.month, now.day))) {
          candidate = DateTime(now.year + 1, m, d);
        }
        targetDate = candidate;
        hasExplicitDate = true;
      }
    }

    // E) Relative Words: "tomorrow", "day after tomorrow", "today"
    if (!hasExplicitDate) {
      if (lower.contains('day after tomorrow')) {
        targetDate = now.add(const Duration(days: 2));
        hasExplicitDate = true;
      } else if (lower.contains('tomorrow')) {
        targetDate = now.add(const Duration(days: 1));
        hasExplicitDate = true;
      } else if (lower.contains('today')) {
        targetDate = now;
        hasExplicitDate = true;
      }
    }

    // F) Weekday Names: e.g. "on Friday", "this Friday", "next Monday"
    if (!hasExplicitDate) {
      final weekdayMatch = RegExp(
        r'\b(?:on\s+|this\s+|next\s+|coming\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
      ).firstMatch(lower);

      if (weekdayMatch != null) {
        final dayName = weekdayMatch.group(1)!;
        final targetWeekday = _weekdayMap[dayName];
        if (targetWeekday != null) {
          int daysAhead = targetWeekday - now.weekday;
          if (daysAhead <= 0 || lower.contains('next $dayName')) {
            daysAhead += 7;
          }
          targetDate = now.add(Duration(days: daysAhead));
          hasExplicitDate = true;
        }
      }
    }

    // 2. Extract Times
    int startH = 10;
    int startM = 0;
    int endH = 11;
    int endM = 0;
    bool hasExplicitTime = false;

    // Strip full ISO/numeric dates so hyphens inside them are not matched as time ranges
    final textForTime = lower
        .replaceAll(RegExp(r'\b20\d{2}[-/]\d{1,2}[-/]\d{1,2}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}[-/]\d{1,2}[-/]20\d{2}\b'), ' ');

    // Pattern 1: Two times range "from 2:30 pm to 4:00 pm", "10am - 12pm", "14:00 to 15:30"
    final rangeMatch = RegExp(
      r'(?:from\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(?:to|-|until|till|and)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)?',
    ).firstMatch(textForTime);

    if (rangeMatch != null) {
      final t1H = int.parse(rangeMatch.group(1)!);
      final t1M = rangeMatch.group(2) != null ? int.parse(rangeMatch.group(2)!) : 0;
      var p1 = rangeMatch.group(3);

      final t2H = int.parse(rangeMatch.group(4)!);
      final t2M = rangeMatch.group(5) != null ? int.parse(rangeMatch.group(5)!) : 0;
      final p2 = rangeMatch.group(6);

      // Contextual AM/PM inference (e.g. "10 to 12 pm" -> 10am to 12pm)
      if (p1 == null && p2 != null) {
        if (p2 == 'pm' && t1H > t2H) {
          p1 = 'am';
        } else {
          p1 = p2;
        }
      }

      startH = _to24Hour(t1H, p1);
      startM = t1M;
      endH = _to24Hour(t2H, p2 ?? p1);
      endM = t2M;
      hasExplicitTime = true;
    } else {
      // Pattern 2: Single time "at 3 pm", "at 14:00", "for 4:30 pm"
      final singleMatch = RegExp(
        r'\b(?:at|from|starts?\s+at)\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b',
      ).firstMatch(textForTime);

      if (singleMatch != null) {
        final tH = int.parse(singleMatch.group(1)!);
        final tM = singleMatch.group(2) != null ? int.parse(singleMatch.group(2)!) : 0;
        final p = singleMatch.group(3);

        startH = _to24Hour(tH, p);
        startM = tM;
        endH = (startH + 1) % 24;
        endM = startM;
        hasExplicitTime = true;
      }
    }

    final startDateTime = DateTime(targetDate.year, targetDate.month, targetDate.day, startH, startM);
    var endDateTime = DateTime(targetDate.year, targetDate.month, targetDate.day, endH, endM);
    if (endDateTime.isBefore(startDateTime)) {
      endDateTime = endDateTime.add(const Duration(days: 1));
    }

    // 3. Extract Title
    String title = 'Calendar Meeting';
    // Priority 1: Explicit name via "called", "named", "titled"
    RegExpMatch? explicitTitleMatch = RegExp(
      r'(?:called|named|titled)\s+([a-zA-Z0-9\s]{2,30})',
      caseSensitive: false,
    ).firstMatch(text);

    // Priority 2: "meeting with ..." or "sync with ..."
    explicitTitleMatch ??= RegExp(
      r'(?:meeting|sync|call|appointment)\s+(?:with|for)\s+([a-zA-Z0-9\s]{2,30})',
      caseSensitive: false,
    ).firstMatch(text);

    // Priority 3: general "with ..."
    explicitTitleMatch ??= RegExp(
      r'\bwith\s+([a-zA-Z0-9\s]{2,30})',
      caseSensitive: false,
    ).firstMatch(text);

    if (explicitTitleMatch != null) {
      var candidate = explicitTitleMatch.group(1)!.trim();
      candidate = candidate.replaceAll(
        RegExp(r'\b(on|at|from|to|tomorrow|today|online|in|silent|vibrate)\b.*', caseSensitive: false),
        '',
      ).trim();
      if (candidate.isNotEmpty && candidate.length > 1) {
        title = _capitalizeWords(candidate);
      }
    } else {
      if (lower.contains('doctor') || lower.contains('dentist') || lower.contains('clinic')) {
        title = 'Doctor Appointment';
      } else if (lower.contains('interview')) {
        title = 'Job Interview';
      } else if (lower.contains('sync') || lower.contains('standup')) {
        title = 'Team Sync';
      } else if (lower.contains('presentation') || lower.contains('demo')) {
        title = 'Project Presentation';
      } else if (lower.contains('class') || lower.contains('lecture')) {
        title = 'Class Lecture';
      } else if (lower.contains('discussion') || lower.contains('review')) {
        title = 'Project Review';
      }
    }

    // 4. Extract Location
    String location = 'Conference Room';
    if (lower.contains('online') || lower.contains('zoom') || lower.contains('google meet') || lower.contains('teams') || lower.contains('meet')) {
      location = 'Google Meet';
    } else if (lower.contains('office') || lower.contains('desk')) {
      location = 'Office Desk';
    } else if (lower.contains('room')) {
      final roomMatch = RegExp(r'\b(room\s+[a-zA-Z0-9]+)\b', caseSensitive: false).firstMatch(text);
      location = roomMatch != null ? _capitalizeWords(roomMatch.group(1)!) : 'Meeting Room';
    } else if (lower.contains('hospital') || lower.contains('clinic')) {
      location = 'Medical Clinic';
    } else if (lower.contains('library')) {
      location = 'City Library';
    }

    // 5. Extract Silence Mode
    SilenceMode mode = SilenceMode.silent;
    if (lower.contains('vibrate') || lower.contains('vibration')) {
      mode = SilenceMode.vibrate;
    } else if (lower.contains('dnd') || lower.contains('do not disturb')) {
      mode = SilenceMode.dnd;
    } else if (lower.contains('normal') || lower.contains('loud') || lower.contains('ring')) {
      mode = SilenceMode.normal;
    }

    return ParsedMeetingInfo(
      title: title,
      startTime: startDateTime,
      endTime: endDateTime,
      location: location,
      mode: mode,
      hasExplicitDate: hasExplicitDate,
      hasExplicitTime: hasExplicitTime,
    );
  }

  static int _to24Hour(int hour, String? period) {
    if (period != null) {
      final p = period.toLowerCase();
      if (p == 'pm' && hour < 12) return hour + 12;
      if (p == 'am' && hour == 12) return 0;
    }
    return hour % 24;
  }

  static String _capitalizeWords(String input) {
    return input
        .split(' ')
        .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
        .join(' ')
        .trim();
  }
}

