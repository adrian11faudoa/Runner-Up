/// FitFlow App Configuration
/// 
/// All environment-specific values are injected at build time
/// via --dart-define flags in flutter build / flutter run

class AppConfig {
  AppConfig._();

  // ── API ───────────────────────────────────────────────────────
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/v1', // Android emulator localhost
  );

  // ── Stripe ────────────────────────────────────────────────────
  static const String stripePublishableKey = String.fromEnvironment(
    'STRIPE_PK',
    defaultValue: 'pk_test_51...', // Test key
  );

  // ── AdMob IDs ─────────────────────────────────────────────────
  // Replace with real IDs from AdMob dashboard before publishing

  // Android
  static const String _androidBannerAdUnitId =
      String.fromEnvironment('ADMOB_BANNER_ID',
          defaultValue: 'ca-app-pub-3940256099942544/6300978111'); // Test

  static const String _androidInterstitialAdUnitId =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ID',
          defaultValue: 'ca-app-pub-3940256099942544/1033173712'); // Test

  static const String _androidRewardedAdUnitId =
      String.fromEnvironment('ADMOB_REWARDED_ID',
          defaultValue: 'ca-app-pub-3940256099942544/5224354917'); // Test

  static const String _androidNativeAdUnitId =
      String.fromEnvironment('ADMOB_NATIVE_ID',
          defaultValue: 'ca-app-pub-3940256099942544/2247696110'); // Test

  // iOS (add your real iOS IDs here)
  static const String _iosBannerAdUnitId =
      'ca-app-pub-3940256099942544/2934735716'; // Test
  static const String _iosInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/4411468910'; // Test
  static const String _iosRewardedAdUnitId =
      'ca-app-pub-3940256099942544/1712485313'; // Test
  static const String _iosNativeAdUnitId =
      'ca-app-pub-3940256099942544/3986624511'; // Test

  static bool get _isIOS {
    return const bool.fromEnvironment('dart.library.io') &&
        !const bool.fromEnvironment('dart.library.html');
  }

  static String get admobBannerAdUnitId =>
      _isIOS ? _iosBannerAdUnitId : _androidBannerAdUnitId;

  static String get admobInterstitialAdUnitId =>
      _isIOS ? _iosInterstitialAdUnitId : _androidInterstitialAdUnitId;

  static String get admobRewardedAdUnitId =>
      _isIOS ? _iosRewardedAdUnitId : _androidRewardedAdUnitId;

  static String get admobNativeAdUnitId =>
      _isIOS ? _iosNativeAdUnitId : _androidNativeAdUnitId;

  // ── AdMob App IDs (put in AndroidManifest.xml and Info.plist) ─
  // Android: <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID"
  //            android:value="ca-app-pub-3940256099942544~3347511713"/>
  // iOS: GADApplicationIdentifier = ca-app-pub-3940256099942544~1458002511

  // ── Feature Flags ─────────────────────────────────────────────
  static const bool enableVoiceCoaching = true;
  static const bool enableAutoPause = true;
  static const bool enableBackgroundTracking = true;
  static const bool enableHealthConnect = true; // Android Health Connect
  static const bool enableAppleHealth = true;   // iOS HealthKit

  // ── Analytics ─────────────────────────────────────────────────
  static const bool enableCrashReporting = bool.fromEnvironment(
    'ENABLE_CRASH_REPORTING',
    defaultValue: true,
  );
  static const bool enableAnalytics = bool.fromEnvironment(
    'ENABLE_ANALYTICS',
    defaultValue: true,
  );

  // ── Limits (Free tier) ────────────────────────────────────────
  static const int freeMaxWorkoutHistory = 50;
  static const int freeMaxCloudBackups = 50;

  // ── GPS Settings ──────────────────────────────────────────────
  static const int gpsMinDistanceFilterMeters = 5;
  static const int gpsUpdateIntervalMs = 1000;
  static const double gpsNoiseTresholdKm = 0.1; // Filter jumps > 100m

  // ── Voice Coaching Intervals ──────────────────────────────────
  static const int voiceKmAnnouncement = 1;       // Every 1km
  static const int voiceTimeAnnouncementMin = 5;  // Every 5 min
}
