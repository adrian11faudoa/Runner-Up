import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  static const _tabs = [
    _Tab('/', Icons.home_outlined, Icons.home, 'Home'),
    _Tab('/history', Icons.history, Icons.history, 'History'),
    _Tab('/analytics', Icons.bar_chart_outlined, Icons.bar_chart, 'Stats'),
    _Tab('/challenges', Icons.emoji_events_outlined, Icons.emoji_events, 'Challenges'),
    _Tab('/social', Icons.people_outline, Icons.people, 'Social'),
  ];

  int _idx(BuildContext context) {
    final loc = GoRouterState.of(context).matchedLocation;
    for (int i = 0; i < _tabs.length; i++) { if (loc == _tabs[i].path) return i; }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final cur = _idx(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: child,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Color(0xFF12151E), border: Border(top: BorderSide(color: Color(0xFF1F2937), width: 0.5))),
        child: SafeArea(
          child: SizedBox(height: 60, child: Row(
            children: List.generate(_tabs.length, (i) {
              final t = _tabs[i]; final active = i == cur;
              return Expanded(child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () { if (!active) { HapticFeedback.selectionClick(); context.go(t.path); } },
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  AnimatedContainer(duration: const Duration(milliseconds: 200), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: active ? AppTheme.primary.withOpacity(0.12) : Colors.transparent, borderRadius: BorderRadius.circular(20)), child: Icon(active ? t.activeIcon : t.icon, color: active ? AppTheme.primary : const Color(0xFF6B7280), size: 22)),
                  const SizedBox(height: 2),
                  Text(t.label, style: TextStyle(color: active ? AppTheme.primary : const Color(0xFF6B7280), fontSize: 10, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                ]),
              ));
            }),
          )),
        ),
      ),
    );
  }
}

class _Tab {
  final String path, label;
  final IconData icon, activeIcon;
  const _Tab(this.path, this.icon, this.activeIcon, this.label);
}
