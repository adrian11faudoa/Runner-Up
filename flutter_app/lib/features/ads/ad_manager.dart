import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../core/config/app_config.dart';

class AdManager {
  static final AdManager _i = AdManager._();
  factory AdManager() => _i;
  AdManager._();

  bool _isWorkoutActive = false;
  DateTime? _lastInterstitialTime;
  static const _cooldownMin = 5;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  Future<void> initializeConsent() async {
    final params = ConsentRequestParameters();
    ConsentInformation.instance.requestConsentInfoUpdate(params, () async {
      if (await ConsentInformation.instance.isConsentFormAvailable()) {
        ConsentForm.loadConsentForm((form) async {
          final status = await ConsentInformation.instance.getConsentStatus();
          if (status == ConsentStatus.required) form.show((_) {});
        }, (_) {});
      }
    }, (_) {});
  }

  void onWorkoutStarted() { _isWorkoutActive = true; _interstitialAd?.dispose(); _interstitialAd = null; }
  void onWorkoutEnded() { _isWorkoutActive = false; _preloadInterstitial(); _preloadRewarded(); }

  Future<void> _preloadInterstitial() async {
    if (_isWorkoutActive) return;
    await InterstitialAd.load(adUnitId: AppConfig.admobInterstitialAdUnitId, request: const AdRequest(), adLoadCallback: InterstitialAdLoadCallback(onAdLoaded: (ad) { _interstitialAd = ad; ad.setImmersiveMode(true); }, onAdFailedToLoad: (_) {}));
  }

  Future<bool> showWorkoutCompletionInterstitial(BuildContext context) async {
    if (_isWorkoutActive || _interstitialAd == null) return false;
    if (_lastInterstitialTime != null && DateTime.now().difference(_lastInterstitialTime!).inMinutes < _cooldownMin) return false;
    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(onAdShowedFullScreenContent: (_) => _lastInterstitialTime = DateTime.now(), onAdDismissedFullScreenContent: (ad) { ad.dispose(); _interstitialAd = null; _preloadInterstitial(); }, onAdFailedToShowFullScreenContent: (ad, _) { ad.dispose(); _interstitialAd = null; });
    await _interstitialAd!.show(); return true;
  }

  Future<void> _preloadRewarded() async {
    if (_isWorkoutActive) return;
    await RewardedAd.load(adUnitId: AppConfig.admobRewardedAdUnitId, request: const AdRequest(), rewardedAdLoadCallback: RewardedAdLoadCallback(onAdLoaded: (ad) => _rewardedAd = ad, onAdFailedToLoad: (_) {}));
  }

  Future<bool> showRewardedForInsight(BuildContext context, {required VoidCallback onRewarded}) async {
    if (_isWorkoutActive) return false;
    if (_rewardedAd == null) { await _preloadRewarded(); if (_rewardedAd == null) return false; }
    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(onAdDismissedFullScreenContent: (ad) { ad.dispose(); _rewardedAd = null; _preloadRewarded(); });
    await _rewardedAd!.show(onUserEarnedReward: (_, __) => onRewarded()); return true;
  }

  void dispose() { _interstitialAd?.dispose(); _rewardedAd?.dispose(); }
}

class RunnerUpBannerAd extends StatefulWidget {
  const RunnerUpBannerAd({super.key});
  @override State<RunnerUpBannerAd> createState() => _RunnerUpBannerAdState();
}

class _RunnerUpBannerAdState extends State<RunnerUpBannerAd> {
  BannerAd? _ad; bool _loaded = false;
  @override void initState() { super.initState(); _ad = BannerAd(adUnitId: AppConfig.admobBannerAdUnitId, size: AdSize.banner, request: const AdRequest(), listener: BannerAdListener(onAdLoaded: (_) => setState(() => _loaded = true), onAdFailedToLoad: (ad, _) { ad.dispose(); setState(() => _loaded = false); }))..load(); }
  @override void dispose() { _ad?.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    if (!_loaded || _ad == null) return const SizedBox.shrink();
    return Container(alignment: Alignment.center, width: _ad!.size.width.toDouble(), height: _ad!.size.height.toDouble(), child: AdWidget(ad: _ad!));
  }
}
