import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../custom_config.dart';
import '../../time_rules/data/schedule_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';

/// A friendly, simple, and intuitive First-Time Guide and Permission Setup sheet.
/// Explains the app in plain English and lets users create their first schedule in 1 tap.
class FirstTimeGuideSheet extends StatefulWidget {
  final ScheduleRepository repository;

  const FirstTimeGuideSheet({super.key, required this.repository});

  static const String prefKey = 'silencesync_first_time_guide_completed_v1';

  static Future<void> show(
    BuildContext context, {
    required ScheduleRepository repository,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FirstTimeGuideSheet(repository: repository),
    );
  }

  static Future<bool> shouldShowGuide() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return !(prefs.getBool(prefKey) ?? false);
    } catch (_) {
      return false;
    }
  }

  static Future<void> markCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefKey, true);
    } catch (_) {}
  }

  @override
  State<FirstTimeGuideSheet> createState() => _FirstTimeGuideSheetState();
}

class _FirstTimeGuideSheetState extends State<FirstTimeGuideSheet> {
  int _currentStep = 0;
  bool _hasDnd = false;
  bool _hasAlarm = false;
  String? _createdRoutineTitle;

  final SoundSchedulerService _soundService = SoundSchedulerService();

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    try {
      final dnd = await _soundService.isDndAccessGranted();
      final alarm = await _soundService.canScheduleExactAlarms();
      if (mounted) {
        setState(() {
          _hasDnd = dnd;
          _hasAlarm = alarm;
        });
      }
    } catch (_) {}
  }

  Future<void> _requestDnd() async {
    await _soundService.requestDndAccess();
    await Future.delayed(const Duration(milliseconds: 600));
    await _checkPermissions();
  }

  Future<void> _requestAlarm() async {
    await _soundService.requestExactAlarmPermission();
    await Future.delayed(const Duration(milliseconds: 600));
    await _checkPermissions();
  }

  Future<void> _createQuickPreset({
    required String title,
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
    required List<int> days,
    required SilenceMode mode,
    required int iconCode,
  }) async {
    final schedule = TimeSchedule(
      id: 'routine_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      startHour: startHour,
      startMinute: startMinute,
      endHour: endHour,
      endMinute: endMinute,
      repeatDays: days,
      mode: mode,
      isEnabled: true,
      iconCode: iconCode,
      createdAt: DateTime.now(),
    );

    await widget.repository.addSchedule(schedule);
    await FirstTimeGuideSheet.markCompleted();

    if (mounted) {
      setState(() => _createdRoutineTitle = title);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: Spacing.sm),
              Text(
                'Schedule "$title" is active!',
                style: const TextStyle(fontFamily: AppTypography.fontFamily),
              ),
            ],
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
        ),
      );
    }
  }

  Future<void> _finishGuide() async {
    await FirstTimeGuideSheet.markCompleted();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Spacing.radiusSheet)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewPadding.bottom + 16,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : const Color(0xFFD1D5DB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentStep == 0
                            ? CustomConfig.welcomeMessage
                            : _currentStep == 1
                                ? 'Permission Setup'
                                : 'Create Your First Schedule',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            'Step ${_currentStep + 1} of 3',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: primaryAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: Spacing.sm),
                          // Subtle step dots
                          Row(
                            children: List.generate(3, (idx) {
                              final isCurrent = idx == _currentStep;
                              final isDone = idx < _currentStep;
                              return Container(
                                margin: const EdgeInsets.only(right: 4),
                                width: isCurrent ? 14 : 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: isCurrent || isDone
                                      ? primaryAccent
                                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: Icon(Icons.close_rounded, color: textSecondary, size: 20),
                  splashRadius: 20,
                  onPressed: _finishGuide,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: borderColor),

          // Step Content
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Spacing.lg),
              child: _buildCurrentStepContent(isDark, primaryAccent, textPrimary, textSecondary),
            ),
          ),

          // Footer Navigation
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.lg, vertical: Spacing.sm),
            child: Row(
              children: [
                if (_currentStep > 0)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => setState(() => _currentStep--),
                      child: Text(
                        'Back',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                if (_currentStep > 0) const SizedBox(width: Spacing.md),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusMd)),
                      minimumSize: const Size.fromHeight(48),
                      elevation: 0,
                    ),
                    onPressed: () {
                      if (_currentStep < 2) {
                        setState(() => _currentStep++);
                      } else {
                        _finishGuide();
                      }
                    },
                    child: Text(
                      _currentStep < 2 ? 'Next' : 'Get Started',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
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

  Widget _buildCurrentStepContent(
    bool isDark,
    Color primaryAccent,
    Color textPrimary,
    Color textSecondary,
  ) {
    switch (_currentStep) {
      case 0:
        return _buildStep1Intro(isDark, primaryAccent, textPrimary, textSecondary);
      case 1:
        return _buildStep2Permissions(isDark, primaryAccent, textPrimary, textSecondary);
      case 2:
      default:
        return _buildStep3FirstSchedule(isDark, primaryAccent, textPrimary, textSecondary);
    }
  }

  // ── STEP 1: INTRO ──
  Widget _buildStep1Intro(
    bool isDark,
    Color primaryAccent,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Spacing.radiusLg),
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              border: Border.all(
                color: primaryAccent.withValues(alpha: isDark ? 0.35 : 0.20),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: primaryAccent.withValues(alpha: isDark ? 0.20 : 0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(Spacing.sm),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Spacing.radiusMd),
              child: Image.asset(
                'assets/images/silencesync_heritage_refresh.png',
                cacheWidth: (72 * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512),
                cacheHeight: (72 * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.volume_off_rounded,
                  size: 32,
                  color: primaryAccent,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Spacing.md),
        Center(
          child: Text(
            'Automatic Sound Profile Control',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 19,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: textPrimary,
            ),
          ),
        ),
        const SizedBox(height: Spacing.xs + 2),
        Text(
          'Never worry about your phone ringing during class, meetings, or sleep again. ${CustomConfig.appName} automatically silences your phone when routines begin and restores your ringer when you finish.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 13,
            height: 1.45,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: Spacing.xl),
        _FeatureBullet(
          icon: Icons.access_time_rounded,
          color: primaryAccent,
          title: 'Automated Quiet Hours',
          description: 'Set routines for College, Office, or Sleep in just 1 tap.',
          isDark: isDark,
        ),
        const SizedBox(height: Spacing.md),
        _FeatureBullet(
          icon: Icons.phone_in_talk_rounded,
          color: AppColors.error,
          title: 'Emergency Call Safeguard',
          description: 'VIP family contacts or urgent repeated callers can still ring through.',
          isDark: isDark,
        ),
        const SizedBox(height: Spacing.md),
        _FeatureBullet(
          icon: Icons.shield_rounded,
          color: AppColors.success,
          title: '100% Free & Works Offline',
          description: 'No ads, no paid subscriptions, and your data stays on your device.',
          isDark: isDark,
        ),
      ],
    );
  }

  // ── STEP 2: PERMISSIONS ──
  Widget _buildStep2Permissions(
    bool isDark,
    Color primaryAccent,
    Color textPrimary,
    Color textSecondary,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'We only need two essential permissions to automate your phone ringer:',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 13,
            height: 1.4,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: Spacing.md),

        // Permission 1: Do Not Disturb
        _PermissionCard(
          icon: Icons.do_not_disturb_on_rounded,
          title: 'Do Not Disturb Access',
          description: 'Allows the app to automatically silence your ringer and restore sound when finished.',
          isGranted: _hasDnd,
          buttonLabel: _hasDnd ? 'Allowed' : 'Grant Access',
          onAction: _hasDnd ? null : _requestDnd,
          isDark: isDark,
        ),
        const SizedBox(height: Spacing.sm + 4),

        // Permission 2: Exact Alarms
        _PermissionCard(
          icon: Icons.alarm_on_rounded,
          title: 'Exact Alarms',
          description: 'Ensures your schedules activate and deactivate at the exact scheduled minute without Android delaying them.',
          isGranted: _hasAlarm,
          buttonLabel: _hasAlarm ? 'Allowed' : 'Grant Access',
          onAction: _hasAlarm ? null : _requestAlarm,
          isDark: isDark,
        ),
        const SizedBox(height: Spacing.md),

        Container(
          padding: const EdgeInsets.all(Spacing.sm + 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
            borderRadius: BorderRadius.circular(Spacing.radiusSm),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.success),
              const SizedBox(width: Spacing.sm + 2),
              Expanded(
                child: Text(
                  'Once allowed, the app never asks again. You can change these anytime in Android Settings.',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 12,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── STEP 3: CREATE FIRST SCHEDULE ──
  Widget _buildStep3FirstSchedule(
    bool isDark,
    Color primaryAccent,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose a preset to activate your first silence routine in one tap:',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 13,
            height: 1.4,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: Spacing.md),

        if (_createdRoutineTitle != null) ...[
          Container(
            padding: const EdgeInsets.all(Spacing.sm + 4),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(Spacing.radiusSm),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                const SizedBox(width: Spacing.sm + 2),
                Expanded(
                  child: Text(
                    'Routine "$_createdRoutineTitle" is now active on your phone!',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: isDark ? const Color(0xFFA7E8D0) : const Color(0xFF166534),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.md),
        ],

        // Preset 1: College
        _QuickPresetCard(
          icon: Icons.school_rounded,
          title: 'College Routine',
          timeStr: '8:30 AM – 1:30 PM (Mon to Fri)',
          modeLabel: 'Silent Mode',
          isSelected: _createdRoutineTitle == 'College',
          onTap: () => _createQuickPreset(
            title: 'College',
            startHour: 8,
            startMinute: 30,
            endHour: 13,
            endMinute: 30,
            days: [1, 2, 3, 4, 5],
            mode: SilenceMode.silent,
            iconCode: 3,
          ),
          isDark: isDark,
        ),
        const SizedBox(height: Spacing.sm + 2),

        // Preset 2: Office
        _QuickPresetCard(
          icon: Icons.work_rounded,
          title: 'Office Hours',
          timeStr: '9:00 AM – 5:00 PM (Mon to Fri)',
          modeLabel: 'Vibrate Mode',
          isSelected: _createdRoutineTitle == 'Office',
          onTap: () => _createQuickPreset(
            title: 'Office',
            startHour: 9,
            startMinute: 0,
            endHour: 17,
            endMinute: 0,
            days: [1, 2, 3, 4, 5],
            mode: SilenceMode.vibrate,
            iconCode: 1,
          ),
          isDark: isDark,
        ),
        const SizedBox(height: Spacing.sm + 2),

        // Preset 3: Sleep
        _QuickPresetCard(
          icon: Icons.bedtime_rounded,
          title: 'Wind Down & Sleep',
          timeStr: '10:30 PM – 7:00 AM (Every day)',
          modeLabel: 'Do Not Disturb / Silent',
          isSelected: _createdRoutineTitle == 'Sleep',
          onTap: () => _createQuickPreset(
            title: 'Sleep',
            startHour: 22,
            startMinute: 30,
            endHour: 7,
            endMinute: 0,
            days: [1, 2, 3, 4, 5, 6, 7],
            mode: SilenceMode.dnd,
            iconCode: 2,
          ),
          isDark: isDark,
        ),
      ],
    );
  }
}

class _FeatureBullet extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final bool isDark;

  const _FeatureBullet({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.16 : 0.10),
            borderRadius: BorderRadius.circular(Spacing.radiusSm),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        const SizedBox(width: Spacing.sm + 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 12.5,
                  color: textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isGranted;
  final String buttonLabel;
  final VoidCallback? onAction;
  final bool isDark;

  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.isGranted,
    required this.buttonLabel,
    required this.onAction,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      padding: const EdgeInsets.all(Spacing.sm + 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isGranted
              ? AppColors.success.withValues(alpha: 0.5)
              : borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (isGranted ? AppColors.success : primaryAccent).withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: Icon(
                  isGranted ? Icons.check_circle_rounded : icon,
                  color: isGranted ? AppColors.success : primaryAccent,
                  size: 19,
                ),
              ),
              const SizedBox(width: Spacing.sm + 2),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              if (isGranted)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(Spacing.radiusSm),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_rounded, color: AppColors.success, size: 14),
                      SizedBox(width: 4),
                      Text(
                        'Allowed',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: AppColors.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                  ),
                  onPressed: onAction,
                  child: Text(
                    buttonLabel,
                    style: const TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          Text(
            description,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 12,
              height: 1.4,
              color: textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickPresetCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String timeStr;
  final String modeLabel;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  const _QuickPresetCard({
    required this.icon,
    required this.title,
    required this.timeStr,
    required this.modeLabel,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        child: Container(
          padding: const EdgeInsets.all(Spacing.sm + 4),
          decoration: BoxDecoration(
            color: isSelected
                ? primaryAccent.withValues(alpha: isDark ? 0.20 : 0.08)
                : (isDark ? AppColors.darkInputFill : AppColors.lightInputFill),
            borderRadius: BorderRadius.circular(Spacing.radiusLg),
            border: Border.all(
              color: isSelected ? primaryAccent : borderColor,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: primaryAccent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: Icon(icon, color: primaryAccent, size: 20),
              ),
              const SizedBox(width: Spacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$timeStr · $modeLabel',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: isSelected ? AppColors.success : null,
                  foregroundColor: isSelected ? Colors.white : null,
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                ),
                onPressed: onTap,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(Icons.check_rounded, size: 14),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      isSelected ? 'Added' : 'Add Routine',
                      style: const TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 12),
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
