import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../core/network/api_client.dart';

abstract class SubscriptionEvent extends Equatable { @override List<Object?> get props => []; }
class SubscriptionLoad extends SubscriptionEvent {}
class SubscriptionPurchased extends SubscriptionEvent { final String tier; SubscriptionPurchased({required this.tier}); @override List<Object?> get props => [tier]; }
class SubscriptionCancelled extends SubscriptionEvent {}

abstract class SubscriptionState extends Equatable { @override List<Object?> get props => []; }
class SubscriptionInitial extends SubscriptionState {}
class SubscriptionLoading extends SubscriptionState {}
class SubscriptionLoaded extends SubscriptionState {
  final String tier; final bool isPremium; final Map<String,dynamic> features; final Map<String,dynamic>? subscription;
  const SubscriptionLoaded({required this.tier,required this.isPremium,required this.features,this.subscription});
  @override List<Object?> get props => [tier,isPremium];
}
class SubscriptionSuccess extends SubscriptionState {}
class SubscriptionError extends SubscriptionState { final String message; SubscriptionError(this.message); @override List<Object?> get props => [message]; }

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  final RunnerUpApiClient _api;
  SubscriptionBloc(this._api) : super(SubscriptionInitial()) {
    on<SubscriptionLoad>(_onLoad);
    on<SubscriptionPurchased>(_onPurchased);
    on<SubscriptionCancelled>(_onCancelled);
  }
  Future<void> _onLoad(SubscriptionLoad e, Emitter emit) async {
    emit(SubscriptionLoading());
    try {
      final d = await _api.getSubscriptionStatus();
      emit(SubscriptionLoaded(tier:d['tier'] as String?? 'free',isPremium:d['is_premium']==true,features:(d['features'] as Map<String,dynamic>?)??{},subscription:d['subscription'] as Map<String,dynamic>?));
    } catch(_) { emit(SubscriptionLoaded(tier:'free',isPremium:false,features:{})); }
  }
  Future<void> _onPurchased(SubscriptionPurchased e, Emitter emit) async { emit(SubscriptionSuccess()); add(SubscriptionLoad()); }
  Future<void> _onCancelled(SubscriptionCancelled e, Emitter emit) async { add(SubscriptionLoad()); }
}
