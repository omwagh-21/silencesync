import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../rules/data/rule_engine_service.dart';
import '../data/emergency_calls_repository.dart';

class EmergencyCallsPage extends StatefulWidget {
  final bool showAppBar;
  const EmergencyCallsPage({super.key, this.showAppBar = false});

  @override
  State<EmergencyCallsPage> createState() => _EmergencyCallsPageState();
}

class _EmergencyCallsPageState extends State<EmergencyCallsPage> {
  final EmergencyCallsRepository _repository = EmergencyCallsRepository();
  final RuleEngineService _ruleEngine = RuleEngineService();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _repository.initialize();
    _ruleEngine.initialize();
  }

  void _showAddVipSheet({VipContact? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final phoneController = TextEditingController(text: existing?.phoneNumber ?? '');
    String selectedTag = existing?.relationshipTag ?? 'Family';
    EmergencySoundBehavior selectedBehavior = existing?.behavior ?? EmergencySoundBehavior.normalMaxVolume;

    final tags = ['Family', 'Spouse', 'Doctor', 'Work Emergency', 'School / Kids'];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.emergency_rounded, color: Color(0xFFE11D48)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              existing == null ? 'Add VIP Emergency Contact' : 'Edit VIP Contact',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'VIP contacts can bypass all quiet routines',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Contact Name',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Relationship Category:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: tags.map((t) {
                      final isSel = selectedTag == t;
                      return ChoiceChip(
                        label: Text(t),
                        selected: isSel,
                        selectedColor: const Color(0xFFE11D48),
                        labelStyle: TextStyle(
                          color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedTag = t);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Ringer Behavior When Calling:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: EmergencySoundBehavior.values.map((b) {
                      final isSel = selectedBehavior == b;
                      return ChoiceChip(
                        label: Text(b.label),
                        selected: isSel,
                        selectedColor: const Color(0xFFE11D48),
                        labelStyle: TextStyle(
                          color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedBehavior = b);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE11D48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 3,
                      ),
                      onPressed: () {
                        if (nameController.text.trim().isEmpty) return;
                        final contact = VipContact(
                          id: existing?.id ?? 'vip_${DateTime.now().millisecondsSinceEpoch}',
                          name: nameController.text.trim(),
                          phoneNumber: phoneController.text.trim().isEmpty
                              ? '+1 (555) 000-1122'
                              : phoneController.text.trim(),
                          relationshipTag: selectedTag,
                          avatarColor: existing?.avatarColor ?? const Color(0xFFE11D48),
                          isEnabled: existing?.isEnabled ?? true,
                          behavior: selectedBehavior,
                        );

                        if (existing == null) {
                          _repository.addVipContact(contact);
                        } else {
                          _repository.updateVipContact(contact);
                        }

                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${nameController.text.trim()} saved to VIP whitelist!'),
                            backgroundColor: const Color(0xFFE11D48),
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        );
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        existing == null ? 'Add to VIP Whitelist' : 'Save Contact',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSimulateCallDialog() {
    final phoneCtrl = TextEditingController(text: '+1 (555) 234-5678');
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
                Icon(Icons.phone_in_talk_rounded, color: Color(0xFFE11D48)),
                SizedBox(width: 10),
                Text('Test Incoming Call'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter caller number to test VIP bypass or repeat call trigger:',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Incoming Phone Number',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('Mom (VIP)'),
                      onPressed: () => setDlgState(() => phoneCtrl.text = '+1 (555) 234-5678'),
                    ),
                    ActionChip(
                      label: const Text('Unknown (+1 555-999-0000)'),
                      onPressed: () => setDlgState(() => phoneCtrl.text = '+1 (555) 999-0000'),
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
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                onPressed: () async {
                  final number = phoneCtrl.text.trim();
                  Navigator.pop(ctx);
                  final result = await _repository.processIncomingCall(number);
                  if (!mounted) return;

                  String message;
                  Color bannerColor;
                  if (result == 'VIP_BYPASS') {
                    message = 'VIP Caller Recognized! Silent mode bypassed; ringer sounding.';
                    bannerColor = const Color(0xFFE11D48);
                  } else if (result == 'REPEAT_CALLER_OVERRIDE') {
                    message = 'Repeat Caller Threshold Reached! Emergency override activated.';
                    bannerColor = const Color(0xFFD97706);
                  } else {
                    message = 'Call registered. Does not qualify for VIP bypass or repeat threshold yet.';
                    bannerColor = Colors.blueGrey;
                  }

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(message),
                      backgroundColor: bannerColor,
                      duration: const Duration(seconds: 4),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                },
                child: const Text('Simulate Call'),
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
    const red = Color(0xFFE11D48);

    return ListenableBuilder(
      listenable: _repository,
      builder: (context, _) {
        final filteredContacts = _repository.vipContacts.where((c) {
          if (_searchQuery.isEmpty) return true;
          return c.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              c.phoneNumber.contains(_searchQuery) ||
              c.relationshipTag.toLowerCase().contains(_searchQuery.toLowerCase());
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            if (widget.showAppBar) ...[
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE11D48), Color(0xFFF43F5E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Calls & Emergency Ringing',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Priority Level 1: VIP whitelist & repeat call override',
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Simulate Test Call',
                    icon: const Icon(Icons.call_made_rounded, color: Color(0xFFE11D48)),
                    onPressed: _showSimulateCallDialog,
                  ),
                  IconButton(
                    tooltip: 'Add VIP Contact',
                    icon: const Icon(Icons.person_add_rounded, color: Color(0xFFE11D48)),
                    onPressed: () => _showAddVipSheet(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            // Priority Level 1 Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFFE4E6)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: red,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.priority_high_rounded, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Priority Level 1: Emergency Override',
                          style: TextStyle(color: Color(0xFF9F1239), fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Highest priority in SilenceSync. Always rings even if library or bedtime rule is active.',
                          style: TextStyle(color: Color(0xFFBE123C), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Repeat Caller Safeguard Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? const Color(0x1F000000) : const Color(0x0A0F172A),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.phone_callback_rounded, color: red, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Repeat Caller Detection',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Emergency call bypass algorithm',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _repository.repeatCallsEnabled,
                        activeTrackColor: red,
                        onChanged: (val) => _repository.updateSettings(repeatCallsEnabled: val),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'If an urgent caller tries reaching you multiple times within a short window, SilenceSync recognizes the emergency and overrides silent mode so you never miss critical events.',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  const SizedBox(height: 14),

                  // Time window & Call count
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Repeat Window',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Within ${_repository.repeatWindowMinutes} mins',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              children: [3, 5, 10, 15].map((mins) {
                                final isSel = _repository.repeatWindowMinutes == mins;
                                return ChoiceChip(
                                  label: Text('$mins m'),
                                  selected: isSel,
                                  selectedColor: red,
                                  labelStyle: TextStyle(
                                    color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (val) {
                                    if (val) _repository.updateSettings(repeatWindowMinutes: mins);
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Required Calls',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${_repository.requiredCallCount} calls needed',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              children: [2, 3].map((count) {
                                final isSel = _repository.requiredCallCount == count;
                                return ChoiceChip(
                                  label: Text('$count calls'),
                                  selected: isSel,
                                  selectedColor: red,
                                  labelStyle: TextStyle(
                                    color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (val) {
                                    if (val) _repository.updateSettings(requiredCallCount: count);
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Max volume switch
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Max Ringer Volume',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Maximize volume on emergency override',
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _repository.maxVolumeOnEmergency,
                        activeTrackColor: red,
                        onChanged: (val) => _repository.updateSettings(maxVolumeOnEmergency: val),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // VIP Contacts Section Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'VIP Whitelist Contacts',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: red),
                  onPressed: () => _showAddVipSheet(),
                  icon: const Icon(Icons.person_add_rounded, size: 18),
                  label: const Text('Add VIP', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Allow VIP callers to bypass silent mode',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: _repository.vipBypassEnabled,
                  activeTrackColor: red,
                  onChanged: (val) => _repository.updateSettings(vipBypassEnabled: val),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Search Contact Field
            TextField(
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: const InputDecoration(
                hintText: 'Search VIP contacts or category...',
                prefixIcon: Icon(Icons.search_rounded),
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            const SizedBox(height: 12),

            if (filteredContacts.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: const Center(
                  child: Text(
                    'No contacts match search. Tap "Add VIP" to create a new contact.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                ),
              )
            else
              for (final contact in filteredContacts)
                _VipContactCard(
                  contact: contact,
                  onToggle: (val) => _repository.toggleVipContact(contact.id, val),
                  onEdit: () => _showAddVipSheet(existing: contact),
                  onDelete: () => _confirmDeleteVipContact(context, contact),
                ),

            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: red,
                side: const BorderSide(color: Color(0xFFFECDD3)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _showSimulateCallDialog,
              icon: const Icon(Icons.phonelink_ring_rounded),
              label: const Text('Simulate Emergency Incoming Call', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteVipContact(BuildContext context, VipContact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete VIP Contact?'),
        content: Text('Are you sure you want to remove "${contact.name}" from your emergency bypass whitelist?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _repository.deleteVipContact(contact.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('VIP Contact "${contact.name}" removed'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _VipContactCard extends StatelessWidget {
  final VipContact contact;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _VipContactCard({
    required this.contact,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: contact.isEnabled
              ? contact.avatarColor.withValues(alpha: 0.3)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x050F172A),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: contact.avatarColor.withValues(alpha: 0.12),
            ),
            alignment: Alignment.center,
            child: Text(
              contact.initials,
              style: TextStyle(
                color: contact.avatarColor,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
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
                        contact.name,
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: contact.avatarColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        contact.relationshipTag,
                        style: TextStyle(
                          color: contact.avatarColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${contact.phoneNumber} · ${contact.behavior.label}',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textMuted),
            onPressed: onEdit,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
            onPressed: onDelete,
          ),
          Switch.adaptive(
            value: contact.isEnabled,
            activeTrackColor: contact.avatarColor,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
