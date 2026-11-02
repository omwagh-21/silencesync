import 'package:flutter/material.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../rules/domain/models/active_rule.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../data/emergency_calls_repository.dart';

class EmergencyCallsPage extends StatefulWidget {
  final bool showAppBar;
  const EmergencyCallsPage({super.key, this.showAppBar = false});

  @override
  State<EmergencyCallsPage> createState() => _EmergencyCallsPageState();
}

class _EmergencyCallsPageState extends State<EmergencyCallsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final EmergencyCallsRepository _repository = EmergencyCallsRepository();
  final RuleEngineService _ruleEngine = RuleEngineService();
  final SoundSchedulerService _soundService = SoundSchedulerService();
  final TextEditingController _simulatorPhoneController = TextEditingController(text: '+1 (555) 234-5678');

  String _searchQuery = '';
  String _selectedTagFilter = 'All';
  CallType? _selectedHistoryFilter;
  bool _filterImportantOnly = false;

  bool _hasDndAccess = true;
  bool _hasPhonePermission = true;
  bool _hasContactsPermission = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _repository.initialize();
    _ruleEngine.initialize();
    _refreshPermissions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _simulatorPhoneController.dispose();
    super.dispose();
  }

  Future<void> _refreshPermissions() async {
    final dnd = await _soundService.isDndAccessGranted();
    final phone = await _soundService.isPhoneStatePermissionGranted();
    final contacts = await _repository.isContactsPermissionGranted();
    if (mounted) {
      setState(() {
        _hasDndAccess = dnd;
        _hasPhonePermission = phone;
        _hasContactsPermission = contacts;
      });
    }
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
            action: SnackBarAction(
              label: 'Settings',
              onPressed: () => _soundService.openAppDetailsSettings(),
            ),
          ),
        );
        return;
      }
    }

    final picked = await _repository.pickContactFromDevice();
    if (picked != null && picked['name'] != null && mounted) {
      _showAddVipSheet(
        importedName: picked['name'],
        importedPhone: picked['phoneNumber'],
      );
    }
  }

  void _showAddVipSheet({VipContact? existing, String? importedName, String? importedPhone}) {
    final nameController = TextEditingController(text: importedName ?? existing?.name ?? '');
    final phoneController = TextEditingController(text: importedPhone ?? existing?.phoneNumber ?? '');
    String selectedTag = existing?.relationshipTag ?? 'Family';
    EmergencySoundBehavior selectedBehavior = existing?.behavior ?? EmergencySoundBehavior.normalMaxVolume;
    bool isFavorite = existing?.isFavorite ?? false;

    final tags = ['Family', 'Spouse', 'Doctor', 'Favorite', 'Work Emergency', 'School / Kids'];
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
                              existing == null ? 'Add Emergency Contact' : 'Edit Contact',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Whitelisted contacts can bypass scheduled quiet routines',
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
                  const SizedBox(height: 16),

                  // Button to pick directly from phone contacts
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

                  // Favorite toggle
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Priority Starred Contact', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: const Text('Allow calls even when strict quiet routine is active', style: TextStyle(fontSize: 11.5)),
                    value: isFavorite,
                    activeTrackColor: const Color(0xFFE11D48),
                    onChanged: (val) => setSheetState(() => isFavorite = val),
                  ),
                  const SizedBox(height: 12),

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
                          isFavorite: isFavorite,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const red = Color(0xFFE11D48);

    return ListenableBuilder(
      listenable: Listenable.merge([_repository, _ruleEngine]),
      builder: (context, _) {
        return Scaffold(
          backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
          appBar: widget.showAppBar
              ? AppBar(
                  title: const Text('Calls & Emergencies', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
                  backgroundColor: isDark ? AppColors.darkCard : Colors.white,
                  elevation: 0,
                  actions: [
                    IconButton(
                      tooltip: 'Simulate Call',
                      icon: const Icon(Icons.phone_in_talk_rounded, color: red),
                      onPressed: () => _tabController.animateTo(3),
                    ),
                    IconButton(
                      tooltip: 'Add VIP',
                      icon: const Icon(Icons.person_add_rounded, color: red),
                      onPressed: () => _showAddVipSheet(),
                    ),
                  ],
                  bottom: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    labelColor: red,
                    unselectedLabelColor: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    indicatorColor: red,
                    indicatorWeight: 3,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      const Tab(icon: Icon(Icons.people_alt_rounded, size: 20), text: 'Contacts'),
                      const Tab(icon: Icon(Icons.security_rounded, size: 20), text: 'Safeguards'),
                      Tab(
                        icon: Badge(
                          isLabelVisible: _repository.unreadMissedAlertsCount > 0,
                          label: Text('${_repository.unreadMissedAlertsCount}'),
                          child: const Icon(Icons.history_rounded, size: 20),
                        ),
                        text: 'Call History',
                      ),
                      const Tab(icon: Icon(Icons.play_circle_outline_rounded, size: 20), text: 'Test Lab'),
                    ],
                  ),
                )
              : null,
          body: SafeArea(
            child: Column(
              children: [
                if (!widget.showAppBar) ...[
                  Container(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    child: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      labelColor: red,
                      unselectedLabelColor: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      indicatorColor: red,
                      indicatorWeight: 3,
                      tabAlignment: TabAlignment.start,
                      tabs: [
                        const Tab(icon: Icon(Icons.people_alt_rounded, size: 20), text: 'Contacts'),
                        const Tab(icon: Icon(Icons.security_rounded, size: 20), text: 'Safeguards'),
                        Tab(
                          icon: Badge(
                            isLabelVisible: _repository.unreadMissedAlertsCount > 0,
                            label: Text('${_repository.unreadMissedAlertsCount}'),
                            child: const Icon(Icons.history_rounded, size: 20),
                          ),
                          text: 'Call History',
                        ),
                        const Tab(icon: Icon(Icons.play_circle_outline_rounded, size: 20), text: 'Test Lab'),
                      ],
                    ),
                  ),
                ],
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildContactsTab(isDark, red),
                      _buildSafeguardsTab(isDark, red),
                      _buildCallHistoryTab(isDark, red),
                      _buildSimulatorTab(isDark, red),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // TAB 1: VIP & PRIORITY CONTACTS
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildContactsTab(bool isDark, Color red) {
    final contacts = _repository.vipContacts.where((c) {
      final matchesSearch = _searchQuery.isEmpty ||
          c.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          c.phoneNumber.contains(_searchQuery) ||
          c.relationshipTag.toLowerCase().contains(_searchQuery.toLowerCase());

      if (!matchesSearch) return false;

      if (_selectedTagFilter == 'All') return true;
      if (_selectedTagFilter == 'Favorites') return c.isFavorite;
      return c.relationshipTag.toLowerCase() == _selectedTagFilter.toLowerCase();
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 90),
      children: [
        // Priority Level 1 Banner
        _buildPriorityLevelBanner(isDark, red),
        const SizedBox(height: 14),

        // Search Bar
        TextField(
          onChanged: (val) => setState(() => _searchQuery = val.trim()),
          decoration: InputDecoration(
            hintText: 'Search emergency contacts...',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: isDark ? AppColors.darkCard : Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'Favorites', 'Family', 'Spouse', 'Doctor', 'Work'].map((tag) {
              final isSel = _selectedTagFilter == tag;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(tag),
                  selected: isSel,
                  selectedColor: red.withValues(alpha: 0.15),
                  checkmarkColor: red,
                  labelStyle: TextStyle(
                    color: isSel ? red : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12,
                  ),
                  onSelected: (val) {
                    if (val) setState(() => _selectedTagFilter = tag);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),

        // Whitelist Header & Add buttons
        LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 440;
            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Whitelisted Contacts (${contacts.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: red.withValues(alpha: 0.12),
                            foregroundColor: red,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => _importFromDeviceContacts(),
                          icon: const Icon(Icons.perm_contact_calendar_rounded, size: 15),
                          label: const Text('Phone Contacts', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: red.withValues(alpha: 0.12),
                            foregroundColor: red,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => _showAddVipSheet(),
                          icon: const Icon(Icons.add_rounded, size: 15),
                          label: const Text('Manual', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: Text(
                    'Whitelisted Contacts (${contacts.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: red.withValues(alpha: 0.12),
                    foregroundColor: red,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _importFromDeviceContacts(),
                  icon: const Icon(Icons.perm_contact_calendar_rounded, size: 15),
                  label: const Text('Phone Contacts', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                ),
                const SizedBox(width: 6),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: red.withValues(alpha: 0.12),
                    foregroundColor: red,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _showAddVipSheet(),
                  icon: const Icon(Icons.add_rounded, size: 15),
                  label: const Text('Manual', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),

        if (contacts.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
            child: Column(
              children: [
                Icon(Icons.contacts_rounded, size: 48, color: isDark ? Colors.white24 : Colors.black26),
                const SizedBox(height: 12),
                Text(
                  'No Emergency Contacts Yet',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'Add trusted contacts (Family, Doctor, Spouse) who can bypass scheduled quiet mode and ring your phone.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: red,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _importFromDeviceContacts(),
                    icon: const Icon(Icons.perm_contact_calendar_rounded, size: 18),
                    label: const Text('Add From Saved Phone Contacts', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _showAddVipSheet(),
                    icon: const Icon(Icons.person_add_rounded, size: 18),
                    label: const Text('Add Number Manually', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
              ],
            ),
          )
        else
          ...contacts.map((contact) => _buildContactCard(contact, isDark, red)),
      ],
    );
  }

  Widget _buildContactCard(VipContact contact, bool isDark, Color red) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : const Color(0x080F172A),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: contact.avatarColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Text(
              contact.initials,
              style: TextStyle(color: contact.avatarColor, fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          const SizedBox(width: 14),

          // Details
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
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (contact.isFavorite) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 16),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  contact.phoneNumber,
                  style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        contact.relationshipTag,
                        style: TextStyle(color: red, fontWeight: FontWeight.w700, fontSize: 10.5),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        contact.behavior.label,
                        style: TextStyle(fontSize: 10.5, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Toggle & Menu
          Switch.adaptive(
            value: contact.isEnabled,
            activeTrackColor: red,
            onChanged: (val) => _repository.toggleVipContact(contact.id, val),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
            onSelected: (action) {
              if (action == 'edit') {
                _showAddVipSheet(existing: contact);
              } else if (action == 'test') {
                _repository.processIncomingCall(contact.phoneNumber);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Simulated call from ${contact.name}! Emergency override sounded.'),
                    backgroundColor: red,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } else if (action == 'delete') {
                _repository.deleteVipContact(contact.id);
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_rounded, size: 18), SizedBox(width: 10), Text('Edit')])),
              const PopupMenuItem(value: 'test', child: Row(children: [Icon(Icons.phone_in_talk_rounded, size: 18), SizedBox(width: 10), Text('Simulate Call')])),
              const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red), SizedBox(width: 10), Text('Delete', style: TextStyle(color: Colors.red))])),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // TAB 2: SAFEGUARDS & RULES
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildSafeguardsTab(bool isDark, Color red) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 90),
      children: [
        // 1. Emergency Repeated Calls Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.repeat_on_rounded, color: red, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Emergency Repeated Calls',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                        ),
                        Text(
                          'Temporarily overrides silent mode if called repeatedly',
                          style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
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
                'If the same person calls repeatedly within a short interval, SilenceSync automatically recognizes a potential emergency and temporarily allows the phone to ring even during scheduled silence.',
                style: TextStyle(fontSize: 12.5, height: 1.4, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 14),

              // Required Calls Selector
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Repeated Calls Trigger', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)),
                      Text('${_repository.requiredCallCount} calls', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: red)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('Triggers emergency override when caller rings this many times', style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [2, 3, 4].map((count) {
                      final isSel = _repository.requiredCallCount == count;
                      return ChoiceChip(
                        label: Text('$count calls'),
                        selected: isSel,
                        selectedColor: red,
                        labelStyle: TextStyle(
                          color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (val) {
                          if (val) _repository.updateSettings(requiredCallCount: count);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Time Window Slider
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Time Interval Window', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)),
                      Text('${_repository.repeatWindowMinutes} minutes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: red)),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(activeTrackColor: red, thumbColor: red),
                    child: Slider(
                      value: _repository.repeatWindowMinutes.toDouble(),
                      min: 1,
                      max: 15,
                      divisions: 14,
                      onChanged: (val) => _repository.updateSettings(repeatWindowMinutes: val.toInt()),
                    ),
                  ),
                ],
              ),

              // Temporary Override Duration Slider
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Emergency Override Duration', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)),
                      Text('${_repository.temporaryOverrideMinutes} minutes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: red)),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(activeTrackColor: red, thumbColor: red),
                    child: Slider(
                      value: _repository.temporaryOverrideMinutes.toDouble(),
                      min: 1,
                      max: 10,
                      divisions: 9,
                      onChanged: (val) => _repository.updateSettings(temporaryOverrideMinutes: val.toInt()),
                    ),
                  ),
                ],
              ),

              // Max volume toggle
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Max Volume On Emergency Override', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                subtitle: const Text('Forces ringer stream to 100% volume when emergency qualifies', style: TextStyle(fontSize: 11.5)),
                value: _repository.maxVolumeOnEmergency,
                activeTrackColor: red,
                onChanged: (val) => _repository.updateSettings(maxVolumeOnEmergency: val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 1b. FLIP TO SILENCE (FACE DOWN ON TABLE) CARD
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.screen_rotation_rounded, color: Color(0xFF0284C7), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Flip to Silence (Face Down)',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                        ),
                        Text(
                          'Place phone on a table to automatically mute',
                          style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _repository.flipToSilenceEnabled,
                    activeTrackColor: const Color(0xFF0284C7),
                    onChanged: (val) => _repository.setFlipToSilenceEnabled(val),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'When you place your smartphone face-down on a flat surface like a desk or table, SilenceSync automatically switches your phone to silent mode. Picking up your phone restores your normal profile.',
                style: TextStyle(fontSize: 12.5, height: 1.4, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),

              // Target Silence Mode
              Text('Silence Mode on Flip:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [SilenceMode.silent, SilenceMode.vibrate].map((m) {
                  final isSel = _repository.flipSilenceMode == m;
                  return ChoiceChip(
                    avatar: Icon(m == SilenceMode.silent ? Icons.volume_off_rounded : Icons.vibration_rounded, size: 16, color: isSel ? Colors.white : const Color(0xFF0284C7)),
                    label: Text(m.label),
                    selected: isSel,
                    selectedColor: const Color(0xFF0284C7),
                    labelStyle: TextStyle(
                      color: isSel ? Colors.white : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: (val) {
                      if (val) _repository.setFlipSilenceMode(m);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Haptic feedback toggle
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Vibrate on Flip', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                subtitle: const Text('Brief haptic vibration confirms silent mode was activated on the table', style: TextStyle(fontSize: 11.5)),
                value: _repository.flipVibrateFeedback,
                activeTrackColor: const Color(0xFF0284C7),
                onChanged: (val) => _repository.setFlipVibrateFeedback(val),
              ),

              const SizedBox(height: 8),
              // Live Sensor Status Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _repository.isCurrentlyFlipped
                      ? const Color(0xFF10B981).withValues(alpha: 0.12)
                      : (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _repository.isCurrentlyFlipped
                        ? const Color(0xFF10B981).withValues(alpha: 0.3)
                        : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _repository.isCurrentlyFlipped ? Icons.check_circle_rounded : Icons.sensors_rounded,
                      color: _repository.isCurrentlyFlipped ? const Color(0xFF10B981) : Colors.blueGrey,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _repository.isCurrentlyFlipped ? 'FACE-DOWN ON TABLE · SILENT ACTIVE' : 'Device in Hand or Face-Up',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _repository.isCurrentlyFlipped ? const Color(0xFF10B981) : (isDark ? AppColors.darkTextPrimary : const Color(0xFF334155)),
                            ),
                          ),
                          Text(
                            _repository.isCurrentlyFlipped
                                ? 'Hardware accelerometer and proximity sensors active'
                                : 'Keep phone face-down on table to test',
                            style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Priority Calling Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Priority Calling',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                        ),
                        Text(
                          'Allow calls from Favorites & Family members',
                          style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _repository.priorityCallingEnabled,
                    activeTrackColor: const Color(0xFFF59E0B),
                    onChanged: (val) => _repository.updateSettings(priorityCallingEnabled: val),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'When enabled, calls from starred contacts or family members are recognized as priority calls and can ring through even during scheduled silent periods.',
                style: TextStyle(fontSize: 12, height: 1.35, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Missed Call Alerts Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.notifications_active_rounded, color: Color(0xFF6366F1), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Missed Call Alerts After Silence',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                        ),
                        Text(
                          'Notifies you when quiet mode routine finishes',
                          style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _repository.missedCallAlertsEnabled,
                    activeTrackColor: const Color(0xFF6366F1),
                    onChanged: (val) => _repository.updateSettings(missedCallAlertsEnabled: val),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'SilenceSync automatically buffers missed calls while quiet mode is active. When the schedule ends and normal sound is restored, a summary alert notifies you of any calls you missed.',
                style: TextStyle(fontSize: 12, height: 1.35, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Permissions & Privacy Notice
        _buildPermissionsAndPrivacyCard(isDark, red),
      ],
    );
  }

  Widget _buildPermissionsAndPrivacyCard(bool isDark, Color red) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.privacy_tip_rounded, color: Color(0xFF0284C7), size: 20),
              const SizedBox(width: 8),
              Text(
                'Android Permissions & Privacy Protection',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'SilenceSync respects user privacy and handles call management safely on-device:\n'
            '• Never blocks or rejects calls automatically.\n'
            '• Call logs and numbers are processed strictly on device and never uploaded.\n'
            '• Requires Do Not Disturb (DND) access to temporarily override quiet mode.',
            style: TextStyle(fontSize: 12, height: 1.45, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _hasDndAccess ? const Color(0xFF10B981) : red,
                  side: BorderSide(color: _hasDndAccess ? const Color(0xFF10B981) : red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  await _soundService.requestDndAccess();
                  _refreshPermissions();
                },
                icon: Icon(_hasDndAccess ? Icons.check_circle_rounded : Icons.warning_rounded, size: 16),
                label: Text(_hasDndAccess ? 'DND Granted' : 'Grant DND', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _hasPhonePermission ? const Color(0xFF10B981) : red,
                  side: BorderSide(color: _hasPhonePermission ? const Color(0xFF10B981) : red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  await _soundService.requestPhoneStatePermission();
                  _refreshPermissions();
                },
                icon: Icon(_hasPhonePermission ? Icons.check_circle_rounded : Icons.warning_rounded, size: 16),
                label: Text(_hasPhonePermission ? 'Phone Perm OK' : 'Grant Phone', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _hasContactsPermission ? const Color(0xFF10B981) : red,
                  side: BorderSide(color: _hasContactsPermission ? const Color(0xFF10B981) : red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  await _repository.requestContactsPermission();
                  _refreshPermissions();
                },
                icon: Icon(_hasContactsPermission ? Icons.check_circle_rounded : Icons.warning_rounded, size: 16),
                label: Text(_hasContactsPermission ? 'Contacts Perm OK' : 'Grant Contacts', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // TAB 3: CALL HISTORY & INSIGHTS
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildCallHistoryTab(bool isDark, Color red) {
    final history = _repository.callHistory.where((c) {
      if (_filterImportantOnly && !c.isImportant) return false;
      if (_selectedHistoryFilter == null) return true;
      return c.type == _selectedHistoryFilter;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 90),
      children: [
        // Missed Call Alerts Banner (if any occurred during quiet mode)
        if (_repository.missedSilentAlerts.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.call_missed_rounded, color: Color(0xFFEF4444), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_repository.missedSilentAlerts.length} Missed Call${_repository.missedSilentAlerts.length > 1 ? "s" : ""} During Quiet Mode',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFFEF4444)),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                      onPressed: () => _repository.clearMissedSilentAlerts(),
                      child: const Text('Dismiss', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'These calls arrived while your scheduled silence routine was active. Emergency override was not triggered.',
                  style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Filter chips & Clear History
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('All Calls'),
                      selected: _selectedHistoryFilter == null && !_filterImportantOnly,
                      onSelected: (val) {
                        setState(() {
                          _selectedHistoryFilter = null;
                          _filterImportantOnly = false;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Overrides ⚡'),
                      selected: _selectedHistoryFilter == CallType.emergencyOverride,
                      selectedColor: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                      onSelected: (val) {
                        setState(() {
                          _selectedHistoryFilter = val ? CallType.emergencyOverride : null;
                          _filterImportantOnly = false;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Missed'),
                      selected: _selectedHistoryFilter == CallType.missed,
                      selectedColor: const Color(0xFFEF4444).withValues(alpha: 0.2),
                      onSelected: (val) {
                        setState(() {
                          _selectedHistoryFilter = val ? CallType.missed : null;
                          _filterImportantOnly = false;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Important ⭐'),
                      selected: _filterImportantOnly,
                      selectedColor: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                      onSelected: (val) {
                        setState(() {
                          _filterImportantOnly = val;
                          _selectedHistoryFilter = null;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Clear Call History',
              icon: const Icon(Icons.delete_sweep_rounded, size: 20),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Clear Call History?'),
                    content: const Text('Are you sure you want to clear your local call history log?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _repository.clearCallHistory();
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (history.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
            child: Column(
              children: [
                Icon(Icons.history_toggle_off_rounded, size: 48, color: isDark ? Colors.white24 : Colors.black26),
                const SizedBox(height: 12),
                Text(
                  'No matching call history',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Incoming calls and emergency overrides will be logged here automatically.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                ),
              ],
            ),
          )
        else
          ...history.map((entry) => _buildCallHistoryCard(entry, isDark, red)),
      ],
    );
  }

  Widget _buildCallHistoryCard(CallHistoryEntry entry, bool isDark, Color red) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: entry.bypassedSilentMode
              ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Call Type Icon
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: entry.type.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(entry.type.icon, color: entry.type.color, size: 22),
          ),
          const SizedBox(width: 14),

          // Caller info & tags
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.callerName,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (entry.isImportant) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 12),
                            SizedBox(width: 2),
                            Text('Important', style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 10)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.phoneNumber} · ${entry.relativeDate} at ${entry.formattedTime}',
                  style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                ),

                if (entry.bypassedSilentMode && entry.overrideReason != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '⚡ ${entry.overrideReason}',
                      style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w600, fontSize: 11),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Repeat count badge or add VIP shortcut
          if (entry.repeatCountInWindow > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${entry.repeatCountInWindow} calls',
                style: TextStyle(color: red, fontWeight: FontWeight.w800, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // TAB 4: SIMULATOR & TEST LAB
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildSimulatorTab(bool isDark, Color red) {
    final activeOverride = _ruleEngine.emergencyOverride;
    final winningRule = _ruleEngine.winningRule;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 90),
      children: [
        // Live Hardware State Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: activeOverride != null
                          ? red.withValues(alpha: 0.15)
                          : const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      activeOverride != null ? Icons.warning_amber_rounded : Icons.sensors_rounded,
                      color: activeOverride != null ? red : const Color(0xFF10B981),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeOverride != null ? 'EMERGENCY OVERRIDE ACTIVE' : 'Normal Schedule Guard Active',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: activeOverride != null ? red : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                          ),
                        ),
                        Text(
                          activeOverride != null
                              ? 'Ringer sounding for urgent call: ${activeOverride.title}'
                              : 'Current profile: ${_ruleEngine.currentEffectiveMode.label}',
                          style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (activeOverride != null)
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(backgroundColor: red.withValues(alpha: 0.15), foregroundColor: red),
                      onPressed: () => _ruleEngine.clearEmergencyOverride(),
                      child: const Text('End Override'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Text(
                'Winning Rule: ${winningRule != null ? "${winningRule.title} (${winningRule.source.displayName})" : "None (Normal Profile)"}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF475569)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Interactive Call Simulator
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Test Emergency Calling',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Test how VIP whitelist, repeat calls, and priority contacts behave when quiet mode is active.',
                style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _simulatorPhoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Incoming Phone Number',
                  prefixIcon: Icon(Icons.phone_rounded),
                ),
              ),
              const SizedBox(height: 12),

              // Quick Presets
              Text('Quick Presets:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: isDark ? AppColors.darkTextSecondary : const Color(0xFF64748B))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.favorite_rounded, color: Colors.pink, size: 16),
                    label: const Text('Mom (+1 555-234-5678)'),
                    onPressed: () => setState(() => _simulatorPhoneController.text = '+1 (555) 234-5678'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.person_outline_rounded, size: 16),
                    label: const Text('Unknown (+1 555-999-0000)'),
                    onPressed: () => setState(() => _simulatorPhoneController.text = '+1 (555) 999-0000'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.medical_services_rounded, color: Colors.blue, size: 16),
                    label: const Text('Doctor (+1 555-412-8900)'),
                    onPressed: () => setState(() => _simulatorPhoneController.text = '+1 (555) 412-8900'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Simulation Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        final num = _simulatorPhoneController.text.trim();
                        final res = await _repository.processIncomingCall(num);
                        _showSimulationResultSnackbar(res, num);
                      },
                      icon: const Icon(Icons.phone_callback_rounded, size: 18),
                      label: const Text(
                        'Single Call (1x)',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: red,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        final num = _simulatorPhoneController.text.trim();
                        // Call 1
                        await _repository.processIncomingCall(num);
                        // Call 2 in window -> triggers emergency override!
                        final res = await _repository.processIncomingCall(num);
                        _showSimulationResultSnackbar(res, num);
                      },
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text(
                        'Rapid Repeat (2x)',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showSimulationResultSnackbar(String result, String number) {
    String msg;
    Color color;

    if (result == 'VIP_BYPASS') {
      msg = '⚡ VIP Caller Recognized! Quiet mode bypassed and emergency ringer activated.';
      color = const Color(0xFFE11D48);
    } else if (result == 'REPEAT_CALLER_OVERRIDE') {
      msg = '⚡ Repeat Caller Threshold Reached! Emergency override activated ($number).';
      color = const Color(0xFFF59E0B);
    } else {
      msg = 'Call recorded. Did not meet VIP or repeat threshold yet. Phone remained silent.';
      color = Colors.blueGrey;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildPriorityLevelBanner(bool isDark, Color red) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF351C27) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF633144) : const Color(0xFFFFE4E6),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: red,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.priority_high_rounded, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Priority Level 1: Emergency & Priority Bypass',
                  style: TextStyle(
                    color: isDark ? const Color(0xFFFFC5D4) : const Color(0xFF9F1239),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Highest priority in SilenceSync. Qualified emergency calls temporarily sound the ringer without altering your schedule.',
                  style: TextStyle(
                    color: isDark ? const Color(0xFFFF9DB5) : const Color(0xFFBE123C),
                    fontSize: 11.5,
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
