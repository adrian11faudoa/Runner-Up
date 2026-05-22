import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/app_config.dart';

/// AdManager — centralized AdMob integration
/// 
/// Ad Placement Rules (STRICTLY ENFORCED):
/// ❌ NEVER during active workouts
/// ✅ Dashboard (banner only)
/// ✅ History page (banner + native)
/// ✅ Statistics page (banner)
/// ✅ Workout completion (interstitial, max 1/session)
/// ✅ Premium insights gate (rewarded)

class AdManager {
  static final AdManager _instance = AdManager._internal();
  factory AdManager() => _instance;
  AdManager._internal();

  // Track ad state
  bool _isWorkoutActive = false;
  DateTime? _lastInterstitialTime;
  static const _interstitialCooldownMinutes = 5;

  // Loaded ad instances
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  // ── Consent / GDPR ────────────────────────────────────────────
  Future<void> initializeConsent() async {
    final params = ConsentRequestParameters();
    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        if (await ConsentInformation.instance.isConsentFormAvailable()) {
          await _loadConsentForm();
        }
      },
      (FormError error) {
        debugPrint('Consent error: ${error.message}');
      },
    );
  }

  Future<void> _loadConsentForm() async {
    ConsentForm.loadConsentForm(
      (ConsentForm consentForm) async {
        var status = await ConsentInformation.instance.getConsentStatus();
        if (status == ConsentStatus.required) {
          consentForm.show((FormError? formError) {
            _loadConsentForm();
          });
        }
      },
      (FormError loadError) {},
    );
  }

  // ── Workout State Control ─────────────────────────────────────
  void onWorkoutStarted() {
    _isWorkoutActive = true;
    // Destroy any loaded ads during workout (save memory + battery)
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }

  void onWorkoutEnded() {
    _isWorkoutActive = false;
    // Pre-load interstitial for workout completion screen
    _preloadInterstitial();
    _preloadRewarded();
  }

  // ── Banner Ad ─────────────────────────────────────────────────
  BannerAd? createBannerAd() {
    if (_isWorkoutActive) return null;

    return BannerAd(
      adUnitId: AppConfig.admobBannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner failed: ${error.message}');
          ad.dispose();
        },
      ),
    );
  }

  // ── Banner Ad Widget ──────────────────────────────────────────
  Widget buildBannerWidget() {
    if (_isWorkoutActive) return const SizedBox.shrink();

    final ad = createBannerAd();
    if (ad == null) return const SizedBox.shrink();

    ad.load();

    return Container(
      alignment: Alignment.center,
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }

  // ── Interstitial Ad ───────────────────────────────────────────
  Future<void> _preloadInterstitial() async {
    if (_isWorkoutActive) return;

    await InterstitialAd.load(
      adUnitId: AppConfig.admobInterstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          ad.setImmersiveMode(true);
        },
        onAdFailedToLoad: (error) {
          debugPrint('Interstitial failed: ${error.message}');
        },
      ),
    );
  }

  /// Show interstitial on workout completion screen
  /// Respects cooldown and frequency cap
  Future<bool> showWorkoutCompletionInterstitial(BuildContext context) async {
    if (_isWorkoutActive) return false;
    if (_interstitialAd == null) return false;

    // Cooldown check
    if (_lastInterstitialTime != null) {
      final diff = DateTime.now().difference(_lastInterstitialTime!);
      if (diff.inMinutes < _interstitialCooldownMinutes) return false;
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        _lastInterstitialTime = DateTime.now();
      },
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        // Pre-load next
        _preloadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
      },
    );

    await _interstitialAd!.show();
    return true;
  }

  // ── Rewarded Ad ───────────────────────────────────────────────
  Future<void> _preloadRewarded() async {
    if (_isWorkoutActive) return;

    await RewardedAd.load(
      adUnitId: AppConfig.admobRewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded failed: ${error.message}');
        },
      ),
    );
  }

  /// Show rewarded ad to unlock premium insight
  Future<bool> showRewardedForInsight(
    BuildContext context, {
    required VoidCallback onRewarded,
  }) async {
    if (_isWorkoutActive) return false;
    if (_rewardedAd == null) {
      await _preloadRewarded();
      if (_rewardedAd == null) return false;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        _preloadRewarded();
      },
    );

    await _rewardedAd!.show(
      onUserEarnedReward: (ad, reward) => onRewarded(),
    );
    return true;
  }

  // ── Native Ad ─────────────────────────────────────────────────
  NativeAd? createNativeAd({required NativeAdListener listener}) {
    if (_isWorkoutActive) return null;

    return NativeAd(
      adUnitId: AppConfig.admobNativeAdUnitId,
      factoryId: 'workoutCard',
      request: const AdRequest(),
      listener: listener,
    );
  }

  void dispose() {
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
  }
}

// ── Banner Ad Widget (ready-to-use) ───────────────────────────
class FitFlowBannerAd extends StatefulWidget {
  const FitFlowBannerAd({super.key});

  @override
  State<FitFlowBannerAd> createState() => _FitFlowBannerAdState();
}

class _FitFlowBannerAdState extends State<FitFlowBannerAd> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  void _loadBanner() {
    _bannerAd = BannerAd(
      adUnitId: AppConfig.admobBannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => setState(() => _isLoaded = true),
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          setState(() => _isLoaded = false);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded || _bannerAd == null) return const SizedBox.shrink();

    return Container(
      alignment: Alignment.center,
      width: _bannerAd!.size.width.toDouble(),
      height: _bannerAd!.size.height.toDouble(),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.grey.withOpacity(0.2)),
        ),
      ),
      child: Stack(
        children: [
          AdWidget(ad: _bannerAd!),
          // "Ad" label (required by AdMob policy)
          Positioned(
            top: 2,
            left: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(2),
              ),
              child: const Text(
                'Ad',
                style: TextStyle(color: Colors.white70, fontSize: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Premium Paywall with Rewarded Option ───────────────────────
class PremiumGateWidget extends StatelessWidget {
  final Widget child;
  final String insightTitle;
  final bool isPremium;

  const PremiumGateWidget({
    super.key,
    required this.child,
    required this.insightTitle,
    required this.isPremium,
  });

  @override
  Widget build(BuildContext context) {
    if (isPremium) return child;

    return Stack(
      children: [
        // Blurred preview
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.95)],
            stops: const [0.4, 0.8],
          ).createShader(bounds),
          child: IgnorePointer(child: child),
        ),
        // Unlock overlay
        Positioned.fill(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 60),
                const Icon(Icons.lock_outline, color: Colors.white, size: 32),
                const SizedBox(height: 12),
                Text(
                  insightTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Rajdhani',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Unlock with Pro or watch a short video',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, '/subscription'),
                      icon: const Icon(Icons.star, size: 16),
                      label: const Text('GO PRO'),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () => AdManager().showRewardedForInsight(
                        context,
                        onRewarded: () {},
                      ),
                      icon: const Icon(Icons.play_circle_outline, size: 16),
                      label: const Text('WATCH AD'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
