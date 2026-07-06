import 'package:get_it/get_it.dart';
import '../network/api_client.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/dashboard/bloc/dashboard_bloc.dart';
import '../../features/subscription/bloc/subscription_bloc.dart';
import '../../features/analytics/bloc/analytics_bloc.dart';
import '../../features/tracking/bloc/tracking_bloc.dart';
import '../../features/ads/ad_manager.dart';

final GetIt sl = GetIt.instance;

Future<void> configureDependencies() async {
  sl.registerLazySingleton<RunnerUpApiClient>(() => RunnerUpApiClient());
  sl.registerLazySingleton<AdManager>(() => AdManager());
  sl.registerFactory<AuthBloc>(() => AuthBloc(sl<RunnerUpApiClient>()));
  sl.registerFactory<DashboardBloc>(() => DashboardBloc(sl<RunnerUpApiClient>()));
  sl.registerFactory<SubscriptionBloc>(() => SubscriptionBloc(sl<RunnerUpApiClient>()));
  sl.registerFactory<AnalyticsBloc>(() => AnalyticsBloc(sl<RunnerUpApiClient>()));
  sl.registerFactory<TrackingBloc>(() => TrackingBloc());
}
