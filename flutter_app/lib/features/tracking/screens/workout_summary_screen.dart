import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../ads/ad_manager.dart';
import '../../subscription/bloc/subscription_bloc.dart';

class WorkoutSummaryScreen extends StatefulWidget {
  final Map<String, dynamic> workout;
  const WorkoutSummaryScreen({super.key, required this.workout});

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen>
    with TickerProviderStateMixin {
  late AnimationController _statsController;
  late AnimationController _mapController;
  late Animation<double> _statsAnimation;
  late Animation<double> _mapAnimation;
  bool _adShown = false;

  @override
  void initState() {
    super.initState();
    _statsController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _mapController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _statsAnimation = CurvedAnimation(
      parent: _statsController, curve: Curves.easeOutBack,
    );
    _mapAnimation = CurvedAnimation(
      parent: _mapController, curve: Curves.easeOut,
    );

    // Animate in
    Future.delayed(const Duration(milliseconds: 200), () {
      _mapController.forward();
      Future.delayed(const Duration(milliseconds: 300), () {
        _statsController.forward();
      });
    });

    // Show interstitial ad for free users (delayed so user sees summary first)
    Future.delayed(const Duration(seconds: 2), _maybeShowAd);

    HapticFeedback.heavyImpact();
  }

  @override
  void dispose() {
    _statsController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _maybeShowAd() async {
    if (_adShown) return;
    final subState = context.read<SubscriptionBloc>().state;
    final isPremium = subState is SubscriptionLoaded && subState.isPremium;
    if (!isPremium) {
      _adShown = true;
      await AdManager().showWorkoutCompletionInterstitial(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.workout;
    final distanceKm = (w['distance_km'] as num?)?.toDouble() ?? 0;
    final durationSec = (w['duration_seconds'] as num?)?.toInt() ?? 0;
    final calories = (w['calories'] as num?)?.toInt() ?? 0;
    final elevationGain = (w['elevation_gain_m'] as num?)?.toDouble() ?? 0;
    final avgPace = (w['avg_pace_min_per_km'] as num?)?.toDouble();
    final activityType = w['activity_type'] as String? ?? 'running';
    final gpsTrack = w['gps_track'] as List<dynamic>?;
    final aiSummary = w['ai_summary'] as String?;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Hero header ──────────────────────────────────────
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: const Color(0xFF0A0D14),
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => context.go('/'),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.share_outlined, color: Colors.white),
                onPressed: () => _shareWorkout(w),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: FadeTransition(
                opacity: _mapAnimation,
                child: gpsTrack != null && gpsTrack.length > 1
                    ? _buildRouteMap(gpsTrack, activityType)
                    : _buildNoGpsHeader(activityType),
              ),
            ),
          ),

          // ── Completion celebration ────────────────────────────
          SliverToBoxAdapter(
            child: ScaleTransition(
              scale: _statsAnimation,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  children: [
                    _buildActivityBadge(activityType),
                    const SizedBox(height: 8),
                    const Text(
                      'WORKOUT COMPLETE!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Rajdhani',
                        letterSpacing: 1,
                      ),
                    ),
                    if (aiSummary != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D1A2E),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.accentBlue.withOpacity(0.2),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('🤖 ', style: TextStyle(fontSize: 16)),
                            Expanded(
                              child: Text(
                                aiSummary,
                                style: const TextStyle(
                                  color: Color(0xFF9CA3AF),
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // ── Primary metrics ───────────────────────────────────
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _statsAnimation,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Column(
                  children: [
                    // Big distance
                    _buildBigMetric(
                      value: distanceKm >= 1
                          ? distanceKm.toStringAsFixed(2)
                          : '${(distanceKm * 1000).toStringAsFixed(0)}m',
                      unit: distanceKm >= 1 ? 'km' : '',
                      label: 'DISTANCE',
                      color: AppTheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildStatCard(
                          label: 'DURATION',
                          value: _formatDuration(durationSec),
                          icon: Icons.timer_outlined,
                          color: AppTheme.accentBlue,
                        )),
                        const SizedBox(width: 10),
                        Expanded(child: _buildStatCard(
                          label: 'AVG PACE',
                          value: avgPace != null ? _formatPace(avgPace) : '--:--',
                          unit: '/km',
                          icon: Icons.speed,
                          color: AppTheme.primary,
                        )),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _buildStatCard(
                          label: 'CALORIES',
                          value: calories.toString(),
                          unit: 'kcal',
                          icon: Icons.local_fire_department,
                          color: AppTheme.accent,
                        )),
                        const SizedBox(width: 10),
                        Expanded(child: _buildStatCard(
                          label: 'ELEVATION',
                          value: '+${elevationGain.toStringAsFixed(0)}',
                          unit: 'm',
                          icon: Icons.terrain,
                          color: const Color(0xFF10B981),
                        )),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Pace chart ────────────────────────────────────────
          if (gpsTrack != null && gpsTrack.length > 10)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: _buildPaceChart(gpsTrack),
              ),
            ),

          // ── Lap splits ────────────────────────────────────────
          if ((w['laps'] as List?)?.isNotEmpty == true)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: _buildLapSplits(w['laps'] as List),
              ),
            ),

          // ── Action buttons ────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.download_outlined,
                          label: 'Export GPX',
                          onTap: () => _exportGpx(w),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.table_chart_outlined,
                          label: 'Export CSV',
                          onTap: () => _exportCsv(w),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.share_outlined,
                          label: 'Share',
                          onTap: () => _shareWorkout(w),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => context.go('/'),
                      child: const Text('DONE'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  // ── Route Map Preview ─────────────────────────────────────────
  Widget _buildRouteMap(List<dynamic> gpsTrack, String activityType) {
    final points = gpsTrack
        .map((pt) => LatLng(
              (pt['lat'] as num).toDouble(),
              (pt['lng'] as num).toDouble(),
            ))
        .toList();

    final center = points[points.length ~/ 2];
    final color = AppTheme.activityColors[activityType] ?? AppTheme.primary;

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: 14,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'app.fitflow',
              tileBuilder: (context, tile, _) => ColorFiltered(
                colorFilter: const ColorFilter.matrix([
                  0.18, 0.72, 0.07, 0, 0,
                  0.18, 0.72, 0.07, 0, 0,
                  0.18, 0.72, 0.07, 0, 0,
                  0, 0, 0, 1, 0,
                ]),
                child: tile,
              ),
            ),
            PolylineLayer(
              polylines: [
                Polyline(points: points, color: color, strokeWidth: 4),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: points.first,
                  child: Container(
                    width: 14, height: 14,
                    decoration: BoxDecoration(
                      color: color, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
                Marker(
                  point: points.last,
                  child: Container(
                    width: 18, height: 18,
                    decoration: BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle,
                      border: Border.all(color: color, width: 3),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        // Gradient overlay at bottom
        Positioned(
          bottom: 0, left: 0, right: 0, height: 80,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xFF0A0D14)],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNoGpsHeader(String activityType) {
    final color = AppTheme.activityColors[activityType] ?? AppTheme.primary;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withOpacity(0.2), const Color(0xFF0A0D14)],
        ),
      ),
      child: Center(
        child: Icon(
          _activityIcon(activityType),
          size: 80,
          color: color.withOpacity(0.4),
        ),
      ),
    );
  }

  Widget _buildActivityBadge(String activityType) {
    final color = AppTheme.activityColors[activityType] ?? AppTheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_activityIcon(activityType), color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            activityType.toUpperCase().replaceAll('_', ' '),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBigMetric({
    required String value,
    required String label,
    String unit = '',
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    color: color,
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Rajdhani',
                    letterSpacing: -2,
                  ),
                ),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(
                      color: color.withOpacity(0.6),
                      fontSize: 20,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    String? unit,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1F2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Rajdhani',
                    letterSpacing: -0.5,
                  ),
                ),
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaceChart(List<dynamic> gpsTrack) {
    // Sample pace data from GPS points
    final spots = <FlSpot>[];
    double distance = 0;
    for (int i = 1; i < gpsTrack.length && i < 200; i++) {
      final pt = gpsTrack[i];
      final speed = (pt['speed'] as num?)?.toDouble();
      if (speed != null && speed > 0) {
        distance += 0.05;
        final pace = 60 / speed; // min/km
        if (pace > 2 && pace < 20) {
          spots.add(FlSpot(distance, pace));
        }
      }
    }

    if (spots.length < 2) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PACE CHART',
          style: TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: LineChart(
            LineChartData(
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: Colors.white.withOpacity(0.05),
                  strokeWidth: 1,
                ),
              ),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (value, meta) => Text(
                      '${value.toStringAsFixed(0)}km',
                      style: const TextStyle(
                        color: Color(0xFF6B7280), fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: AppTheme.primary,
                  barWidth: 2.5,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppTheme.primary.withOpacity(0.08),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLapSplits(List<dynamic> laps) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'LAP SPLITS',
          style: TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A1F2E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF374151)),
          ),
          child: Column(
            children: [
              // Header
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(width: 40, child: Text('LAP',
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w700),
                    )),
                    Expanded(child: Text('DIST', textAlign: TextAlign.right,
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w700),
                    )),
                    Expanded(child: Text('TIME', textAlign: TextAlign.right,
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w700),
                    )),
                    Expanded(child: Text('PACE', textAlign: TextAlign.right,
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w700),
                    )),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFF374151)),
              ...laps.asMap().entries.map((e) {
                final i = e.key;
                final lap = e.value as Map<String, dynamic>;
                final pace = (lap['pace'] as num?)?.toDouble();
                return Container(
                  color: i.isEven
                      ? Colors.transparent
                      : Colors.white.withOpacity(0.02),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(
                          '${lap['lap_number']}',
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${((lap['distance_km'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} km',
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _formatDuration((lap['duration_seconds'] as num?)?.toInt() ?? 0),
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          pace != null ? _formatPace(pace) : '--:--',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: pace != null && pace < 5.5
                                ? AppTheme.primary
                                : const Color(0xFF9CA3AF),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  void _shareWorkout(Map<String, dynamic> w) {
    final dist = (w['distance_km'] as num?)?.toStringAsFixed(2) ?? '0';
    final dur = _formatDuration((w['duration_seconds'] as num?)?.toInt() ?? 0);
    final type = (w['activity_type'] as String? ?? 'workout')
        .replaceAll('_', ' ').toLowerCase();
    Share.share(
      'Just completed a $dist km $type in $dur on FitFlow! 🏃\n\nTrack your fitness at fitflow.app',
    );
  }

  void _exportGpx(Map<String, dynamic> w) {
    // TODO: call API export endpoint
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('GPX export starting...')),
    );
  }

  void _exportCsv(Map<String, dynamic> w) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('CSV export starting...')),
    );
  }

  String _formatDuration(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    if (h > 0) {
      return '${h}h ${m.toString().padLeft(2, '0')}m';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatPace(double pace) {
    final min = pace.floor();
    final sec = ((pace - min) * 60).round();
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  IconData _activityIcon(String type) {
    switch (type) {
      case 'running': return Icons.directions_run;
      case 'walking': return Icons.directions_walk;
      case 'cycling': return Icons.directions_bike;
      case 'hiking': return Icons.terrain;
      case 'hiit': return Icons.flash_on;
      case 'gym_cardio': return Icons.fitness_center;
      case 'martial_arts': return Icons.sports_martial_arts;
      default: return Icons.directions_run;
    }
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1F2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF374151)),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white70, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF9CA3AF),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
