import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/permission_guard.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/spacing.dart';
import '../../domain/models/time_schedule.dart';

class ScheduleCard extends StatelessWidget {
  final TimeSchedule schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onTestNow;
  final VoidCallback? onDuplicate;

  const ScheduleCard({
    super.key,
    required this.schedule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onTestNow,
    this.onDuplicate,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = schedule.isCurrentlyActive();
    final accentColor = schedule.accentColor;

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(Spacing.radiusLg),
          border: isActive
              ? Border.all(color: AppColors.primary.withValues(alpha: 0.8), width: 1.5)
              : Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12)
                  : (isDark ? const Color(0x30000000) : const Color(0x0A0B1020)),
              blurRadius: isActive ? 18 : 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(Spacing.radiusLg),
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: isDark ? 0.20 : 0.12),
                        borderRadius: BorderRadius.circular(Spacing.radiusMd),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Icon(schedule.iconData, color: accentColor, size: 22),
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
                                  schedule.title,
                                  style: TextStyle(
                                    color: schedule.isEnabled
                                        ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                        : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isActive) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.success.withValues(alpha: 0.18)
                                        : AppColors.greenLight,
                                    borderRadius: BorderRadius.circular(10),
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
                                          fontSize: 9.5,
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
                          const SizedBox(height: 3),
                          Text(
                            schedule.statusSummary,
                            style: TextStyle(
                              color: isActive
                                  ? (isDark ? AppColors.cyanAccent : AppColors.primary)
                                  : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                              fontSize: 12,
                              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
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
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              schedule.formattedTimeRange,
                              style: TextStyle(
                                color: schedule.isEnabled
                                    ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (schedule.crossesMidnight) ...[
                            const SizedBox(width: 6),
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
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(schedule.mode.icon, size: 13, color: accentColor),
                          const SizedBox(width: 4),
                          Text(
                            schedule.mode.label,
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert_rounded,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
                        size: 20,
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
                              SizedBox(width: 10),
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
                              SizedBox(width: 10),
                              Text('Delete', style: TextStyle(color: AppColors.errorRed)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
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
          width: 27,
          height: 27,
          margin: const EdgeInsets.only(right: 6),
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
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      }).toList(),
    );
  }
}
