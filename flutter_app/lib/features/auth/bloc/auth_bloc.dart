import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/network/api_client.dart';

abstract class AuthEvent extends Equatable { @override List<Object?> get props => []; }
class AuthCheckRequested extends AuthEvent {}
class AuthLoginRequested extends AuthEvent {
  final String email, password;
  AuthLoginRequested(this.email, this.password);
  @override List<Object?> get props => [email, password];
}
class AuthGoogleLogin extends AuthEvent { final String idToken; AuthGoogleLogin(this.idToken); }
class AuthLoggedOut extends AuthEvent {}

abstract class AuthState extends Equatable { @override List<Object?> get props => []; }
class AuthInitial extends AuthState {}
class AuthLoading extends AuthState {}
class AuthAuthenticated extends AuthState {
  final Map<String, dynamic> user;
  AuthAuthenticated(this.user);
  @override List<Object?> get props => [user];
}
class AuthUnauthenticated extends AuthState {}
class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
  @override List<Object?> get props => [message];
}

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final RunnerUpApiClient _api;
  final _storage = const FlutterSecureStorage();

  AuthBloc(this._api) : super(AuthInitial()) {
    on<AuthCheckRequested>(_onCheck);
    on<AuthLoginRequested>(_onLogin);
    on<AuthGoogleLogin>(_onGoogle);
    on<AuthLoggedOut>(_onLogout);
  }

  Future<void> _onCheck(AuthCheckRequested e, Emitter emit) async {
    emit(AuthLoading());
    final token = await _storage.read(key: 'access_token');
    token != null ? emit(AuthAuthenticated({"token": token})) : emit(AuthUnauthenticated());
  }

  Future<void> _onLogin(AuthLoginRequested e, Emitter emit) async {
    emit(AuthLoading());
    try {
      final data = await _api.login(e.email, e.password);
      emit(AuthAuthenticated(data['user'] as Map<String, dynamic>));
    } catch (ex) { emit(AuthError(ex.toString())); }
  }

  Future<void> _onGoogle(AuthGoogleLogin e, Emitter emit) async {
    emit(AuthLoading());
    try {
      final data = await _api.googleAuth(e.idToken);
      emit(AuthAuthenticated(data['user'] as Map<String, dynamic>));
    } catch (ex) { emit(AuthError(ex.toString())); }
  }

  Future<void> _onLogout(AuthLoggedOut e, Emitter emit) async {
    await _api.logout();
    emit(AuthUnauthenticated());
  }
}
