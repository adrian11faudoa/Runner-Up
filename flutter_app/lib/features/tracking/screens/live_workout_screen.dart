import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/theme/app_theme.dart';
import '../bloc/tracking_bloc.dart';
import '../widgets/tracking_widgets.dart';

class LiveWorkoutScreen extends StatefulWidget {
  final String activityType;
  const LiveWorkoutScreen({super.key, required this.activityType});
  @override State<LiveWorkoutScreen> createState() => _LiveWorkoutScreenState();
}

class _LiveWorkoutScreenState extends State<LiveWorkoutScreen> with TickerProviderStateMixin {
  final MapController _map = MapController();
  late AnimationController _pulse;
  late Animation<double> _pulseAnim;
  bool _mapExpanded = false;

  @override void initState() {
    super.initState();
    _pulse = AnimationController(duration: const Duration(seconds: 1), vsync: this)..repeat(reverse: true);
    _pulseAnim = Tween(begin: 0.8, end: 1.0).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    context.read<TrackingBloc>().add(TrackingStarted(widget.activityType));
  }

  @override void dispose() {
    _pulse.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TrackingBloc, TrackingState>(
      listener: (ctx, state) {
        if (state is TrackingCompleted) Navigator.pushReplacementNamed(ctx, '/workout/summary', arguments: state.workout);
      },
      builder: (ctx, state) {
        if (state is! TrackingInProgress) return const Scaffold(backgroundColor: Color(0xFF0A0D14), body: Center(child: CircularProgressIndicator(color: AppTheme.primary)));
        return _buildUI(ctx, state);
      },
    );
  }

  Widget _buildUI(BuildContext context, TrackingInProgress state) {
    final mapH = _mapExpanded ? MediaQuery.of(context).size.height : MediaQuery.of(context).size.height * 0.38;
    return Stack(children: [
      AnimatedContainer(duration: const Duration(milliseconds: 400), curve: Curves.easeInOut, height: mapH, child: _buildMap(state)),
      if (!_mapExpanded) Positioned(top: mapH * 0.79, left: 0, right: 0, height: 80, child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xFF0A0D14)])))),
      _buildTopHUD(state),
      if (!_mapExpanded) Positioned(top: MediaQuery.of(context).size.height * 0.36, left: 0, right: 0, bottom: 0, child: _buildPanel(context, state)),
      Positioned(top: 60, right: 16, child: _mapToggle()),
    ]);
  }

  Widget _buildMap(TrackingInProgress state) {
    final center = state.currentPosition != null ? LatLng(state.currentPosition!.latitude, state.currentPosition!.longitude) : const LatLng(40.7128, -74.0060);
    return FlutterMap(
      mapController: _map,
      options: MapOptions(initialCenter: center, initialZoom: 16),
      children: [
        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'app.runnerup'),
        if (state.routePoints.length > 1) PolylineLayer(polylines: [Polyline(points: state.routePoints, color: AppTheme.primary, strokeWidth: 4)]),
        if (state.currentPosition != null) MarkerLayer(markers: [Marker(point: center, width: 40, height: 40, child: ScaleTransition(scale: _pulseAnim, child: Container(decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.primary, border: Border.all(color: Colors.white, width: 3), boxShadow: [BoxShadow(color: AppTheme.primary.withOpacity(0.5), blurRadius: 12, spreadRadius: 4)]))))]),
      ],
    );
  }

  Widget _buildTopHUD(TrackingInProgress state) {
    return Positioned(top: 0, left: 0, right: 0, child: Container(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, left: 16, right: 16, bottom: 12),
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withOpacity(0.8), Colors.transparent])),
      child: Row(children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: (AppTheme.activityColors[state.activityType] ?? AppTheme.primary), borderRadius: BorderRadius.circular(20)), child: Text(state.activityType.toUpperCase(), style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2))),
        const Spacer(),
        if (state.currentHeartRate != null) HeartRateIndicator(bpm: state.currentHeartRate!),
      ]),
    ));
  }

  Widget _buildPanel(BuildContext context, TrackingInProgress state) {
    final h = state.elapsedSeconds ~/ 3600, m = (state.elapsedSeconds % 3600) ~/ 60, s = state.elapsedSeconds % 60;
    final timeStr = h > 0 ? '${h.toString().padLeft(2,"0")}:${m.toString().padLeft(2,"0")}:${s.toString().padLeft(2,"0")}' : '${m.toString().padLeft(2,"0")}:${s.toString().padLeft(2,"0")}';
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF0A0D14), borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(children: [
        Center(child: Container(margin: const EdgeInsets.only(top: 12), width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF374151), borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 8),
        Text(timeStr, style: const TextStyle(fontFamily: 'Rajdhani', fontSize: 64, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -2, height: 1)),
        if (state.isPaused) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: AppTheme.accent.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: AppTheme.accent)), child: const Text('PAUSED', style: TextStyle(color: AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2))),
        const SizedBox(height: 16),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
          Expanded(child: MetricCard(label:'DISTANCE', value: state.distanceKm >= 1 ? state.distanceKm.toStringAsFixed(2) : '${(state.distanceKm*1000).toStringAsFixed(0)}m', unit: state.distanceKm >= 1 ? 'km' : '', icon: Icons.straighten, color: AppTheme.accentBlue)),
          const SizedBox(width: 12),
          Expanded(child: MetricCard(label:'PACE', value: _fmtPace(state.avgPaceMinPerKm), unit: '/km', icon: Icons.speed, color: AppTheme.primary)),
        ])),
        const SizedBox(height: 12),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
          Expanded(child: MetricCard(label:'CALORIES', value: '${state.calories}', unit: 'kcal', icon: Icons.local_fire_department, color: AppTheme.accent)),
          const SizedBox(width: 12),
          Expanded(child: MetricCard(label:'ELEVATION', value: '+${state.elevationGainM.toStringAsFixed(0)}', unit: 'm', icon: Icons.terrain, color: const Color(0xFF10B981))),
        ])),
        const Spacer(),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _CtrlBtn(icon: Icons.flag_outlined, label: 'LAP', color: const Color(0xFF374151), onTap: () => context.read<TrackingBloc>().add(TrackingLapRecorded())),
          GestureDetector(onTap: () => context.read<TrackingBloc>().add(state.isPaused ? TrackingResumed() : TrackingPaused()), child: Container(width: 76, height: 76, decoration: BoxDecoration(shape: BoxShape.circle, color: state.isPaused ? AppTheme.primary : const Color(0xFF1A1F2E), border: Border.all(color: state.isPaused ? AppTheme.primary : const Color(0xFF374151), width: 2), boxShadow: state.isPaused ? [BoxShadow(color: AppTheme.primary.withOpacity(0.4), blurRadius: 20, spreadRadius: 4)] : null), child: Icon(state.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: state.isPaused ? Colors.black : Colors.white, size: 40))),
          _CtrlBtn(icon: Icons.stop_rounded, label: 'STOP', color: AppTheme.zone5.withOpacity(0.15), iconColor: AppTheme.zone5, onTap: () => _confirmStop(context)),
        ])),
        SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
      ]),
    );
  }

  Widget _mapToggle() => GestureDetector(onTap: () => setState(() => _mapExpanded = !_mapExpanded), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white24)), child: Icon(_mapExpanded ? Icons.fullscreen_exit : Icons.fullscreen, color: Colors.white, size: 20)));

  void _confirmStop(BuildContext context) {
    showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1A1F2E), shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))), builder: (_) => Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('End Workout?', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani')),
      const SizedBox(height: 8), const Text('Your progress will be saved.', style: TextStyle(color: Colors.white54, fontSize: 14)),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('CONTINUE'))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(onPressed: () { Navigator.pop(context); context.read<TrackingBloc>().add(TrackingStopped()); }, style: ElevatedButton.styleFrom(backgroundColor: AppTheme.zone5, foregroundColor: Colors.white), child: const Text('END'))),
      ]),
      const SizedBox(height: 8),
    ])));
  }

  String _fmtPace(double? pace) { if (pace == null || pace <= 0) return '--:--'; final min = pace.floor(); final sec = ((pace - min) * 60).round(); return '$min:${sec.toString().padLeft(2, "0")}'; }
}

class _CtrlBtn extends StatelessWidget {
  final IconData icon; final String label; final Color color; final Color iconColor; final VoidCallback onTap;
  const _CtrlBtn({required this.icon, required this.label, required this.color, required this.onTap, this.iconColor = Colors.white});
  @override Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Column(children: [
    Container(width: 56, height: 56, decoration: BoxDecoration(shape: BoxShape.circle, color: color), child: Icon(icon, color: iconColor, size: 24)),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
  ]));
}
