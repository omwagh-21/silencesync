import 'package:flutter/material.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../../activity/presentation/activity_history_page.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/forgot_password_dialog.dart';
import '../../auth/presentation/login_screen.dart';
import '../../auth/presentation/widgets/user_agreement_dialog.dart';
import '../../calls/data/emergency_calls_repository.dart';
import '../../onboarding/presentation/first_time_guide_sheet.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../rules/presentation/rule_engine_page.dart';
import '../../time_rules/data/schedule_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';

/// Profile & Settings view accessed from the Home header avatar (NOT a bottom tab).
/// Can be rendered as a slide-out sidebar (`asSidebar: true`) or a full page.
/// Organized into: ACCOUNT, SOUND, AUTOMATION, PERMISSIONS, APPEARANCE, ACTIVITY, HELP.
class SettingsPage extends StatefulWidget {
  final ScheduleRepository scheduleRepository;
  final AuthRepository authRepository;
  final ActivityService activityService;
  final EmergencyCallsRepository callsRepository;
  final bool asSidebar;

  const SettingsPage({
    super.key,
    required this.scheduleRepository,
    required this.authRepository,
    required this.activityService,
    required this.callsRepository,
    this.asSidebar = false,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with WidgetsBindingObserver {
  final SoundSchedulerService _soundService = SoundSchedulerService();
  final RuleEngineService _ruleEngine = RuleEngineService();

  bool _hasDnd = true;
  bool _hasExactAlarms = true;
  bool _hasNotifications = true;
  bool _batteryIgnored = true;
  bool _hasLocation = true;
  bool _hasCalendar = true;
  bool _hasContacts = true;
  bool _hasPhoneState = true;
  bool _hasSms = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
      widget.scheduleRepository.refreshState();
    }
  }

  Future<void> _refreshPermissions() async {
    final results = await Future.wait([
      _soundService.isDndAccessGranted(),
      _soundService.canScheduleExactAlarms(),
      _soundService.isNotificationPermissionGranted(),
      _soundService.isIgnoringBatteryOptimizations(),
      _soundService.isLocationPermissionGranted(),
      _soundService.isCalendarPermissionGranted(),
      _soundService.isContactsPermissionGranted(),
      _soundService.isPhoneStatePermissionGranted(),
      _soundService.isSmsPermissionGranted(),
    ]);
    if (!mounted) return;
    setState(() {
      _hasDnd = results[0];
      _hasExactAlarms = results[1];
      _hasNotifications = results[2];
      _batteryIgnored = results[3];
      _hasLocation = results[4];
      _hasCalendar = results[5];
      _hasContacts = results[6];
      _hasPhoneState = results[7];
      _hasSms = results[8];
    });
  }

  void _openAvatarPicker() {
    ProfileAvatarPickerSheet.show(
      context,
      selectedAsset: widget.authRepository.selectedAvatarAsset,
      onSelect: (asset) => widget.authRepository.setAvatarAsset(asset),
    );
  }

  Future<void> _editDisplayName() async {
    final controller = TextEditingController(
      text: widget.authRepository.currentUser?.displayName ?? '',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Display Name'),
        content: CommonTextField(
          controller: controller,
          label: 'Display Name',
          hintText: 'Enter your name',
          prefixIcon: const Icon(Icons.person_outline_rounded),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final val = controller.text.trim();
              if (val.isNotEmpty) {
                await widget.authRepository.updateProfile(displayName: val);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> _handleSignOut() async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Sign Out?',
      message: 'Your saved routines, places, and settings remain stored on this device.',
      confirmLabel: 'Sign Out',
      isDestructive: true,
      icon: Icons.logout_rounded,
    );
    if (ok == true && mounted) {
      await widget.authRepository.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _clearHistory() async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Clear Activity History?',
      message: 'All recorded sound and automation logs on this device will be removed.',
      confirmLabel: 'Clear History',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      await widget.activityService.clearAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Activity history cleared.')),
        );
      }
    }
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/silencesync_heritage_refresh.png',
                width: 36,
                height: 36,
                cacheWidth: (36 * MediaQuery.devicePixelRatioOf(ctx)).round().clamp(32, 256),
                cacheHeight: (36 * MediaQuery.devicePixelRatioOf(ctx)).round().clamp(32, 256),
                errorBuilder: (_, _, _) => Icon(
                  Icons.volume_off_rounded,
                  color: AppColors.primary(ctx),
                  size: 32,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(CustomConfig.appName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(
                  CustomConfig.appTagline,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary(ctx)),
                ),
              ],
            ),
          ],
        ),
        content: Text(
          '${CustomConfig.appName} automates your phone sound profiles using schedules, calendar meetings, GPS places, face-down detection, and caller protection — all processed locally on your device.',
          style: TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.textSecondary(ctx)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.authRepository,
        widget.scheduleRepository,
        widget.activityService,
        widget.callsRepository,
        _ruleEngine,
        ThemeController.instance,
      ]),
      builder: (context, _) {
        final user = widget.authRepository.currentUser;
        final isGuest = user?.isAnonymous ?? true;

        final listContent = ListView(
          padding: EdgeInsets.fromLTRB(
            widget.asSidebar ? 14 : 16,
            widget.asSidebar ? 12 : 8,
            widget.asSidebar ? 14 : 16,
            36,
          ),
          children: [
              // ── ACCOUNT ──
              const _GroupLabel('ACCOUNT'),
              AppSurfaceCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        InkWell(
                          key: const Key('settings_profile_avatar_button'),
                          borderRadius: BorderRadius.circular(Spacing.radiusMd),
                          onTap: _openAvatarPicker,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ProfileAvatar(
                                avatarAsset: widget.authRepository.selectedAvatarAsset,
                                initials: user?.initials ?? 'G',
                                size: 56,
                                borderRadius: Spacing.radiusMd,
                                backgroundColor: primary,
                              ),
                              Positioned(
                                right: -4,
                                bottom: -4,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.card(context),
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.photo_camera_outlined,
                                    color: Colors.white,
                                    size: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user?.displayName ?? 'Guest User',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (isGuest ? AppColors.warning : AppColors.success)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isGuest ? 'GUEST' : 'ACTIVE',
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isGuest ? AppColors.warning : AppColors.success,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? 'Local guest session',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit display name',
                          onPressed: _editDisplayName,
                          icon: const Icon(Icons.edit_outlined, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('settings_choose_avatar_button'),
                        onPressed: _openAvatarPicker,
                        icon: const Icon(Icons.face_retouching_natural_rounded, size: 17),
                        label: const Text('Choose Profile Picture'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: AppColors.divider(context)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: isGuest
                              ? OutlinedButton.icon(
                                  style: widget.asSidebar
                                      ? OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        )
                                      : null,
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const LoginScreen(),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.person_add_outlined, size: 17),
                                  label: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('Sign Up', maxLines: 1),
                                  ),
                                )
                              : OutlinedButton.icon(
                                  style: widget.asSidebar
                                      ? OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        )
                                      : null,
                                  onPressed: () => ForgotPasswordDialog.show(
                                    context,
                                    widget.authRepository,
                                  ),
                                  icon: const Icon(Icons.lock_reset_rounded, size: 17),
                                  label: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('Reset Password', maxLines: 1),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: BorderSide(color: AppColors.error.withValues(alpha: 0.35)),
                              padding: widget.asSidebar
                                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
                                  : null,
                            ),
                            onPressed: _handleSignOut,
                            icon: const Icon(Icons.logout_rounded, size: 17),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Sign Out', maxLines: 1),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── SOUND ──
              const _GroupLabel('SOUND'),
              AppSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sound Profile Override',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _ruleEngine.manualOverride != null
                                    ? 'Manual override active: ${_ruleEngine.manualOverride!.requestedMode.label}'
                                    : 'No manual override active',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_ruleEngine.manualOverride != null)
                          TextButton(
                            onPressed: () async {
                              await _ruleEngine.clearManualOverride();
                              await widget.scheduleRepository.refreshState();
                            },
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    if (CustomConfig.showManualHardwareTestSection) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => widget.scheduleRepository.restoreSoundNow(),
                              child: const Text('Normal'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  widget.scheduleRepository.testSilenceMode(SilenceMode.vibrate),
                              child: const Text('Vibrate'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  widget.scheduleRepository.testSilenceMode(SilenceMode.silent),
                              child: const Text('Silent'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── AUTOMATION ──
              const _GroupLabel('AUTOMATION'),
              _SettingsGroupCard(
                children: [
                  _SettingsNavRow(
                    icon: Icons.account_tree_outlined,
                    iconColor: primary,
                    title: 'Conflict & Priority Explanation',
                    subtitle: 'How overlapping rules are resolved and decision history',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RuleEnginePage(showAppBar: true),
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(Spacing.radiusSm),
                          ),
                          child: const Icon(Icons.sync_rounded, color: AppColors.success, size: 19),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Background Monitoring Service',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              Text(
                                widget.scheduleRepository.isBackgroundServiceEnabled
                                    ? 'Keeps schedules and sensors active reliably'
                                    : 'Paused — alarms may be delayed',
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
                          value: widget.scheduleRepository.isBackgroundServiceEnabled,
                          onChanged: (val) =>
                              widget.scheduleRepository.toggleBackgroundService(val),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── PERMISSIONS ──
              const _GroupLabel('PERMISSIONS'),
              _SettingsGroupCard(
                children: [
                  _PermissionStatusRow(
                    icon: Icons.do_not_disturb_on_outlined,
                    title: 'Do Not Disturb',
                    granted: _hasDnd,
                    onTap: () async {
                      await _soundService.requestDndAccess();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.alarm_rounded,
                    title: 'Exact Alarms',
                    granted: _hasExactAlarms,
                    onTap: () async {
                      await _soundService.requestExactAlarmPermission();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.notifications_outlined,
                    title: 'Notifications',
                    granted: _hasNotifications,
                    onTap: () async {
                      await _soundService.requestNotificationPermission();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.battery_charging_full_rounded,
                    title: 'Battery Optimization',
                    granted: _batteryIgnored,
                    grantedText: 'Unrestricted',
                    missingText: 'Restricted',
                    onTap: () async {
                      await _soundService.requestIgnoreBatteryOptimizations();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.location_on_outlined,
                    title: 'Location',
                    granted: _hasLocation,
                    onTap: () async {
                      await _soundService.requestLocationPermission();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.calendar_today_outlined,
                    title: 'Calendar',
                    granted: _hasCalendar,
                    onTap: () async {
                      await _soundService.requestCalendarPermission();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.contacts_outlined,
                    title: 'Contacts',
                    granted: _hasContacts,
                    onTap: () async {
                      await _soundService.requestContactsPermission();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.phone_in_talk_outlined,
                    title: 'Phone & Call Log',
                    granted: _hasPhoneState,
                    onTap: () async {
                      await _soundService.requestPhoneStatePermission();
                      await _refreshPermissions();
                    },
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _PermissionStatusRow(
                    icon: Icons.sms_outlined,
                    title: 'SMS Alerts',
                    granted: _hasSms,
                    onTap: () async {
                      await _soundService.requestSmsPermission();
                      await _refreshPermissions();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── APPEARANCE ──
              if (CustomConfig.showThemeSelectorSection) ...[
                const _GroupLabel('APPEARANCE'),
                AppSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Theme Mode',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          showSelectedIcon: !widget.asSidebar,
                          style: widget.asSidebar
                              ? ButtonStyle(
                                  visualDensity: VisualDensity.compact,
                                  padding: const WidgetStatePropertyAll(
                                    EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                                  ),
                                )
                              : null,
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined, size: 16),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Light', maxLines: 1),
                              ),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined, size: 16),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Dark', maxLines: 1),
                              ),
                            ),
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_outlined, size: 16),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('System', maxLines: 1),
                              ),
                            ),
                          ],
                          selected: {ThemeController.instance.themeMode},
                          onSelectionChanged: (set) =>
                              ThemeController.instance.setThemeMode(set.first),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // ── ACTIVITY ──
              const _GroupLabel('ACTIVITY'),
              _SettingsGroupCard(
                children: [
                  _SettingsNavRow(
                    icon: Icons.history_rounded,
                    iconColor: primary,
                    title: 'Full Activity History',
                    subtitle: '${widget.activityService.activities.length} recorded events',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ActivityHistoryPage(
                          activityService: widget.activityService,
                        ),
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _SettingsNavRow(
                    icon: Icons.delete_sweep_outlined,
                    iconColor: AppColors.error,
                    title: 'Clear History',
                    subtitle: 'Remove all stored sound event logs',
                    onTap: _clearHistory,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── HELP ──
              const _GroupLabel('HELP'),
              _SettingsGroupCard(
                children: [
                  if (CustomConfig.showAppGuideActions) ...[
                    _SettingsNavRow(
                      icon: Icons.help_outline_rounded,
                      iconColor: primary,
                      title: 'App Guide',
                      subtitle: 'Quick setup walkthrough and tips',
                      onTap: () => FirstTimeGuideSheet.show(
                        context,
                        repository: widget.scheduleRepository,
                      ),
                    ),
                    Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  ],
                  _SettingsNavRow(
                    icon: Icons.privacy_tip_outlined,
                    iconColor: AppColors.secondary,
                    title: 'Privacy Policy',
                    subtitle: 'Local-first privacy details',
                    onTap: () => UserAgreementDialog.show(context),
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _SettingsNavRow(
                    icon: Icons.description_outlined,
                    iconColor: AppColors.secondary,
                    title: 'User Agreement',
                    subtitle: 'Terms of using ${CustomConfig.appName}',
                    onTap: () => UserAgreementDialog.show(context),
                  ),
                  Divider(height: 1, indent: 56, color: AppColors.divider(context)),
                  _SettingsNavRow(
                    icon: Icons.info_outline_rounded,
                    iconColor: AppColors.secondary,
                    title: 'About ${CustomConfig.appName}',
                    subtitle: CustomConfig.appTagline,
                    onTap: _showAboutDialog,
                  ),
                ],
              ),

              if (CustomConfig.showAppFooter) ...[
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    '${CustomConfig.appName} · ${CustomConfig.appTagline}',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ),
              ],
            ],
          );

        if (widget.asSidebar) {
          final drawerWidth = (MediaQuery.sizeOf(context).width * 0.88).clamp(280.0, 400.0);
          return Drawer(
            width: drawerWidth,
            backgroundColor: AppColors.background(context),
            surfaceTintColor: Colors.transparent,
            elevation: 8,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.horizontal(
                right: Radius.circular(Spacing.radiusXl),
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.background(context),
                border: Border(
                  right: BorderSide(color: AppColors.divider(context)),
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        border: Border(
                          bottom: BorderSide(color: AppColors.divider(context)),
                        ),
                      ),
                      child: Row(
                        children: [
                          ProfileAvatar(
                            avatarAsset: widget.authRepository.selectedAvatarAsset,
                            initials: user?.initials ?? 'G',
                            size: 32,
                            borderRadius: 16,
                            backgroundColor: primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              CustomConfig.profileSettingsTitle,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                          ),
                          IconButton(
                            key: const Key('settings_sidebar_close_button'),
                            tooltip: 'Close',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: listContent),
                  ],
                ),
              ),
            ),
          );
        }

        return AppScaffold(
          appBar: AppBar(title: Text(CustomConfig.profileSettingsTitle)),
          useSafeArea: false,
          body: listContent,
        );
      },
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String text;
  const _GroupLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
          color: AppColors.textSecondary(context),
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroupCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(color: AppColors.divider(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _SettingsNavRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsNavRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Spacing.radiusSm),
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textMuted(context)),
          ],
        ),
      ),
    );
  }
}

class _PermissionStatusRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool granted;
  final String grantedText;
  final String missingText;
  final VoidCallback onTap;

  const _PermissionStatusRow({
    required this.icon,
    required this.title,
    required this.granted,
    this.grantedText = 'Allowed',
    this.missingText = 'Allow',
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = granted ? AppColors.success : AppColors.warning;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Spacing.radiusSm),
              ),
              child: Icon(icon, size: 19, color: badgeColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                granted ? grantedText : missingText,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
