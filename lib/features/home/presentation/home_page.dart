import 'package:flutter/material.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/runtime_utils.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../core/widgets/guest_guard_dialog.dart';
import '../../../custom_config.dart';
import '../../activity/presentation/activity_history_page.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/widgets/account_suspended_dialog.dart';
import '../../calls/data/emergency_calls_repository.dart';
import '../../location/data/location_repository.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../onboarding/presentation/first_time_guide_sheet.dart';
import '../../places/presentation/places_page.dart';
import '../../protection/presentation/protection_page.dart';
import '../../routines/presentation/routines_page.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../settings/presentation/settings_page.dart';
import '../../time_rules/data/schedule_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';

/// Main 4-tab application shell:
/// HOME | ROUTINES | PLACES | PROTECTION
/// Profile & Settings are accessed from the Home header top-left avatar.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentTabIndex = 0;
  int _routinesInitialTab = 0;
  int _protectionInitialSection = 0;
  final Set<int> _visitedTabs = {0};
  bool _lastIsGuest = false;

  late final ScheduleRepository _scheduleRepo;
  late final AuthRepository _authRepo;
  late final ActivityService _activityService;
  late final LocationRepository _locationRepo;
  late final MeetingRepository _meetingRepo;
  late final EmergencyCallsRepository _callsRepo;
  late final RuleEngineService _ruleEngine;
  late final Listenable _homeListenable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleRepo = ScheduleRepository()..initialize();
    _authRepo = AuthRepository()..initialize();
    _lastIsGuest = _authRepo.isGuest;
    _authRepo.addListener(_onAuthChanged);
    _activityService = ActivityService()..initialize();
    _locationRepo = LocationRepository()..initialize();
    _meetingRepo = MeetingRepository()..initialize();
    _callsRepo = EmergencyCallsRepository()..initialize();
    _ruleEngine = RuleEngineService()..initialize();
    _homeListenable = Listenable.merge([
      _scheduleRepo,
      _authRepo,
      _activityService,
      _locationRepo,
      _meetingRepo,
      _callsRepo,
      _ruleEngine,
      ThemeController.instance,
    ]);

    if (!isFlutterTestEnvironment && CustomConfig.showAppGuideActions) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final shouldShow = await FirstTimeGuideSheet.shouldShowGuide();
        if (shouldShow && mounted) {
          FirstTimeGuideSheet.show(context, repository: _scheduleRepo);
        }
      });
    }
  }

  void _onAuthChanged() {
    if (!mounted) return;
    if (_authRepo.isAccountSuspended) {
      AccountSuspendedDialog.show(
        context,
        email: _authRepo.suspendedEmail,
        reason: _authRepo.suspensionMessage,
      );
    }
    if (_authRepo.isGuest != _lastIsGuest) {
      setState(() {
        _lastIsGuest = _authRepo.isGuest;
      });
    }
  }

  @override
  void dispose() {
    _authRepo.removeListener(_onAuthChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _authRepo.setAppInForeground(true);
      _locationRepo.setAppInForeground(true);
      _meetingRepo.setAppInForeground(true);
      _ruleEngine.setAppInForeground(true);
      _scheduleRepo.refreshState();
      _locationRepo.checkPermissionsAndServices();
      _authRepo.verifyAccountStatus();
    } else if (state == AppLifecycleState.paused) {
      _authRepo.setAppInForeground(false);
      _locationRepo.setAppInForeground(false);
      _meetingRepo.setAppInForeground(false);
      _ruleEngine.setAppInForeground(false);
      _scheduleRepo.syncNow();
    }
  }

  Future<void> _selectMainTab(int index, {int routinesSubTab = 0, int protectionSection = 0}) async {
    if (_authRepo.isGuest && (index == 2 || index == 3)) {
      final name = index == 2 ? 'Places & Geofencing' : 'Protection & Caller Safety';
      final ok = await showGuestLoginPrompt(context, moduleName: name);
      if (!ok || !mounted) return;
    }
    setState(() {
      if (index == 1) _routinesInitialTab = routinesSubTab;
      if (index == 3) _protectionInitialSection = protectionSection;
      _visitedTabs.add(index);
      _currentTabIndex = index;
    });
  }

  void _openSettings() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openActivityHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityHistoryPage(activityService: _activityService),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background(context),
      drawerEnableOpenDragGesture: _currentTabIndex == 0,
      drawer: SettingsPage(
        scheduleRepository: _scheduleRepo,
        authRepository: _authRepo,
        activityService: _activityService,
        callsRepository: _callsRepo,
        asSidebar: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: IndexedStack(
            index: _currentTabIndex,
            children: [
              ListenableBuilder(
                listenable: _homeListenable,
                builder: (context, _) => _HomeControlCenter(
                  scheduleRepo: _scheduleRepo,
                  authRepo: _authRepo,
                  activityService: _activityService,
                  locationRepo: _locationRepo,
                  meetingRepo: _meetingRepo,
                  callsRepo: _callsRepo,
                  ruleEngine: _ruleEngine,
                  onOpenSettings: _openSettings,
                  onOpenActivityHistory: _openActivityHistory,
                  onOpenRoutines: () => _selectMainTab(1, routinesSubTab: 0),
                  onOpenFlipSettings: () => _selectMainTab(3, protectionSection: 1),
                ),
              ),
              if (_visitedTabs.contains(1))
                RoutinesPage(
                  key: ValueKey('routines_${_routinesInitialTab}_$_lastIsGuest'),
                  repository: _scheduleRepo,
                  initialTabIndex: _routinesInitialTab,
                  isGuest: _lastIsGuest,
                )
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(2))
                PlacesPage(
                  locationRepo: _locationRepo,
                  isActiveTab: _currentTabIndex == 2,
                )
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(3))
                ProtectionPage(
                  repository: _callsRepo,
                  initialSection: _protectionInitialSection,
                )
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _currentTabIndex,
        onDestinationSelected: (idx) => _selectMainTab(idx),
      ),
    );
  }
}

class _HomeControlCenter extends StatelessWidget {
  final ScheduleRepository scheduleRepo;
  final AuthRepository authRepo;
  final ActivityService activityService;
  final LocationRepository locationRepo;
  final MeetingRepository meetingRepo;
  final EmergencyCallsRepository callsRepo;
  final RuleEngineService ruleEngine;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenActivityHistory;
  final VoidCallback onOpenRoutines;
  final VoidCallback onOpenFlipSettings;

  const _HomeControlCenter({
    required this.scheduleRepo,
    required this.authRepo,
    required this.activityService,
    required this.locationRepo,
    required this.meetingRepo,
    required this.callsRepo,
    required this.ruleEngine,
    required this.onOpenSettings,
    required this.onOpenActivityHistory,
    required this.onOpenRoutines,
    required this.onOpenFlipSettings,
  });

  String _effectiveModeCode() {
    final nativeMode = scheduleRepo.nativeState.ringerMode.toUpperCase();
    if (nativeMode != 'NORMAL') return nativeMode;
    return ruleEngine.currentEffectiveMode.code;
  }

  ({String? name, String reason, String? endTime, bool needsRestore}) _describeStatus() {
    final modeCode = _effectiveModeCode();
    final activeSched = scheduleRepo.activeSchedule;
    final activeMeeting = meetingRepo.calendarSyncEnabled ? meetingRepo.activeMeeting : null;
    final activePlace = locationRepo.activeGeofence;
    final winning = ruleEngine.winningRule;

    if (callsRepo.isCurrentlyFlipped && callsRepo.flipToSilenceEnabled) {
      return (
        name: 'Flip-to-Silence',
        reason: 'Your phone is placed face down.',
        endTime: 'Pick up your phone to restore sound.',
        needsRestore: true,
      );
    }
    if (activeMeeting != null) {
      return (
        name: activeMeeting.title,
        reason: 'Calendar meeting is active.',
        endTime: 'Returns to Normal at ${CustomConfig.formatTime(activeMeeting.endTime.hour, activeMeeting.endTime.minute)}.',
        needsRestore: modeCode != 'NORMAL',
      );
    }
    if (activePlace != null) {
      return (
        name: activePlace.name,
        reason: 'You are inside ${activePlace.name}.',
        endTime: 'Sound restores automatically when you leave.',
        needsRestore: modeCode != 'NORMAL',
      );
    }
    if (activeSched != null) {
      return (
        name: activeSched.title,
        reason: '${activeSched.title} routine is active.',
        endTime: 'Your phone will return to Normal at ${CustomConfig.formatTime(activeSched.endHour, activeSched.endMinute)}.',
        needsRestore: modeCode != 'NORMAL',
      );
    }
    if (winning != null) {
      final endLabel = winning.expiresAt != null
          ? 'Ends at ${CustomConfig.formatTime(winning.expiresAt!.hour, winning.expiresAt!.minute)}.'
          : null;
      return (
        name: winning.title,
        reason: '${winning.title} is controlling your sound.',
        endTime: endLabel,
        needsRestore: modeCode != 'NORMAL',
      );
    }
    if (modeCode != 'NORMAL') {
      return (
        name: null,
        reason: 'Set manually or via device controls.',
        endTime: null,
        needsRestore: true,
      );
    }
    return (
      name: null,
      reason: 'Calls, messages, and alerts will ring as usual.',
      endTime: null,
      needsRestore: false,
    );
  }

  ({String title, String timeRange, SilenceMode mode, String kind})? _findNextAutomation() {
    final now = DateTime.now();
    DateTime? bestStart;
    ({String title, String timeRange, SilenceMode mode, String kind})? best;

    // Check enabled schedules within next 7 days
    for (final s in scheduleRepo.schedules) {
      if (!s.isEnabled) continue;
      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        final date = now.add(Duration(days: dayOffset));
        if (s.repeatDays.isNotEmpty && !s.repeatDays.contains(date.weekday)) continue;
        final candidate = DateTime(date.year, date.month, date.day, s.startHour, s.startMinute);
        if (candidate.isAfter(now)) {
          if (bestStart == null || candidate.isBefore(bestStart)) {
            bestStart = candidate;
            best = (
              title: s.title,
              timeRange: s.formattedTimeRange,
              mode: s.mode,
              kind: dayOffset == 0 ? 'Today' : (dayOffset == 1 ? 'Tomorrow' : CustomConfig.formatDate(candidate, pattern: 'EEE')),
            );
          }
          break;
        }
      }
    }

    // Check upcoming meetings
    if (meetingRepo.calendarSyncEnabled) {
      for (final m in meetingRepo.meetings) {
        if (!m.isEnabled) continue;
        if (m.startTime.isAfter(now)) {
          if (bestStart == null || m.startTime.isBefore(bestStart)) {
            bestStart = m.startTime;
            best = (
              title: m.title,
              timeRange: m.formattedTime,
              mode: m.silenceMode,
              kind: m.formattedDate,
            );
          }
        }
      }
    }

    return best;
  }

  Widget? _buildSinglePermissionWarning(BuildContext context) {
    final status = scheduleRepo.reliabilityStatus;
    if (!status.hasDndAccess) {
      return PermissionCard(
        icon: Icons.do_not_disturb_on_outlined,
        title: 'DND permission missing',
        message: 'Allow Do Not Disturb so QuietTime can silence your phone.',
        actionLabel: 'Allow',
        accentColor: AppColors.error,
        onAction: scheduleRepo.requestDndAccess,
      );
    }
    if (!status.canScheduleExactAlarms) {
      return PermissionCard(
        icon: Icons.alarm_off_rounded,
        title: 'Exact alarms unavailable',
        message: 'Enable exact alarms so schedules start right on time.',
        actionLabel: 'Enable',
        onAction: scheduleRepo.requestExactAlarmPermission,
      );
    }
    if (!status.isBatteryOptimizationIgnored) {
      return PermissionCard(
        icon: Icons.battery_alert_rounded,
        title: 'Battery optimization active',
        message: 'Unrestrict battery so automation works while screen is off.',
        actionLabel: 'Fix',
        onAction: scheduleRepo.requestIgnoreBatteryOptimizations,
      );
    }
    if (!locationRepo.isLocationServiceEnabled && locationRepo.locations.isNotEmpty) {
      return PermissionCard(
        icon: Icons.gps_off_rounded,
        title: 'Location disabled',
        message: 'Turn on GPS for your saved quiet places.',
        actionLabel: 'Open',
        onAction: locationRepo.openLocationSettings,
      );
    }
    if (!status.hasNotificationPermission) {
      return PermissionCard(
        icon: Icons.notifications_off_outlined,
        title: 'Notifications disabled',
        message: 'Enable notifications for active quiet status and quick restore.',
        actionLabel: 'Allow',
        onAction: scheduleRepo.requestNotificationPermission,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = authRepo.currentUser;
    final firstName = (user != null && !user.isAnonymous && user.displayName.trim().isNotEmpty)
        ? user.displayName.trim().split(' ').first
        : null;
    final greeting = firstName != null
        ? '${CustomConfig.timeOfDayGreeting()}, $firstName'
        : CustomConfig.timeOfDayGreeting();
    final modeCode = _effectiveModeCode();
    final status = _describeStatus();
    final todayWeekday = DateTime.now().weekday;
    final todaysSchedules = scheduleRepo.schedules
        .where((s) => s.repeatDays.isEmpty || s.repeatDays.contains(todayWeekday))
        .toList();
    final nextAutomation = _findNextAutomation();
    final latestActivities = activityService.activities.take(3).toList();
    final permissionWarning = _buildSinglePermissionWarning(context);
    final activeControlRule = ruleEngine.winningRule;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await scheduleRepo.refreshState();
          await locationRepo.checkPermissionsAndServices();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // A. COMPACT TOP HEADER
            Row(
              children: [
                InkWell(
                  key: const Key('home_profile_settings_button'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: onOpenSettings,
                  child: ProfileAvatar(
                    avatarAsset: authRepo.selectedAvatarAsset,
                    initials: user?.initials ?? 'Q',
                    size: 40,
                    borderRadius: 20,
                    backgroundColor: AppColors.primary(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greeting,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.35,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        CustomConfig.formatDate(DateTime.now()),
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 12.5,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Activity History',
                  onPressed: onOpenActivityHistory,
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: AppColors.textPrimary(context),
                    size: 24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Guest notice (compact, only when guest)
            if (authRepo.isGuest && CustomConfig.showGuestModeBanner) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.primary(context).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                  border: Border.all(color: AppColors.primary(context).withValues(alpha: 0.22)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primary(context)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Guest mode · Sign in from Profile to unlock Places & Protection.',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 12,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // I. SINGLE COMPACT PERMISSION WARNING (only when needed)
            if (permissionWarning != null) ...[
              permissionWarning,
              const SizedBox(height: 12),
            ],

            // B. MAIN SOUND STATUS CARD
            SoundStatusCard(
              modeCode: modeCode,
              activeRoutineName: status.name,
              reasonText: status.reason,
              endTimeLabel: status.endTime,
              showRestoreButton: status.needsRestore,
              onRestoreSound: scheduleRepo.restoreSoundNow,
            ),
            const SizedBox(height: 14),

            // C. QUICK SOUND CONTROLS (Normal / Vibrate / Silent)
            if (CustomConfig.showManualSoundControls) ...[
              Row(
                children: [
                  Expanded(
                    child: SoundModeButton(
                      label: 'Normal',
                      icon: BrandModuleIconType.normal,
                      activeColor: AppColors.soundNormal,
                      isSelected: modeCode == 'NORMAL',
                      onTap: scheduleRepo.restoreSoundNow,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoundModeButton(
                      label: 'Vibrate',
                      icon: BrandModuleIconType.vibrate,
                      activeColor: AppColors.soundVibrate,
                      isSelected: modeCode == 'VIBRATE',
                      onTap: () => scheduleRepo.testSilenceMode(SilenceMode.vibrate),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoundModeButton(
                      label: 'Silent',
                      icon: BrandModuleIconType.silent,
                      activeColor: AppColors.soundSilent,
                      isSelected: modeCode == 'SILENT' || modeCode == 'DND',
                      onTap: () {
                        if (!scheduleRepo.isDndGranted) {
                          scheduleRepo.requestDndAccess();
                        } else {
                          scheduleRepo.testSilenceMode(SilenceMode.silent);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],

            // D. FLIP-TO-SILENCE — DIRECTLY ON HOME SCREEN
            if (CustomConfig.showFlipToSilenceCard) ...[
              FlipSilenceCard(
                isEnabled: callsRepo.flipToSilenceEnabled,
                isCurrentlyFlipped: callsRepo.isCurrentlyFlipped,
                behaviorLabel: callsRepo.flipSilenceMode == SilenceMode.vibrate
                    ? 'Vibrate'
                    : 'Silent',
                hapticFeedbackEnabled: callsRepo.flipVibrateFeedback,
                onToggle: callsRepo.setFlipToSilenceEnabled,
                onOpenSettings: onOpenFlipSettings,
              ),
              const SizedBox(height: 16),
            ],

            // E. ACTIVE AUTOMATION (plain language, no priority internals)
            if (activeControlRule != null) ...[
              const SectionHeader(title: CustomConfig.dashboardActiveRoutineTitle),
              AppSurfaceCard(
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.forSoundModeCode(activeControlRule.requestedMode.code)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(Spacing.radiusSm),
                      ),
                      child: Icon(
                        activeControlRule.icon,
                        color: AppColors.forSoundModeCode(activeControlRule.requestedMode.code),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeControlRule.title,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${activeControlRule.title} is controlling your sound.',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SoundModeBadge(mode: activeControlRule.requestedMode),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // F. NEXT AUTOMATION
            if (CustomConfig.showNextAutomationCard && nextAutomation != null) ...[
              const SectionHeader(title: CustomConfig.dashboardNextAutomationTitle),
              AppSurfaceCard(
                onTap: onOpenRoutines,
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary(context).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(Spacing.radiusSm),
                      ),
                      child: BrandModuleIcon(
                        BrandModuleIconType.routines,
                        color: AppColors.primary(context),
                        size: 20,
                        filled: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nextAutomation.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${nextAutomation.kind} · ${nextAutomation.timeRange}',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SoundModeBadge(mode: nextAutomation.mode),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // G. TODAY'S ROUTINES
            if (CustomConfig.showTodaysRoutinesSection) ...[
              SectionHeader(
                title: CustomConfig.dashboardTodaysRoutinesTitle,
                action: TextButton(
                  onPressed: onOpenRoutines,
                  child: const Text('View All'),
                ),
              ),
              if (todaysSchedules.isEmpty)
                AppSurfaceCard(
                  child: Text(
                    'No routines scheduled for today. Tap View All to add one.',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 13,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                )
              else
                ...todaysSchedules.take(4).map((s) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RoutineCard(
                      schedule: s,
                      compact: true,
                      onTap: onOpenRoutines,
                      onToggle: (val) => scheduleRepo.toggleSchedule(s.id, val),
                    ),
                  );
                }),
              const SizedBox(height: 14),
            ],

            // H. RECENT ACTIVITY (latest 2-3 events)
            if (CustomConfig.showRecentActivitySection) ...[
              SectionHeader(
                title: CustomConfig.dashboardRecentActivityTitle,
                action: TextButton(
                  onPressed: onOpenActivityHistory,
                  child: const Text('View History'),
                ),
              ),
              if (latestActivities.isEmpty)
                AppSurfaceCard(
                  child: Text(
                    'No recent events yet. Your sound changes will appear here.',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 13,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                )
              else
                ...latestActivities.map((item) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ActivityEventTile(item: item),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }
}
