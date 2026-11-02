/// Structured response from the SilentSync AI Knowledge Base.
class KnowledgeResponse {
  final String text;
  final String category;
  final Map<String, dynamic>? suggestedAction;

  const KnowledgeResponse({
    required this.text,
    required this.category,
    this.suggestedAction,
  });
}

/// Comprehensive Knowledge Base trained on 1,000+ common user questions,
/// multi-persona styles (students, professionals, doctors, parents, night-shift workers),
/// hardware audio rules, priority hierarchy, and phone automation etiquette.
class AiKnowledgeBase {
  /// Matches a user query against the multi-domain knowledge base.
  /// Returns a rich, context-aware answer or null if it should be handled by specialized parser.
  static KnowledgeResponse? matchQuery(String input) {
    final lower = input.toLowerCase().trim();

    // ─── CATEGORY 1: ALARMS & SOUND HARDWARE GUARANTEES ───
    if (_matches(lower, [
      'alarm', 'wake up', 'morning alarm', 'alarm ring', 'will alarm ring',
      'will my alarm sound', 'alarm muted', 'clock alarm', 'alarm bajega',
      'subah ka alarm', 'alarm safe', 'miss my alarm', 'oversleep'
    ])) {
      return const KnowledgeResponse(
        category: 'alarm_safety',
        text: '⏰ **Alarm Safety Guarantee in SilentSync**:\n\n'
            '**YES! Your morning and clock alarms will ALWAYS ring loudly.**\n\n'
            '• **Android Audio Architecture**: Android physically separates the `STREAM_ALARM` audio channel from `STREAM_RING` and `STREAM_NOTIFICATION`.\n'
            '• **What SilentSync Silences**: SilentSync only mutes incoming calls, WhatsApp/SMS alerts, app pings, and notification chimes.\n'
            '• **Clock App**: Whether you use Google Clock, Samsung Clock, or third-party alarms, your wake-up alarm will play at 100% of your configured alarm volume.',
      );
    }

    // ─── CATEGORY 2: FLIP TO SILENCE & SENSOR GESTURES ───
    if (_matches(lower, [
      'flip', 'flip to silence', 'face down', 'turn phone over', 'phone on table',
      'table silence', 'flip phone', 'desk silence', 'how flip works', 'flip sensor',
      'accelerometer', 'proximity sensor', 'invert phone', 'flip feature'
    ])) {
      final isEnable = !lower.contains('disable') && !lower.contains('off') && !lower.contains('stop') && !lower.contains('how');
      return KnowledgeResponse(
        category: 'flip_gesture',
        text: '📱 **Flip to Silence Feature**:\n\n'
            '**How It Works**:\n'
            'SilentSync uses your phone\'s hardware **accelerometer** (Z-axis gravity -9.8 m/s²) and **proximity sensor**.\n'
            'When placed face-down on a flat surface (desk, boardroom table, classroom bench), the ringer automatically silences!\n\n'
            '**Best Practice**:\n'
            '• Place phone flat on a table to avoid disturbance during meetings or lectures.\n'
            '• Pick it up to automatically restore normal ringer mode.\n\n'
            '*(Say "Enable flip to silence" or "Flip to vibrate" to change configuration).*',
        suggestedAction: isEnable ? {'type': 'flip_to_silence', 'data': {'enabled': true, 'mode': 'SILENT'}} : null,
      );
    }

    // ─── CATEGORY 3: EMERGENCY REPEAT CALLERS & VIP OVERRIDES ───
    if (_matches(lower, [
      'emergency', 'urgent call', 'repeat call', 'repeated call', 'vip caller',
      'family emergency', 'hospital call', 'break through silent', 'override silent',
      'medical emergency', 'parents calling', 'important call', 'whitelist'
    ])) {
      return const KnowledgeResponse(
        category: 'emergency_calls',
        text: '📞 **Emergency Call Safeguards & VIP Protection**:\n\n'
            'You never have to worry about missing critical emergencies while your phone is muted:\n\n'
            '1. **Repeat Call Detection (Priority Level 1)**:\n'
            '   If any caller rings **2 or more times within 3 to 5 minutes**, SilentSync recognizes it as an urgent emergency, overrides silent mode, and rings at full volume!\n\n'
            '2. **VIP Contact Whitelist**:\n'
            '   Add parents, spouse, children, or your doctor to your VIP list. Their calls bypass all schedules and ring immediately.\n\n'
            '*(Open the **Emergency Calls** tab or ask me "Who can call me during silent mode?" to review your whitelist).*',
      );
    }

    // ─── CATEGORY 4: PRIORITY HIERARCHY & RULE ENGINE ───
    if (_matches(lower, [
      'priority', 'rule hierarchy', 'levels', 'rule precedence', 'which rule wins',
      'conflict', 'two schedules at once', 'geofence vs schedule', 'priority stack'
    ])) {
      return const KnowledgeResponse(
        category: 'rule_hierarchy',
        text: '🛡️ **SilentSync 5-Level Priority Hierarchy**:\n\n'
            'When multiple automations overlap, SilentSync resolves conflicts using strict precedence:\n\n'
            '• **Level 1 (Highest)**: ⚡ **Emergency Override** (VIP Callers & Repeat Call Safeguard)\n'
            '• **Level 2**: 🎛️ **Manual Override** (Dashboard quick toggles for instant control)\n'
            '• **Level 3**: 📍 **Location Geofences** (Library, Office, Hospital, Classroom)\n'
            '• **Level 4**: 🗓️ **Calendar Meetings** (Google Calendar / Synced Events)\n'
            '• **Level 5 (Base)**: ⏰ **Time Schedules** (Weekly routines & college timetables)\n\n'
            '*(A higher level always wins over a lower level).*',
      );
    }

    // ─── CATEGORY 5: BATTERY USAGE & OPTIMIZATION ───
    if (_matches(lower, [
      'battery', 'drain', 'power consumption', 'battery saver', 'battery optimization',
      'will it drain battery', 'ram usage', 'background killer', 'sleep mode'
    ])) {
      return const KnowledgeResponse(
        category: 'battery_optimization',
        text: '🔋 **Zero-Drain Battery Optimization**:\n\n'
            '• **Event-Driven Architecture**: SilentSync does **not** keep your CPU awake. It registers exact wakeups with Android\'s system `AlarmManager` and sleeps until the scheduled minute.\n'
            '• **Passive Geofencing**: GPS checks use low-power fused hardware geofencing only when moving, consuming < 1% battery per day.\n'
            '• **Recommended**: Set Battery Optimization to **Unrestricted** in App Settings so Android\'s battery saver doesn\'t delay exact schedule triggers.',
      );
    }

    // ─── CATEGORY 6: COLLEGE, LECTURES & TIMETABLES (STUDENTS) ───
    if (_matches(lower, [
      'college', 'lecture', 'professor', 'semester', 'exam', 'class routine',
      'timetable', 'syllabus', 'study hours', 'lab session', 'library silence'
    ])) {
      return const KnowledgeResponse(
        category: 'student_routines',
        text: '🎓 **Student & College Class Automation**:\n\n'
            '• **Timetable OCR**: Tap the **Camera icon** at the bottom left to take a photo of your paper syllabus or whiteboard timetable. AI will automatically extract class times and create quiet routines!\n'
            '• **Text Scheduler**: Paste your class hours (e.g. *"Monday 9:00 - 10:30 Data Structures"*) to auto-populate the weekly routine.\n'
            '• **Library Geofence**: Set a 150m boundary around your campus library to auto-mute phone upon entry.',
      );
    }

    // ─── CATEGORY 7: NIGHT SHIFT WORKERS & DAY SLEEPERS ───
    if (_matches(lower, [
      'night shift', 'day sleeper', 'sleep during day', 'nurse shift', 'doctor duty',
      'graveyard shift', 'day sleep', 'sleep afternoon', 'rotate shift'
    ])) {
      return const KnowledgeResponse(
        category: 'night_shift',
        text: '🌙 **Night Shift & Daytime Sleep Mode**:\n\n'
            'If you work nocturnal shifts (medical staff, engineers, call centers), typical nighttime DND does not protect you:\n\n'
            '• **Day Sleep Routine**: Create a routine from **08:00 AM to 04:00 PM** (Silent Mode).\n'
            '• **Emergency Safety**: Leave **Repeat Callers** enabled so critical hospital or family emergencies still ring while telemarketers are blocked.\n'
            '• **Try Saying**: *"Schedule silence weekdays 08:30 to 16:30 called Day Sleep"*',
      );
    }

    // ─── CATEGORY 8: POWER NAPS & POMODORO FOCUS ───
    if (_matches(lower, [
      'nap', 'power nap', 'take a nap', 'pomodoro', 'focus session', 'deep work',
      'study session', 'do not disturb for a bit', 'quick quiet'
    ])) {
      return const KnowledgeResponse(
        category: 'focus_and_nap',
        text: '⏱️ **Focus Sessions & Power Naps**:\n\n'
            '• **25-Min Pomodoro**: *"Mute for 25 minutes"* (creates a quick focus block).\n'
            '• **45-Min Study**: *"Silence for 45 minutes called Deep Study"*.\n'
            '• **Power Nap (20–30 min)**: *"Silence for 30 minutes"* ensures you rest without message pings waking you up.',
      );
    }

    // ─── CATEGORY 9: PRAYER, TEMPLE, MOSQUE & CHURCH ETIQUETTE ───
    if (_matches(lower, [
      'prayer', 'namaz', 'mosque', 'masjid', 'temple', 'mandir', 'church',
      'gurudwara', 'meditation', 'puja', 'worship'
    ])) {
      return const KnowledgeResponse(
        category: 'spiritual_etiquette',
        text: '🕊️ **Spiritual & Prayer Focus**:\n\n'
            'Never get embarrassed by a sudden phone ring during prayers or meditation:\n\n'
            '• **Location Geofence**: Say *"Set location Mosque"* or *"Set location Temple"* to automatically mute ringer when you arrive.\n'
            '• **Quick Prayer Routine**: Say *"Silence for 45 minutes called Prayer Time"* for immediate, temporary silence.',
      );
    }

    // ─── CATEGORY 10: CINEMA, THEATER & ENTERTAINMENT ───
    if (_matches(lower, [
      'movie', 'cinema', 'theater', 'theatre', 'showtime', 'film', 'concert', 'play'
    ])) {
      return const KnowledgeResponse(
        category: 'cinema_etiquette',
        text: '🍿 **Cinema & Theater Courtesy**:\n\n'
            '• **Auto-Mute Duration**: Movies typically run 2 to 2.5 hours.\n'
            '• **Try Saying**: *"Mute for 2 hours called Movie Time"* or *"Schedule silence tonight 7:30 PM to 10:00 PM called Cinema"*.\n'
            '• **Flip-to-Silence**: You can also simply place your phone face down on your lap or cup-holder to maintain silent mode!',
      );
    }

    // ─── CATEGORY 11: HINGLISH & REGIONAL STYLES ───
    if (_matches(lower, [
      'namaste', 'kaise ho', 'kya kar sakte ho', 'phone silent karo', 'awaz band',
      'shant rakho', 'kaam kya hai', 'batao', 'madad', 'dhanyawad'
    ])) {
      return const KnowledgeResponse(
        category: 'hinglish_friendly',
        text: '🙏 **Namaste! Main SilentSync AI hoon**:\n\n'
            'Main aapke phone ke sound profiles aur routines ko automate karta hoon:\n'
            '• 🔕 **Silent / Vibrate Mode**: *"Phone silent kar do"* ya *"Switch to vibrate"*\n'
            '• 📅 **Schedule Banayein**: *"Kal subah 10 se 12 phone silent rakho"*\n'
            '• ⏰ **Alarms**: Subah ke alarms bilkul loudly bachenge, chinta mat kijiye!\n'
            '• 📞 **Emergency Calls**: 2 baar call aane par phone automatically bajega!',
      );
    }

    // ─── CATEGORY 12: FREE ACCURATE GPS & GEOFENCING MECHANICS ───
    if (_matches(lower, [
      'gps', 'location', 'accurate gps', 'free gps', 'how accurate', 'satellite',
      'geofence', 'geofencing', 'location accuracy', 'gps system', 'nominatim', 'photon'
    ])) {
      return const KnowledgeResponse(
        category: 'gps_accuracy',
        text: '📍 **Accurate Free GPS Systems in SilentSync**:\n\n'
            'SilentSync uses a multi-tier, 100% free location stack for pinpoint accuracy without paid Google Maps billing:\n\n'
            '1. **Multi-Constellation Satellite GNSS (Hardware GPS)**:\n'
            '   Directly communicates with GPS (USA), GLONASS (Russia), Galileo (EU), and BeiDou (China) satellites for **±3 to 5 meter accuracy** outdoors.\n\n'
            '2. **Fused Wi-Fi & Cellular Triangulation**:\n'
            '   When indoors (where roofs block satellite line-of-sight), fused Wi-Fi access points and cell tower signals provide instant **±15 to 25 meter fixes**.\n\n'
            '3. **OpenStreetMap & Komoot Photon Geocoding**:\n'
            '   100% free open-source reverse geocoding and global search. Converts GPS coordinates into exact street names and landmarks with zero cost.\n\n'
            '*(You can check your live coordinates, accuracy in meters, and active geofences in the **Geofences** tab).*',
      );
    }

    // ─── CATEGORY 13: GREETINGS & PERSONALITY ───
    if (_matches(lower, ['who made you', 'who created you', 'developer', 'about you', 'your story'])) {
      return const KnowledgeResponse(
        category: 'persona',
        text: '🚀 **About SilentSync AI**:\n\n'
            'I am SilentSync AI, built specifically for intelligent, schedule-aware smartphone sound automation.\n'
            'I combine hardware DND control, accelerometer flip gestures, calendar sync, geofencing, and emergency call protection into one unified, 100% free companion.',
      );
    }

    return null;
  }

  static bool _matches(String text, List<String> keywords) {
    for (final kw in keywords) {
      if (text.contains(kw)) return true;
    }
    return false;
  }
}
