import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../features/location/data/location_repository.dart';
import '../../features/meetings/data/meeting_repository.dart';
import '../../features/time_rules/domain/models/time_schedule.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';
import 'app_section_header.dart';
import 'app_text_field.dart';

// Named aliases matching the QuiteTime design system component catalog
typedef SectionHeader = AppSectionHeader;
typedef EmptyState = AppEmptyState;
typedef CommonTextField = AppTextField;

/// Professional empty-state icon, title, message, and optional action button.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? iconColor;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = iconColor ?? (isDark ? AppColors.darkPrimary : AppColors.primary);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: accent),
            ),
            const SizedBox(height: Spacing.xl),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: Spacing.xs + 2),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 13.5,
                height: 1.45,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: Spacing.xl),
              SizedBox(
                height: 44,
                child: FilledButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onAction!();
                  },
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Consistent Material 3 rounded modal bottom sheet wrapper (22 dp top radius).
class CommonBottomSheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxHeightFactor;

  const CommonBottomSheet({
    super.key,
    required this.child,
    this.padding,
    this.maxHeightFactor = 0.90,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isScrollControlled = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: Colors.transparent,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxHeight = MediaQuery.of(context).size.height * maxHeightFactor;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Spacing.radiusSheet),
        ),
        border: Border(
          top: BorderSide(color: AppColors.divider(context)),
        ),
      ),
      padding: (padding ??
              const EdgeInsets.fromLTRB(Spacing.xl, Spacing.md, Spacing.xl, Spacing.xl))
          .add(EdgeInsets.only(bottom: bottomInset)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: Spacing.lg),
              decoration: BoxDecoration(
                color: AppColors.divider(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// Consistent adaptive switch styled with QuiteTime primary accent.
class CommonSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;

  const CommonSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Switch.adaptive(
      value: value,
      activeTrackColor: activeColor ?? AppColors.primary(context),
      onChanged: onChanged == null
          ? null
          : (val) {
              HapticFeedback.selectionClick();
              onChanged!(val);
            },
    );
  }
}

/// Consistent rounded Material 3 dropdown field.
class CommonDropdown<T> extends StatelessWidget {
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? labelText;

  const CommonDropdown({
    super.key,
    required this.value,
    required this.items,
    this.onChanged,
    this.labelText,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      dropdownColor: AppColors.card(context),
      icon: Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSecondary(context)),
      decoration: InputDecoration(
        labelText: labelText,
        filled: true,
        fillColor: AppColors.inputFill(context),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusInput),
          borderSide: BorderSide(color: AppColors.divider(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusInput),
          borderSide: BorderSide(color: AppColors.divider(context)),
        ),
      ),
    );
  }
}

/// Compact reusable mode pill badge (Normal / Vibrate / Silent / DND).
class SoundModeBadge extends StatelessWidget {
  final SilenceMode mode;

  const SoundModeBadge({super.key, required this.mode});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forSoundModeCode(mode.code);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(mode.icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            mode.label,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable Routine card for Time Schedules (Home & Routines).
class RoutineCard extends StatelessWidget {
  final TimeSchedule schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onTap;
  final Widget? trailingMenu;
  final bool compact;

  const RoutineCard({
    super.key,
    required this.schedule,
    required this.onToggle,
    this.onTap,
    this.trailingMenu,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = schedule.isCurrentlyActive();
    final modeColor = AppColors.forSoundModeCode(schedule.mode.code);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isActive ? modeColor.withValues(alpha: 0.65) : AppColors.divider(context),
          width: isActive ? 1.4 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Spacing.radiusLg),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(compact ? 12 : 16),
            child: Row(
              children: [
                Container(
                  width: compact ? 38 : 44,
                  height: compact ? 38 : 44,
                  decoration: BoxDecoration(
                    color: (isActive ? modeColor : AppColors.primary(context))
                        .withValues(alpha: isDark ? 0.20 : 0.10),
                    borderRadius: BorderRadius.circular(Spacing.radiusSm),
                  ),
                  child: Icon(
                    schedule.iconData,
                    size: compact ? 19 : 21,
                    color: isActive ? modeColor : AppColors.primary(context),
                  ),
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: compact ? 14.5 : 15.5,
                                fontWeight: FontWeight.w600,
                                color: schedule.isEnabled
                                    ? AppColors.textPrimary(context)
                                    : AppColors.textMuted(context),
                              ),
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: modeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'ACTIVE',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: modeColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                          if (schedule.crossesMidnight && !compact) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryBackground(context),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Overnight',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        compact
                            ? schedule.formattedTimeRange
                            : '${schedule.formattedTimeRange} · ${schedule.formattedDays}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 12.5,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      if (!compact) ...[
                        const SizedBox(height: 7),
                        SoundModeBadge(mode: schedule.mode),
                      ],
                    ],
                  ),
                ),
                if (compact) ...[
                  const SizedBox(width: 6),
                  SoundModeBadge(mode: schedule.mode),
                ],
                const SizedBox(width: 6),
                CommonSwitch(
                  value: schedule.isEnabled,
                  activeColor: modeColor,
                  onChanged: onToggle,
                ),
                if (trailingMenu != null) trailingMenu!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable Meeting card displaying title, date, time, buffer, mode, and Calendar/Manual source.
class MeetingCard extends StatelessWidget {
  final MeetingEventItem meeting;
  final int bufferMinutes;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onSimulate;
  final VoidCallback? onDelete;

  const MeetingCard({
    super.key,
    required this.meeting,
    required this.bufferMinutes,
    required this.onToggle,
    this.onEdit,
    this.onSimulate,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = meeting.isEnabled && meeting.isCurrentlyActive(bufferMinutes);
    final isCalendar = meeting.id.startsWith('cal_') ||
        meeting.calendarName.toLowerCase().contains('android calendar');
    final modeColor = AppColors.forSoundModeCode(meeting.silenceMode.code);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isActive ? modeColor.withValues(alpha: 0.65) : AppColors.divider(context),
          width: isActive ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (isActive ? modeColor : AppColors.primary(context))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: Icon(
                  isCalendar ? Icons.event_rounded : Icons.edit_calendar_rounded,
                  size: 20,
                  color: isActive ? modeColor : AppColors.primary(context),
                ),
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
                            meeting.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                        ),
                        if (isActive) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: modeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'NOW',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: modeColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${meeting.formattedDate} · ${meeting.formattedTime}',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              CommonSwitch(value: meeting.isEnabled, onChanged: onToggle),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: AppColors.divider(context)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SoundModeBadge(mode: meeting.silenceMode),
              _MetaChip(
                icon: Icons.timer_outlined,
                label: bufferMinutes == 0 ? 'No buffer' : '${bufferMinutes}m buffer',
              ),
              _MetaChip(
                icon: isCalendar ? Icons.cloud_done_outlined : Icons.person_outline_rounded,
                label: isCalendar ? 'Calendar' : 'Manual',
              ),
            ],
          ),
          if (onEdit != null || onSimulate != null || onDelete != null) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onSimulate != null)
                  TextButton.icon(
                    onPressed: onSimulate,
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: const Text('Test Now', style: TextStyle(fontSize: 12)),
                  ),
                if (onEdit != null)
                  IconButton(
                    tooltip: 'Edit meeting',
                    icon: Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary(context)),
                    onPressed: onEdit,
                  ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete meeting',
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                    onPressed: onDelete,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Reusable saved Place card for GPS geofencing.
class PlaceCard extends StatelessWidget {
  final GeofenceLocationItem place;
  final double distanceMeters;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onSimulateToggle;

  const PlaceCard({
    super.key,
    required this.place,
    required this.distanceMeters,
    required this.onToggle,
    this.onEdit,
    this.onDelete,
    this.onSimulateToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isInsideActive = place.isInside && place.isEnabled;
    final modeColor = AppColors.forSoundModeCode(place.silenceMode.code);
    final distText = distanceMeters < 1000
        ? '${distanceMeters.toInt()} m away'
        : '${(distanceMeters / 1000).toStringAsFixed(1)} km away';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isInsideActive ? AppColors.success.withValues(alpha: 0.6) : AppColors.divider(context),
          width: isInsideActive ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (isInsideActive ? AppColors.success : AppColors.primary(context))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: Icon(
                  isInsideActive ? Icons.place_rounded : Icons.location_on_outlined,
                  color: isInsideActive ? AppColors.success : AppColors.primary(context),
                  size: 22,
                ),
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
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (place.isEnabled ? AppColors.success : AppColors.secondary)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isInsideActive
                                ? 'INSIDE'
                                : (place.isEnabled ? 'ACTIVE' : 'PAUSED'),
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: place.isEnabled ? AppColors.success : AppColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      place.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _MetaChip(
                          icon: Icons.radar_rounded,
                          label: '${place.radiusMeters.toInt()} m',
                        ),
                        _MetaChip(
                          icon: Icons.near_me_outlined,
                          label: isInsideActive ? 'Inside zone' : distText,
                        ),
                        SoundModeBadge(mode: place.silenceMode),
                      ],
                    ),
                  ],
                ),
              ),
              CommonSwitch(
                value: place.isEnabled,
                activeColor: modeColor,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: AppColors.divider(context)),
          const SizedBox(height: 6),
          Row(
            children: [
              if (onSimulateToggle != null)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: place.isInside ? AppColors.error : AppColors.success,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  onPressed: onSimulateToggle,
                  icon: Icon(
                    place.isInside ? Icons.logout_rounded : Icons.login_rounded,
                    size: 16,
                  ),
                  label: Text(
                    place.isInside ? 'Simulate Exit' : 'Simulate Enter',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              const Spacer(),
              if (onEdit != null)
                IconButton(
                  tooltip: 'Edit place',
                  icon: Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary(context)),
                  onPressed: onEdit,
                ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete place',
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                  onPressed: onDelete,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Reusable Contact card for VIP contacts, muted contacts, and contact rules.
class ContactCard extends StatelessWidget {
  final String initials;
  final String name;
  final String phoneNumber;
  final String? badgeLabel;
  final Color? badgeColor;
  final String? subtitleExtra;
  final bool isFavorite;
  final bool isEnabled;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Color? avatarColor;

  const ContactCard({
    super.key,
    required this.initials,
    required this.name,
    required this.phoneNumber,
    this.badgeLabel,
    this.badgeColor,
    this.subtitleExtra,
    this.isFavorite = false,
    this.isEnabled = true,
    this.onToggle,
    this.onEdit,
    this.onDelete,
    this.avatarColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = avatarColor ?? AppColors.primary(context);
    final effectiveBadgeColor = badgeColor ?? accent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(color: AppColors.divider(context)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: accent.withValues(alpha: 0.14),
            child: Text(
              initials,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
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
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                    if (isFavorite) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.star_rounded, size: 15, color: AppColors.warning),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleExtra != null ? '$phoneNumber · $subtitleExtra' : phoneNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 12.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                if (badgeLabel != null) ...[
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: effectiveBadgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badgeLabel!,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: effectiveBadgeColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onToggle != null) CommonSwitch(value: isEnabled, onChanged: onToggle),
          if (onEdit != null || onDelete != null)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textSecondary(context)),
              color: AppColors.card(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Spacing.radiusSm),
                side: BorderSide(color: AppColors.divider(context)),
              ),
              onSelected: (val) {
                if (val == 'edit') onEdit?.call();
                if (val == 'delete') onDelete?.call();
              },
              itemBuilder: (_) => [
                if (onEdit != null)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 17),
                        SizedBox(width: 8),
                        Text('Edit'),
                      ],
                    ),
                  ),
                if (onDelete != null)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.error),
                        SizedBox(width: 8),
                        Text('Delete', style: TextStyle(color: AppColors.error)),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.textSecondary(context)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
