import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/di/injection.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/config/app_config.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/subscription/bloc/subscription_bloc.dart';
import 'features/ads/ad_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  await Hive.initFlutter();
  await MobileAds.instance.initialize();
  Stripe.publishableKey = AppConfig.stripePublishableKey;
  await Stripe.instance.applySettings();
  await configureDependencies();
  await GetIt.I<AdManager>().initializeConsent();
  runApp(const RunnerUpApp());
}

class RunnerUpApp extends StatelessWidget {
  const RunnerUpApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => GetIt.I<AuthBloc>()..add(AuthCheckRequested())),
        BlocProvider(create: (_) => GetIt.I<SubscriptionBloc>()..add(SubscriptionLoad())),
      ],
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, authState) => MaterialApp.router(
          title: 'Runner Up',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.system,
          routerConfig: AppRouter.router(authState),
        ),
      ),
    );
  }
}
