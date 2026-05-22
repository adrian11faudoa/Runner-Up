import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_tts/flutter_tts.dart';

// ── Events ─────────────────────────────────────────────────────
abstract class TrackingEvent extends Equatable {
  @override
  List<Object?> get props => [];
}
class TrackingStarted extends TrackingEvent {
  final String activityType;
  TrackingStarted(this.activityType);
  @override List<Object?> get props => [activityType];
}
class TrackingPaused extends TrackingEvent {}
class TrackingResumed extends TrackingEvent {}
class TrackingStopped extends TrackingEvent {}
class TrackingLapRecorded extends TrackingEvent {}
class _TrackingPositionUpdated extends TrackingEvent {
  final Position position;
  _TrackingPositionUpdated(this.position);
}
class _TrackingTick extends TrackingEvent {}


// ── States ─────────────────────────────────────────────────────
abstract class TrackingState extends Equatable {
  @override List<Object?> get props => [];
}
class TrackingInitial extends TrackingState {}
class TrackingInProgress extends TrackingState {
  final String activityType;
  final int elapsedSeconds;
  final double distanceKm;
  final double? currentPaceMinPerKm;
  final double? avgPaceMinPerKm;
  final double elevationGainM;
  final int calories;
  final int? currentHeartRate;
  final double? gpsAccuracy;
  final List<LatLng> routePoints;
  final List<Map<String, dynamic>> laps;
  final bool isPaused;
  final bool useMetric;
  final Position? currentPosition;

  const TrackingInProgress({
    required this.activityType,
    this.elapsedSeconds = 0,
    this.distanceKm = 0.0,
    this.currentPaceMinPerKm,
    this.avgPaceMinPerKm,
    this.elevationGainM = 0.0,
    this.calories = 0,
    this.currentHeartRate,
    this.gpsAccuracy,
    this.routePoints = const [],
    this.laps = const [],
    this.isPaused = false,
    this.useMetric = true,
    this.currentPosition,
  });

  TrackingInProgress copyWith({
    int? elapsedSeconds,
    double? distanceKm,
    double? currentPaceMinPerKm,
    double? avgPaceMinPerKm,
    double? elevationGainM,
    int? calories,
    int? currentHeartRate,
    double? gpsAccuracy,
    List<LatLng>? routePoints,
    List<Map<String, dynamic>>? laps,
    bool? isPaused,
    Position? currentPosition,
  }) => TrackingInProgress(
    activityType: activityType,
    elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
    distanceKm: distanceKm ?? this.distanceKm,
    currentPaceMinPerKm: currentPaceMinPerKm ?? this.currentPaceMinPerKm,
    avgPaceMinPerKm: avgPaceMinPerKm ?? this.avgPaceMinPerKm,
    elevationGainM: elevationGainM ?? this.elevationGainM,
    calories: calories ?? this.calories,
    currentHeartRate: currentHeartRate ?? this.currentHeartRate,
    gpsAccuracy: gpsAccuracy ?? this.gpsAccuracy,
    routePoints: routePoints ?? this.routePoints,
    laps: laps ?? this.laps,
    isPaused: isPaused ?? this.isPaused,
    useMetric: useMetric,
    currentPosition: currentPosition ?? this.currentPosition,
  );

  @override
  List<Object?> get props => [
    activityType, elapsedSeconds, distanceKm, currentPaceMinPerKm,
    elevationGainM, calories, currentHeartRate, routePoints, laps, isPaused,
  ];
}
class TrackingCompleted extends TrackingState {
  final Map<String, dynamic> workout;
  TrackingCompleted(this.workout);
}


// ── BLoC ───────────────────────────────────────────────────────
class TrackingBloc extends Bloc<TrackingEvent, TrackingState> {
  StreamSubscription<Position>? _positionSub;
  Timer? _timer;
  final FlutterTts _tts = FlutterTts();

  // Internal tracking state
  List<Map<String, dynamic>> _gpsTrack = [];
  double _lapDistance = 0.0;
  int _lapStartSeconds = 0;
  DateTime? _startTime;
  double _lastElevation = 0.0;
  double _totalElevationGain = 0.0;

  // Voice coaching milestones
  final Set<int> _announcedKm = {};

  TrackingBloc() : super(TrackingInitial()) {
    on<TrackingStarted>(_onStarted);
    on<TrackingPaused>(_onPaused);
    on<TrackingResumed>(_onResumed);
    on<TrackingStopped>(_onStopped);
    on<TrackingLapRecorded>(_onLapRecorded);
    on<_TrackingPositionUpdated>(_onPositionUpdated);
    on<_TrackingTick>(_onTick);
  }

  Future<void> _onStarted(TrackingStarted event, Emitter emit) async {
    // Check/request permissions
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) return;

    _startTime = DateTime.now();
    _gpsTrack = [];
    _totalElevationGain = 0;
    _announcedKm.clear();

    emit(TrackingInProgress(activityType: event.activityType));

    // Start GPS
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5, // Update every 5 meters
      ),
    ).listen((pos) => add(_TrackingPositionUpdated(pos)));

    // Start timer
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => add(_TrackingTick()));

    // Voice start announcement
    await _tts.speak('Workout started. Good luck!');
  }

  void _onPaused(TrackingPaused event, Emitter emit) {
    if (state is TrackingInProgress) {
      _timer?.cancel();
      _positionSub?.pause();
      emit((state as TrackingInProgress).copyWith(isPaused: true));
      _tts.speak('Workout paused.');
    }
  }

  void _onResumed(TrackingResumed event, Emitter emit) {
    if (state is TrackingInProgress) {
      _positionSub?.resume();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => add(_TrackingTick()));
      emit((state as TrackingInProgress).copyWith(isPaused: false));
      _tts.speak('Workout resumed.');
    }
  }

  Future<void> _onStopped(TrackingStopped event, Emitter emit) async {
    if (state is! TrackingInProgress) return;
    final s = state as TrackingInProgress;

    _timer?.cancel();
    await _positionSub?.cancel();

    // Build workout result
    final workout = {
      'activity_type': s.activityType,
      'started_at': _startTime?.toIso8601String(),
      'ended_at': DateTime.now().toIso8601String(),
      'distance_km': s.distanceKm,
      'duration_seconds': s.elapsedSeconds,
      'calories': s.calories,
      'elevation_gain_m': s.elevationGainM,
      'avg_pace_min_per_km': s.avgPaceMinPerKm,
      'gps_track': _gpsTrack,
      'laps': s.laps,
    };

    emit(TrackingCompleted(workout));
    await _tts.speak(
      'Workout complete! You ran ${s.distanceKm.toStringAsFixed(1)} kilometers. Great job!',
    );
  }

  void _onLapRecorded(TrackingLapRecorded event, Emitter emit) {
    if (state is! TrackingInProgress) return;
    final s = state as TrackingInProgress;

    final lapDuration = s.elapsedSeconds - _lapStartSeconds;
    final lapPace = _lapDistance > 0
        ? (lapDuration / 60) / _lapDistance
        : null;

    final newLap = {
      'lap_number': s.laps.length + 1,
      'distance_km': _lapDistance,
      'duration_seconds': lapDuration,
      'pace': lapPace,
    };

    _lapDistance = 0;
    _lapStartSeconds = s.elapsedSeconds;

    emit(s.copyWith(laps: [...s.laps, newLap]));
    _tts.speak('Lap ${newLap["lap_number"]}. '
        '${_lapDistance.toStringAsFixed(2)} kilometers.');
  }

  void _onTick(_TrackingTick event, Emitter emit) {
    if (state is TrackingInProgress) {
      final s = state as TrackingInProgress;
      if (!s.isPaused) {
        emit(s.copyWith(elapsedSeconds: s.elapsedSeconds + 1));
      }
    }
  }

  Future<void> _onPositionUpdated(
    _TrackingPositionUpdated event, Emitter emit,
  ) async {
    if (state is! TrackingInProgress) return;
    final s = state as TrackingInProgress;
    if (s.isPaused) return;

    final pos = event.position;
    final newPoint = LatLng(pos.latitude, pos.longitude);

    // Calculate distance delta
    double distDelta = 0;
    if (s.routePoints.isNotEmpty) {
      final prev = s.routePoints.last;
      distDelta = _haversineKm(
        prev.latitude, prev.longitude,
        pos.latitude, pos.longitude,
      );
      // Filter out GPS noise
      if (distDelta > 0.5) distDelta = 0; // >500m jump = noise
    }

    final newDist = s.distanceKm + distDelta;
    _lapDistance += distDelta;

    // Elevation
    if (pos.altitude > _lastElevation + 2) {
      _totalElevationGain += pos.altitude - _lastElevation;
    }
    _lastElevation = pos.altitude;

    // Current pace (over last 30 seconds / ~200m)
    double? currentPace;
    if (distDelta > 0 && s.elapsedSeconds > 0) {
      // Moving average pace
      currentPace = s.elapsedSeconds > 0 && newDist > 0
          ? (s.elapsedSeconds / 60) / newDist
          : null;
    }

    // Calories (simplified MET-based)
    final mets = _getMets(s.activityType, currentPace);
    final weightKg = 70.0; // TODO: use user's weight
    final calories = (mets * weightKg * (s.elapsedSeconds / 3600)).toInt();

    // GPS track point
    _gpsTrack.add({
      'lat': pos.latitude,
      'lng': pos.longitude,
      'alt': pos.altitude,
      'timestamp': DateTime.now().toIso8601String(),
      'speed': pos.speed * 3.6, // m/s to km/h
      'accuracy': pos.accuracy,
    });

    emit(s.copyWith(
      distanceKm: newDist,
      currentPaceMinPerKm: currentPace,
      avgPaceMinPerKm: newDist > 0 ? (s.elapsedSeconds / 60) / newDist : null,
      elevationGainM: _totalElevationGain,
      calories: calories,
      gpsAccuracy: pos.accuracy,
      routePoints: [...s.routePoints, newPoint],
      currentPosition: pos,
    ));

    // Voice coaching: announce each kilometer
    final kmPassed = newDist.floor();
    if (kmPassed > 0 && !_announcedKm.contains(kmPassed)) {
      _announcedKm.add(kmPassed);
      final paceStr = currentPace != null
          ? '${currentPace.floor()} minutes ${((currentPace % 1) * 60).round()} seconds per kilometer'
          : '';
      await _tts.speak('$kmPassed kilometer. $paceStr');
    }
  }

  double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
    const R = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLng = _deg2rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) * math.cos(_deg2rad(lat2)) *
        math.sin(dLng / 2) * math.sin(dLng / 2);
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double _deg2rad(double deg) => deg * math.pi / 180;

  double _getMets(String activityType, double? pace) {
    switch (activityType) {
      case 'running': return pace != null && pace < 6 ? 11.0 : 8.0;
      case 'walking': return 3.5;
      case 'hiking': return 6.0;
      case 'cycling': return 8.0;
      case 'gym_cardio': return 6.0;
      case 'hiit': return 10.0;
      case 'martial_arts': return 8.0;
      case 'aerobics': return 6.5;
      default: return 6.0;
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _positionSub?.cancel();
    _tts.stop();
    return super.close();
  }
}
