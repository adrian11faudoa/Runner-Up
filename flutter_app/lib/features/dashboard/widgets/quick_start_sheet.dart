import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';

class QuickStartSheet extends StatelessWidget {
  const QuickStartSheet({super.key});

  static const _activities = [
    _Activity('running',      'Running',       Icons.directions_run,    AppTheme.primary),
    _Activity('walking',      'Walking',       Icons.directions_walk,   AppTheme.accentBlue),
    _Activity('cycling',      'Cycling',       Icons.directions_bike,   Color(0xFFFF6B35)),
    _Activity('hiking',       'Hiking',        Icons.terrain,           Color(0xFF10B981)),
    _Activity('hiit',         'HIIT',          Icons.flash_on,          Color(0xFFEF4444)),
    _Activity('gym_cardio',   'Gym Cardio',    Icons.fitness_center,    Color(0xFFB721FF)),
    _Activity('martial_arts', 'Martial Arts',  Icons.sports_martial_arts, Color(0xFFF59E0B)),
    _Activity('aerobics',     'Aerobics',      Icons.self_improvement,  Color(0xFFEC4899)),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF12151E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 20),
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF374151),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Row(
              children: [
                Text(
                  'SELECT ACTIVITY',
                  style: TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.9,
            ),
            itemCount: _activities.length,
            itemBuilder: (ctx, i) => _ActivityTile(activity: _activities[i]),
          ),
          const SizedBox(height: 20),
          // Indoor mode toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1A1F2E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF374151)),
              ),
              child: SwitchListTile(
                title: const Text(
                  'Indoor Mode (no GPS)',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
                subtitle: const Text(
                  'Disables GPS tracking to save battery',
                  style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                ),
                value: false,
                onChanged: (_) {},
                activeColor: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Activity {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  const _Activity(this.id, this.label, this.icon, this.color);
}

class _ActivityTile extends StatelessWidget {
  final _Activity activity;
  const _ActivityTile({super.key, required this.activity});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        Navigator.pop(context);
        context.push('/workout/live', extra: activity.id);
      },
      child: Container(
        decoration: BoxDecoration(
          color: activity.color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: activity.color.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(activity.icon, color: activity.color, size: 28),
            const SizedBox(height: 6),
            Text(
              activity.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: activity.color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
