import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/meeting_repository.dart';

class MeetingsPage extends StatefulWidget {
  final VoidCallback? onRefresh;

  const MeetingsPage({super.key, this.onRefresh});

  @override
  State<MeetingsPage> createState() => _MeetingsPageState();
}

class _MeetingsPageState extends State<MeetingsPage> {
  late final MeetingRepository _meetingRepo;
  bool _hasCalendarPermission = true;

  @override
  void initState() {
    super.initState();
    _meetingRepo = MeetingRepository()..initialize();
    _checkCalendarPermission();
  }

  Future<void> _checkCalendarPermission() async {
    final granted = await SoundSchedulerService().isCalendarPermissionGranted();
    if (mounted) {
      setState(() => _hasCalendarPermission = granted);
    }
  }

  void _showAddMeetingSheet({MeetingEventItem? existing}) {
    final isEditing = existing != null;
    final titleController = TextEditingController(text: existing?.title ?? '');
    final locController = TextEditingController(text: existing?.location ?? '');
    DateTime selectedDate = existing?.startTime ?? DateTime.now();
    TimeOfDay selectedStartTime = existing != null
        ? TimeOfDay(hour: existing.startTime.hour, minute: existing.startTime.minute)
        : TimeOfDay.now();
    int selectedDuration = existing?.durationMinutes ?? 45;
    SilenceMode selectedMode = existing?.silenceMode ?? _meetingRepo.defaultSilenceMode;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;

          String formatDateLabel(DateTime dt) {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final d = DateTime(dt.year, dt.month, dt.day);
            final diff = d.difference(today).inDays;
            if (diff == 0) return 'Today';
            if (diff == 1) return 'Tomorrow';
            const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
            return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
          }

          String formatTimeLabel(TimeOfDay tod) {
            final period = tod.period == DayPeriod.pm ? 'PM' : 'AM';
            final h = tod.hourOfPeriod == 0 ? 12 : tod.hourOfPeriod;
            final m = tod.minute.toString().padLeft(2, '0');
            return '$h:$m $period';
          }

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.90,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: EdgeInsets.fromLTRB(
              24,
              18,
              24,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBorder : const Color(0xFFD1D5DB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.violetAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.event_available_rounded, color: AppColors.violetAccent, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditing ? 'Edit Calendar Meeting' : 'Schedule Calendar Meeting',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Select date, time & automatic silence trigger',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Meeting Title
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Meeting Title',
                      hintText: 'Enter title (e.g., Client Pitch, Team Standup)',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Location
                  TextField(
                    controller: locController,
                    decoration: const InputDecoration(
                      labelText: 'Location / Platform',
                      hintText: 'Enter location (e.g., Google Meet, Conference Room A)',
                      prefixIcon: Icon(Icons.meeting_room_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // DATE SELECTION SECTION
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Meeting Date',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.violetAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.violetAccent.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          formatDateLabel(selectedDate),
                          style: const TextStyle(
                            color: AppColors.violetAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Date Quick Chips & Date Picker Button
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.today_rounded, size: 16, color: AppColors.violetAccent),
                        label: const Text('Today'),
                        backgroundColor: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                        onPressed: () {
                          setSheetState(() => selectedDate = DateTime.now());
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.skip_next_rounded, size: 16, color: AppColors.violetAccent),
                        label: const Text('Tomorrow'),
                        backgroundColor: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                        onPressed: () {
                          setSheetState(() => selectedDate = DateTime.now().add(const Duration(days: 1)));
                        },
                      ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.violetAccent.withValues(alpha: 0.15),
                          foregroundColor: AppColors.violetAccent,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 30)),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                            helpText: 'SELECT MEETING DATE',
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_month_rounded, size: 16),
                        label: const Text('Select Other Date', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // TIME & DURATION SECTION
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Start Time',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () async {
                                final picked = await showTimePicker(
                                  context: ctx,
                                  initialTime: selectedStartTime,
                                  helpText: 'SELECT START TIME',
                                );
                                if (picked != null) {
                                  setSheetState(() => selectedStartTime = picked);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.schedule_rounded, size: 18, color: AppColors.violetAccent),
                                    const SizedBox(width: 8),
                                    Text(
                                      formatTimeLabel(selectedStartTime),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Duration',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: selectedDuration,
                                  isExpanded: true,
                                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.violetAccent),
                                  dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                                  items: const [
                                    DropdownMenuItem(value: 15, child: Text('15 min')),
                                    DropdownMenuItem(value: 30, child: Text('30 min')),
                                    DropdownMenuItem(value: 45, child: Text('45 min')),
                                    DropdownMenuItem(value: 60, child: Text('1 hour')),
                                    DropdownMenuItem(value: 90, child: Text('1.5 hours')),
                                    DropdownMenuItem(value: 120, child: Text('2 hours')),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) setSheetState(() => selectedDuration = val);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Silence Mode Selection
                  Text(
                    'Silence profile during meeting:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<SilenceMode>(
                      segments: const [
                        ButtonSegment(value: SilenceMode.silent, label: Text('Silent (DND)')),
                        ButtonSegment(value: SilenceMode.vibrate, label: Text('Vibrate')),
                      ],
                      selected: {selectedMode},
                      onSelectionChanged: (set) => setSheetState(() => selectedMode = set.first),
                      style: SegmentedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        selectedBackgroundColor: AppColors.violetAccent.withValues(alpha: 0.15),
                        selectedForegroundColor: AppColors.violetAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.violetAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 2,
                      ),
                      onPressed: () async {
                        final title = titleController.text.trim().isEmpty ? 'Scheduled Meeting' : titleController.text.trim();
                        final loc = locController.text.trim().isEmpty ? 'Online' : locController.text.trim();

                        if (selectedMode != SilenceMode.normal && selectedMode != SilenceMode.vibrate) {
                          final dndOk = await PermissionGuard.checkAndPromptDnd(context, routineTitle: title);
                          if (!dndOk) return;
                        }

                        final startDt = DateTime(
                          selectedDate.year,
                          selectedDate.month,
                          selectedDate.day,
                          selectedStartTime.hour,
                          selectedStartTime.minute,
                        );
                        final endDt = startDt.add(Duration(minutes: selectedDuration));

                        if (isEditing) {
                          final updated = existing.copyWith(
                            title: title,
                            location: loc,
                            startTime: startDt,
                            endTime: endDt,
                            silenceMode: selectedMode,
                          );
                          await _meetingRepo.updateMeeting(updated);
                        } else {
                          final newItem = MeetingEventItem(
                            id: 'meet_${DateTime.now().millisecondsSinceEpoch}',
                            title: title,
                            calendarName: 'Synced Calendar',
                            location: loc,
                            startTime: startDt,
                            endTime: endDt,
                            isBusy: true,
                            isEnabled: true,
                            silenceMode: selectedMode,
                          );
                          await _meetingRepo.addMeeting(newItem);
                        }

                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEditing
                                  ? 'Meeting updated! Scheduled for ${formatDateLabel(startDt)} at ${formatTimeLabel(selectedStartTime)}.'
                                  : 'New meeting scheduled! Auto-silence rule created for ${formatDateLabel(startDt)}.'),
                              backgroundColor: AppColors.violetAccent,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check_circle_rounded),
                      label: Text(
                        isEditing ? 'Update Meeting' : 'Save Meeting & Schedule Silence',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _meetingRepo,
      builder: (context, _) {
        final meetings = _meetingRepo.meetings;
        final syncEnabled = _meetingRepo.calendarSyncEnabled;
        final activeMeeting = _meetingRepo.activeMeeting;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            // Calendar Permission Request Banner if not granted
            if (!_hasCalendarPermission)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? const Color(0xFF8B5CF6).withValues(alpha: 0.4) : const Color(0xFFDDD6FE),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.calendar_month_rounded, color: Color(0xFF8B5CF6), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Calendar Access Required',
                            style: TextStyle(
                              color: isDark ? AppColors.darkTextPrimary : const Color(0xFF4C1D95),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Grant permission to sync meetings and auto-mute your phone.',
                            style: TextStyle(
                              color: isDark ? AppColors.darkTextSecondary : const Color(0xFF6D28D9),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF8B5CF6),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await SoundSchedulerService().requestCalendarPermission();
                        _checkCalendarPermission();
                      },
                      child: const Text('Grant', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            if (activeMeeting != null && syncEnabled)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.volume_off_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              '🔴 MEETING IN PROGRESS · PHONE SILENCED',
                              style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            activeMeeting.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Until ${activeMeeting.formattedTime.split('–').last.trim()} · ${activeMeeting.silenceMode.label} Mode Active',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Calendar Status Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.accentGreen.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.event_available_rounded, color: AppColors.accentGreen, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Calendar Engine Active',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Monitoring busy meeting slots & silence schedules',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accentGreen.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'CONNECTED',
                      style: TextStyle(
                        color: AppColors.accentGreen,
                        fontWeight: FontWeight.w800,
                        fontSize: 9.5,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Master Settings Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? const Color(0x1F000000) : const Color(0x0817213A),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.violetAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.calendar_month_rounded, color: AppColors.violetAccent, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Calendar Meeting Silencer',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Automatic silence during scheduled meetings',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: syncEnabled,
                        activeTrackColor: AppColors.violetAccent,
                        onChanged: (val) async {
                          if (val) {
                            final ok = await PermissionGuard.checkAndPromptCalendar(context);
                            if (!ok) return;
                          }
                          _meetingRepo.setCalendarSyncEnabled(val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Automatically silences your phone when a scheduled meeting starts, and restores normal sound once it concludes.',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  const SizedBox(height: 14),

                  // Pre-meeting buffer settings
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pre-Meeting Buffer',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Silence ${_meetingRepo.bufferMinutes}m prior to start',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        children: [0, 5, 10].map((mins) {
                          final isSel = _meetingRepo.bufferMinutes == mins;
                          return ChoiceChip(
                            label: Text(mins == 0 ? 'Exact' : '${mins}m early'),
                            selected: isSel,
                            selectedColor: AppColors.violetAccent,
                            labelStyle: TextStyle(
                              color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (val) {
                              if (val) _meetingRepo.setBufferMinutes(mins);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Header & Add Meeting button
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 420;
                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Meetings (${meetings.length})',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.violetAccent,
                                side: const BorderSide(color: AppColors.violetAccent),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () async {
                                final count = await _meetingRepo.syncDeviceCalendar();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(count > 0
                                          ? 'Synced $count event(s) from device calendar!'
                                          : 'Device calendar synced. No new events found.'),
                                      backgroundColor: AppColors.violetAccent,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.sync_rounded, size: 16),
                              label: const Text('Sync', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12), overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.violetAccent,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () => _showAddMeetingSheet(),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add Meeting', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13), overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Your Meetings (${meetings.length})',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.violetAccent,
                            side: const BorderSide(color: AppColors.violetAccent),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () async {
                            final count = await _meetingRepo.syncDeviceCalendar();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(count > 0
                                      ? 'Synced $count event(s) from device calendar!'
                                      : 'Device calendar synced. No new events found.'),
                                  backgroundColor: AppColors.violetAccent,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.sync_rounded, size: 16),
                          label: const Text('Sync', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.violetAccent,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => _showAddMeetingSheet(),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Meeting', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),

            if (meetings.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.event_busy_rounded, size: 44, color: Color(0xFF94A3B8)),
                    const SizedBox(height: 12),
                    Text(
                      'No meetings scheduled yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap "Add Meeting" to schedule quiet zones with custom dates and times.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else
              // Clean Inset Grouped List Pattern for Meetings
              Container(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: meetings.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    indent: 64,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                  itemBuilder: (context, index) {
                    final meeting = meetings[index];
                    final isActiveNow = meeting.isCurrentlyActive(_meetingRepo.bufferMinutes) && syncEnabled;
                    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
                    final monthStr = months[meeting.startTime.month - 1];
                    final dayStr = meeting.startTime.day.toString();

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isActiveNow
                              ? AppColors.errorRed.withValues(alpha: 0.15)
                              : (meeting.isEnabled
                                  ? AppColors.violetAccent.withValues(alpha: 0.12)
                                  : (isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9))),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isActiveNow
                                ? AppColors.errorRed
                                : (meeting.isEnabled ? AppColors.violetAccent.withValues(alpha: 0.3) : Colors.transparent),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              monthStr,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: isActiveNow
                                    ? AppColors.errorRed
                                    : (meeting.isEnabled ? AppColors.violetAccent : (isDark ? AppColors.darkTextMuted : AppColors.textMuted)),
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              dayStr,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                                color: isActiveNow
                                    ? AppColors.errorRed
                                    : (meeting.isEnabled ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary) : (isDark ? AppColors.darkTextMuted : AppColors.textMuted)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              meeting.title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: meeting.isEnabled
                                    ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.textMuted),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isActiveNow) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.errorRed.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'MUTED NOW',
                                style: TextStyle(
                                  color: AppColors.errorRed,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: meeting.silenceMode.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              meeting.silenceMode.label.toUpperCase(),
                              style: TextStyle(
                                color: meeting.silenceMode.color,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(Icons.schedule_rounded, size: 12, color: isDark ? AppColors.darkTextMuted : AppColors.textMuted),
                            const SizedBox(width: 4),
                            Text(
                              meeting.formattedTime,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.location_on_outlined, size: 12, color: isDark ? AppColors.darkTextMuted : AppColors.textMuted),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                meeting.location.isNotEmpty ? meeting.location : 'Online',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch.adaptive(
                            value: meeting.isEnabled,
                            activeTrackColor: AppColors.violetAccent,
                            onChanged: (val) async {
                              if (val) {
                                final ok = await PermissionGuard.checkAndPromptCalendar(context);
                                if (!ok) return;
                                if (meeting.silenceMode != SilenceMode.normal && meeting.silenceMode != SilenceMode.vibrate) {
                                  final dndOk = await PermissionGuard.checkAndPromptDnd(context, routineTitle: meeting.title);
                                  if (!dndOk) return;
                                }
                              }
                              _meetingRepo.toggleMeeting(meeting.id, val);
                            },
                          ),
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 18,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                            onSelected: (action) async {
                              if (action == 'edit') {
                                _showAddMeetingSheet(existing: meeting);
                              } else if (action == 'simulate') {
                                await _meetingRepo.simulateMeetingNow(meeting.id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Simulating active meeting: "${meeting.title}" — Phone silenced!'),
                                      backgroundColor: AppColors.violetAccent,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              } else if (action == 'delete') {
                                _meetingRepo.deleteMeeting(meeting.id);
                              }
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(
                                value: 'simulate',
                                child: Row(
                                  children: [
                                    Icon(Icons.play_circle_outline_rounded, size: 16),
                                    SizedBox(width: 8),
                                    Text('Simulate Now'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_rounded, size: 16),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.errorRed),
                                    SizedBox(width: 8),
                                    Text('Delete', style: TextStyle(color: AppColors.errorRed)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MeetingCard extends StatelessWidget {
  final MeetingEventItem meeting;
  final bool isActiveNow;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSimulate;

  const _MeetingCard({
    required this.meeting,
    required this.isActiveNow,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onSimulate,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const purple = AppColors.violetAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActiveNow
              ? purple
              : (meeting.isEnabled ? purple.withValues(alpha: 0.3) : (isDark ? AppColors.darkBorder : AppColors.lightBorder)),
          width: isActiveNow ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x060F172A),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: meeting.isEnabled
                      ? purple.withValues(alpha: 0.12)
                      : (isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isActiveNow ? Icons.volume_off_rounded : Icons.business_center_rounded,
                  color: meeting.isEnabled ? purple : const Color(0xFF94A3B8),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meeting.title,
                      style: TextStyle(
                        color: meeting.isEnabled
                            ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                            : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    // Date & Time badge
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: purple.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            meeting.formattedDate,
                            style: const TextStyle(
                              color: purple,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${meeting.formattedTime} (${meeting.durationMinutes}m)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (meeting.location.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.place_outlined, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              meeting.location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Switch.adaptive(
                value: meeting.isEnabled,
                activeTrackColor: purple,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isActiveNow ? const Color(0xFFEF4444).withValues(alpha: 0.15) : purple.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isActiveNow ? Icons.fiber_manual_record_rounded : Icons.flash_on_rounded,
                      color: isActiveNow ? const Color(0xFFDC2626) : purple,
                      size: 11,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isActiveNow ? 'SILENCE ACTIVE (${meeting.silenceMode.label})' : 'Priority 3 · ${meeting.silenceMode.label}',
                      style: TextStyle(
                        color: isActiveNow ? const Color(0xFFDC2626) : purple,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Test Simulation Button
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: purple.withValues(alpha: 0.12),
                      foregroundColor: purple,
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      minimumSize: const Size(54, 28),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: onSimulate,
                    child: const Text('Test Now', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.edit_outlined, size: 17, color: AppColors.textMuted),
                    onPressed: onEdit,
                  ),
                  IconButton(
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.textMuted),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
