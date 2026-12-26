import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../data/rule_engine_service.dart';
import '../domain/models/active_rule.dart';

/// Advanced Rule Engine conflict explanation & decision history screen.
/// Accessible from Settings -> Automation.
class RuleEnginePage extends StatefulWidget {
  final bool showAppBar;

  const RuleEnginePage({super.key, this.showAppBar = false});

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

  @override
  Widget build(BuildContext context) {
    final content = ListenableBuilder(
      listenable: _ruleEngine,
      builder: (context, _) {
        final winner = _ruleEngine.winningRule;
        final stack = _ruleEngine.lastDecision?.activeStack ?? _ruleEngine.activeRules;
        final decision = _ruleEngine.lastDecision;
        final history = _ruleEngine.decisionHistory;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            // Current Decision Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: winner != null
                    ? AppColors.forSoundModeCode(winner.requestedMode.code)
                    : AppColors.primary(context),
                borderRadius: BorderRadius.circular(Spacing.radiusXl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      winner != null ? 'WINNING RULE · PRIORITY ${winner.priority}' : 'DEFAULT NORMAL',
                      style: const TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    winner?.title ?? 'No active automation rules',
                    style: const TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    decision?.rationale ?? 'Your phone is using its normal sound profile.',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Active Competing Rules
            SectionHeader(
              title: 'Competing Active Rules (${stack.length})',
              subtitle: 'Higher priority rules take control automatically.',
            ),
            if (stack.isEmpty)
              AppSurfaceCard(
                child: Text(
                  'No rules are currently competing for control.',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 13.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              )
            else
              ...stack.map((rule) {
                final isWinner = winner?.id == rule.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppSurfaceCard(
                    borderColor: isWinner ? AppColors.primary(context) : null,
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: rule.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(Spacing.radiusSm),
                          ),
                          child: Text(
                            'P${rule.priority}',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: rule.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rule.title,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              Text(
                                '${rule.sourceName} · ${rule.requestedMode.label}',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 12,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isWinner)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary(context).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'WINNER',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary(context),
                              ),
                            ),
                          ),
                        if (rule.source == RuleSource.manualOverride)
                          IconButton(
                            tooltip: 'Clear manual override',
                            onPressed: _ruleEngine.clearManualOverride,
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        else if (rule.source == RuleSource.emergencyCall)
                          IconButton(
                            tooltip: 'Clear emergency override',
                            onPressed: _ruleEngine.clearEmergencyOverride,
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                      ],
                    ),
                  ),
                );
              }),

            const SizedBox(height: 18),
            const SectionHeader(
              title: 'Priority Hierarchy',
              subtitle: 'Ties resolve by strictest mode: DND/Silent > Vibrate > Normal.',
            ),
            const _PriorityRow(
              level: 1,
              title: 'Emergency / VIP Call Override',
              description: 'Whitelisted VIP contacts and repeat callers break through silence.',
              color: Color(0xFFDC2626),
              icon: Icons.phone_in_talk_rounded,
            ),
            const _PriorityRow(
              level: 2,
              title: 'Flip-to-Silence / Manual Override',
              description: 'Face-down detection or a quick manual choice from Home.',
              color: Color(0xFF2563EB),
              icon: Icons.touch_app_rounded,
            ),
            const _PriorityRow(
              level: 3,
              title: 'Calendar Meeting',
              description: 'Active busy calendar events and manually scheduled meetings.',
              color: Color(0xFF64748B),
              icon: Icons.event_rounded,
            ),
            const _PriorityRow(
              level: 4,
              title: 'Location Geofence',
              description: 'Saved Places monitored via GPS quiet-zone boundaries.',
              color: Color(0xFF16A34A),
              icon: Icons.place_rounded,
            ),
            const _PriorityRow(
              level: 5,
              title: 'Time Schedule',
              description: 'Recurring or one-time daily quiet routines.',
              color: Color(0xFFD97706),
              icon: Icons.schedule_rounded,
            ),

            if (history.isNotEmpty) ...[
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Decision History (${history.length})',
                subtitle: 'Recent rule evaluations during this session.',
              ),
              ...history.take(10).map((d) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppSurfaceCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        SoundModeBadge(mode: d.appliedMode),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            d.rationale,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          CustomConfig.formatTime(d.timestamp.hour, d.timestamp.minute),
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 11,
                            color: AppColors.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );

    if (widget.showAppBar) {
      return AppScaffold(
        appBar: AppBar(title: const Text('Automation & Priority')),
        useSafeArea: false,
        body: content,
      );
    }
    return content;
  }
}

class _PriorityRow extends StatelessWidget {
  final int level;
  final String title;
  final String description;
  final Color color;
  final IconData icon;

  const _PriorityRow({
    required this.level,
    required this.title,
    required this.description,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Spacing.radiusSm),
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$level. $title',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
