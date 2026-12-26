import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/permission_guard.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../custom_config.dart';
import '../../domain/models/time_schedule.dart';

/// Professional Timeline-Based Schedule Card.
/// Displays a chronological vertical timeline node connected to a docked routine block.
class ScheduleCard extends StatelessWidget {
  final TimeSchedule schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onTestNow;
  final VoidCallback? onDuplicate;
  final bool showTimelineRail;
  final bool isFirstInTimeline;
  final bool isLastInTimeline;

  const ScheduleCard({
    super.key,
    required this.schedule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onTestNow,
    this.onDuplicate,
    this.showTimelineRail = true,
    this.isFirstInTimeline = false,
    this.isLastInTimeline = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = schedule.isCurrentlyActive();
    final accentColor = schedule.accentColor;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

    if (!showTimelineRail) {
      return _buildDockedBlock(context, isDark, isActive, accentColor, primaryAccent);
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── VERTICAL TIMELINE RAIL ──
          SizedBox(
            width: 58,
            child: Column(
              children: [
                // Start time label
                Text(
                  _formatShortTime(schedule.startHour, schedule.startMinute),
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive
                        ? primaryAccent
                        : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                // Timeline node indicator
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive
                        ? primaryAccent
                        : (schedule.isEnabled
                            ? accentColor.withValues(alpha: isDark ? 0.5 : 0.7)
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder)),
                    border: Border.all(
                      color: isActive
                          ? Colors.white
                          : (isDark ? AppColors.darkCard : Colors.white),
                      width: 2.5,
                    ),
                    boxShadow: isActive
                        ? [
                            BoxShadow(
                              color: primaryAccent.withValues(alpha: 0.4),
                              blurRadius: 6,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                ),
                // Continuous vertical line connecting to next node
                Expanded(
                  child: Center(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                ),
                // End time label
                Text(
                  _formatShortTime(schedule.endHour, schedule.endMinute),
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                    color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // ── DOCKED SCHEDULE BLOCK ──
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildDockedBlock(context, isDark, isActive, accentColor, primaryAccent),
            ),
          ),
        ],
      ),
    );
  }

  String _formatShortTime(int hour, int minute) {
    return CustomConfig.formatTime(hour, minute);
  }

  Widget _buildDockedBlock(
    BuildContext context,
    bool isDark,
    bool isActive,
    Color accentColor,
    Color primaryAccent,
  ) {
    final durationMinutes = schedule.durationMinutes;
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;
    final durationStr = mins > 0 ? '${hours}h ${mins}m' : '${hours}h';

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(Spacing.radiusLg),
          border: isActive
              ? Border.all(color: primaryAccent, width: 1.5)
              : Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? primaryAccent.withValues(alpha: isDark ? 0.20 : 0.10)
                  : (isDark ? const Color(0x22000000) : const Color(0x06182230)),
              blurRadius: isActive ? 12 : 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(Spacing.radiusLg),
            onTap: onEdit,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header Row: Icon squircle, Title, Active Badge, Mode Badge, and Toggle Switch
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: isDark ? 0.18 : 0.10),
                          borderRadius: BorderRadius.circular(Spacing.radiusSm),
                        ),
                        child: Icon(schedule.iconData, color: accentColor, size: 19),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    schedule.title,
                                    style: TextStyle(
                                      fontFamily: AppTypography.fontFamily,
                                      color: schedule.isEnabled
                                          ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                          : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.2,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isActive) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.success.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(Spacing.radiusSm),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 3,
                                          backgroundColor: AppColors.success,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'ACTIVE',
                                          style: TextStyle(
                                            fontFamily: AppTypography.fontFamily,
                                            color: AppColors.success,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              schedule.statusSummary,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                color: isActive
                                    ? primaryAccent
                                    : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                fontSize: 11.5,
                                fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Mode badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: isDark ? 0.16 : 0.10),
                          borderRadius: BorderRadius.circular(Spacing.radiusSm),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(schedule.mode.icon, size: 12, color: accentColor),
                            const SizedBox(width: 4),
                            Text(
                              schedule.mode.label,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                color: accentColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Switch toggle
                      Transform.scale(
                        scale: 0.85,
                        child: Switch.adaptive(
                          value: schedule.isEnabled,
                          onChanged: (val) async {
                            HapticFeedback.lightImpact();
                            if (val && schedule.mode != SilenceMode.normal && schedule.mode != SilenceMode.vibrate) {
                              final ok = await PermissionGuard.checkAndPromptDnd(context, routineTitle: schedule.title);
                              if (!ok) return;
                            }
                            onToggle(val);
                          },
                          activeTrackColor: primaryAccent,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  const SizedBox(height: 10),

                  // Middle Row: Formatted Time, Duration, Midnight cross tag, Context menu
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          schedule.formattedTimeRange,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            color: schedule.isEnabled
                                ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSecondaryBg : AppColors.lightSecondaryBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          durationStr,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (schedule.crossesMidnight) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: primaryAccent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '+1 day',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: primaryAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      // Context action popup
                      PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
                          size: 18,
                        ),
                        padding: EdgeInsets.zero,
                        color: isDark ? AppColors.darkCard : AppColors.lightCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Spacing.radiusMd),
                          side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        ),
                        onSelected: (val) {
                          switch (val) {
                            case 'edit':
                              onEdit();
                              break;
                            case 'test':
                              onTestNow();
                              break;
                            case 'duplicate':
                              onDuplicate?.call();
                              break;
                            case 'delete':
                              onDelete();
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_rounded, size: 18, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                                const SizedBox(width: 10),
                                const Text('Edit Routine', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 13.5)),
                              ],
                            ),
                          ),
                          if (onDuplicate != null)
                            PopupMenuItem(
                              value: 'duplicate',
                              child: Row(
                                children: [
                                  Icon(Icons.copy_rounded, size: 18, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                                  const SizedBox(width: 10),
                                  const Text('Duplicate Routine', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 13.5)),
                                ],
                              ),
                            ),
                          PopupMenuItem(
                            value: 'test',
                            child: Row(
                              children: [
                                Icon(Icons.volume_off_rounded, size: 18, color: primaryAccent),
                                const SizedBox(width: 10),
                                const Text('Test Silence Now', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 13.5)),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                                const SizedBox(width: 10),
                                Text('Delete', style: TextStyle(fontFamily: AppTypography.fontFamily, color: AppColors.error, fontSize: 13.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),
                  // Bottom Row: Repeat Day Pills
                  _DaySelectorPills(repeatDays: schedule.repeatDays, isEnabled: schedule.isEnabled),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DaySelectorPills extends StatelessWidget {
  final List<int> repeatDays;
  final bool isEnabled;

  const _DaySelectorPills({
    required this.repeatDays,
    required this.isEnabled,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

    const days = [
      (1, 'M'),
      (2, 'T'),
      (3, 'W'),
      (4, 'T'),
      (5, 'F'),
      (6, 'S'),
      (7, 'S'),
    ];

    return Row(
      children: days.map((entry) {
        final isSelected = repeatDays.contains(entry.$1);
        final color = isSelected
            ? (isEnabled ? primaryAccent : (isDark ? AppColors.darkTextMuted : AppColors.textMuted))
            : (isDark ? AppColors.darkSecondaryBg : AppColors.lightSecondaryBg);
        final textColor = isSelected
            ? Colors.white
            : (isDark ? AppColors.darkTextMuted : AppColors.textMuted);

        return Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.only(right: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            border: isSelected
                ? null
                : Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 0.8,
                  ),
          ),
          child: Text(
            entry.$2,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              color: textColor,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );
  }
}
