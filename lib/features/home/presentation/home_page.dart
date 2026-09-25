import 'package:flutter/material.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF17213A);
    const muted = Color(0xFF75809A);
    const accent = Color(0xFF4765E8);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.graphic_eq_rounded, color: accent),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SilentSync', style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('Your sound, your rules', style: TextStyle(color: muted, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () {},
                  icon: const Icon(Icons.tune_rounded, color: ink),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const Text('Good afternoon', style: TextStyle(color: muted, fontSize: 14)),
            const SizedBox(height: 6),
            const Text(
              'Stay in control of your sound',
              style: TextStyle(color: ink, fontSize: 27, height: 1.2, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF506FEF), Color(0xFF354FC4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x294765E8), blurRadius: 22, offset: Offset(0, 10))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Sound profile', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                        child: const Text('ACTIVE', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 23),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Quiet mode', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w700)),
                      Spacer(),
                      Icon(Icons.nightlight_round, color: Colors.white, size: 28),
                    ],
                  ),
                  const SizedBox(height: 7),
                  const Text('Notifications are kept calm while you focus.', style: TextStyle(color: Color(0xFFE0E6FF), fontSize: 13)),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: accent),
                      onPressed: () {},
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Manage profile'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                const Expanded(child: Text('Your routines', style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w700))),
                TextButton(onPressed: () {}, child: const Text('See all')),
              ],
            ),
            const SizedBox(height: 8),
            _RoutineTile(
              icon: Icons.work_outline_rounded,
              iconColor: const Color(0xFF4765E8),
              title: 'Focus time',
              subtitle: 'Weekdays · 9:00 AM – 5:00 PM',
              enabled: true,
            ),
            const SizedBox(height: 12),
            _RoutineTile(
              icon: Icons.bedtime_outlined,
              iconColor: const Color(0xFF9A67D5),
              title: 'Wind down',
              subtitle: 'Every day · 10:00 PM – 7:00 AM',
              enabled: false,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                minimumSize: const Size.fromHeight(52),
                side: const BorderSide(color: Color(0xFFD9DFF2)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () {},
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create a routine'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.schedule_outlined), selectedIcon: Icon(Icons.schedule_rounded), label: 'Schedules'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
        ],
      ),
    );
  }
}

class _RoutineTile extends StatelessWidget {
  const _RoutineTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.enabled,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Color(0xFF17213A), fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: Color(0xFF75809A), fontSize: 11)),
              ],
            ),
          ),
          Switch(value: enabled, onChanged: (_) {}),
        ],
      ),
    );
  }
}
