import 'package:flutter/material.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';

/// Full Activity History screen accessible from Home header, Home "View History",
/// and Settings -> Activity.
class ActivityHistoryPage extends StatefulWidget {
  final ActivityService activityService;

  const ActivityHistoryPage({
    super.key,
    required this.activityService,
  });

  @override
  State<ActivityHistoryPage> createState() => _ActivityHistoryPageState();
}

class _ActivityHistoryPageState extends State<ActivityHistoryPage> {
  int _selectedFilter = 0; // 0: All, 1: Schedules, 2: Places, 3: Meetings, 4: Sound & Calls

  Future<void> _confirmClear() async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Clear Activity History?',
      message: 'This permanently deletes all recorded sound and automation events on this device.',
      confirmLabel: 'Clear All',
      isDestructive: true,
      icon: Icons.delete_sweep_rounded,
    );
    if (ok == true) {
      await widget.activityService.clearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary(context);

    return ListenableBuilder(
      listenable: widget.activityService,
      builder: (context, _) {
        final all = widget.activityService.activities;
        final filtered = all.where((item) {
          switch (_selectedFilter) {
            case 1:
              return item.type == ActivityType.schedule;
            case 2:
              return item.type == ActivityType.location;
            case 3:
              return item.type == ActivityType.meeting;
            case 4:
              return item.type == ActivityType.sound || item.type == ActivityType.call;
            default:
              return true;
          }
        }).toList();

        return AppScaffold(
          appBar: AppBar(
            title: Text(CustomConfig.activityHistoryTitle),
            actions: [
              if (all.isNotEmpty)
                IconButton(
                  tooltip: 'Clear history',
                  onPressed: _confirmClear,
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                ),
            ],
          ),
          useSafeArea: false,
          body: Column(
            children: [
              // Filter Chips
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    _CategoryChip(
                      label: 'All (${all.length})',
                      selected: _selectedFilter == 0,
                      onTap: () => setState(() => _selectedFilter = 0),
                    ),
                    const SizedBox(width: 8),
                    _CategoryChip(
                      label: 'Schedules',
                      icon: Icons.schedule_rounded,
                      selected: _selectedFilter == 1,
                      onTap: () => setState(() => _selectedFilter = 1),
                    ),
                    const SizedBox(width: 8),
                    _CategoryChip(
                      label: 'Places',
                      icon: Icons.place_outlined,
                      selected: _selectedFilter == 2,
                      onTap: () => setState(() => _selectedFilter = 2),
                    ),
                    const SizedBox(width: 8),
                    _CategoryChip(
                      label: 'Meetings',
                      icon: Icons.event_outlined,
                      selected: _selectedFilter == 3,
                      onTap: () => setState(() => _selectedFilter = 3),
                    ),
                    const SizedBox(width: 8),
                    _CategoryChip(
                      label: 'Sound & Calls',
                      icon: Icons.volume_up_outlined,
                      selected: _selectedFilter == 4,
                      onTap: () => setState(() => _selectedFilter = 4),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyState(
                        icon: Icons.history_rounded,
                        title: 'No activity yet',
                        message: 'Sound changes, routines, meetings, places, and caller alerts appear here.',
                        iconColor: primary,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final item = filtered[idx];
                          return ActivityEventTile(item: item);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Shared compact activity row reused on both Home preview and Activity History.
class ActivityEventTile extends StatelessWidget {
  final ActivityItem item;

  const ActivityEventTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(color: AppColors.divider(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: isDark ? 0.20 : 0.12),
              borderRadius: BorderRadius.circular(Spacing.radiusSm),
            ),
            child: Icon(item.icon, size: 19, color: item.color),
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
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                    if (item.statusLabel != null && item.statusLabel!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.statusLabel!,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: item.color,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 12,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            item.relativeTime,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 11,
              color: AppColors.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary(context);
    return InkWell(
      borderRadius: BorderRadius.circular(Spacing.radiusSm),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? primary : AppColors.card(context),
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
          border: Border.all(
            color: selected ? primary : AppColors.divider(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? Colors.white : AppColors.textSecondary(context),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? Colors.white : AppColors.textPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
