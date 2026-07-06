import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class StatSummaryCard extends StatelessWidget {
  final String label, primaryValue, primaryUnit, secondaryValue;
  final Color color; final IconData icon;
  const StatSummaryCard({super.key, required this.label, required this.primaryValue, required this.primaryUnit, required this.secondaryValue, required this.color, required this.icon});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF374151))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: color, size: 14), const SizedBox(width: 5), Text(label, style: TextStyle(color: color.withOpacity(0.7), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2))]),
      const SizedBox(height: 8),
      RichText(text: TextSpan(children: [TextSpan(text: primaryValue, style: TextStyle(color: color, fontSize: 26, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani', letterSpacing: -0.5)), TextSpan(text: ' $primaryUnit', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12))])),
      const SizedBox(height: 2),
      Text(secondaryValue, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
    ]),
  );
}

class RecentWorkoutTile extends StatelessWidget {
  final Map<String,dynamic> workout; final VoidCallback? onTap;
  const RecentWorkoutTile({super.key, required this.workout, this.onTap});
  @override Widget build(BuildContext context) {
    final type = workout['activity_type'] as String? ?? 'running';
    final color = AppTheme.activityColors[type] ?? AppTheme.primary;
    final dist = (workout['distance_km'] as num?)?.toDouble() ?? 0;
    final dur = (workout['duration_seconds'] as num?)?.toInt() ?? 0;
    final pace = (workout['avg_pace_min_per_km'] as num?)?.toDouble();
    return GestureDetector(onTap: onTap, child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.2))),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)), child: Icon(_icon(type), color: color, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(workout['title'] as String? ?? _label(type), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Row(children: [
            if (dist > 0) ...[Text('${dist.toStringAsFixed(1)} km', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12)), const Text(' · ', style: TextStyle(color: Color(0xFF6B7280), fontSize: 12))],
            Text(_fmtDur(dur), style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12)),
            if (pace != null) ...[const Text(' · ', style: TextStyle(color: Color(0xFF6B7280), fontSize: 12)), Text('${_fmtPace(pace)}/km', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12))],
          ]),
        ])),
        const Icon(Icons.chevron_right, color: Color(0xFF4B5563), size: 18),
      ]),
    ));
  }
  String _fmtDur(int s) { final m=s~/60; return m>=60?'${m~/60}h ${(m%60).toString().padLeft(2,"0")}m':'${m}min'; }
  String _fmtPace(double p) { final min=p.floor(); final sec=((p-min)*60).round(); return '$min:${sec.toString().padLeft(2,"0")}'; }
  IconData _icon(String t) { switch(t) { case 'running': return Icons.directions_run; case 'walking': return Icons.directions_walk; case 'cycling': return Icons.directions_bike; case 'hiking': return Icons.terrain; case 'hiit': return Icons.flash_on; default: return Icons.fitness_center; } }
  String _label(String t) => t.replaceAll('_',' ').split(' ').map((w)=>w[0].toUpperCase()+w.substring(1)).join(' ');
}

class StreakBanner extends StatelessWidget {
  final int days; const StreakBanner({super.key, required this.days});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(gradient: LinearGradient(colors: [AppTheme.accent.withOpacity(0.15), AppTheme.accent.withOpacity(0.05)], begin: Alignment.centerLeft, end: Alignment.centerRight), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.accent.withOpacity(0.3))),
    child: Row(children: [
      const Text('🔥', style: TextStyle(fontSize: 20)), const SizedBox(width: 10),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$days-day streak!', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
        const Text("Keep it up!", style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11)),
      ]),
    ]),
  );
}
