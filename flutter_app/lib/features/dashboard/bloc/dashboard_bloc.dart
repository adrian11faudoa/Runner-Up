import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../core/network/api_client.dart';

abstract class DashboardEvent extends Equatable { @override List<Object?> get props => []; }
class DashboardLoad extends DashboardEvent {}
class DashboardRefresh extends DashboardEvent {}

abstract class DashboardState extends Equatable { @override List<Object?> get props => []; }
class DashboardInitial extends DashboardState {}
class DashboardLoading extends DashboardState {}
class DashboardLoaded extends DashboardState {
  final String displayName;
  final int weekWorkouts, monthWorkouts, streakDays;
  final double weekDistanceKm, monthDistanceKm;
  final List<Map<String,dynamic>> recentWorkouts, recentAchievements;
  const DashboardLoaded({required this.displayName,required this.weekWorkouts,required this.weekDistanceKm,required this.monthWorkouts,required this.monthDistanceKm,required this.streakDays,required this.recentWorkouts,required this.recentAchievements});
  @override List<Object?> get props => [displayName,weekWorkouts,streakDays];
}
class DashboardError extends DashboardState {
  final String message; DashboardError(this.message);
  @override List<Object?> get props => [message];
}

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final RunnerUpApiClient _api;
  DashboardBloc(this._api) : super(DashboardInitial()) {
    on<DashboardLoad>(_onLoad);
    on<DashboardRefresh>(_onLoad);
  }
  Future<void> _onLoad(DashboardEvent e, Emitter emit) async {
    emit(DashboardLoading());
    try {
      final results = await Future.wait([_api.getSummary(), _api.getWorkouts(limit: 5)]);
      final s = results[0] as Map<String,dynamic>;
      final ws = results[1] as List<dynamic>;
      final week = (s['this_week'] as Map<String,dynamic>?) ?? {};
      final month = (s['this_month'] as Map<String,dynamic>?) ?? {};
      emit(DashboardLoaded(displayName:'Athlete',weekWorkouts:(week['workouts'] as num?)?.toInt()??0,weekDistanceKm:(week['distance_km'] as num?)?.toDouble()??0,monthWorkouts:(month['workouts'] as num?)?.toInt()??0,monthDistanceKm:(month['distance_km'] as num?)?.toDouble()??0,streakDays:(s['streak_days'] as num?)?.toInt()??0,recentWorkouts:ws.cast<Map<String,dynamic>>(),recentAchievements:const []));
    } catch(ex) { emit(DashboardError(ex.toString())); }
  }
}
