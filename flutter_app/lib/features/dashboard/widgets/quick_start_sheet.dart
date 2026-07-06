import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';

class QuickStartSheet extends StatelessWidget {
  const QuickStartSheet({super.key});

  static const _activities = [
    _A('running','Running',Icons.directions_run,AppTheme.primary),
    _A('walking','Walking',Icons.directions_walk,AppTheme.accentBlue),
    _A('cycling','Cycling',Icons.directions_bike,Color(0xFFFF6B35)),
    _A('hiking','Hiking',Icons.terrain,Color(0xFF10B981)),
    _A('hiit','HIIT',Icons.flash_on,Color(0xFFEF4444)),
    _A('gym_cardio','Gym Cardio',Icons.fitness_center,Color(0xFFB721FF)),
    _A('martial_arts','Martial Arts',Icons.sports_martial_arts,Color(0xFFF59E0B)),
    _A('aerobics','Aerobics',Icons.self_improvement,Color(0xFFEC4899)),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF12151E), borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Center(child: Container(margin: const EdgeInsets.only(top: 12, bottom: 20), width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF374151), borderRadius: BorderRadius.circular(2)))),
        const Padding(padding: EdgeInsets.fromLTRB(20,0,20,16), child: Row(children: [Text('SELECT ACTIVITY', style: TextStyle(color: Color(0xFF6B7280), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5))])),
        GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.symmetric(horizontal: 16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.9),
          itemCount: _activities.length,
          itemBuilder: (ctx, i) => _Tile(activity: _activities[i])),
        const SizedBox(height: 16),
      ]),
    );
  }
}

class _A { final String id, label; final IconData icon; final Color color; const _A(this.id, this.label, this.icon, this.color); }

class _Tile extends StatelessWidget {
  final _A activity; const _Tile({super.key, required this.activity});
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: () { HapticFeedback.mediumImpact(); Navigator.pop(context); context.push('/workout/live', extra: activity.id); },
    child: Container(
      decoration: BoxDecoration(color: activity.color.withOpacity(0.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: activity.color.withOpacity(0.3))),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(activity.icon, color: activity.color, size: 28),
        const SizedBox(height: 6),
        Text(activity.label, textAlign: TextAlign.center, style: TextStyle(color: activity.color, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
      ]),
    ),
  );
}
