import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../custom_config.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/contact_rules_repository.dart';
import '../domain/models/contact_rule.dart';

/// Redesigned Contact Rules section inside Routines tab.
/// Uses ContactRulesRepository (strictly separate from VIP Contacts database).
class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final ContactRulesRepository _repository = ContactRulesRepository();
  String _searchQuery = '';
  List<ContactRule> _filteredRules = const [];

  @override
  void initState() {
    super.initState();
    _repository.addListener(_recomputeFiltered);
    _recomputeFiltered();
    _repository.initialize();
  }

  @override
  void dispose() {
    _repository.removeListener(_recomputeFiltered);
    super.dispose();
  }

  void _recomputeFiltered() {
    final query = _searchQuery.toLowerCase();
    _filteredRules = _repository.rules.where((r) {
      if (query.isEmpty) return true;
      return r.contactName.toLowerCase().contains(query) ||
          r.phoneNumber.contains(query);
    }).toList(growable: false);
  }

  Future<void> _importFromDeviceContacts() async {
    final hasPerm = await _repository.isContactsPermissionGranted();
    if (!hasPerm) {
      final granted = await _repository.requestContactsPermission();
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contacts permission is needed to import saved numbers.'),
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

  Future<void> _showAddEditSheet({
    ContactRule? existing,
    String? importedName,
    String? importedPhone,
  }) async {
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
    final selectedDays = existing != null
        ? List<int>.from(existing.activeDays)
        : <int>[1, 2, 3, 4, 5];

    await CommonBottomSheet.show<void>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return CommonBottomSheet(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'Add Contact Rule' : 'Edit Contact Rule',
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
                      Navigator.pop(ctx);
                      await _importFromDeviceContacts();
                    },
                    icon: const Icon(Icons.contacts_outlined, size: 17),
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
                    'Sound mode',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary(ctx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<SilenceMode>(
                      segments: const [
                        ButtonSegment(value: SilenceMode.normal, label: Text('Normal')),
                        ButtonSegment(value: SilenceMode.vibrate, label: Text('Vibrate')),
                        ButtonSegment(value: SilenceMode.silent, label: Text('Silent')),
                      ],
                      selected: {selectedMode == SilenceMode.dnd ? SilenceMode.silent : selectedMode},
                      onSelectionChanged: (set) => setSheetState(() => selectedMode = set.first),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('All day'),
                    subtitle: const Text('Apply whenever this contact calls'),
                    value: isAllDay,
                    onChanged: (val) => setSheetState(() => isAllDay = val),
                  ),
                  if (!isAllDay) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(context: ctx, initialTime: startTime);
                              if (picked != null) setSheetState(() => startTime = picked);
                            },
                            icon: const Icon(Icons.access_time_rounded, size: 16),
                            label: Text('From ${CustomConfig.formatTimeOfDay(startTime)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(context: ctx, initialTime: endTime);
                              if (picked != null) setSheetState(() => endTime = picked);
                            },
                            icon: const Icon(Icons.update_rounded, size: 16),
                            label: Text('To ${CustomConfig.formatTimeOfDay(endTime)}'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (int d = 1; d <= 7; d++)
                          ChoiceChip(
                            label: Text(['M', 'T', 'W', 'T', 'F', 'S', 'S'][d - 1]),
                            selected: selectedDays.contains(d),
                            onSelected: (sel) {
                              setSheetState(() {
                                if (sel) {
                                  if (!selectedDays.contains(d)) selectedDays.add(d);
                                } else {
                                  selectedDays.remove(d);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  CommonTextField(
                    controller: noteCtrl,
                    label: 'Note (optional)',
                    hintText: 'e.g. Work hours only',
                    prefixIcon: const Icon(Icons.notes_rounded),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final rule = ContactRule(
                        id: existing?.id ?? 'contact_rule_${DateTime.now().millisecondsSinceEpoch}',
                        contactName: name,
                        phoneNumber: phoneCtrl.text.trim(),
                        soundMode: selectedMode,
                        isAllDay: isAllDay,
                        startHour: startTime.hour,
                        startMinute: startTime.minute,
                        endHour: endTime.hour,
                        endMinute: endTime.minute,
                        activeDays: selectedDays,
                        isEnabled: existing?.isEnabled ?? true,
                        note: noteCtrl.text.trim(),
                      );
                      if (existing == null) {
                        _repository.addRule(rule);
                      } else {
                        _repository.updateRule(rule);
                      }
                      Navigator.pop(ctx);
                    },
                    child: Text(existing == null ? 'Save Rule' : 'Update Rule'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _confirmDelete(ContactRule rule) async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Delete Contact Rule?',
      message: 'Remove the rule for "${rule.contactName}"?',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      await _repository.deleteRule(rule.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repository,
      builder: (context, _) {
        final rules = _filteredRules;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Contact Rules (${rules.length})',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              'Custom sound rules per caller',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 12,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _importFromDeviceContacts,
                        icon: const Icon(Icons.contacts_outlined, size: 16),
                        label: const Text('Import'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => _showAddEditSheet(),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Add Rule'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (val) => setState(() {
                      _searchQuery = val.trim();
                      _recomputeFiltered();
                    }),
                    decoration: InputDecoration(
                      hintText: 'Search name or phone number...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Spacing.radiusInput),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (rules.isEmpty)
                    EmptyState(
                      icon: Icons.person_search_outlined,
                      title: 'No contact rules yet',
                      message: 'Assign Normal, Vibrate, or Silent rules to specific contacts.',
                      actionLabel: 'Add Rule',
                      onAction: () => _showAddEditSheet(),
                    ),
                ],
              ),
            ),
            if (rules.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
                sliver: SliverList.builder(
                  itemCount: rules.length,
                  itemBuilder: (context, index) {
                    final rule = rules[index];
                    final color = AppColors.forSoundModeCode(rule.soundMode.code);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ContactCard(
                        initials: rule.initials,
                        name: rule.contactName,
                        phoneNumber: rule.phoneNumber,
                        subtitleExtra: '${rule.formattedTimeRange} · ${rule.formattedDays}',
                        badgeLabel: rule.note.isNotEmpty
                            ? '${rule.soundMode.label} · ${rule.note}'
                            : rule.soundMode.label,
                        badgeColor: color,
                        avatarColor: color,
                        isEnabled: rule.isEnabled,
                        onToggle: (val) => _repository.toggleRule(rule.id, val),
                        onEdit: () => _showAddEditSheet(existing: rule),
                        onDelete: () => _confirmDelete(rule),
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
