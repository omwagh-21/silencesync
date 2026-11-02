import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/rule_engine_service.dart';
import '../domain/models/active_rule.dart';

class RuleEnginePage extends StatefulWidget {
  const RuleEnginePage({super.key});

  @override
  State<RuleEnginePage> createState() => _RuleEnginePageState();
}

class _RuleEnginePageState extends State<RuleEnginePage> {
  final RuleEngineService _ruleEngine = RuleEngineService();

  @override
  void initState() {
    super.initState();
    _ruleEngine.initialize();
  }

  void _showSetManualOverrideDialog() {
    SilenceMode selectedMode = SilenceMode.silent;
    int durationMinutes = 60; // default 1 hour
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          return AlertDialog(
            backgroundColor: isDark ? AppColors.darkCard : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: const Row(
              children: [
                Icon(Icons.touch_app_rounded, color: AppColors.primary),
                SizedBox(width: 10),
                Text('Set Manual Override'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Manual override holds Priority Level 2 and takes precedence over routines, geofences, and meetings.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 14),
                const Text('Choose Profile:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _ModeChip(
                      label: 'Silent',
                      icon: Icons.volume_off_rounded,
                      color: AppColors.primary,
                      isSelected: selectedMode == SilenceMode.silent,
                      onTap: () => setDlgState(() => selectedMode = SilenceMode.silent),
                    ),
                    const SizedBox(width: 6),
                    _ModeChip(
                      label: 'Vibrate',
                      icon: Icons.vibration_rounded,
                      color: AppColors.secondary,
                      isSelected: selectedMode == SilenceMode.vibrate,
                      onTap: () => setDlgState(() => selectedMode = SilenceMode.vibrate),
                    ),
                    const SizedBox(width: 6),
                    _ModeChip(
                      label: 'Normal',
                      icon: Icons.volume_up_rounded,
                      color: AppColors.accentGreen,
                      isSelected: selectedMode == SilenceMode.normal,
                      onTap: () => setDlgState(() => selectedMode = SilenceMode.normal),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Duration:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final mins in [15, 30, 60, 120])
                      ChoiceChip(
                        label: Text('$mins min'),
                        selected: durationMinutes == mins,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: durationMinutes == mins ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (selected) {
                          if (selected) setDlgState(() => durationMinutes = mins);
                        },
                      ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _ruleEngine.setManualOverride(
                    selectedMode,
                    duration: Duration(minutes: durationMinutes),
                    reason: 'User Manual Override (${selectedMode.label})',
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Manual override applied for $durationMinutes minutes.'),
                        backgroundColor: AppColors.primary,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    );
                  }
                },
                child: const Text('Apply Override'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _ruleEngine,
      builder: (context, _) {
        final winner = _ruleEngine.winningRule;
        final stack = _ruleEngine.lastDecision?.activeStack ?? _ruleEngine.activeRules;
        final decision = _ruleEngine.lastDecision;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            // Winner / Current Output Banner
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: winner != null
                      ? [winner.color.withValues(alpha: 0.9), winner.color]
                      : [const Color(0xFF334155), const Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: (winner?.color ?? const Color(0xFF1E293B)).withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircleAvatar(radius: 3.5, backgroundColor: AppColors.accentGreen),
                            const SizedBox(width: 6),
                            Text(
                              winner != null ? 'WINNING RULE (LEVEL ${winner.priority})' : 'NO RESTRICTIVE RULES',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.account_tree_rounded, color: Colors.white, size: 24),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    winner != null
                        ? '${winner.title}'
                        : 'Default Phone Profile: Normal',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    winner != null
                        ? 'Applied Output: ${winner.requestedMode.label.toUpperCase()} · ${decision?.rationale ?? "Active leader in priority hierarchy."}'
                        : 'All quiet routines & geofences cleared. Normal audio profile restored.',
                    style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Live Active Rule State Stack Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Active Rule State Stack (${stack.length})',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_ruleEngine.manualOverride != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                    onPressed: () => _ruleEngine.clearManualOverride(),
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    label: const Text('Clear Override'),
                  )
                else
                  TextButton.icon(
                    onPressed: _showSetManualOverrideDialog,
                    icon: const Icon(Icons.touch_app_rounded, size: 16),
                    label: const Text('Manual Override'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'When concurrent routines, geofences, and meetings overlap, SilentSync resolves priority without dropping quiet protection prematurely.',
              style: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),

            if (stack.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: const Center(
                  child: Text(
                    'Stack is currently empty. Device is in standard Normal audio mode.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                ),
              )
            else
              Column(
                children: stack.map((rule) {
                  final isTopWinner = winner?.id == rule.id;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isTopWinner ? rule.color : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        width: isTopWinner ? 2 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isDark ? const Color(0x1F000000) : const Color(0x060F172A),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: rule.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'L${rule.priority}',
                            style: TextStyle(
                              color: rule.color,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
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
                                      rule.title,
                                      style: TextStyle(
                                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (isTopWinner) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: rule.color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'ACTIVE LEADER',
                                        style: TextStyle(
                                          color: rule.color,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${rule.sourceName} · Requires ${rule.requestedMode.label.toUpperCase()}',
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (rule.source == RuleSource.manualOverride)
                          IconButton(
                            tooltip: 'Clear manual override',
                            onPressed: () => _ruleEngine.clearManualOverride(),
                            icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF94A3B8)),
                          )
                        else if (rule.source == RuleSource.emergencyCall)
                          IconButton(
                            tooltip: 'Clear emergency override',
                            onPressed: () => _ruleEngine.clearEmergencyOverride(),
                            icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF94A3B8)),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ),

            const SizedBox(height: 16),

            // Live Simulator Controls for Presentation & Testing
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SIMULATE CONFLICT & PRIORITY PRECEDENCE',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569),
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFE4E6),
                          foregroundColor: const Color(0xFFBE123C),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _ruleEngine.triggerEmergencyOverride(
                          callerName: 'Mom (Repeat Caller 2nd ring)',
                          reason: 'Emergency safety threshold reached',
                        ),
                        icon: const Icon(Icons.emergency_rounded, size: 16),
                        label: const Text('+ Push Emergency Call (Level 1)'),
                      ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDBEAFE),
                          foregroundColor: const Color(0xFF1E40AF),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _ruleEngine.setManualOverride(
                          SilenceMode.normal,
                          duration: const Duration(minutes: 30),
                          reason: 'User Manual Quick Unmute',
                        ),
                        icon: const Icon(Icons.touch_app_rounded, size: 16),
                        label: const Text('+ Push Manual Override (Level 2)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Master Priority Ladder from Prompt Section 10
            Text(
              'Master Rule Priority Hierarchy',
              style: TextStyle(
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),

            const _PriorityLevelCard(
              level: 1,
              name: 'Emergency & Repeat Caller',
              action: 'Always Rings (Highest)',
              description: 'Overrides everything. VIP contacts and verified repeat callers within the safety window are never missed.',
              color: Color(0xFFE11D48),
              icon: Icons.emergency_rounded,
            ),
            const SizedBox(height: 10),

            const _PriorityLevelCard(
              level: 2,
              name: 'Manual Override & Flip-to-Silence',
              action: 'Overrides Automations',
              description: 'When you tap a mode on the dashboard or place phone face-down on table, it takes precedence until cleared or flipped.',
              color: Color(0xFF2563EB),
              icon: Icons.touch_app_rounded,
            ),
            const SizedBox(height: 10),

            const _PriorityLevelCard(
              level: 3,
              name: 'Calendar Meeting Mode',
              action: 'Strict Meeting Silence',
              description: 'Active during busy calendar appointments to maintain etiquette during conferences, labs, and lectures.',
              color: Color(0xFF7C3AED),
              icon: Icons.calendar_today_rounded,
            ),
            const SizedBox(height: 10),

            const _PriorityLevelCard(
              level: 4,
              name: 'Location Geofence Rules',
              action: 'GPS Zone Automation',
              description: 'Applies silence profile whenever device enters a saved geofence (library, hospital, classroom).',
              color: Color(0xFF0D9488),
              icon: Icons.place_rounded,
            ),
            const SizedBox(height: 10),

            const _PriorityLevelCard(
              level: 5,
              name: 'Time-Based Schedules',
              action: 'Scheduled Routines',
              description: 'Recurring sleep/focus time routines by time of day and days of the week.',
              color: Color(0xFF4F46E5),
              icon: Icons.schedule_rounded,
            ),
          ],
        );
      },
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? color : Colors.grey.shade300, width: isSelected ? 1.8 : 1),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? color : Colors.grey, size: 18),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? color : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriorityLevelCard extends StatelessWidget {
  final int level;
  final String name;
  final String action;
  final String description;
  final Color color;
  final IconData icon;

  const _PriorityLevelCard({
    required this.level,
    required this.name,
    required this.action,
    required this.description,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x040F172A),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Level $level: $name',
                      style: TextStyle(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        action,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
