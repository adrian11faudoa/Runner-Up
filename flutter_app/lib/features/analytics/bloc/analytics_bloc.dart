import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../core/network/api_client.dart';

abstract class AnalyticsEvent extends Equatable { @override List<Object?> get props => []; }
class AnalyticsLoad extends AnalyticsEvent {}
class AnalyticsChangePeriod extends AnalyticsEvent { final String period; AnalyticsChangePeriod(this.period); @override List<Object?> get props => [period]; }

abstract class AnalyticsState extends Equatable { @override List<Object?> get props => []; }
class AnalyticsInitial extends AnalyticsState {}
class AnalyticsLoading extends AnalyticsState {}
class AnalyticsLoaded extends AnalyticsState {
  final Map<String,dynamic> summary, trends; final String period;
  const AnalyticsLoaded({required this.summary,required this.trends,this.period='month'});
  @override List<Object?> get props => [summary,trends,period];
}
class AnalyticsError extends AnalyticsState { final String message; AnalyticsError(this.message); @override List<Object?> get props => [message]; }

class AnalyticsBloc extends Bloc<AnalyticsEvent, AnalyticsState> {
  final RunnerUpApiClient _api; String _period = 'month';
  AnalyticsBloc(this._api) : super(AnalyticsInitial()) { on<AnalyticsLoad>(_onLoad); on<AnalyticsChangePeriod>(_onPeriod); }
  Future<void> _onLoad(AnalyticsLoad e, Emitter emit) async {
    emit(AnalyticsLoading());
    try {
      final r = await Future.wait([_api.getSummary(), _api.getTrends(_period)]);
      emit(AnalyticsLoaded(summary:r[0] as Map<String,dynamic>,trends:r[1] as Map<String,dynamic>,period:_period));
    } catch(ex) { emit(AnalyticsError(ex.toString())); }
  }
  Future<void> _onPeriod(AnalyticsChangePeriod e, Emitter emit) async { _period=e.period; add(AnalyticsLoad()); }
}
