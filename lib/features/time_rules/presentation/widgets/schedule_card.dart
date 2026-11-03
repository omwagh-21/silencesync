import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/permission_guard.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/spacing.dart';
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

    if (!showTimelineRail) {
      return _buildDockedBlock(context, isDark, isActive, accentColor);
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
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                    color: isActive
                        ? AppColors.primary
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
                        ? AppColors.primary
                        : (schedule.isEnabled
                            ? accentColor.withValues(alpha: isDark ? 0.4 : 0.6)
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
                              color: AppColors.primary.withValues(alpha: 0.6),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                ),
                // Continuous vertical line connecting to the next node
                Expanded(
                  child: Center(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            isActive
                                ? AppColors.primary
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // End time label
                Text(
                  _formatShortTime(schedule.endHour, schedule.endMinute),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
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
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildDockedBlock(context, isDark, isActive, accentColor),
            ),
          ),
        ],
      ),
    );
  }

  String _formatShortTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  Widget _buildDockedBlock(
    BuildContext context,
    bool isDark,
    bool isActive,
    Color accentColor,
  ) {
    final durationMinutes = schedule.durationMinutes;
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;
    final durationStr = mins > 0 ? '${hours}h ${mins}m' : '${hours}h';

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(Spacing.radiusLg),
          border: isActive
              ? Border.all(color: AppColors.primary, width: 1.5)
              : Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12)
                  : (isDark ? const Color(0x22000000) : const Color(0x060F172A)),
              blurRadius: isActive ? 16 : 8,
              offset: const Offset(0, 3),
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
                          color: accentColor.withValues(alpha: isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(Spacing.radiusMd),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.3),
                            width: 1,
                          ),
                        ),
                        child: Icon(schedule.iconData, color: accentColor, size: 20),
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
                                      color: schedule.isEnabled
                                          ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                          : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isActive) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.success.withValues(alpha: 0.18)
                                          : AppColors.greenLight,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isDark ? AppColors.success : AppColors.accentGreen,
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 3,
                                          backgroundColor: isDark ? AppColors.success : AppColors.greenDark,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'ACTIVE',
                                          style: TextStyle(
                                            color: isDark ? AppColors.success : AppColors.greenDark,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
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
                                color: isActive
                                    ? (isDark ? AppColors.cyanAccent : AppColors.primary)
                                    : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                fontSize: 11.5,
                                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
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
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(schedule.mode.icon, size: 12, color: accentColor),
                            const SizedBox(width: 4),
                            Text(
                              schedule.mode.label,
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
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
                          activeTrackColor: AppColors.primary,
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
                            color: schedule.isEnabled
                                ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCardElevated : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          durationStr,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (schedule.crossesMidnight) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '+1 day',
                            style: TextStyle(
                              color: AppColors.primaryLight,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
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
                                Icon(Icons.edit_rounded, size: 18, color: isDark ? Colors.white : AppColors.textPrimary),
                                const SizedBox(width: 10),
                                const Text('Edit Routine'),
                              ],
                            ),
                          ),
                          if (onDuplicate != null)
                            PopupMenuItem(
                              value: 'duplicate',
                              child: Row(
                                children: [
                                  Icon(Icons.copy_rounded, size: 18, color: isDark ? Colors.white : AppColors.textPrimary),
                                  const SizedBox(width: 10),
                                  const Text('Duplicate Routine'),
                                ],
                              ),
                            ),
                          const PopupMenuItem(
                            value: 'test',
                            child: Row(
                              children: [
                                Icon(Icons.volume_off_rounded, size: 18, color: AppColors.primary),
                                const SizedBox(width: 10),
                                Text('Test Silence Now'),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.errorRed),
                                const SizedBox(width: 10),
                                Text('Delete', style: TextStyle(color: AppColors.errorRed)),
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
            ? (isEnabled ? AppColors.primary : const Color(0xFF6B7A99))
            : (isDark ? AppColors.darkCardElevated : const Color(0xFFEDF1FA));
        final textColor = isSelected
            ? Colors.white
            : (isDark ? AppColors.darkTextMuted : const Color(0xFF94A3B8));

        return Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.only(right: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: isSelected && isEnabled
                ? Border.all(color: AppColors.primaryLight.withValues(alpha: 0.5), width: 1)
                : null,
          ),
          child: Text(
            entry.$2,
            style: TextStyle(
              color: textColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      }).toList(),
    );
  }
}
