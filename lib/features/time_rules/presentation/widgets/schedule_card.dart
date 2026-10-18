import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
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

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: isActive
            ? Border.all(color: accentColor.withValues(alpha: 0.6), width: 1.5)
            : Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: isActive
                ? accentColor.withValues(alpha: 0.12)
                : (isDark ? const Color(0x1F000000) : const Color(0x0617213A)),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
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
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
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
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isActive) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.greenLight,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppColors.accentGreen, width: 1),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(radius: 3, backgroundColor: AppColors.greenDark),
                                      SizedBox(width: 4),
                                      Text(
                                        'ACTIVE',
                                        style: TextStyle(
                                          color: AppColors.greenDark,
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
                              color: isActive ? accentColor : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                              fontSize: 12,
                              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: schedule.isEnabled,
                      onChanged: onToggle,
                      activeTrackColor: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      schedule.formattedTimeRange,
                      style: TextStyle(
                        color: schedule.isEnabled
                            ? (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)
                            : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (schedule.crossesMidnight) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.violetAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '+1 day',
                          style: TextStyle(
                            color: AppColors.violetAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(schedule.mode.icon, size: 14, color: AppColors.primary),
                          const SizedBox(width: 5),
                          Text(
                            schedule.mode.label,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 11.5,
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
            ? (isEnabled ? AppColors.primary : const Color(0xFF9EA8BE))
            : (isDark ? AppColors.darkInputFill : const Color(0xFFEEF2F9));
        final textColor = isSelected ? Colors.white : (isDark ? AppColors.darkTextMuted : const Color(0xFF9AA4BA));

        return Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(right: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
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
