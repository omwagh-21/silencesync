import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/meeting_repository.dart';

/// Redesigned Meetings section inside Routines tab.
/// Preserves calendar sync, manual creation/edit/delete, Today/Tomorrow/Custom date,
/// pre-meeting buffer, busy-only filter, default sound mode, and meeting simulation.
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

  Future<void> _syncCalendar() async {
    final ok = await PermissionGuard.checkAndPromptCalendar(context);
    if (!ok) return;
    final count = await _meetingRepo.syncDeviceCalendar();
    await _checkCalendarPermission();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? 'Synced $count event(s) from device calendar.'
                : 'Calendar synced. No new events found.',
          ),
        ),
      );
    }
  }

  Future<void> _showAddEditMeetingSheet({MeetingEventItem? existing}) async {
    final isEditing = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final locCtrl = TextEditingController(text: existing?.location ?? '');
    DateTime selectedDate = existing?.startTime ?? DateTime.now();
    TimeOfDay startTime = existing != null
        ? TimeOfDay(hour: existing.startTime.hour, minute: existing.startTime.minute)
        : TimeOfDay.now();
    int durationMins = existing?.durationMinutes ?? 45;
    SilenceMode mode = existing?.silenceMode ?? _meetingRepo.defaultSilenceMode;

    await CommonBottomSheet.show<void>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final pickedDay = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
          final diff = pickedDay.difference(today).inDays;
          final dateLabel = diff == 0
              ? 'Today'
              : (diff == 1
                  ? 'Tomorrow'
                  : CustomConfig.formatDate(selectedDate, pattern: CustomConfig.fullDateFormatPattern));

          return CommonBottomSheet(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isEditing ? 'Edit Meeting' : 'Add Meeting',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(ctx),
                    ),
                  ),
                  const SizedBox(height: 14),
                  CommonTextField(
                    controller: titleCtrl,
                    label: 'Meeting Title',
                    hintText: 'e.g. Team Standup, Client Call',
                    prefixIcon: const Icon(Icons.title_rounded),
                  ),
                  const SizedBox(height: 10),
                  CommonTextField(
                    controller: locCtrl,
                    label: 'Location / Platform (optional)',
                    hintText: 'e.g. Google Meet, Room B',
                    prefixIcon: const Icon(Icons.meeting_room_outlined),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Date: $dateLabel',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(ctx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Today'),
                        selected: diff == 0,
                        onSelected: (_) => setSheetState(() => selectedDate = DateTime.now()),
                      ),
                      ChoiceChip(
                        label: const Text('Tomorrow'),
                        selected: diff == 1,
                        onSelected: (_) => setSheetState(
                          () => selectedDate = DateTime.now().add(const Duration(days: 1)),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                        label: const Text('Custom date'),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 30)),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) setSheetState(() => selectedDate = picked);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: ctx,
                              initialTime: startTime,
                            );
                            if (picked != null) setSheetState(() => startTime = picked);
                          },
                          icon: const Icon(Icons.schedule_rounded, size: 17),
                          label: Text(CustomConfig.formatTimeOfDay(startTime)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CommonDropdown<int>(
                          value: [15, 30, 45, 60, 90, 120].contains(durationMins) ? durationMins : 45,
                          labelText: 'Duration',
                          items: const [
                            DropdownMenuItem(value: 15, child: Text('15 min')),
                            DropdownMenuItem(value: 30, child: Text('30 min')),
                            DropdownMenuItem(value: 45, child: Text('45 min')),
                            DropdownMenuItem(value: 60, child: Text('1 hour')),
                            DropdownMenuItem(value: 90, child: Text('1.5 hours')),
                            DropdownMenuItem(value: 120, child: Text('2 hours')),
                          ],
                          onChanged: (val) {
                            if (val != null) setSheetState(() => durationMins = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Sound mode during meeting',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(ctx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<SilenceMode>(
                      segments: const [
                        ButtonSegment(value: SilenceMode.silent, label: Text('Silent')),
                        ButtonSegment(value: SilenceMode.vibrate, label: Text('Vibrate')),
                        ButtonSegment(value: SilenceMode.dnd, label: Text('DND')),
                      ],
                      selected: {mode == SilenceMode.normal ? SilenceMode.silent : mode},
                      onSelectionChanged: (set) => setSheetState(() => mode = set.first),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () async {
                      final title = titleCtrl.text.trim().isEmpty
                          ? 'Scheduled Meeting'
                          : titleCtrl.text.trim();
                      final loc = locCtrl.text.trim().isEmpty ? 'Online' : locCtrl.text.trim();

                      if (mode == SilenceMode.silent || mode == SilenceMode.dnd) {
                        final ok = await PermissionGuard.checkAndPromptDnd(context, routineTitle: title);
                        if (!ok) return;
                      }

                      final startDt = DateTime(
                        selectedDate.year,
                        selectedDate.month,
                        selectedDate.day,
                        startTime.hour,
                        startTime.minute,
                      );
                      final endDt = startDt.add(Duration(minutes: durationMins));

                      if (isEditing) {
                        await _meetingRepo.updateMeeting(
                          existing.copyWith(
                            title: title,
                            location: loc,
                            startTime: startDt,
                            endTime: endDt,
                            silenceMode: mode,
                          ),
                        );
                      } else {
                        await _meetingRepo.addMeeting(
                          MeetingEventItem(
                            id: 'meet_${DateTime.now().millisecondsSinceEpoch}',
                            title: title,
                            calendarName: 'Manual Meeting',
                            location: loc,
                            startTime: startDt,
                            endTime: endDt,
                            isBusy: true,
                            isEnabled: true,
                            silenceMode: mode,
                          ),
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      widget.onRefresh?.call();
                    },
                    child: Text(isEditing ? 'Update Meeting' : 'Save Meeting'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    titleCtrl.dispose();
    locCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _meetingRepo,
      builder: (context, _) {
        final meetings = _meetingRepo.meetings;
        final syncEnabled = _meetingRepo.calendarSyncEnabled;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverList.list(
                children: [
            if (!_hasCalendarPermission) ...[
              PermissionCard(
                icon: Icons.calendar_today_outlined,
                title: 'Calendar permission missing',
                message: 'Grant access to automatically sync meetings from your device calendar.',
                actionLabel: 'Allow',
                onAction: () async {
                  await SoundSchedulerService().requestCalendarPermission();
                  await _checkCalendarPermission();
                },
              ),
              const SizedBox(height: 12),
            ],

            // Calendar Settings Card
            AppSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primary(context).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(Spacing.radiusSm),
                        ),
                        child: Icon(
                          Icons.calendar_month_outlined,
                          color: AppColors.primary(context),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Calendar Meeting Silencer',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              'Silence automatically during busy events',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 12,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      CommonSwitch(
                        value: syncEnabled,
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
                  const SizedBox(height: 12),
                  Divider(height: 1, color: AppColors.divider(context)),
                  const SizedBox(height: 10),

                  // Pre-meeting buffer
                  Text(
                    'Pre-Meeting Buffer',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [0, 5, 10, 15].map((mins) {
                      return ChoiceChip(
                        label: Text(mins == 0 ? 'Exact' : '${mins}m early'),
                        selected: _meetingRepo.bufferMinutes == mins,
                        onSelected: (_) => _meetingRepo.setBufferMinutes(mins),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),

                  // Default sound mode & Busy-only filter
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Busy events only',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ),
                      CommonSwitch(
                        value: _meetingRepo.onlyBusyEvents,
                        onChanged: _meetingRepo.setOnlyBusyEvents,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Default mode:',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 13,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final m in [SilenceMode.silent, SilenceMode.vibrate]) ...[
                        ChoiceChip(
                          label: Text(m.label),
                          selected: _meetingRepo.defaultSilenceMode == m,
                          onSelected: (_) => _meetingRepo.setDefaultSilenceMode(m),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Actions header
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Meetings (${meetings.length})',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _syncCalendar,
                  icon: const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('Sync'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _showAddEditMeetingSheet(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Add Meeting'),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (meetings.isEmpty)
              EmptyState(
                icon: Icons.event_available_outlined,
                title: 'No meetings yet',
                message: 'Sync your device calendar or add a meeting manually.',
                actionLabel: 'Add Meeting',
                onAction: () => _showAddEditMeetingSheet(),
              ),
                ],
              ),
            ),
            if (meetings.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
                sliver: SliverList.builder(
                  itemCount: meetings.length,
                  itemBuilder: (context, index) {
                    final m = meetings[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: MeetingCard(
                        meeting: m,
                        bufferMinutes: _meetingRepo.bufferMinutes,
                        onToggle: (val) async {
                          if (val &&
                              (m.silenceMode == SilenceMode.silent ||
                                  m.silenceMode == SilenceMode.dnd)) {
                            final ok = await PermissionGuard.checkAndPromptDnd(
                              context,
                              routineTitle: m.title,
                            );
                            if (!ok) return;
                          }
                          await _meetingRepo.toggleMeeting(m.id, val);
                        },
                        onEdit: () => _showAddEditMeetingSheet(existing: m),
                        onSimulate: () async {
                          await _meetingRepo.simulateMeetingNow(m.id);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Simulating meeting "${m.title}".')),
                            );
                          }
                        },
                        onDelete: () => _meetingRepo.deleteMeeting(m.id),
                      ),
                    );
                  },
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
          ],
        );
      },
    );
  }
}
