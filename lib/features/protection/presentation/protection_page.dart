import 'package:flutter/material.dart';
import '../../../core/services/permission_guard.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../../calls/data/emergency_calls_repository.dart';
import '../../time_rules/domain/models/time_schedule.dart';

/// Dedicated main navigation tab: PROTECTION (Tab 4).
/// Contains:
/// - VIP Contacts
/// - Repeat Caller Protection (simple defaults + expandable advanced options)
/// - Muted Contacts (always-silent calls + optional SMS silencing)
/// - Call History & Missed Silent Call Alerts
/// - Flip-to-Silence Settings (shared EmergencyCallsRepository state with Home)
/// NO Test Lab / Incoming Call Simulator UI anywhere.
class ProtectionPage extends StatefulWidget {
  final EmergencyCallsRepository repository;
  final int initialSection;

  const ProtectionPage({
    super.key,
    required this.repository,
    this.initialSection = 0,
  });

  @override
  State<ProtectionPage> createState() => _ProtectionPageState();
}

class _ProtectionPageState extends State<ProtectionPage> with WidgetsBindingObserver {
  final SoundSchedulerService _soundService = SoundSchedulerService();
  late int _section; // 0: Callers, 1: Rules & Sensors, 2: History
  bool _hasPhoneAndCallLog = true;
  bool _hasDndAccess = true;
  bool _hasSmsPermission = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _section = widget.initialSection;
    _refreshMutePermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshMutePermissions();
    }
  }

  Future<void> _refreshMutePermissions() async {
    final results = await Future.wait([
      _soundService.isPhoneStatePermissionGranted(),
      _soundService.isDndAccessGranted(),
      _soundService.isSmsPermissionGranted(),
    ]);
    if (!mounted) return;
    setState(() {
      _hasPhoneAndCallLog = results[0];
      _hasDndAccess = results[1];
      _hasSmsPermission = results[2];
    });
  }

  Future<void> _ensureMutedContactPermissions({bool includeSms = false}) async {
    final phoneOk = await PermissionGuard.checkAndPromptPhoneState(context);
    if (!mounted) return;
    if (phoneOk) {
      await PermissionGuard.checkAndPromptDnd(context, routineTitle: 'Muted Contacts');
    }
    if (mounted && includeSms && widget.repository.muteMessagesFromMutedContacts) {
      final hasSms = await _soundService.isSmsPermissionGranted();
      if (!hasSms) {
        await _soundService.requestSmsPermission();
      }
    }
    await _refreshMutePermissions();
  }

  @override
  void didUpdateWidget(covariant ProtectionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSection != oldWidget.initialSection) {
      setState(() => _section = widget.initialSection);
    }
  }

  Future<void> _showAddEditVipSheet({VipContact? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phoneNumber ?? '');
    String tag = existing?.relationshipTag ?? 'Family';
    EmergencySoundBehavior behavior =
        existing?.behavior ?? EmergencySoundBehavior.normalMaxVolume;
    bool isFav = existing?.isFavorite ?? false;

    const tags = ['Family', 'Spouse', 'Doctor', 'Work', 'Favorite', 'School'];

    await CommonBottomSheet.show<void>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => CommonBottomSheet(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? 'Add VIP Contact' : 'Edit VIP Contact',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(ctx),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await PermissionGuard.checkAndPromptContacts(ctx);
                    if (!ok) return;
                    final picked = await widget.repository.pickContactFromDevice();
                    if (picked != null) {
                      setSheetState(() {
                        nameCtrl.text = picked['name'] ?? nameCtrl.text;
                        phoneCtrl.text = picked['phoneNumber'] ?? phoneCtrl.text;
                      });
                    }
                  },
                  icon: const Icon(Icons.contacts_outlined, size: 18),
                  label: const Text('Import from phone contacts'),
                ),
                const SizedBox(height: 12),
                CommonTextField(
                  controller: nameCtrl,
                  label: 'Contact Name',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
                const SizedBox(height: 10),
                CommonTextField(
                  controller: phoneCtrl,
                  label: 'Phone Number',
                  keyboardType: TextInputType.phone,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                const SizedBox(height: 12),
                Text(
                  'Relationship',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(ctx),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: tags.map((t) {
                    return ChoiceChip(
                      label: Text(t),
                      selected: tag == t,
                      onSelected: (_) => setSheetState(() => tag = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                CommonDropdown<EmergencySoundBehavior>(
                  value: behavior,
                  labelText: 'Sound Behavior',
                  items: EmergencySoundBehavior.values
                      .map((b) => DropdownMenuItem(value: b, child: Text(b.label)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setSheetState(() => behavior = val);
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Favorite contact'),
                  subtitle: const Text('Mark as high-priority caller'),
                  value: isFav,
                  onChanged: (val) => setSheetState(() => isFav = val),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    final phone = phoneCtrl.text.trim();
                    if (name.isEmpty || phone.isEmpty) return;
                    final contact = VipContact(
                      id: existing?.id ?? 'vip_${DateTime.now().millisecondsSinceEpoch}',
                      name: name,
                      phoneNumber: phone,
                      relationshipTag: tag,
                      avatarColor: existing?.avatarColor ?? AppColors.soundNormal,
                      isEnabled: existing?.isEnabled ?? true,
                      behavior: behavior,
                      isFavorite: isFav,
                    );
                    if (existing == null) {
                      widget.repository.addVipContact(contact);
                    } else {
                      widget.repository.updateVipContact(contact);
                    }
                    Navigator.pop(ctx);
                  },
                  child: Text(existing == null ? 'Save VIP Contact' : 'Update Contact'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _showAddMutedSheet() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    await CommonBottomSheet.show<void>(
      context,
      builder: (ctx) => CommonBottomSheet(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Add Muted Contact',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Always silence calls from this number, even when no routine is active.',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 12.5,
                  color: AppColors.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await PermissionGuard.checkAndPromptContacts(ctx);
                  if (!ok) return;
                  final picked = await widget.repository.pickContactFromDevice();
                  if (picked != null) {
                    nameCtrl.text = picked['name'] ?? nameCtrl.text;
                    phoneCtrl.text = picked['phoneNumber'] ?? phoneCtrl.text;
                  }
                },
                icon: const Icon(Icons.contacts_outlined, size: 18),
                label: const Text('Select from contacts'),
              ),
              const SizedBox(height: 12),
              CommonTextField(
                controller: nameCtrl,
                label: 'Name',
                prefixIcon: const Icon(Icons.person_outline_rounded),
              ),
              const SizedBox(height: 10),
              CommonTextField(
                controller: phoneCtrl,
                label: 'Phone Number',
                keyboardType: TextInputType.phone,
                prefixIcon: const Icon(Icons.phone_outlined),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () async {
                  final phone = phoneCtrl.text.trim();
                  if (phone.isEmpty) return;
                  final name = nameCtrl.text.trim().isEmpty ? phone : nameCtrl.text.trim();
                  await widget.repository.addMutedContact(
                    name: name,
                    phoneNumber: phone,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    await _ensureMutedContactPermissions(includeSms: true);
                  }
                },
                child: const Text('Mute Contact'),
              ),
            ],
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  CustomConfig.protectionScreenTitle,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: CustomConfig.headlineLargeFontSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                Text(
                  CustomConfig.protectionScreenSubtitle,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 13,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: repo,
            builder: (context, _) => AppSectionTabs<int>(
              items: [
                const AppSectionTabItem(
                  value: 0,
                  label: 'Callers',
                  icon: Icons.people_outline_rounded,
                ),
                const AppSectionTabItem(
                  value: 1,
                  label: 'Safety',
                  icon: Icons.shield_outlined,
                ),
                AppSectionTabItem(
                  value: 2,
                  label: 'History',
                  icon: Icons.history_rounded,
                  badgeCount: repo.unreadMissedAlertsCount,
                ),
              ],
              selectedValue: _section,
              onChanged: (val) => setState(() => _section = val),
            ),
          ),
          Expanded(
            child: switch (_section) {
              0 => _CallersSection(
                  repo: repo,
                  hasPhoneAndCallLog: _hasPhoneAndCallLog,
                  hasDndAccess: _hasDndAccess,
                  hasSmsPermission: _hasSmsPermission,
                  onAddEditVip: _showAddEditVipSheet,
                  onAddMuted: _showAddMutedSheet,
                  onEnsureMutedPermissions: _ensureMutedContactPermissions,
                  onRefreshPermissions: _refreshMutePermissions,
                  soundService: _soundService,
                ),
              1 => _SafetyAndSensorsSection(repo: repo),
              _ => _HistorySection(repo: repo),
            },
          ),
        ],
      ),
    );
  }
}

class _CallersSection extends StatelessWidget {
  final EmergencyCallsRepository repo;
  final bool hasPhoneAndCallLog;
  final bool hasDndAccess;
  final bool hasSmsPermission;
  final Future<void> Function({VipContact? existing}) onAddEditVip;
  final Future<void> Function() onAddMuted;
  final Future<void> Function({bool includeSms}) onEnsureMutedPermissions;
  final Future<void> Function() onRefreshPermissions;
  final SoundSchedulerService soundService;

  const _CallersSection({
    required this.repo,
    required this.hasPhoneAndCallLog,
    required this.hasDndAccess,
    required this.hasSmsPermission,
    required this.onAddEditVip,
    required this.onAddMuted,
    required this.onEnsureMutedPermissions,
    required this.onRefreshPermissions,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final vips = repo.vipContacts;
        final muted = repo.mutedContacts;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      title: 'VIP Contacts (${vips.length})',
                      subtitle: 'Important callers who can ring through silent mode',
                      action: TextButton.icon(
                        onPressed: () => onAddEditVip(),
                        icon: const Icon(Icons.person_add_outlined, size: 17),
                        label: const Text('Add VIP'),
                      ),
                    ),
                    if (vips.isEmpty)
                      AppSurfaceCard(
                        child: EmptyState(
                          icon: Icons.star_outline_rounded,
                          title: 'No VIP contacts yet',
                          message: 'Add family, doctors, or key contacts so urgent calls break through silence.',
                          actionLabel: 'Add VIP Contact',
                          onAction: () => onAddEditVip(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (vips.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: vips.length,
                  itemBuilder: (context, index) {
                    final c = vips[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ContactCard(
                        initials: c.initials,
                        name: c.name,
                        phoneNumber: c.phoneNumber,
                        subtitleExtra: c.relationshipTag,
                        badgeLabel: c.behavior.label,
                        badgeColor: c.behavior == EmergencySoundBehavior.vibrateOnly
                            ? AppColors.soundVibrate
                            : AppColors.soundNormal,
                        avatarColor: c.avatarColor,
                        isFavorite: c.isFavorite,
                        isEnabled: c.isEnabled,
                        onToggle: (val) => repo.toggleVipContact(c.id, val),
                        onEdit: () => onAddEditVip(existing: c),
                        onDelete: () => repo.deleteVipContact(c.id),
                      ),
                    );
                  },
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      title: 'Muted Contacts (${muted.length})',
                      subtitle: 'Always silent — whether routines or silent mode are on or off',
                      action: TextButton.icon(
                        onPressed: onAddMuted,
                        icon: const Icon(Icons.person_off_outlined, size: 17),
                        label: const Text('Mute'),
                      ),
                    ),
                    if (repo.mutedContactsEnabled &&
                        (!hasPhoneAndCallLog ||
                            !hasDndAccess ||
                            (repo.muteMessagesFromMutedContacts && !hasSmsPermission))) ...[
                      PermissionCard(
                        icon: Icons.volume_off_rounded,
                        title: !hasPhoneAndCallLog
                            ? 'Phone & Call Log needed'
                            : (!hasDndAccess ? 'DND access needed' : 'SMS permission needed'),
                        message: !hasPhoneAndCallLog
                            ? 'Required so Android reveals the caller number to silence muted contacts.'
                            : (!hasDndAccess
                                ? 'Required to force total silence even when your phone is in Normal mode.'
                                : 'Required to mute SMS alerts from muted contacts.'),
                        actionLabel: 'Allow',
                        accentColor: AppColors.error,
                        onAction: () => onEnsureMutedPermissions(
                          includeSms: repo.muteMessagesFromMutedContacts,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    AppSurfaceCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Always-silent contacts',
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                    Text(
                                      'Silences incoming calls immediately in any mode',
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 12,
                                        color: AppColors.textSecondary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CommonSwitch(
                                value: repo.mutedContactsEnabled,
                                activeColor: AppColors.soundSilent,
                                onChanged: (val) async {
                                  await repo.setMutedContactsEnabled(val);
                                  if (val && context.mounted) {
                                    await onEnsureMutedPermissions(
                                      includeSms: repo.muteMessagesFromMutedContacts,
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                          if (repo.mutedContactsEnabled) ...[
                            Divider(height: 18, color: AppColors.divider(context)),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Also silence SMS alerts',
                                        style: TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13.5,
                                          color: AppColors.textPrimary(context),
                                        ),
                                      ),
                                      Text(
                                        'Mute text notifications from muted contacts',
                                        style: TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontSize: 12,
                                          color: AppColors.textSecondary(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                CommonSwitch(
                                  value: repo.muteMessagesFromMutedContacts,
                                  onChanged: (val) async {
                                    await repo.setMuteMessagesFromMutedContacts(val);
                                    if (val && context.mounted) {
                                      final hasSms = await soundService.isSmsPermissionGranted();
                                      if (!hasSms) {
                                        await soundService.requestSmsPermission();
                                      }
                                      await onRefreshPermissions();
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
            if (muted.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
                sliver: SliverList.builder(
                  itemCount: muted.length,
                  itemBuilder: (context, index) {
                    final m = muted[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ContactCard(
                        initials: m.initials,
                        name: m.name,
                        phoneNumber: m.phoneNumber,
                        badgeLabel: m.isEnabled ? 'Always Silent' : 'Paused',
                        badgeColor: AppColors.soundSilent,
                        avatarColor: AppColors.soundSilent,
                        isEnabled: m.isEnabled,
                        onToggle: (val) => repo.toggleMutedContact(m.id, val),
                        onDelete: () => repo.deleteMutedContact(m.id),
                      ),
                    );
                  },
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
          ],
        );
      },
    );
  }
}

class _SafetyAndSensorsSection extends StatefulWidget {
  final EmergencyCallsRepository repo;

  const _SafetyAndSensorsSection({required this.repo});

  @override
  State<_SafetyAndSensorsSection> createState() => _SafetyAndSensorsSectionState();
}

class _SafetyAndSensorsSectionState extends State<_SafetyAndSensorsSection> {
  bool _showRepeatAdvanced = false;

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // 1. Repeat Caller Protection
          const SectionHeader(
            title: 'Repeat Caller Protection',
            subtitle: 'Let repeated urgent calls ring through silent mode',
          ),
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.soundSilent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(Spacing.radiusSm),
                      ),
                      child: const Icon(Icons.repeat_rounded, color: AppColors.soundSilent, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Allow repeat callers',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          Text(
                            'Ring after ${repo.requiredCallCount} calls in ${repo.repeatWindowMinutes} min',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CommonSwitch(
                      value: repo.repeatCallsEnabled,
                      activeColor: AppColors.soundSilent,
                      onChanged: (val) async {
                        if (val) {
                          final ok = await PermissionGuard.checkAndPromptPhoneState(context);
                          if (!ok) return;
                        }
                        await repo.updateSettings(repeatCallsEnabled: val);
                      },
                    ),
                  ],
                ),
                if (repo.repeatCallsEnabled) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Time window',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [3, 5, 10, 15, 30].map((mins) {
                      return ChoiceChip(
                        label: Text('$mins min'),
                        selected: repo.repeatWindowMinutes == mins,
                        onSelected: (_) => repo.updateSettings(repeatWindowMinutes: mins),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => setState(() => _showRepeatAdvanced = !_showRepeatAdvanced),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Text(
                            'Advanced options',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary(context),
                            ),
                          ),
                          Icon(
                            _showRepeatAdvanced ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                            color: AppColors.primary(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showRepeatAdvanced) ...[
                    Divider(height: 16, color: AppColors.divider(context)),
                    Text(
                      'Required repeat calls',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [2, 3, 4].map((count) {
                        return ChoiceChip(
                          label: Text('$count calls'),
                          selected: repo.requiredCallCount == count,
                          onSelected: (_) => repo.updateSettings(requiredCallCount: count),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Temporary override duration',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [1, 2, 5, 10].map((mins) {
                        return ChoiceChip(
                          label: Text('$mins min'),
                          selected: repo.temporaryOverrideMinutes == mins,
                          onSelected: (_) => repo.updateSettings(temporaryOverrideMinutes: mins),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Maximum ring volume'),
                      subtitle: const Text('Ring at max volume during repeat-caller override'),
                      value: repo.maxVolumeOnEmergency,
                      onChanged: (val) => repo.updateSettings(maxVolumeOnEmergency: val),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 2. Flip-to-Silence Detailed Settings (shared repository state with Home)
          const SectionHeader(
            title: 'Flip-to-Silence Settings',
            subtitle: 'Synced directly with the Flip-to-Silence card on Home',
          ),
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primary(context).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(Spacing.radiusSm),
                      ),
                      child: Icon(
                        Icons.screen_rotation_rounded,
                        color: AppColors.primary(context),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enable Flip-to-Silence',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          Text(
                            repo.flipToSilenceEnabled
                                ? 'Face-down detection active (350 ms debounce)'
                                : 'Face-down detection is inactive',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CommonSwitch(
                      key: const Key('protection_flip_to_silence_switch'),
                      value: repo.flipToSilenceEnabled,
                      onChanged: repo.setFlipToSilenceEnabled,
                    ),
                  ],
                ),
                if (repo.flipToSilenceEnabled) ...[
                  Divider(height: 22, color: AppColors.divider(context)),
                  Text(
                    'Behavior when placed face down',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<SilenceMode>(
                      segments: const [
                        ButtonSegment(
                          value: SilenceMode.silent,
                          icon: Icon(Icons.volume_off_rounded, size: 17),
                          label: Text('Silent'),
                        ),
                        ButtonSegment(
                          value: SilenceMode.vibrate,
                          icon: Icon(Icons.vibration_rounded, size: 17),
                          label: Text('Vibrate'),
                        ),
                      ],
                      selected: {
                        repo.flipSilenceMode == SilenceMode.vibrate
                            ? SilenceMode.vibrate
                            : SilenceMode.silent,
                      },
                      onSelectionChanged: (set) => repo.setFlipSilenceMode(set.first),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Haptic feedback'),
                    subtitle: const Text('Gentle vibration when silencing or picking up'),
                    value: repo.flipVibrateFeedback,
                    onChanged: repo.setFlipVibrateFeedback,
                  ),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryBackground(context),
                      borderRadius: BorderRadius.circular(Spacing.radiusSm),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primary(context)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Smart recovery restores your sound on pickup only when Flip-to-Silence caused it. Active routines stay silenced.',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 11.5,
                              height: 1.35,
                              color: AppColors.textSecondary(context),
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
      ),
    );
  }
}

class _HistorySection extends StatefulWidget {
  final EmergencyCallsRepository repo;

  const _HistorySection({required this.repo});

  @override
  State<_HistorySection> createState() => _HistorySectionState();
}

class _HistorySectionState extends State<_HistorySection> {
  CallType? _historyFilter;
  bool _importantOnly = false;
  List<CallHistoryEntry> _filteredEntries = const [];

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_recomputeEntries);
    _recomputeEntries();
  }

  @override
  void didUpdateWidget(covariant _HistorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repo != oldWidget.repo) {
      oldWidget.repo.removeListener(_recomputeEntries);
      widget.repo.addListener(_recomputeEntries);
      _recomputeEntries();
    }
  }

  @override
  void dispose() {
    widget.repo.removeListener(_recomputeEntries);
    super.dispose();
  }

  void _recomputeEntries() {
    _filteredEntries = widget.repo.callHistory.where((entry) {
      if (_importantOnly && !entry.isImportant && !entry.bypassedSilentMode) return false;
      if (_historyFilter != null && entry.type != _historyFilter) return false;
      return true;
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final entries = _filteredEntries;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (repo.missedSilentAlerts.isNotEmpty) ...[
                      AppSurfaceCard(
                        borderColor: AppColors.warning.withValues(alpha: 0.45),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.notifications_active_outlined, color: AppColors.warning, size: 19),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Missed Silent Calls (${repo.missedSilentAlerts.length})',
                                    style: TextStyle(
                                      fontFamily: AppTypography.fontFamily,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary(context),
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: repo.clearMissedSilentAlerts,
                                  child: const Text('Clear'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ...repo.missedSilentAlerts.take(4).map((alert) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${alert.callerName} · ${alert.routineTitle}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary(context),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      CustomConfig.formatTime(alert.timestamp.hour, alert.timestamp.minute),
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 11,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            label: const Text('All'),
                            selected: _historyFilter == null && !_importantOnly,
                            onSelected: (_) => setState(() {
                              _historyFilter = null;
                              _importantOnly = false;
                              _recomputeEntries();
                            }),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            label: const Text('Important'),
                            selected: _importantOnly,
                            onSelected: (val) => setState(() {
                              _importantOnly = val;
                              _recomputeEntries();
                            }),
                          ),
                          const SizedBox(width: 6),
                          for (final type in CallType.values) ...[
                            FilterChip(
                              label: Text(type.label),
                              selected: _historyFilter == type,
                              onSelected: (val) => setState(() {
                                _historyFilter = val ? type : null;
                                _recomputeEntries();
                              }),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Call Timeline (${entries.length})',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        if (repo.callHistory.isNotEmpty)
                          TextButton(
                            onPressed: repo.clearCallHistory,
                            child: const Text('Clear all', style: TextStyle(color: AppColors.error)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (entries.isEmpty)
                      const EmptyState(
                        icon: Icons.call_outlined,
                        title: 'No calls recorded',
                        message: 'Incoming, missed, outgoing, and emergency override calls will appear here.',
                      ),
                  ],
                ),
              ),
            ),
            if (entries.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
                sliver: SliverList.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) => _CallHistoryTile(entry: entries[index]),
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
          ],
        );
      },
    );
  }
}

class _CallHistoryTile extends StatelessWidget {
  final CallHistoryEntry entry;

  const _CallHistoryTile({required this.entry});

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
                color: entry.type.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(Spacing.radiusSm),
              ),
              child: Icon(entry.type.icon, color: entry.type.color, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.callerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    entry.overrideReason ?? '${entry.phoneNumber} · ${entry.type.label}',
                    maxLines: 1,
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  entry.formattedTime,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                Text(
                  entry.relativeDate,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10.5,
                    color: AppColors.textMuted(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
