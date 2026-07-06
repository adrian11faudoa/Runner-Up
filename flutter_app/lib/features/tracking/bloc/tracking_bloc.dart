import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_tts/flutter_tts.dart';

abstract class TrackingEvent extends Equatable { @override List<Object?> get props => []; }
class TrackingStarted extends TrackingEvent { final String activityType; TrackingStarted(this.activityType); @override List<Object?> get props => [activityType]; }
class TrackingPaused extends TrackingEvent {}
class TrackingResumed extends TrackingEvent {}
class TrackingStopped extends TrackingEvent {}
class TrackingLapRecorded extends TrackingEvent {}
class _PositionUpdated extends TrackingEvent { final Position position; _PositionUpdated(this.position); }
class _Tick extends TrackingEvent {}

abstract class TrackingState extends Equatable { @override List<Object?> get props => []; }
class TrackingInitial extends TrackingState {}
class TrackingInProgress extends TrackingState {
  final String activityType; final int elapsedSeconds; final double distanceKm; final double? currentPaceMinPerKm, avgPaceMinPerKm; final double elevationGainM; final int calories; final int? currentHeartRate; final double? gpsAccuracy; final List<LatLng> routePoints; final List<Map<String,dynamic>> laps; final bool isPaused; final bool useMetric; final Position? currentPosition;
  const TrackingInProgress({required this.activityType,this.elapsedSeconds=0,this.distanceKm=0.0,this.currentPaceMinPerKm,this.avgPaceMinPerKm,this.elevationGainM=0.0,this.calories=0,this.currentHeartRate,this.gpsAccuracy,this.routePoints=const[],this.laps=const[],this.isPaused=false,this.useMetric=true,this.currentPosition});
  TrackingInProgress copyWith({int? elapsedSeconds,double? distanceKm,double? currentPaceMinPerKm,double? avgPaceMinPerKm,double? elevationGainM,int? calories,double? gpsAccuracy,List<LatLng>? routePoints,List<Map<String,dynamic>>? laps,bool? isPaused,Position? currentPosition}) => TrackingInProgress(activityType:activityType,elapsedSeconds:elapsedSeconds??this.elapsedSeconds,distanceKm:distanceKm??this.distanceKm,currentPaceMinPerKm:currentPaceMinPerKm??this.currentPaceMinPerKm,avgPaceMinPerKm:avgPaceMinPerKm??this.avgPaceMinPerKm,elevationGainM:elevationGainM??this.elevationGainM,calories:calories??this.calories,gpsAccuracy:gpsAccuracy??this.gpsAccuracy,routePoints:routePoints??this.routePoints,laps:laps??this.laps,isPaused:isPaused??this.isPaused,useMetric:useMetric,currentPosition:currentPosition??this.currentPosition);
  @override List<Object?> get props => [activityType,elapsedSeconds,distanceKm,elevationGainM,calories,routePoints,laps,isPaused];
}
class TrackingCompleted extends TrackingState { final Map<String,dynamic> workout; TrackingCompleted(this.workout); }

class TrackingBloc extends Bloc<TrackingEvent, TrackingState> {
  StreamSubscription<Position>? _posSub; Timer? _timer; final FlutterTts _tts=FlutterTts();
  List<Map<String,dynamic>> _track=[]; double _lapDist=0, _totalElevGain=0, _lastElev=0; DateTime? _startTime; final Set<int> _announcedKm={};

  TrackingBloc() : super(TrackingInitial()) {
    on<TrackingStarted>(_onStart); on<TrackingPaused>(_onPause); on<TrackingResumed>(_onResume);
    on<TrackingStopped>(_onStop); on<TrackingLapRecorded>(_onLap); on<_PositionUpdated>(_onPos); on<_Tick>(_onTick);
  }

  Future<void> _onStart(TrackingStarted e, Emitter emit) async {
    var perm=await Geolocator.checkPermission();
    if(perm==LocationPermission.denied) perm=await Geolocator.requestPermission();
    if(perm==LocationPermission.deniedForever) return;
    _startTime=DateTime.now(); _track=[]; _totalElevGain=0; _announcedKm.clear();
    emit(TrackingInProgress(activityType:e.activityType));
    _posSub=Geolocator.getPositionStream(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,distanceFilter:5)).listen((pos)=>add(_PositionUpdated(pos)));
    _timer=Timer.periodic(const Duration(seconds:1),(_)=>add(_Tick()));
    await _tts.speak('Workout started. Good luck!');
  }

  void _onPause(TrackingPaused e, Emitter emit) { if(state is TrackingInProgress) { _timer?.cancel(); _posSub?.pause(); emit((state as TrackingInProgress).copyWith(isPaused:true)); _tts.speak('Paused.'); } }
  void _onResume(TrackingResumed e, Emitter emit) { if(state is TrackingInProgress) { _posSub?.resume(); _timer=Timer.periodic(const Duration(seconds:1),(_)=>add(_Tick())); emit((state as TrackingInProgress).copyWith(isPaused:false)); _tts.speak('Resumed.'); } }

  Future<void> _onStop(TrackingStopped e, Emitter emit) async {
    if(state is! TrackingInProgress) return;
    final s=state as TrackingInProgress;
    _timer?.cancel(); await _posSub?.cancel();
    emit(TrackingCompleted({'activity_type':s.activityType,'started_at':_startTime?.toIso8601String(),'ended_at':DateTime.now().toIso8601String(),'distance_km':s.distanceKm,'duration_seconds':s.elapsedSeconds,'calories':s.calories,'elevation_gain_m':s.elevationGainM,'avg_pace_min_per_km':s.avgPaceMinPerKm,'gps_track':_track,'laps':s.laps}));
    await _tts.speak('Workout complete! Great job!');
  }

  void _onLap(TrackingLapRecorded e, Emitter emit) {
    if(state is! TrackingInProgress) return;
    final s=state as TrackingInProgress;
    final dur=s.elapsedSeconds-(s.laps.isEmpty?0:(s.laps.last['start_second'] as int? ?? 0));
    final pace=_lapDist>0?(dur/60)/_lapDist:null;
    _lapDist=0;
    emit(s.copyWith(laps:[...s.laps,{'lap_number':s.laps.length+1,'distance_km':_lapDist,'duration_seconds':dur,'pace':pace,'start_second':s.elapsedSeconds}]));
  }

  void _onTick(_Tick e, Emitter emit) { if(state is TrackingInProgress) { final s=state as TrackingInProgress; if(!s.isPaused) emit(s.copyWith(elapsedSeconds:s.elapsedSeconds+1)); } }

  Future<void> _onPos(_PositionUpdated e, Emitter emit) async {
    if(state is! TrackingInProgress) return;
    final s=state as TrackingInProgress; if(s.isPaused) return;
    final pos=e.position; final newPt=LatLng(pos.latitude,pos.longitude);
    double distDelta=0;
    if(s.routePoints.isNotEmpty) {
      final prev=s.routePoints.last;
      distDelta=_haversine(prev.latitude,prev.longitude,pos.latitude,pos.longitude);
      if(distDelta>0.5) distDelta=0;
    }
    final newDist=s.distanceKm+distDelta; _lapDist+=distDelta;
    if(pos.altitude>_lastElev+2) _totalElevGain+=pos.altitude-_lastElev;
    _lastElev=pos.altitude;
    final mets=_getMets(s.activityType); final cals=(mets*70*(s.elapsedSeconds/3600)).toInt();
    _track.add({'lat':pos.latitude,'lng':pos.longitude,'alt':pos.altitude,'timestamp':DateTime.now().toIso8601String(),'speed':pos.speed*3.6,'accuracy':pos.accuracy});
    emit(s.copyWith(distanceKm:newDist,avgPaceMinPerKm:newDist>0?(s.elapsedSeconds/60)/newDist:null,elevationGainM:_totalElevGain,calories:cals,gpsAccuracy:pos.accuracy,routePoints:[...s.routePoints,newPt],currentPosition:pos));
    final km=newDist.floor();
    if(km>0 && !_announcedKm.contains(km)) { _announcedKm.add(km); await _tts.speak('$km kilometer.'); }
  }

  double _haversine(double lat1,double lng1,double lat2,double lng2) {
    const R=6371.0; final dLat=(lat2-lat1)*math.pi/180; final dLng=(lng2-lng1)*math.pi/180;
    final a=math.sin(dLat/2)*math.sin(dLat/2)+math.cos(lat1*math.pi/180)*math.cos(lat2*math.pi/180)*math.sin(dLng/2)*math.sin(dLng/2);
    return R*2*math.atan2(math.sqrt(a),math.sqrt(1-a));
  }

  double _getMets(String t) { switch(t) { case 'running': return 8.0; case 'walking': return 3.5; case 'cycling': return 8.0; case 'hiking': return 6.0; case 'hiit': return 10.0; case 'gym_cardio': return 6.0; default: return 6.0; } }

  @override Future<void> close() { _timer?.cancel(); _posSub?.cancel(); _tts.stop(); return super.close(); }
}
