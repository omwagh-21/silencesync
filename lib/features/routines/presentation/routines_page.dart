import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../../meetings/presentation/meetings_page.dart';
import '../../time_rules/data/schedule_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../../time_rules/presentation/schedule_edit_sheet.dart';

/// Dedicated main navigation tab: ROUTINES (Tab 2).
/// Contains two internal sections via clean underline tabs:
/// 0: Schedules | 1: Meetings
class RoutinesPage extends StatefulWidget {
  final ScheduleRepository repository;
  final int initialTabIndex;
  final bool isGuest;

  const RoutinesPage({
    super.key,
    required this.repository,
    this.initialTabIndex = 0,
    this.isGuest = false,
  });

  @override
  State<RoutinesPage> createState() => _RoutinesPageState();
}

class _RoutinesPageState extends State<RoutinesPage> {
  late int _section;

  @override
  void initState() {
    super.initState();
    _section = widget.initialTabIndex.clamp(0, 1);
  }

  @override
  void didUpdateWidget(covariant RoutinesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      setState(() => _section = widget.initialTabIndex.clamp(0, 1));
    }
  }

  void _selectSection(int idx) {
    setState(() => _section = idx.clamp(0, 1));
  }

  void _openScheduleEditor({TimeSchedule? existing}) {
    ScheduleEditSheet.show(
      context,
      existingSchedule: existing,
      onSave: (schedule) async {
        if (existing == null) {
          await widget.repository.addSchedule(schedule);
        } else {
          await widget.repository.updateSchedule(schedule);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                CustomConfig.formatMessage(
                  CustomConfig.scheduleSavedMessage,
                  {'title': schedule.title},
                ),
              ),
            ),
          );
        }
      },
    );
  }

  Future<void> _createPreset({
    required String title,
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
    required List<int> repeatDays,
    required SilenceMode mode,
    required int iconCode,
  }) async {
    if (mode == SilenceMode.silent || mode == SilenceMode.dnd) {
      final ok = await PermissionGuard.checkAndPromptDnd(context, routineTitle: title);
      if (!ok) return;
    }
    final schedule = TimeSchedule(
      id: 'routine_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      startHour: startHour,
      startMinute: startMinute,
      endHour: endHour,
      endMinute: endMinute,
      repeatDays: repeatDays,
      mode: mode,
      isEnabled: true,
      iconCode: iconCode,
      createdAt: DateTime.now(),
    );
    await widget.repository.addSchedule(schedule);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added "$title" schedule.')),
      );
    }
  }

  Future<void> _confirmDelete(TimeSchedule schedule) async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Delete Schedule?',
      message: 'Remove "${schedule.title}" permanently? Active alarms for it will be cancelled.',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      await widget.repository.deleteSchedule(schedule.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      floatingActionButton: _section == 0
          ? FloatingActionButton.extended(
              heroTag: 'routines_add_schedule_fab',
              onPressed: () => _openScheduleEditor(),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'New Schedule',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            // Header + clean underline section tabs
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          CustomConfig.routinesScreenTitle,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: CustomConfig.headlineLargeFontSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        Text(
                          CustomConfig.routinesScreenSubtitle,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 13,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_section == 0)
                    ListenableBuilder(
                      listenable: widget.repository,
                      builder: (context, _) {
                        if (widget.repository.activeSchedule == null) {
                          return const SizedBox.shrink();
                        }
                        return TextButton.icon(
                          onPressed: widget.repository.restoreSoundNow,
                          icon: const Icon(Icons.volume_up_rounded, size: 17),
                          label: const Text('Restore'),
                        );
                      },
                    ),
                  IconButton(
                    tooltip: 'Sync schedules',
                    onPressed: widget.repository.checkAndApplyScheduleNow,
                    icon: Icon(Icons.sync_rounded, color: AppColors.textSecondary(context)),
                  ),
                ],
              ),
            ),
            AppSectionTabs<int>(
              items: const [
                AppSectionTabItem(
                  value: 0,
                  label: 'Schedules',
                  icon: Icons.schedule_rounded,
                ),
                AppSectionTabItem(
                  value: 1,
                  label: 'Meetings',
                  icon: Icons.event_note_outlined,
                ),
              ],
              selectedValue: _section,
              onChanged: _selectSection,
            ),

            // Content
            Expanded(
              child: IndexedStack(
                index: _section,
                children: [
                  // 0: Schedules (isolated day filter & lazy sliver list)
                  _SchedulesSection(
                    repository: widget.repository,
                    onEditSchedule: (s) => _openScheduleEditor(existing: s),
                    onNewSchedule: () => _openScheduleEditor(),
                    onCreatePreset: _createPreset,
                    onConfirmDelete: _confirmDelete,
                  ),

                  // 1: Meetings (preserves full calendar sync, manual add/edit/delete, buffers, simulation)
                  MeetingsPage(onRefresh: widget.repository.refreshState),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SchedulesSection extends StatefulWidget {
  final ScheduleRepository repository;
  final ValueChanged<TimeSchedule> onEditSchedule;
  final VoidCallback onNewSchedule;
  final Future<void> Function({
    required String title,
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
    required List<int> repeatDays,
    required SilenceMode mode,
    required int iconCode,
  }) onCreatePreset;
  final Future<void> Function(TimeSchedule schedule) onConfirmDelete;

  const _SchedulesSection({
    required this.repository,
    required this.onEditSchedule,
    required this.onNewSchedule,
    required this.onCreatePreset,
    required this.onConfirmDelete,
  });

  @override
  State<_SchedulesSection> createState() => _SchedulesSectionState();
}

class _SchedulesSectionState extends State<_SchedulesSection> {
  int _dayFilter = 0; // 0 = All, 1 = Mon .. 7 = Sun
  List<TimeSchedule> _filtered = const [];

  @override
  void initState() {
    super.initState();
    widget.repository.addListener(_recomputeFiltered);
    _recomputeFiltered();
  }

  @override
  void didUpdateWidget(covariant _SchedulesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      oldWidget.repository.removeListener(_recomputeFiltered);
      widget.repository.addListener(_recomputeFiltered);
      _recomputeFiltered();
    }
  }

  @override
  void dispose() {
    widget.repository.removeListener(_recomputeFiltered);
    super.dispose();
  }

  void _recomputeFiltered() {
    final schedules = widget.repository.schedules;
    if (_dayFilter == 0) {
      _filtered = schedules;
    } else {
      _filtered = schedules
          .where((s) => s.repeatDays.isEmpty || s.repeatDays.contains(_dayFilter))
          .toList(growable: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final filtered = _filtered;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverList.list(
                children: [
                  // Day filter chips
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final d in const [
                          (0, 'All Days'),
                          (1, 'Mon'),
                          (2, 'Tue'),
                          (3, 'Wed'),
                          (4, 'Thu'),
                          (5, 'Fri'),
                          (6, 'Sat'),
                          (7, 'Sun'),
                        ]) ...[
                          ChoiceChip(
                            label: Text(d.$2),
                            selected: _dayFilter == d.$1,
                            onSelected: (_) => setState(() {
                              _dayFilter = d.$1;
                              _recomputeFiltered();
                            }),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Quick presets row
                  const SectionHeader(
                    title: 'Quick Presets',
                    subtitle: 'Add a common quiet schedule in one tap',
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _PresetChip(
                          icon: Icons.bedtime_outlined,
                          label: 'Sleep · 10 PM–7 AM',
                          onTap: () => widget.onCreatePreset(
                            title: 'Sleep',
                            startHour: 22,
                            startMinute: 0,
                            endHour: 7,
                            endMinute: 0,
                            repeatDays: const [1, 2, 3, 4, 5, 6, 7],
                            mode: SilenceMode.silent,
                            iconCode: 2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _PresetChip(
                          icon: Icons.work_outline_rounded,
                          label: 'Work · 9 AM–5 PM',
                          onTap: () => widget.onCreatePreset(
                            title: 'Work',
                            startHour: 9,
                            startMinute: 0,
                            endHour: 17,
                            endMinute: 0,
                            repeatDays: const [1, 2, 3, 4, 5],
                            mode: SilenceMode.vibrate,
                            iconCode: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _PresetChip(
                          icon: Icons.menu_book_rounded,
                          label: 'Study · 6–8 PM',
                          onTap: () => widget.onCreatePreset(
                            title: 'Study',
                            startHour: 18,
                            startMinute: 0,
                            endHour: 20,
                            endMinute: 0,
                            repeatDays: const [1, 2, 3, 4, 5],
                            mode: SilenceMode.silent,
                            iconCode: 3,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _PresetChip(
                          icon: Icons.fitness_center_rounded,
                          label: 'Gym · 6–7 AM',
                          onTap: () => widget.onCreatePreset(
                            title: 'Gym',
                            startHour: 6,
                            startMinute: 0,
                            endHour: 7,
                            endMinute: 0,
                            repeatDays: const [1, 3, 5],
                            mode: SilenceMode.vibrate,
                            iconCode: 4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  SectionHeader(
                    title: 'Your Schedules (${filtered.length})',
                    subtitle: _dayFilter == 0
                        ? 'Tap any schedule to edit times, days, or sound mode'
                        : 'Filtered by selected day',
                  ),
                  if (filtered.isEmpty)
                    EmptyState(
                      icon: Icons.schedule_rounded,
                      title: 'No schedules here',
                      message: _dayFilter == 0
                          ? 'Create your first automated quiet schedule.'
                          : 'No schedules repeat on this day.',
                      actionLabel: 'New Schedule',
                      onAction: widget.onNewSchedule,
                    ),
                ],
              ),
            ),
            if (filtered.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final s = filtered[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RoutineCard(
                        schedule: s,
                        onTap: () => widget.onEditSchedule(s),
                        onToggle: (val) async {
                          if (val &&
                              (s.mode == SilenceMode.silent ||
                                  s.mode == SilenceMode.dnd)) {
                            final ok = await PermissionGuard.checkAndPromptDnd(
                              context,
                              routineTitle: s.title,
                            );
                            if (!ok) return;
                          }
                          await widget.repository.toggleSchedule(s.id, val);
                        },
                        trailingMenu: PopupMenuButton<String>(
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 18,
                            color: AppColors.textSecondary(context),
                          ),
                          color: AppColors.card(context),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Spacing.radiusSm),
                            side: BorderSide(color: AppColors.divider(context)),
                          ),
                          onSelected: (action) async {
                            switch (action) {
                              case 'edit':
                                widget.onEditSchedule(s);
                                break;
                              case 'duplicate':
                                await widget.repository.duplicateSchedule(s.id);
                                break;
                              case 'test':
                                await widget.repository.testSilenceMode(s.mode);
                                break;
                              case 'restore':
                                await widget.repository.restoreSoundNow();
                                break;
                              case 'delete':
                                await widget.onConfirmDelete(s);
                                break;
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 17),
                                  SizedBox(width: 8),
                                  Text('Edit'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'duplicate',
                              child: Row(
                                children: [
                                  Icon(Icons.copy_outlined, size: 17),
                                  SizedBox(width: 8),
                                  Text('Duplicate'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'test',
                              child: Row(
                                children: [
                                  Icon(Icons.play_arrow_outlined, size: 17),
                                  SizedBox(width: 8),
                                  Text('Test Mode'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'restore',
                              child: Row(
                                children: [
                                  Icon(Icons.volume_up_outlined, size: 17),
                                  SizedBox(width: 8),
                                  Text('Restore Sound'),
                                ],
                              ),
                            ),
                            PopupMenuDivider(),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.error),
                                  SizedBox(width: 8),
                                  Text('Delete', style: TextStyle(color: AppColors.error)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        );
      },
    );
  }
}

class _PresetChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PresetChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: AppColors.primary(context)),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary(context),
        ),
      ),
      backgroundColor: AppColors.card(context),
      side: BorderSide(color: AppColors.divider(context)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
      onPressed: onTap,
    );
  }
}
