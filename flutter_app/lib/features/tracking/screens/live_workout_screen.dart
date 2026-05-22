import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/theme/app_theme.dart';
import '../bloc/tracking_bloc.dart';
import '../widgets/metric_card.dart';
import '../widgets/heart_rate_indicator.dart';
import '../widgets/lap_list.dart';

class LiveWorkoutScreen extends StatefulWidget {
  final String activityType;
  const LiveWorkoutScreen({super.key, required this.activityType});

  @override
  State<LiveWorkoutScreen> createState() => _LiveWorkoutScreenState();
}

class _LiveWorkoutScreenState extends State<LiveWorkoutScreen>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  late AnimationController _pulseController;
  late AnimationController _slideController;
  late Animation<double> _pulseAnimation;
  bool _mapExpanded = false;
  bool _showLaps = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    // Keep screen on during workout
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _slideController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: BlocConsumer<TrackingBloc, TrackingState>(
        listener: (context, state) {
          if (state is TrackingCompleted) {
            Navigator.pushReplacementNamed(
              context,
              '/workout-summary',
              arguments: state.workout,
            );
          }
        },
        builder: (context, state) {
          if (state is! TrackingInProgress) {
            return const Center(child: CircularProgressIndicator());
          }
          return _buildWorkoutUI(context, state);
        },
      ),
    );
  }

  Widget _buildWorkoutUI(BuildContext context, TrackingInProgress state) {
    return Stack(
      children: [
        // ── Map Layer ─────────────────────────────────────────────
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          height: _mapExpanded
              ? MediaQuery.of(context).size.height
              : MediaQuery.of(context).size.height * 0.38,
          child: _buildMap(state),
        ),

        // ── Gradient overlay on map ───────────────────────────────
        if (!_mapExpanded)
          Positioned(
            top: MediaQuery.of(context).size.height * 0.30,
            left: 0,
            right: 0,
            height: 80,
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

        // ── Top HUD (status bar) ──────────────────────────────────
        _buildTopHUD(state),

        // ── Bottom panel ──────────────────────────────────────────
        if (!_mapExpanded)
          Positioned(
            top: MediaQuery.of(context).size.height * 0.36,
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomPanel(context, state),
          ),

        // ── Map expand button ─────────────────────────────────────
        Positioned(
          top: 60,
          right: 16,
          child: _buildMapToggle(),
        ),

        // ── Fullscreen close ──────────────────────────────────────
        if (_mapExpanded)
          Positioned(
            bottom: 32,
            left: 0,
            right: 0,
            child: Center(child: _buildMapToggle()),
          ),
      ],
    );
  }

  // ── Map ───────────────────────────────────────────────────────
  Widget _buildMap(TrackingInProgress state) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: state.currentPosition != null
            ? LatLng(state.currentPosition!.latitude, state.currentPosition!.longitude)
            : const LatLng(40.7128, -74.0060),
        initialZoom: 16,
        maxZoom: 19,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'app.fitflow',
          tileBuilder: (context, tile, tileImage) => ColorFiltered(
            colorFilter: const ColorFilter.matrix([
              0.2126, 0.7152, 0.0722, 0, 0,
              0.2126, 0.7152, 0.0722, 0, 0,
              0.2126, 0.7152, 0.0722, 0, 0,
              0, 0, 0, 1, 0,
            ]),
            child: tile,
          ),
        ),
        // Route polyline
        if (state.routePoints.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: state.routePoints,
                color: AppTheme.primary,
                strokeWidth: 4,
                isDotted: false,
              ),
            ],
          ),
        // Current position marker
        if (state.currentPosition != null)
          MarkerLayer(
            markers: [
              Marker(
                point: LatLng(
                  state.currentPosition!.latitude,
                  state.currentPosition!.longitude,
                ),
                width: 40,
                height: 40,
                child: ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.primary,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withOpacity(0.5),
                          blurRadius: 12,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  // ── Top HUD ───────────────────────────────────────────────────
  Widget _buildTopHUD(TrackingInProgress state) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 16,
          right: 16,
          bottom: 12,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.8),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            // Activity type badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.activityColors[state.activityType] ??
                    AppTheme.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_activityIcon(state.activityType),
                      color: Colors.black, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    state.activityType.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // GPS signal indicator
            _buildGpsIndicator(state.gpsAccuracy),
            const SizedBox(width: 12),
            // Heart rate monitor (if available)
            if (state.currentHeartRate != null)
              HeartRateIndicator(bpm: state.currentHeartRate!),
          ],
        ),
      ),
    );
  }

  // ── Bottom Panel ──────────────────────────────────────────────
  Widget _buildBottomPanel(BuildContext context, TrackingInProgress state) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0A0D14),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag indicator
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF374151),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Timer (big) ────────────────────────────────────────
          _buildTimer(state),

          const SizedBox(height: 16),

          // ── Metrics Grid ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: MetricCard(
                    label: 'DISTANCE',
                    value: _formatDistance(state.distanceKm),
                    unit: state.useMetric ? 'km' : 'mi',
                    icon: Icons.straighten,
                    color: AppTheme.accentBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MetricCard(
                    label: 'PACE',
                    value: _formatPace(state.currentPaceMinPerKm),
                    unit: '/km',
                    icon: Icons.speed,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: MetricCard(
                    label: 'CALORIES',
                    value: state.calories.toString(),
                    unit: 'kcal',
                    icon: Icons.local_fire_department,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MetricCard(
                    label: 'ELEVATION',
                    value: '${state.elevationGainM.toStringAsFixed(0)}',
                    unit: 'm ↑',
                    icon: Icons.terrain,
                    color: const Color(0xFF10B981),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ── Lap Summary ────────────────────────────────────────
          if (state.laps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: GestureDetector(
                onTap: () => setState(() => _showLaps = !_showLaps),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1F2E),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.flag, color: AppTheme.primary, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'LAP ${state.laps.length}  •  ${_formatPace(state.laps.last['pace'])} /km',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        _showLaps ? Icons.expand_less : Icons.expand_more,
                        color: Colors.white54,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (_showLaps && state.laps.isNotEmpty)
            LapList(laps: state.laps),

          const Spacer(),

          // ── Control Buttons ────────────────────────────────────
          _buildControls(context, state),

          SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
        ],
      ),
    );
  }

  Widget _buildTimer(TrackingInProgress state) {
    final h = state.elapsedSeconds ~/ 3600;
    final m = (state.elapsedSeconds % 3600) ~/ 60;
    final s = state.elapsedSeconds % 60;
    final timeStr = h > 0
        ? '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';

    return Column(
      children: [
        Text(
          'DURATION',
          style: TextStyle(
            color: Colors.white.withOpacity(0.4),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          timeStr,
          style: const TextStyle(
            fontFamily: 'Rajdhani',
            fontSize: 64,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -2,
            height: 1,
          ),
        ),
        if (state.isPaused)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accent.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.accent, width: 1),
            ),
            child: const Text(
              'PAUSED',
              style: TextStyle(
                color: AppTheme.accent,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, TrackingInProgress state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Lap button
          _CircleButton(
            icon: Icons.flag_outlined,
            label: 'LAP',
            color: const Color(0xFF374151),
            onTap: () => context.read<TrackingBloc>().add(TrackingLapRecorded()),
          ),

          // Main pause/resume
          GestureDetector(
            onTap: () => context.read<TrackingBloc>().add(
                  state.isPaused ? TrackingResumed() : TrackingPaused(),
                ),
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: state.isPaused ? AppTheme.primary : const Color(0xFF1A1F2E),
                border: Border.all(
                  color: state.isPaused ? AppTheme.primary : const Color(0xFF374151),
                  width: 2,
                ),
                boxShadow: state.isPaused
                    ? [
                        BoxShadow(
                          color: AppTheme.primary.withOpacity(0.4),
                          blurRadius: 20,
                          spreadRadius: 4,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                state.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                color: state.isPaused ? Colors.black : Colors.white,
                size: 40,
              ),
            ),
          ),

          // Stop button
          _CircleButton(
            icon: Icons.stop_rounded,
            label: 'STOP',
            color: AppTheme.zone5.withOpacity(0.15),
            iconColor: AppTheme.zone5,
            onTap: () => _showStopConfirmation(context),
          ),
        ],
      ),
    );
  }

  Widget _buildGpsIndicator(double? accuracy) {
    final hasGps = accuracy != null && accuracy < 20;
    return Row(
      children: [
        Icon(
          hasGps ? Icons.gps_fixed : Icons.gps_not_fixed,
          color: hasGps ? AppTheme.primary : Colors.orange,
          size: 16,
        ),
        const SizedBox(width: 4),
        Text(
          hasGps ? 'GPS' : 'WEAK',
          style: TextStyle(
            color: hasGps ? AppTheme.primary : Colors.orange,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildMapToggle() {
    return GestureDetector(
      onTap: () => setState(() => _mapExpanded = !_mapExpanded),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(
          _mapExpanded ? Icons.fullscreen_exit : Icons.fullscreen,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }

  void _showStopConfirmation(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1F2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'End Workout?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFamily: 'Rajdhani',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your workout progress will be saved.',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('CONTINUE'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      context.read<TrackingBloc>().add(TrackingStopped());
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.zone5,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('END WORKOUT'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  String _formatDistance(double km) {
    if (km >= 1.0) return km.toStringAsFixed(2);
    return (km * 1000).toStringAsFixed(0) + '';
  }

  String _formatPace(double? pace) {
    if (pace == null || pace <= 0) return '--:--';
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
      case 'gym_cardio': return Icons.fitness_center;
      case 'hiit': return Icons.flash_on;
      case 'martial_arts': return Icons.sports_martial_arts;
      default: return Icons.directions_run;
    }
  }
}


// ── Helper Widgets ─────────────────────────────────────────────
class _CircleButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _CircleButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}
