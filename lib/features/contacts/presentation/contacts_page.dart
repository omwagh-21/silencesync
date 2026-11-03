import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/contact_rules_repository.dart';
import '../domain/models/contact_rule.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final ContactRulesRepository _repository = ContactRulesRepository();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _repository.initialize();
  }

  Future<void> _importFromDeviceContacts() async {
    final hasPerm = await _repository.isContactsPermissionGranted();
    if (!hasPerm) {
      final granted = await _repository.requestContactsPermission();
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Contact permission is needed to import saved numbers from your phone.'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }
    }

    final picked = await _repository.pickContactFromDevice();
    if (picked != null && picked['name'] != null && mounted) {
      _showAddEditSheet(
        importedName: picked['name'],
        importedPhone: picked['phoneNumber'],
      );
    }
  }

  void _showAddEditSheet({ContactRule? existing, String? importedName, String? importedPhone}) {
    final nameCtrl = TextEditingController(text: importedName ?? existing?.contactName ?? '');
    final phoneCtrl = TextEditingController(text: importedPhone ?? existing?.phoneNumber ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    SilenceMode selectedMode = existing?.soundMode ?? SilenceMode.normal;
    bool isAllDay = existing?.isAllDay ?? true;
    TimeOfDay startTime = existing != null
        ? TimeOfDay(hour: existing.startHour, minute: existing.startMinute)
        : const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay endTime = existing != null
        ? TimeOfDay(hour: existing.endHour, minute: existing.endMinute)
        : const TimeOfDay(hour: 18, minute: 0);
    List<int> selectedDays = existing?.activeDays != null
        ? List<int>.from(existing!.activeDays)
        : [1, 2, 3, 4, 5];

    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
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
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.person_pin_rounded, color: AppColors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                existing == null ? 'Add Contact Rule' : 'Edit Contact Rule',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Apply tailored sound behavior when this contact calls',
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
                    // Pick directly from phone contacts button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _importFromDeviceContacts();
                        },
                        icon: const Icon(Icons.perm_contact_calendar_rounded, size: 16),
                        label: const Text('Pick From Saved Contacts on Phone', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Contact Name',
                        prefixIcon: Icon(Icons.person_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: Icon(Icons.phone_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Ringer Profile for this Contact:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _SoundModeChoice(
                          label: 'Normal',
                          icon: Icons.volume_up_rounded,
                          color: AppColors.accentGreen,
                          isSelected: selectedMode == SilenceMode.normal,
                          onTap: () => setSheetState(() => selectedMode = SilenceMode.normal),
                        ),
                        const SizedBox(width: 8),
                        _SoundModeChoice(
                          label: 'Vibrate',
                          icon: Icons.vibration_rounded,
                          color: AppColors.secondary,
                          isSelected: selectedMode == SilenceMode.vibrate,
                          onTap: () => setSheetState(() => selectedMode = SilenceMode.vibrate),
                        ),
                        const SizedBox(width: 8),
                        _SoundModeChoice(
                          label: 'Silent',
                          icon: Icons.volume_off_rounded,
                          color: AppColors.primary,
                          isSelected: selectedMode == SilenceMode.silent,
                          onTap: () => setSheetState(() => selectedMode = SilenceMode.silent),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active All Day', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text('Applies whenever this person calls', style: TextStyle(fontSize: 12)),
                      value: isAllDay,
                      onChanged: (val) => setSheetState(() => isAllDay = val),
                      activeTrackColor: AppColors.primary,
                    ),
                    if (!isAllDay) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showTimePicker(context: context, initialTime: startTime);
                                if (picked != null) setSheetState(() => startTime = picked);
                              },
                              icon: const Icon(Icons.access_time_rounded, size: 18),
                              label: Text('From: ${startTime.format(context)}'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showTimePicker(context: context, initialTime: endTime);
                                if (picked != null) setSheetState(() => endTime = picked);
                              },
                              icon: const Icon(Icons.update_rounded, size: 18),
                              label: Text('To: ${endTime.format(context)}'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Active Days:',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkTextSecondary : const Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (int d = 1; d <= 7; d++)
                            ChoiceChip(
                              label: Text(['M', 'T', 'W', 'T', 'F', 'S', 'S'][d - 1]),
                              selected: selectedDays.contains(d),
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                color: selectedDays.contains(d) ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (selected) {
                                setSheetState(() {
                                  if (selected) {
                                    selectedDays.add(d);
                                  } else {
                                    selectedDays.remove(d);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Optional note (e.g. Work colleague, Family)',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          if (nameCtrl.text.trim().isEmpty) return;
                          final rule = ContactRule(
                            id: existing?.id ?? 'contact_rule_${DateTime.now().millisecondsSinceEpoch}',
                            contactName: nameCtrl.text.trim(),
                            phoneNumber: phoneCtrl.text.trim(),
                            soundMode: selectedMode,
                            isAllDay: isAllDay,
                            startHour: startTime.hour,
                            startMinute: startTime.minute,
                            endHour: endTime.hour,
                            endMinute: endTime.minute,
                            activeDays: selectedDays,
                            note: noteCtrl.text.trim(),
                          );
                          if (existing == null) {
                            _repository.addRule(rule);
                          } else {
                            _repository.updateRule(rule);
                          }
                          Navigator.pop(ctx);
                        },
                        child: Text(existing == null ? 'Save Contact Rule' : 'Update Rule', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _repository,
      builder: (context, _) {
        final rules = _repository.rules.where((r) {
          if (_searchQuery.isEmpty) return true;
          return r.contactName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              r.phoneNumber.contains(_searchQuery);
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
          children: [
            // Clean Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Contact Rules',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${rules.length} configured · Automatic caller exceptions',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Import Phone Contact',
                  onPressed: _importFromDeviceContacts,
                  icon: Icon(
                    Icons.perm_contact_calendar_rounded,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 4),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _showAddEditSheet(),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add Rule', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search Bar
            TextField(
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: 'Search by name or number...',
                hintStyle: TextStyle(
                  color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                  fontSize: 13,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
                filled: true,
                fillColor: isDark ? AppColors.darkCard : Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (rules.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.person_search_rounded,
                      size: 40,
                      color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No contact rules found',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add specific contacts to allow sound or trigger vibration when they call.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _showAddEditSheet(),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Add First Rule'),
                    ),
                  ],
                ),
              )
            else
              // Clean Inset Grouped List
              Container(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rules.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    indent: 64,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                  itemBuilder: (context, index) {
                    final rule = rules[index];
                    final initials = rule.contactName.trim().isNotEmpty
                        ? rule.contactName.trim().split(' ').map((p) => p.isNotEmpty ? p[0].toUpperCase() : '').take(2).join()
                        : '#';

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: rule.soundMode == SilenceMode.normal
                            ? const Color(0xFF10B981).withValues(alpha: 0.15)
                            : (rule.soundMode == SilenceMode.vibrate
                                ? const Color(0xFF06B6D4).withValues(alpha: 0.15)
                                : AppColors.primary.withValues(alpha: 0.15)),
                        child: Text(
                          initials,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: rule.soundMode == SilenceMode.normal
                                ? const Color(0xFF10B981)
                                : (rule.soundMode == SilenceMode.vibrate
                                    ? const Color(0xFF06B6D4)
                                    : AppColors.primary),
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              rule.contactName,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: rule.soundMode == SilenceMode.normal
                                  ? const Color(0xFF10B981).withValues(alpha: 0.12)
                                  : (rule.soundMode == SilenceMode.vibrate
                                      ? const Color(0xFF06B6D4).withValues(alpha: 0.12)
                                      : AppColors.primary.withValues(alpha: 0.12)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              rule.soundMode.label.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: rule.soundMode == SilenceMode.normal
                                    ? const Color(0xFF10B981)
                                    : (rule.soundMode == SilenceMode.vibrate
                                        ? const Color(0xFF06B6D4)
                                        : AppColors.primary),
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Text(
                              rule.phoneNumber,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              rule.isAllDay ? '· All Day' : '· ${rule.startHour}:${rule.startMinute.toString().padLeft(2, '0')}-${rule.endHour}:${rule.endMinute.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch.adaptive(
                            value: rule.isEnabled,
                            activeTrackColor: AppColors.primary,
                            onChanged: (val) => _repository.toggleRule(rule.id, val),
                          ),
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 18,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            ),
                            onSelected: (action) {
                              if (action == 'edit') {
                                _showAddEditSheet(existing: rule);
                              } else if (action == 'delete') {
                                _confirmDeleteRule(context, rule);
                              }
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_rounded, size: 16),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.errorRed),
                                    SizedBox(width: 8),
                                    Text('Delete', style: TextStyle(color: AppColors.errorRed)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteRule(BuildContext context, ContactRule rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Contact Rule?'),
        content: Text('Are you sure you want to delete the rule for "${rule.contactName}"?'),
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
      await _repository.deleteRule(rule.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Rule for "${rule.contactName}" deleted'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _SoundModeChoice extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _SoundModeChoice({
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
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? color : Colors.grey.shade300, width: isSelected ? 1.8 : 1),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? color : Colors.grey, size: 20),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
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

class _ContactRuleCard extends StatelessWidget {
  final ContactRule rule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ContactRuleCard({
    required this.rule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final modeColor = rule.soundMode == SilenceMode.silent
        ? AppColors.primary
        : (rule.soundMode == SilenceMode.vibrate ? AppColors.secondary : AppColors.accentGreen);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : const Color(0x0A0F172A),
            blurRadius: 10,
            offset: const Offset(0, 3),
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
                  gradient: LinearGradient(colors: [modeColor, modeColor.withValues(alpha: 0.7)]),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  rule.initials,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rule.contactName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rule.phoneNumber.isNotEmpty ? rule.phoneNumber : 'Any number',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: rule.isEnabled,
                onChanged: onToggle,
                activeTrackColor: modeColor,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: modeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(rule.soundMode.icon, size: 14, color: modeColor),
                    const SizedBox(width: 4),
                    Text(
                      rule.soundMode.label.toUpperCase(),
                      style: TextStyle(color: modeColor, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${rule.formattedTimeRange} · ${rule.formattedDays}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: onEdit,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
