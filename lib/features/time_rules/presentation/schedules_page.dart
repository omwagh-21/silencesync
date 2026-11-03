import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_guard_dialog.dart';
import '../../calls/presentation/emergency_calls_page.dart';
import '../../contacts/presentation/contacts_page.dart';
import '../../location/presentation/geofences_page.dart';
import '../../meetings/presentation/meetings_page.dart';
import '../../rules/presentation/rule_engine_page.dart';
import '../data/schedule_repository.dart';
import '../domain/models/time_schedule.dart';
import 'ai_timetable_page.dart';
import 'schedule_edit_sheet.dart';
import 'widgets/background_setup_banner.dart';
import 'widgets/schedule_card.dart';

class SchedulesPage extends StatefulWidget {
  final ScheduleRepository repository;
  final int initialTabIndex;
  final bool isGuest;

  const SchedulesPage({
    super.key,
    required this.repository,
    this.initialTabIndex = 0,
    this.isGuest = false,
  });

  @override
  State<SchedulesPage> createState() => _SchedulesPageState();
}

class _SchedulesPageState extends State<SchedulesPage> {
  late int _activeTab;
  int _selectedTimelineDay = 0; // 0 = All Days, 1 = Mon ... 7 = Sun

  void _selectTab(int index) async {
    if (widget.isGuest && index != 0 && index != 1) {
      final moduleNames = {
        2: 'Geofences & Monitored Locations',
        3: 'Emergency Calls & VIP Safeguards',
        4: 'Contact Rules',
        5: 'Rule Engine & Priority Stack',
        6: 'AI Timetable Scanner',
      };
      final moduleName = moduleNames[index] ?? 'this feature';
      final loggedIn = await showGuestLoginPrompt(context, moduleName: moduleName);
      if (loggedIn && mounted) {
        setState(() => _activeTab = index);
      }
      return;
    }
    setState(() => _activeTab = index);
  }

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex;
  }

  @override
  void didUpdateWidget(covariant SchedulesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      setState(() {
        _activeTab = widget.initialTabIndex;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final schedules = widget.repository.schedules;
        final activeSchedule = widget.repository.activeSchedule;

        return Scaffold(
          backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
          body: SafeArea(
            child: Column(
              children: [
                // Top Header Row
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCard : Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isDark ? const Color(0x1F000000) : const Color(0x060F172A),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.alarm_on_rounded, color: AppColors.primary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Automations',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              'Automated quiet time & ringer control',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh state',
                        onPressed: () => widget.repository.refreshState(),
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                // Automation Category Horizontal Selector
                Container(
                  height: 44,
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    children: [
                      _CategoryTab(
                        label: 'Time Rules',
                        icon: Icons.schedule_rounded,
                        isSelected: _activeTab == 0,
                        accentColor: AppColors.primary,
                        onTap: () => _selectTab(0),
                      ),
                      const SizedBox(width: 8),
                      _CategoryTab(
                        label: 'Meetings',
                        icon: Icons.calendar_month_rounded,
                        isSelected: _activeTab == 1,
                        accentColor: AppColors.violetAccent,
                        onTap: () => _selectTab(1),
                      ),
                      const SizedBox(width: 8),
                      _CategoryTab(
                        label: 'Geofences',
                        icon: Icons.location_on_rounded,
                        isSelected: _activeTab == 2,
                        accentColor: AppColors.accentGreen,
                        onTap: () => _selectTab(2),
                      ),
                      const SizedBox(width: 8),
                      _CategoryTab(
                        label: 'Calls & VIP',
                        icon: Icons.phonelink_ring_rounded,
                        isSelected: _activeTab == 3,
                        accentColor: const Color(0xFFE11D48),
                        onTap: () => _selectTab(3),
                      ),
                      const SizedBox(width: 8),
                      _CategoryTab(
                        label: 'Contact Rules',
                        icon: Icons.contacts_rounded,
                        isSelected: _activeTab == 4,
                        accentColor: const Color(0xFF0F766E),
                        onTap: () => _selectTab(4),
                      ),
                      const SizedBox(width: 8),
                      _CategoryTab(
                        label: 'Rule Engine',
                        icon: Icons.account_tree_rounded,
                        isSelected: _activeTab == 5,
                        accentColor: AppColors.infoBlue,
                        onTap: () => _selectTab(5),
                      ),
                      const SizedBox(width: 8),
                      _CategoryTab(
                        label: '✨ AI Timetable',
                        icon: Icons.auto_awesome_rounded,
                        isSelected: _activeTab == 6,
                        accentColor: AppColors.secondary,
                        onTap: () => _selectTab(6),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Tab Content
                Expanded(
                  child: IndexedStack(
                    index: _activeTab,
                    children: [
                      // Tab 0: Time Routines (Optimized Lazy Sliver Rendering)
                      CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BackgroundSetupBanner(repository: widget.repository),
                                  _ActiveStatusHeaderCard(
                                    activeSchedule: activeSchedule,
                                    nativeRingerMode: widget.repository.nativeState.ringerMode,
                                    onRestoreSound: () => widget.repository.restoreSoundNow(),
                                  ),
                                  const SizedBox(height: 16),

                                  // AI Timetable Ingestion Quick Banner
                                  _AiTimetableQuickBanner(
                                    onTap: () => _selectTab(6),
                                  ),
                                  const SizedBox(height: 20),

                                  Row(
                                    children: [
                                      Text(
                                        'Your routines',
                                        style: TextStyle(
                                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${schedules.where((s) => s.isEnabled).length} active',
                                        style: TextStyle(
                                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Timeline Day Filter Strip
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        _TimelineDayChip(
                                          label: 'All Days',
                                          isSelected: _selectedTimelineDay == 0,
                                          count: schedules.length,
                                          onTap: () => setState(() => _selectedTimelineDay = 0),
                                        ),
                                        for (final d in [
                                          (1, 'Mon'),
                                          (2, 'Tue'),
                                          (3, 'Wed'),
                                          (4, 'Thu'),
                                          (5, 'Fri'),
                                          (6, 'Sat'),
                                          (7, 'Sun'),
                                        ])
                                          _TimelineDayChip(
                                            label: d.$2,
                                            isSelected: _selectedTimelineDay == d.$1,
                                            count: schedules.where((s) => s.repeatDays.contains(d.$1)).length,
                                            onTap: () => setState(() => _selectedTimelineDay = d.$1),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                              ),
                            ),
                          ),
                          Builder(
                            builder: (context) {
                              final filteredSchedules = _selectedTimelineDay == 0
                                  ? schedules
                                  : schedules.where((s) => s.repeatDays.contains(_selectedTimelineDay)).toList();

                              final sortedTimelineSchedules = List<TimeSchedule>.from(filteredSchedules)
                                ..sort((a, b) {
                                  if (a.isCurrentlyActive() && !b.isCurrentlyActive()) return -1;
                                  if (!a.isCurrentlyActive() && b.isCurrentlyActive()) return 1;
                                  final aMin = a.startHour * 60 + a.startMinute;
                                  final bMin = b.startHour * 60 + b.startMinute;
                                  return aMin.compareTo(bMin);
                                });

                              if (schedules.isEmpty) {
                                return SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 100),
                                  sliver: SliverToBoxAdapter(
                                    child: _EmptySchedulesView(
                                      onCreate: () => ScheduleEditSheet.show(
                                        context,
                                        onSave: (newSchedule) => widget.repository.addSchedule(newSchedule),
                                      ),
                                    ),
                                  ),
                                );
                              }

                              if (sortedTimelineSchedules.isEmpty) {
                                return SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 100),
                                  sliver: SliverToBoxAdapter(
                                    child: _TimelineEmptyDayView(
                                      selectedDay: _selectedTimelineDay,
                                      onCreate: () => ScheduleEditSheet.show(
                                        context,
                                        onSave: (newSchedule) => widget.repository.addSchedule(newSchedule),
                                      ),
                                    ),
                                  ),
                                );
                              }

                              return SliverPadding(
                                padding: const EdgeInsets.fromLTRB(22, 0, 22, 100),
                                sliver: SliverList.builder(
                                  itemCount: sortedTimelineSchedules.length,
                                  itemBuilder: (context, index) {
                                    final schedule = sortedTimelineSchedules[index];
                                    return ScheduleCard(
                                      key: ValueKey(schedule.id),
                                      schedule: schedule,
                                      showTimelineRail: true,
                                      isFirstInTimeline: index == 0,
                                      isLastInTimeline: index == sortedTimelineSchedules.length - 1,
                                      onToggle: (enabled) => widget.repository.toggleSchedule(schedule.id, enabled),
                                      onEdit: () => ScheduleEditSheet.show(
                                        context,
                                        existingSchedule: schedule,
                                        onSave: (updated) => widget.repository.updateSchedule(updated),
                                      ),
                                      onDelete: () => _confirmDeleteSchedule(context, schedule),
                                      onDuplicate: () => widget.repository.duplicateSchedule(schedule.id),
                                      onTestNow: () => _showTestSilenceModal(context, widget.repository, schedule),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ],
                      ),

                      // Tab 1: Calendar Meetings
                      const MeetingsPage(),

                      // Tab 2: Geofencing Locations
                      widget.isGuest
                          ? const _SignInRequiredFeature(feature: 'Geofences')
                          : GeofencesPage(
                              isActiveTab: _activeTab == 2,
                            ),

                      // Tab 3: Emergency & Repeat Calls
                      widget.isGuest
                          ? const _SignInRequiredFeature(feature: 'Calls')
                          : const EmergencyCallsPage(),

                      // Tab 4: Custom Contact Rules
                      const ContactsPage(),

                      // Tab 5: Smart Rule Engine & Conflict Hierarchy
                      const RuleEnginePage(),

                      // Tab 6: AI Timetable & Schedule Parser
                      AiTimetablePage(
                        repository: widget.repository,
                        onImportCompleted: () => setState(() => _activeTab = 0),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          floatingActionButton: _activeTab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 3,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Routine', style: TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: () => ScheduleEditSheet.show(
                    context,
                    onSave: (newSchedule) => widget.repository.addSchedule(newSchedule),
                  ),
                )
              : null,
        );
      },
    );
  }

  void _showTestSilenceModal(
    BuildContext context,
    ScheduleRepository repo,
    TimeSchedule schedule,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(schedule.mode.icon, color: AppColors.primary, size: 24),
                  const SizedBox(width: 10),
                  Text(
                    'Test Mode: ${schedule.mode.label}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Apply this silence mode immediately to verify your mobile hardware responds properly.',
                style: TextStyle(
                  color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569),
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        repo.restoreSoundNow();
                        Navigator.pop(ctx);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Restore Normal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        repo.testSilenceMode(schedule.mode);
                        Navigator.pop(ctx);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text('Silence Now (${schedule.mode.label})'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteSchedule(
    BuildContext context,
    TimeSchedule schedule,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Routine?'),
        content: Text('Are you sure you want to permanently delete "${schedule.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.repository.deleteSchedule(schedule.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Routine "${schedule.title}" deleted'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _SignInRequiredFeature extends StatelessWidget {
  final String feature;

  const _SignInRequiredFeature({required this.feature});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppColors.primary, size: 44),
            const SizedBox(height: 14),
            Text(
              'Sign in to use $feature',
              style: TextStyle(
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Sign in for free to unlock this feature.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isSelected ? accentColor : (isDark ? AppColors.darkCard : Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? Colors.transparent
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : [
                BoxShadow(
                  color: isDark ? const Color(0x1F000000) : const Color(0x040F172A),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? AppColors.darkTextSecondary : const Color(0xFF64748B)),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 12.5,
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

class _ActiveStatusHeaderCard extends StatelessWidget {
  final TimeSchedule? activeSchedule;
  final String nativeRingerMode;
  final VoidCallback onRestoreSound;

  const _ActiveStatusHeaderCard({
    required this.activeSchedule,
    required this.nativeRingerMode,
    required this.onRestoreSound,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isActive = activeSchedule != null;

    if (isActive) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF4F46E5), Color(0xFF3730A3)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x354F46E5),
              blurRadius: 22,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(radius: 3.5, backgroundColor: AppColors.accentGreen),
                      SizedBox(width: 6),
                      Text(
                        'ROUTINE ACTIVE NOW',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const Icon(Icons.nightlight_round, color: Colors.white, size: 26),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              activeSchedule!.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Silenced until ${activeSchedule!.formatTime(activeSchedule!.endHour, activeSchedule!.endMinute)} (${activeSchedule!.mode.label} mode)',
              style: const TextStyle(color: Color(0xFFE2E7FF), fontSize: 13),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: onRestoreSound,
              icon: const Icon(Icons.volume_up_rounded, size: 18),
              label: const Text('End Silence & Restore Sound'),
            ),
          ],
        ),
      );
    }

    // Idle Card
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x0817213A),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All routines idle',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Current phone ringer: $nativeRingerMode',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 12,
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

class _EmptySchedulesView extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptySchedulesView({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.schedule_rounded, color: AppColors.primary, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            'No schedules created yet',
            style: TextStyle(
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create routines to automatically silence your phone during work, sleep, or study sessions.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Create your first routine'),
          ),
        ],
      ),
    );
  }
}

class _AiTimetableQuickBanner extends StatelessWidget {
  final VoidCallback onTap;

  const _AiTimetableQuickBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF4338CA), Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x334F46E5),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0x2EFFFFFF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFFFDE047), size: 26),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'AI Schedule Generator',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 8),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(0xFFFDE047),
                              borderRadius: BorderRadius.all(Radius.circular(6)),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Text(
                                'AI POWERED',
                                style: TextStyle(
                                  color: Color(0xFF3B0764),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Upload student timetable image or syllabus to build quiet schedules',
                        style: TextStyle(color: Color(0xFFE0E7FF), fontSize: 12),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimelineDayChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final int count;
  final VoidCallback onTap;

  const _TimelineDayChip({
    required this.label,
    required this.isSelected,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkCard : Colors.white),
            borderRadius: BorderRadius.circular(10),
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.25)
                        : (isDark ? AppColors.darkCardElevated : const Color(0xFFEDF2F7)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineEmptyDayView extends StatelessWidget {
  final int selectedDay;
  final VoidCallback onCreate;

  const _TimelineEmptyDayView({
    required this.selectedDay,
    required this.onCreate,
  });

  String _dayName(int day) {
    const names = {1: 'Monday', 2: 'Tuesday', 3: 'Wednesday', 4: 'Thursday', 5: 'Friday', 6: 'Saturday', 7: 'Sunday'};
    return names[day] ?? 'this day';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.event_available_rounded, color: AppColors.primary, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            'No routines on ${_dayName(selectedDay)}',
            style: TextStyle(
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your ringer will follow normal system volume on ${_dayName(selectedDay)} unless a meeting or geofence rule triggers.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text('Add Routine for ${_dayName(selectedDay)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

