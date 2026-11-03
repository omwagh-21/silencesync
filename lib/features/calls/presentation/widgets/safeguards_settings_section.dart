import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../time_rules/domain/models/time_schedule.dart';
import '../../data/emergency_calls_repository.dart';

/// Clean, unified Safeguards and Sensor Settings section.
/// Displays single important detection time selection for repeat calls,
/// plus smart flip-to-silence controls with selective audio recovery.
class SafeguardsSettingsSection extends StatelessWidget {
  final EmergencyCallsRepository repository;

  const SafeguardsSettingsSection({
    super.key,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const red = Color(0xFFE11D48);

    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header
            Row(
              children: [
                Icon(Icons.shield_rounded, size: 16, color: red),
                const SizedBox(width: 6),
                Text(
                  'PRIORITY CALL SAFEGUARDS & SENSORS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // ── CARD 1: REPEAT CALLER OVERRIDES ──
            Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? const Color(0x1F000000) : const Color(0x0617213A),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Master Switch
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: red.withValues(alpha: isDark ? 0.22 : 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.repeat_on_rounded, color: red, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Emergency Repeat Calls',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Ring when same number calls 2 times',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: repository.repeatCallsEnabled,
                          activeTrackColor: red,
                          onChanged: (val) => repository.updateSettings(repeatCallsEnabled: val),
                        ),
                      ],
                    ),
                  ),

                  if (repository.repeatCallsEnabled) ...[
                    Divider(height: 1, indent: 16, endIndent: 16, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

                    // Single Important Time Window Selection
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Repeat Call Time Window',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: red.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Within ${repository.repeatWindowMinutes} min',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5, color: red),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'If a caller rings twice within this time, your phone will ring to alert you.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [3, 5, 10, 15, 30].map((mins) {
                              final isSel = repository.repeatWindowMinutes == mins;
                              return ChoiceChip(
                                label: Text('$mins min'),
                                selected: isSel,
                                selectedColor: red,
                                labelStyle: TextStyle(
                                  color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                                onSelected: (val) {
                                  if (val) {
                                    repository.updateSettings(repeatWindowMinutes: mins);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1, indent: 16, endIndent: 16, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

                    // Max volume on emergency
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile.adaptive(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        secondary: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.accentGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.volume_up_rounded, color: AppColors.accentGreen, size: 20),
                        ),
                        title: Text(
                          'Max Volume on Emergency',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'Overrides silent mode with full ring volume',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          ),
                        ),
                        value: repository.maxVolumeOnEmergency,
                        activeTrackColor: AppColors.accentGreen,
                        onChanged: (val) => repository.updateSettings(maxVolumeOnEmergency: val),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── CARD 2: TABLE & GESTURE SENSORS (FLIP TO SILENCE) ──
            Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? const Color(0x1F000000) : const Color(0x0617213A),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Master Switch
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.cyanAccent.withValues(alpha: isDark ? 0.22 : 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.screen_rotation_rounded, color: AppColors.cyanAccent, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Flip to Silence (Face-Down)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Silences when face-down on table',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: repository.flipToSilenceEnabled,
                          activeTrackColor: AppColors.cyanAccent,
                          onChanged: (val) => repository.setFlipToSilenceEnabled(val),
                        ),
                      ],
                    ),
                  ),

                  if (repository.flipToSilenceEnabled) ...[
                    Divider(height: 1, indent: 16, endIndent: 16, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

                    // Silence Mode Selection
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'When face-down, set sound to:',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                          ),
                          ChoiceChip(
                            label: const Text('Silent'),
                            selected: repository.flipSilenceMode == SilenceMode.silent,
                            selectedColor: AppColors.primary,
                            labelStyle: TextStyle(
                              color: repository.flipSilenceMode == SilenceMode.silent
                                  ? Colors.white
                                  : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            onSelected: (val) {
                              if (val) repository.setFlipSilenceMode(SilenceMode.silent);
                            },
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Vibrate'),
                            selected: repository.flipSilenceMode == SilenceMode.vibrate,
                            selectedColor: AppColors.cyanAccent,
                            labelStyle: TextStyle(
                              color: repository.flipSilenceMode == SilenceMode.vibrate
                                  ? Colors.white
                                  : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            onSelected: (val) {
                              if (val) repository.setFlipSilenceMode(SilenceMode.vibrate);
                            },
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1, indent: 16, endIndent: 16, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

                    // Smart Audio Recovery Explanation Banner
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline_rounded, color: AppColors.cyanAccent, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Smart Recovery: Audio will recover when kept straight ONLY if it was silenced due to flip. If a routine schedule or meeting is active, it remains silenced.',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.4,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

