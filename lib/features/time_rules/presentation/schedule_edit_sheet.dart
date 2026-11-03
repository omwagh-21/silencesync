import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/spacing.dart';
import '../domain/models/time_schedule.dart';

/// Professional Structured Form & Elegant Modal Sheet for Creating and Editing Silence Routines.
class ScheduleEditSheet extends StatefulWidget {
  final TimeSchedule? existingSchedule;
  final ValueChanged<TimeSchedule> onSave;

  const ScheduleEditSheet({
    super.key,
    this.existingSchedule,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    TimeSchedule? existingSchedule,
    required ValueChanged<TimeSchedule> onSave,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ScheduleEditSheet(
        existingSchedule: existingSchedule,
        onSave: onSave,
      ),
    );
  }

  @override
  State<ScheduleEditSheet> createState() => _ScheduleEditSheetState();
}

class _ScheduleEditSheetState extends State<ScheduleEditSheet> {
  late final TextEditingController _titleController;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late List<int> _repeatDays;
  late SilenceMode _mode;
  late int _iconCode;

  @override
  void initState() {
    super.initState();
    final s = widget.existingSchedule;
    if (s != null) {
      _titleController = TextEditingController(text: s.title);
      _startTime = s.startTime;
      _endTime = s.endTime;
      _repeatDays = List<int>.from(s.repeatDays);
      _mode = s.mode;
      _iconCode = s.iconCode;
    } else {
      _titleController = TextEditingController(text: 'Focus time');
      _startTime = const TimeOfDay(hour: 9, minute: 0);
      _endTime = const TimeOfDay(hour: 17, minute: 0);
      _repeatDays = [1, 2, 3, 4, 5]; // Weekdays
      _mode = SilenceMode.silent;
      _iconCode = 1;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _applyPreset(String title, TimeOfDay start, TimeOfDay end, List<int> days, SilenceMode mode, int icon) {
    setState(() {
      _titleController.text = title;
      _startTime = start;
      _endTime = end;
      _repeatDays = List<int>.from(days);
      _mode = mode;
      _iconCode = icon;
    });
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
      helpText: 'SELECT START TIME',
    );
    if (picked != null) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
      helpText: 'SELECT END TIME',
    );
    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  void _toggleDay(int day) {
    setState(() {
      if (_repeatDays.contains(day)) {
        if (_repeatDays.length > 1) {
          _repeatDays.remove(day);
        }
      } else {
        _repeatDays.add(day);
      }
    });
  }

  void _setWeekdays() {
    setState(() => _repeatDays = [1, 2, 3, 4, 5]);
  }

  void _setWeekends() {
    setState(() => _repeatDays = [6, 7]);
  }

  void _setEveryday() {
    setState(() => _repeatDays = [1, 2, 3, 4, 5, 6, 7]);
  }

  String _formatTimeOfDay(TimeOfDay tod) {
    final period = tod.period == DayPeriod.pm ? 'PM' : 'AM';
    final standardHour = tod.hourOfPeriod == 0 ? 12 : tod.hourOfPeriod;
    final minute = tod.minute.toString().padLeft(2, '0');
    return '$standardHour:$minute $period';
  }

  bool get _crossesMidnight {
    return (_startTime.hour * 60 + _startTime.minute) >= (_endTime.hour * 60 + _endTime.minute);
  }

  int get _calculatedDurationMinutes {
    final start = _startTime.hour * 60 + _startTime.minute;
    final end = _endTime.hour * 60 + _endTime.minute;
    if (end > start) return end - start;
    return (24 * 60 - start) + end;
  }

  String get _durationFormatted {
    final total = _calculatedDurationMinutes;
    final h = total ~/ 60;
    final m = total % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m duration';
    if (h > 0) return '${h}h duration';
    return '${m}m duration';
  }

  String get _formattedDaysSummary {
    if (_repeatDays.length == 7) return 'Every day';
    if (_repeatDays.length == 5 && !_repeatDays.contains(6) && !_repeatDays.contains(7)) return 'Weekdays (Mon - Fri)';
    if (_repeatDays.length == 2 && _repeatDays.contains(6) && _repeatDays.contains(7)) return 'Weekends (Sat & Sun)';
    const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
    final sorted = List<int>.from(_repeatDays)..sort();
    return sorted.map((d) => names[d] ?? '').join(', ');
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final isEnabled = widget.existingSchedule?.isEnabled ?? true;
    if (isEnabled && _mode != SilenceMode.normal && _mode != SilenceMode.vibrate) {
      final dndOk = await PermissionGuard.checkAndPromptDnd(context, routineTitle: title);
      if (!dndOk) return;
    }

    final schedule = TimeSchedule(
      id: widget.existingSchedule?.id ?? 'routine_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      startHour: _startTime.hour,
      startMinute: _startTime.minute,
      endHour: _endTime.hour,
      endMinute: _endTime.minute,
      repeatDays: _repeatDays,
      mode: _mode,
      isEnabled: isEnabled,
      iconCode: _iconCode,
      createdAt: widget.existingSchedule?.createdAt ?? DateTime.now(),
    );

    widget.onSave(schedule);

    final soundService = SoundSchedulerService();
    final canAlarm = await soundService.canScheduleExactAlarms();
    if (!canAlarm) {
      await soundService.requestExactAlarmPermission();
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCreating = widget.existingSchedule == null;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── DRAG HANDLE ──
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 6),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : const Color(0xFFD6DBEA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // ── MODAL HEADER BAR ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    size: 22,
                  ),
                  tooltip: 'Cancel',
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCreating ? 'Create Routine' : 'Edit Routine',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Text(
                        'Automate silence & ringer controls',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _submit,
                  child: Text(
                    isCreating ? 'Save' : 'Update',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

          // ── STRUCTURED FORM BODY ──
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                // SECTION: PRESETS
                _SectionTitle(title: 'QUICK TEMPLATES', isDark: isDark),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _PresetChip(
                        label: 'Focus time',
                        icon: Icons.work_outline_rounded,
                        onTap: () => _applyPreset(
                          'Focus time',
                          const TimeOfDay(hour: 9, minute: 0),
                          const TimeOfDay(hour: 17, minute: 0),
                          [1, 2, 3, 4, 5],
                          SilenceMode.silent,
                          1,
                        ),
                      ),
                      _PresetChip(
                        label: 'Wind down / Sleep',
                        icon: Icons.bedtime_outlined,
                        onTap: () => _applyPreset(
                          'Wind down',
                          const TimeOfDay(hour: 22, minute: 0),
                          const TimeOfDay(hour: 7, minute: 0),
                          [1, 2, 3, 4, 5, 6, 7],
                          SilenceMode.dnd,
                          2,
                        ),
                      ),
                      _PresetChip(
                        label: 'Library / Study',
                        icon: Icons.menu_book_rounded,
                        onTap: () => _applyPreset(
                          'Library / Study',
                          const TimeOfDay(hour: 14, minute: 0),
                          const TimeOfDay(hour: 18, minute: 0),
                          [1, 3, 5],
                          SilenceMode.silent,
                          3,
                        ),
                      ),
                      _PresetChip(
                        label: 'Workout / Gym',
                        icon: Icons.fitness_center_rounded,
                        onTap: () => _applyPreset(
                          'Workout / Gym',
                          const TimeOfDay(hour: 6, minute: 30),
                          const TimeOfDay(hour: 8, minute: 0),
                          [1, 2, 3, 4, 5, 6],
                          SilenceMode.vibrate,
                          4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // SECTION: ROUTINE DETAILS
                _SectionTitle(title: 'ROUTINE DETAILS', isDark: isDark),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
                    borderRadius: BorderRadius.circular(Spacing.radiusMd),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: TextField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      hintText: 'e.g., Focus time, Class, Sleep, Meeting',
                      prefixIcon: const Icon(Icons.edit_calendar_rounded, size: 20),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      suffixIcon: _titleController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () => setState(() => _titleController.clear()),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // SECTION: TIME SCHEDULE & DURATION
                _SectionTitle(title: 'TIME & DURATION', isDark: isDark),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TimePickTile(
                        label: 'STARTS AT',
                        timeStr: _formatTimeOfDay(_startTime),
                        icon: Icons.play_arrow_rounded,
                        onTap: _pickStartTime,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TimePickTile(
                        label: 'ENDS AT',
                        timeStr: _formatTimeOfDay(_endTime),
                        icon: Icons.stop_rounded,
                        onTap: _pickEndTime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Duration & midnight tag row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCardElevated : const Color(0xFFEDF2F7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.timelapse_rounded,
                            size: 13,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _durationFormatted,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_crossesMidnight) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.violetAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.nightlight_round, size: 13, color: AppColors.violetAccent),
                            SizedBox(width: 4),
                            Text(
                              '+1 day · Crosses midnight',
                              style: TextStyle(
                                color: AppColors.violetAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),

                // SECTION: REPEAT SCHEDULE
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _SectionTitle(title: 'REPEAT DAYS', isDark: isDark),
                    Row(
                      children: [
                        _FilterTextBtn(label: 'Weekdays', onTap: _setWeekdays),
                        const SizedBox(width: 4),
                        _FilterTextBtn(label: 'Weekends', onTap: _setWeekends),
                        const SizedBox(width: 4),
                        _FilterTextBtn(label: 'Every day', onTap: _setEveryday),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final day in [
                      (1, 'M', 'Mon'),
                      (2, 'T', 'Tue'),
                      (3, 'W', 'Wed'),
                      (4, 'T', 'Thu'),
                      (5, 'F', 'Fri'),
                      (6, 'S', 'Sat'),
                      (7, 'S', 'Sun'),
                    ])
                      _DayToggleCircle(
                        label: day.$2,
                        isSelected: _repeatDays.contains(day.$1),
                        onTap: () => _toggleDay(day.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 22),

                // SECTION: SILENCE MODE
                _SectionTitle(title: 'SOUND BEHAVIOR', isDark: isDark),
                const SizedBox(height: 8),
                for (final mode in SilenceMode.values)
                  _StructuredModeTile(
                    mode: mode,
                    isSelected: _mode == mode,
                    onTap: () => setState(() => _mode = mode),
                  ),

                const SizedBox(height: 16),
                // Summary banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCardElevated : const Color(0xFFF1F5FD),
                    borderRadius: BorderRadius.circular(Spacing.radiusMd),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Mutes phone to ${_mode.label} mode from ${_formatTimeOfDay(_startTime)} to ${_formatTimeOfDay(_endTime)} on $_formattedDaysSummary.',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── FIXED ACTION FOOTER ──
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).viewPadding.bottom),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              border: Border(
                top: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
                        side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
                        elevation: 0,
                      ),
                      onPressed: _submit,
                      child: Text(
                        isCreating ? 'Save Routine' : 'Update Routine',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final bool isDark;

  const _SectionTitle({required this.title, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimePickTile extends StatelessWidget {
  final String label;
  final String timeStr;
  final IconData icon;
  final VoidCallback onTap;

  const _TimePickTile({
    required this.label,
    required this.timeStr,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
            borderRadius: BorderRadius.circular(Spacing.radiusMd),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: AppColors.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayToggleCircle extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _DayToggleCircle({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9)),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? Colors.white
                : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _StructuredModeTile extends StatelessWidget {
  final SilenceMode mode;
  final bool isSelected;
  final VoidCallback onTap;

  const _StructuredModeTile({
    required this.mode,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? mode.color.withValues(alpha: isDark ? 0.16 : 0.08)
                  : (isDark ? AppColors.darkInputFill : Colors.white),
              borderRadius: BorderRadius.circular(Spacing.radiusMd),
              border: Border.all(
                color: isSelected
                    ? mode.color
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: mode.color.withValues(alpha: isDark ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(mode.icon, color: mode.color, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                              : (isDark ? AppColors.darkTextSecondary : AppColors.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        mode.description,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Radio<SilenceMode>(
                  value: mode,
                  groupValue: isSelected ? mode : null,
                  activeColor: mode.color,
                  onChanged: (_) => onTap(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterTextBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _FilterTextBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
