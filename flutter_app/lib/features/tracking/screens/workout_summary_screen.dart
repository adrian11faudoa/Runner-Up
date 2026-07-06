import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_theme.dart';
import '../../ads/ad_manager.dart';
import '../../subscription/bloc/subscription_bloc.dart';

class WorkoutSummaryScreen extends StatefulWidget {
  final Map<String,dynamic> workout;
  const WorkoutSummaryScreen({super.key, required this.workout});
  @override State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> with TickerProviderStateMixin {
  late AnimationController _statsCtrl;
  late Animation<double> _statsAnim;

  @override void initState() {
    super.initState();
    _statsCtrl = AnimationController(duration: const Duration(milliseconds: 800), vsync: this);
    _statsAnim = CurvedAnimation(parent: _statsCtrl, curve: Curves.easeOutBack);
    Future.delayed(const Duration(milliseconds: 300), () => _statsCtrl.forward());
    Future.delayed(const Duration(seconds: 2), _maybeShowAd);
  }

  @override void dispose() { _statsCtrl.dispose(); super.dispose(); }

  Future<void> _maybeShowAd() async {
    final sub = context.read<SubscriptionBloc>().state;
    if (sub is! SubscriptionLoaded || !sub.isPremium) {
      await AdManager().showWorkoutCompletionInterstitial(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.workout;
    final dist = (w['distance_km'] as num?)?.toDouble() ?? 0;
    final dur = (w['duration_seconds'] as num?)?.toInt() ?? 0;
    final cals = (w['calories'] as num?)?.toInt() ?? 0;
    final elev = (w['elevation_gain_m'] as num?)?.toDouble() ?? 0;
    final pace = (w['avg_pace_min_per_km'] as num?)?.toDouble();
    final type = w['activity_type'] as String? ?? 'running';
    final track = w['gps_track'] as List<dynamic>?;
    final summary = w['ai_summary'] as String?;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(expandedHeight: 200, pinned: true, backgroundColor: const Color(0xFF0A0D14),
            leading: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => context.go('/')),
            actions: [IconButton(icon: const Icon(Icons.share_outlined, color: Colors.white), onPressed: () => _share(w))],
            flexibleSpace: FlexibleSpaceBar(background: track != null && track.length > 1 ? _buildMap(track, type) : _buildNoMap(type))),

          SliverToBoxAdapter(child: ScaleTransition(scale: _statsAnim, child: Padding(padding: const EdgeInsets.fromLTRB(20,20,20,0), child: Column(children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), decoration: BoxDecoration(color: (AppTheme.activityColors[type] ?? AppTheme.primary).withOpacity(0.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: (AppTheme.activityColors[type] ?? AppTheme.primary).withOpacity(0.4))), child: Text(type.toUpperCase().replaceAll('_',' '), style: TextStyle(color: AppTheme.activityColors[type] ?? AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2))),
            const SizedBox(height: 8),
            const Text('WORKOUT COMPLETE!', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, fontFamily: 'Rajdhani', letterSpacing: 1)),
            if (summary != null) ...[
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF0D1A2E), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.accentBlue.withOpacity(0.2))), child: Text(summary, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 13, height: 1.5))),
            ],
          ])))),

          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16,20,16,0), child: Column(children: [
            _bigMetric(value: dist >= 1 ? dist.toStringAsFixed(2) : '${(dist*1000).toStringAsFixed(0)}m', unit: dist >= 1 ? 'km' : '', label: 'DISTANCE', color: AppTheme.primary),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _stat('DURATION', _fmtDur(dur), null, Icons.timer_outlined, AppTheme.accentBlue)),
              const SizedBox(width: 10),
              Expanded(child: _stat('AVG PACE', pace != null ? _fmtPace(pace) : '--:--', '/km', Icons.speed, AppTheme.primary)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _stat('CALORIES', '$cals', 'kcal', Icons.local_fire_department, AppTheme.accent)),
              const SizedBox(width: 10),
              Expanded(child: _stat('ELEVATION', '+${elev.toStringAsFixed(0)}', 'm', Icons.terrain, const Color(0xFF10B981))),
            ]),
          ]))),

          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16,24,16,0), child: Column(children: [
            Row(children: [
              Expanded(child: _actionBtn(Icons.share_outlined, 'Share', () => _share(w))),
              const SizedBox(width: 10),
              Expanded(child: _actionBtn(Icons.download_outlined, 'Export GPX', () {})),
              const SizedBox(width: 10),
              Expanded(child: _actionBtn(Icons.table_chart_outlined, 'Export CSV', () {})),
            ]),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => context.go('/'), child: const Text('DONE'))),
          ]))),

          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  Widget _buildMap(List<dynamic> track, String type) {
    final pts = track.map((p) => LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble())).toList();
    final c = pts[pts.length ~/ 2];
    final col = AppTheme.activityColors[type] ?? AppTheme.primary;
    return Stack(children: [
      FlutterMap(options: MapOptions(initialCenter: c, initialZoom: 14, interactionOptions: const InteractionOptions(flags: InteractiveFlag.none)), children: [
        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'app.runnerup'),
        PolylineLayer(polylines: [Polyline(points: pts, color: col, strokeWidth: 4)]),
      ]),
      Positioned(bottom: 0, left: 0, right: 0, height: 80, child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xFF0A0D14)])))),
    ]);
  }

  Widget _buildNoMap(String type) => Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [(AppTheme.activityColors[type] ?? AppTheme.primary).withOpacity(0.2), const Color(0xFF0A0D14)], begin: Alignment.topLeft, end: Alignment.bottomRight)), child: Center(child: Icon(Icons.directions_run, size: 80, color: (AppTheme.activityColors[type] ?? AppTheme.primary).withOpacity(0.4))));

  Widget _bigMetric({required String value, required String unit, required String label, required Color color}) => Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 20), decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.2))), child: Column(children: [
    Text(label, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
    const SizedBox(height: 4),
    RichText(text: TextSpan(children: [TextSpan(text: value, style: TextStyle(color: color, fontSize: 56, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani', letterSpacing: -2)), if (unit.isNotEmpty) TextSpan(text: ' $unit', style: TextStyle(color: color.withOpacity(0.6), fontSize: 20))])),
  ]));

  Widget _stat(String label, String value, String? unit, IconData icon, Color color) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF374151))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Icon(icon, color: color, size: 14), const SizedBox(width: 5), Text(label, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2))]),
    const SizedBox(height: 6),
    RichText(text: TextSpan(children: [TextSpan(text: value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani', letterSpacing: -0.5)), if (unit != null) TextSpan(text: ' $unit', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12))])),
  ]));

  Widget _actionBtn(IconData icon, String label, VoidCallback onTap) => GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF374151))), child: Column(children: [Icon(icon, color: Colors.white70, size: 20), const SizedBox(height: 4), Text(label, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 10, fontWeight: FontWeight.w600))])));

  void _share(Map w) {
    final dist = (w['distance_km'] as num?)?.toStringAsFixed(2) ?? '0';
    final dur = _fmtDur((w['duration_seconds'] as num?)?.toInt() ?? 0);
    Share.share('Just completed $dist km in $dur on Runner Up! 🏃 runnerup.app');
  }

  String _fmtDur(int s) { final h=s~/3600,m=(s%3600)~/60; return h>0?'${h}h ${m.toString().padLeft(2,"0")}m':'${m.toString().padLeft(2,"0")}:${(s%60).toString().padLeft(2,"0")}'; }
  String _fmtPace(double p) { final min=p.floor(),sec=((p-min)*60).round(); return '$min:${sec.toString().padLeft(2,"0")}'; }
}
