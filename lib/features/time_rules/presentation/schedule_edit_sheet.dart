import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../custom_config.dart';
import '../domain/models/time_schedule.dart';

/// Professional Structured Form & Minimalist Modal Sheet for Creating and Editing Silence Routines.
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
  late bool _isEnabled;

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
      _isEnabled = s.isEnabled;
    } else {
      _titleController = TextEditingController(text: 'College');
      _startTime = const TimeOfDay(hour: 8, minute: 30);
      _endTime = const TimeOfDay(hour: 13, minute: 30);
      _repeatDays = [1, 2, 3, 4, 5]; // Weekdays
      _mode = SilenceMode.silent;
      _iconCode = 3;
      _isEnabled = true;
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
      _isEnabled = true;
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
    return CustomConfig.formatTimeOfDay(tod);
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

    if (_isEnabled && _mode != SilenceMode.normal && _mode != SilenceMode.vibrate) {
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
      isEnabled: _isEnabled,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(CustomConfig.formatMessage(CustomConfig.scheduleSavedMessage, {'title': title})),
            ],
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final isCreating = widget.existingSchedule == null;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Spacing.radiusSheet)),
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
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
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 6),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    size: 20,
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
                          fontFamily: AppTypography.fontFamily,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        'Automate silence & ringer controls',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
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
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      color: primaryAccent,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

          // Body
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                // Presets
                _SectionTitle(title: 'QUICK PRESETS', isDark: isDark),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _PresetChip(
                        label: 'College',
                        icon: Icons.school_outlined,
                        onTap: () => _applyPreset(
                          'College',
                          const TimeOfDay(hour: 8, minute: 30),
                          const TimeOfDay(hour: 13, minute: 30),
                          [1, 2, 3, 4, 5],
                          SilenceMode.silent,
                          3,
                        ),
                      ),
                      _PresetChip(
                        label: 'Office',
                        icon: Icons.work_outline_rounded,
                        onTap: () => _applyPreset(
                          'Office',
                          const TimeOfDay(hour: 9, minute: 0),
                          const TimeOfDay(hour: 17, minute: 0),
                          [1, 2, 3, 4, 5],
                          SilenceMode.vibrate,
                          1,
                        ),
                      ),
                      _PresetChip(
                        label: 'Meeting',
                        icon: Icons.groups_outlined,
                        onTap: () => _applyPreset(
                          'Meeting',
                          const TimeOfDay(hour: 10, minute: 0),
                          const TimeOfDay(hour: 11, minute: 30),
                          [1, 2, 3, 4, 5],
                          SilenceMode.silent,
                          1,
                        ),
                      ),
                      _PresetChip(
                        label: 'Exam',
                        icon: Icons.assignment_outlined,
                        onTap: () => _applyPreset(
                          'Exam',
                          const TimeOfDay(hour: 14, minute: 0),
                          const TimeOfDay(hour: 17, minute: 0),
                          [1, 2, 3, 4, 5],
                          SilenceMode.silent,
                          3,
                        ),
                      ),
                      _PresetChip(
                        label: 'Sleep',
                        icon: Icons.bedtime_outlined,
                        onTap: () => _applyPreset(
                          'Sleep',
                          const TimeOfDay(hour: 22, minute: 30),
                          const TimeOfDay(hour: 7, minute: 0),
                          [1, 2, 3, 4, 5, 6, 7],
                          SilenceMode.dnd,
                          2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Routine Details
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
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 14.5,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'e.g., Focus time, Class, Sleep, Meeting',
                      hintStyle: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(Icons.edit_calendar_rounded, size: 19, color: primaryAccent),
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
                const SizedBox(height: 18),

                // Time Schedule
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
                    const SizedBox(width: 8),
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
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSecondaryBg : AppColors.lightSecondaryBg,
                        borderRadius: BorderRadius.circular(Spacing.radiusSm),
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
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_crossesMidnight) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: primaryAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(Spacing.radiusSm),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.nightlight_round, size: 12, color: primaryAccent),
                            const SizedBox(width: 4),
                            Text(
                              '+1 day · Crosses midnight',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                color: primaryAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),

                // Repeat Days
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
                const SizedBox(height: 20),

                // Silence Mode
                _SectionTitle(title: 'SOUND BEHAVIOR', isDark: isDark),
                const SizedBox(height: 8),
                RadioGroup<SilenceMode>(
                  groupValue: _mode,
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _mode = val);
                    }
                  },
                  child: Column(
                    children: [
                      for (final mode in SilenceMode.values)
                        _StructuredModeTile(
                          mode: mode,
                          isSelected: _mode == mode,
                          onTap: () => setState(() => _mode = mode),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                // Active Toggle
                _SectionTitle(title: 'ROUTINE STATUS', isDark: isDark),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
                    borderRadius: BorderRadius.circular(Spacing.radiusMd),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Turn ON routine now',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      _isEnabled ? 'Active: Will automatically silence on schedule' : 'Disabled: Inactive until you turn it on',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                    value: _isEnabled,
                    activeTrackColor: primaryAccent,
                    onChanged: (val) => setState(() => _isEnabled = val),
                  ),
                ),

                const SizedBox(height: 18),
                // Live Schedule Preview
                _SectionTitle(title: 'SCHEDULE PREVIEW', isDark: isDark),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCardElevated : AppColors.lightSecondaryBg,
                    borderRadius: BorderRadius.circular(Spacing.radiusMd),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: primaryAccent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(Spacing.radiusSm),
                            ),
                            child: Icon(
                              _iconCode == 2 ? Icons.bedtime_rounded : (_iconCode == 3 ? Icons.school_rounded : Icons.work_rounded),
                              color: primaryAccent,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _titleController.text.trim().isEmpty ? 'Untitled Routine' : _titleController.text.trim(),
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${_formatTimeOfDay(_startTime)} – ${_formatTimeOfDay(_endTime)} ($_durationFormatted)',
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: primaryAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: (_isEnabled ? AppColors.success : AppColors.textMuted).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(Spacing.radiusSm),
                            ),
                            child: Text(
                              _isEnabled ? 'ENABLED' : 'PAUSED',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                color: _isEnabled ? AppColors.success : AppColors.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(Icons.calendar_today_rounded, size: 14, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _formattedDaysSummary,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: primaryAccent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(Spacing.radiusSm),
                            ),
                            child: Text(
                              _mode.label,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Fixed Action Footer
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).viewPadding.bottom),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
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
                    height: 48,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
                        side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 14)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
                        elevation: 0,
                      ),
                      onPressed: _submit,
                      child: Text(
                        isCreating ? 'Save Routine' : 'Update Routine',
                        style: const TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 14.5, fontWeight: FontWeight.w600),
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
        fontFamily: AppTypography.fontFamily,
        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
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
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
              borderRadius: BorderRadius.circular(Spacing.radiusSm),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: primaryAccent),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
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
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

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
                  color: primaryAccent.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: Icon(icon, color: primaryAccent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        letterSpacing: -0.2,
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
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
          color: isSelected
              ? primaryAccent
              : (isDark ? AppColors.darkInputFill : AppColors.lightInputFill),
          border: Border.all(
            color: isSelected
                ? primaryAccent
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: isSelected
                ? Colors.white
                : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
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
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? mode.color.withValues(alpha: isDark ? 0.16 : 0.08)
                  : (isDark ? AppColors.darkInputFill : AppColors.lightCard),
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
                    color: mode.color.withValues(alpha: isDark ? 0.20 : 0.12),
                    borderRadius: BorderRadius.circular(Spacing.radiusSm),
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
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        mode.description,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Radio<SilenceMode>(
                  value: mode,
                  activeColor: mode.color,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: primaryAccent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: primaryAccent,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
