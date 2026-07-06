import 'dart:io';
import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/v1');
  static const String cdnBaseUrl = String.fromEnvironment('CDN_BASE_URL', defaultValue: 'http://localhost:9000/runnerup-dev-media');
  static const String stripePublishableKey = String.fromEnvironment('STRIPE_PK', defaultValue: 'pk_test_placeholder');
  static String get admobBannerAdUnitId => _isIOS ? 'ca-app-pub-3940256099942544/2934735716' : const String.fromEnvironment('ADMOB_BANNER_ANDROID', defaultValue: 'ca-app-pub-3940256099942544/6300978111');
  static String get admobInterstitialAdUnitId => _isIOS ? 'ca-app-pub-3940256099942544/4411468910' : 'ca-app-pub-3940256099942544/1033173712';
  static String get admobRewardedAdUnitId => _isIOS ? 'ca-app-pub-3940256099942544/1712485313' : 'ca-app-pub-3940256099942544/5224354917';
  static bool get _isIOS => !kIsWeb && Platform.isIOS;
  static String get platform => _isIOS ? 'ios' : 'android';
  static const String appVersion = '1.0.0';
  static String deviceId = '';
  static const bool enableVoiceCoaching = true;
  static const bool enableAutoPause = true;
  static const int gpsMinDistanceFilterMeters = 5;
  static const double gpsNoiseThresholdKm = 0.1;
  static bool get isProduction => const String.fromEnvironment('ENVIRONMENT', defaultValue: 'development') == 'prod';
}
