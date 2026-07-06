import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class MetricCard extends StatelessWidget {
  final String label, value, unit; final IconData icon; final Color color;
  const MetricCard({super.key, required this.label, required this.value, required this.unit, required this.icon, required this.color});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.2))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: color, size: 12), const SizedBox(width: 4), Text(label, style: TextStyle(color: color.withOpacity(0.7), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2))]),
      const SizedBox(height: 6),
      RichText(text: TextSpan(children: [TextSpan(text: value, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani', letterSpacing: -1)), TextSpan(text: ' $unit', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11))])),
    ]),
  );
}

class HeartRateIndicator extends StatefulWidget {
  final int bpm; const HeartRateIndicator({super.key, required this.bpm});
  @override State<HeartRateIndicator> createState() => _HeartRateIndicatorState();
}

class _HeartRateIndicatorState extends State<HeartRateIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _c; late Animation<double> _a;
  @override void initState() { super.initState(); _c=AnimationController(duration:const Duration(milliseconds:600),vsync:this)..repeat(reverse:true); _a=Tween(begin:0.8,end:1.2).animate(CurvedAnimation(parent:_c,curve:Curves.easeInOut)); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  Color get _color { if(widget.bpm<100) return AppTheme.zone1; if(widget.bpm<120) return AppTheme.zone2; if(widget.bpm<140) return AppTheme.zone3; if(widget.bpm<160) return AppTheme.zone4; return AppTheme.zone5; }
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: _color.withOpacity(0.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: _color.withOpacity(0.3))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [ScaleTransition(scale: _a, child: Icon(Icons.favorite, color: _color, size: 12)), const SizedBox(width: 4), Text('${widget.bpm}', style: TextStyle(color: _color, fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani')), Text(' bpm', style: TextStyle(color: _color.withOpacity(0.7), fontSize: 10))]),
  );
}

class LapList extends StatelessWidget {
  final List<Map<String,dynamic>> laps; const LapList({super.key, required this.laps});
  @override Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(color: const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF374151))),
    child: Column(children: laps.map((lap) {
      final num=lap['lap_number'] as int? ?? 0; final dist=(lap['distance_km'] as num?)?.toDouble()??0; final dur=(lap['duration_seconds'] as num?)?.toInt()??0; final pace=(lap['pace'] as num?)?.toDouble();
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: [
        SizedBox(width: 36, child: Text('$num', style: const TextStyle(color: AppTheme.primary, fontSize: 14, fontWeight: FontWeight.w700))),
        Expanded(child: Text('${dist.toStringAsFixed(2)} km', style: const TextStyle(color: Colors.white, fontSize: 13))),
        Text(_fmt(dur), style: const TextStyle(color: Colors.white, fontSize: 13)),
        const SizedBox(width: 12),
        Text(pace!=null?_fmtPace(pace):'--:--', style: const TextStyle(color: AppTheme.primary, fontSize: 13, fontWeight: FontWeight.w600)),
      ]));
    }).toList()),
  );
  String _fmt(int s) { final m=s~/60,sec=s%60; return '${m.toString().padLeft(2,"0")}:${sec.toString().padLeft(2,"0")}'; }
  String _fmtPace(double p) { final min=p.floor(),sec=((p-min)*60).round(); return '$min:${sec.toString().padLeft(2,"0")}'; }
}
