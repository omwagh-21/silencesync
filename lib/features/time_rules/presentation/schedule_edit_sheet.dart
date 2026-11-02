import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../domain/models/time_schedule.dart';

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

  String get _formattedDaysSummary {
    if (_repeatDays.length == 7) return 'Everyday';
    if (_repeatDays.length == 5 && !_repeatDays.contains(6) && !_repeatDays.contains(7)) return 'Weekdays';
    if (_repeatDays.length == 2 && _repeatDays.contains(6) && _repeatDays.contains(7)) return 'Weekends';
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

    // Verify background scheduling and alarm permissions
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

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : const Color(0xFFF9FAFD),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : const Color(0xFFD6DBEA),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existingSchedule == null ? 'Create Routine' : 'Edit Routine',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: isDark ? AppColors.darkTextMuted : AppColors.textMuted),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
              children: [
                // Quick Presets
                Text(
                  'QUICK PRESETS',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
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
                        label: 'Wind down',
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

                // Routine Title
                Text(
                  'ROUTINE NAME',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    hintText: 'e.g., Focus time, Sleep, Class, Meditation',
                    prefixIcon: Icon(Icons.schedule_rounded),
                  ),
                ),
                const SizedBox(height: 20),

                // Time Pickers
                Text(
                  'TIME SCHEDULE',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TimePickTile(
                        label: 'STARTS AT',
                        timeStr: _formatTimeOfDay(_startTime),
                        icon: Icons.play_circle_outline_rounded,
                        onTap: _pickStartTime,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TimePickTile(
                        label: 'ENDS AT',
                        timeStr: _formatTimeOfDay(_endTime),
                        icon: Icons.stop_circle_outlined,
                        onTap: _pickEndTime,
                      ),
                    ),
                  ],
                ),
                if (_crossesMidnight) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.violetAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.nightlight_round, size: 14, color: AppColors.violetAccent),
                        SizedBox(width: 6),
                        Text(
                          'Routine crosses midnight into the next morning',
                          style: TextStyle(color: AppColors.violetAccent, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // Repeat Days
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'REPEAT DAYS',
                      style: TextStyle(
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Row(
                      children: [
                        _FilterTextBtn(label: 'Weekdays', onTap: _setWeekdays),
                        const SizedBox(width: 6),
                        _FilterTextBtn(label: 'Weekends', onTap: _setWeekends),
                        const SizedBox(width: 6),
                        _FilterTextBtn(label: 'Everyday', onTap: _setEveryday),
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
                      _DayToggleChip(
                        label: day.$2,
                        isSelected: _repeatDays.contains(day.$1),
                        onTap: () => _toggleDay(day.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 22),

                // Sound Mode Selection
                Text(
                  'PHONE SILENCE MODE',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                for (final mode in SilenceMode.values)
                  _ModeSelectionTile(
                    mode: mode,
                    isSelected: _mode == mode,
                    onTap: () => setState(() => _mode = mode),
                  ),

                const SizedBox(height: 16),

                // Schedule Summary Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkInputFill : const Color(0xFFF0F4FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Will automatically mute your phone to ${_mode.label} mode from ${_formatTimeOfDay(_startTime)} to ${_formatTimeOfDay(_endTime)} on $_formattedDaysSummary.',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: _submit,
                    child: Text(
                      widget.existingSchedule == null ? 'Save Routine' : 'Update',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
      child: ActionChip(
        avatar: Icon(icon, size: 16, color: AppColors.primary),
        label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        backgroundColor: isDark ? AppColors.darkInputFill : Colors.white,
        side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onPressed: onTap,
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

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkInputFill : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              timeStr,
              style: TextStyle(
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _DayToggleChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _DayToggleChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkInputFill : Colors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? Colors.white
                : (isDark ? AppColors.darkTextSecondary : const Color(0xFF56627E)),
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _ModeSelectionTile extends StatelessWidget {
  final SilenceMode mode;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeSelectionTile({
    required this.mode,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.08)
            : (isDark ? AppColors.darkInputFill : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: isSelected ? 1.6 : 1,
        ),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onTap: onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.15)
                : (isDark ? AppColors.darkCard : const Color(0xFFF4F6FB)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            mode.icon,
            color: isSelected ? AppColors.primary : AppColors.textMuted,
            size: 20,
          ),
        ),
        title: Text(
          mode.label,
          style: TextStyle(
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 15,
          ),
        ),
        subtitle: Text(
          mode.description,
          style: TextStyle(
            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
        trailing: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? AppColors.primary : const Color(0xFFC4CBD9),
              width: isSelected ? 6 : 2,
            ),
          ),
        ),
      ),
    );
  }
}
