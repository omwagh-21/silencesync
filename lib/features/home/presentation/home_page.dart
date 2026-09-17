import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../app/router/route_names.dart';

import '../../../core/theme/app_theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Timer? _authCheckTimer;
  bool _checkingAccount = false;

  int _selectedMode = 0;
  bool _automationEnabled = true;

  @override
  void initState() {
    super.initState();
    // An account deleted from the Firebase Console may not immediately
    // update FirebaseAuth.currentUser on the device. Check periodically.
    _authCheckTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _checkAccountStillExists(),
    );
    _checkAccountStillExists();
  }

  @override
  void dispose() {
    _authCheckTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkAccountStillExists() async {
    if (!mounted || _checkingAccount) return;
    _checkingAccount = true;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        await _forceLogout();
        return;
      }

      await user.reload();
      if (FirebaseAuth.instance.currentUser == null) {
        await _forceLogout();
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'user-disabled') {
        await _forceLogout();
      }
    } finally {
      _checkingAccount = false;
    }
  }

  Future<void> _forceLogout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      RouteNames.login,
      (route) => false,
    );
  }

  static const modes = [
    (label: 'Normal', icon: Icons.volume_up_rounded),
    (label: 'Vibrate', icon: Icons.vibration_rounded),
    (label: 'Silent', icon: Icons.volume_off_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildWelcome(),
                      const SizedBox(height: 20),
                      _StatusCard(
                        mode: modes[_selectedMode].label,
                        automationEnabled: _automationEnabled,
                        onToggle: (value) => setState(() => _automationEnabled = value),
                      ),
                      const SizedBox(height: 28),
                      _SectionTitle(title: 'Sound profile', action: 'Customize'),
                      const SizedBox(height: 12),
                      _buildModeSelector(),
                      const SizedBox(height: 28),
                      const _SectionTitle(title: 'Quick access'),
                      const SizedBox(height: 12),
                      _buildQuickActions(),
                      const SizedBox(height: 28),
                      const _SectionTitle(title: 'Today at a glance'),
                      const SizedBox(height: 12),
                      const _TodayCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      decoration: const BoxDecoration(
        color: AppTheme.navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 25),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SilenceSync', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text('Your calm, automated day', style: TextStyle(color: Colors.white60, fontSize: 12)),
              ],
            ),
          ),
          _HeaderButton(icon: Icons.notifications_none_rounded, onTap: () {}),
          const SizedBox(width: 8),
          _HeaderButton(icon: Icons.person_outline_rounded, onTap: () {}),
        ],
      ),
    );
  }

  Widget _buildWelcome() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Good morning, Om', style: TextStyle(color: AppTheme.navy, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
        SizedBox(height: 6),
        Text('Everything is quiet and under control.', style: TextStyle(color: Color(0xFF718096), fontSize: 14)),
      ],
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7ECF4))),
      child: Row(
        children: [
          for (var index = 0; index < modes.length; index++)
            Expanded(
              child: _ModeButton(
                mode: modes[index],
                selected: _selectedMode == index,
                onTap: () => setState(() => _selectedMode = index),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    const actions = [
      (icon: Icons.schedule_rounded, label: 'Schedules', color: Color(0xFF4C7DFF)),
      (icon: Icons.location_on_outlined, label: 'Locations', color: Color(0xFF10A67A)),
      (icon: Icons.event_outlined, label: 'Meetings', color: Color(0xFFFF8A4C)),
      (icon: Icons.contacts_outlined, label: 'Contacts', color: Color(0xFF8A63D2)),
    ];

    return GridView.builder(
      itemCount: actions.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.55,
      ),
      itemBuilder: (context, index) => _QuickAction(action: actions[index]),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: Colors.white, size: 21),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action});
  final String title;
  final String? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: const TextStyle(color: AppTheme.navy, fontSize: 17, fontWeight: FontWeight.w800)),
        const Spacer(),
        if (action != null) Text(action!, style: const TextStyle(color: AppTheme.blue, fontSize: 12, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.mode, required this.automationEnabled, required this.onToggle});
  final String mode;
  final bool automationEnabled;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF4C7DFF), Color(0xFF6252D9)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [BoxShadow(color: Color(0x224C7DFF), blurRadius: 20, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle),
                child: const Icon(Icons.shield_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              const Expanded(child: Text('Your phone is protected', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
              Switch.adaptive(value: automationEnabled, onChanged: onToggle, activeThumbColor: Colors.white, activeTrackColor: Colors.white38),
            ],
          ),
          const SizedBox(height: 22),
          Text(mode, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          const SizedBox(height: 4),
          Text(automationEnabled ? 'Automatic rules are active' : 'Automatic rules are paused', style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded, color: Colors.white70, size: 16),
              const SizedBox(width: 7),
              Text(automationEnabled ? 'Ready for your next context' : 'Turn automation on to stay in sync', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.mode, required this.selected, required this.onTap});
  final ({String label, IconData icon}) mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(color: selected ? AppTheme.navy : Colors.transparent, borderRadius: BorderRadius.circular(14)),
        child: Column(
          children: [
            Icon(mode.icon, color: selected ? Colors.white : const Color(0xFF8491A7), size: 21),
            const SizedBox(height: 6),
            Text(mode.label, style: TextStyle(color: selected ? Colors.white : const Color(0xFF6D788B), fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.action});
  final ({IconData icon, String label, Color color}) action;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: action.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(action.icon, color: action.color, size: 21),
              ),
              const SizedBox(height: 10),
              Text(action.label, style: const TextStyle(color: AppTheme.navy, fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: const Color(0xFFFFF1E9), borderRadius: BorderRadius.circular(13)),
              child: const Icon(Icons.wb_sunny_outlined, color: Color(0xFFFF8A4C)),
            ),
            const SizedBox(width: 13),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No events scheduled', style: TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w700)),
                  SizedBox(height: 4),
                  Text('Your day is clear for now', style: TextStyle(color: Color(0xFF8290A3), fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFAFB8C6)),
          ],
        ),
      ),
    );
  }
}
