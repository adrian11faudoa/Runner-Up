# FitFlow AdMob Integration Guide

## Overview

FitFlow uses Google AdMob for monetization of free-tier users. Ads are integrated in a way that
**never interrupts active workouts** and provides a premium, non-intrusive experience.

---

## Step 1: Create AdMob Account & App

1. Go to [admob.google.com](https://admob.google.com) and sign in
2. Click **Apps → Add App**
3. Select platform (Android/iOS)
4. Enter app name: **FitFlow**
5. Note your **App ID** (format: `ca-app-pub-XXXXXXXX~XXXXXXXXXX`)

---

## Step 2: Create Ad Units

Create the following ad units in AdMob dashboard:

| Ad Unit Name | Format | Placement |
|---|---|---|
| FitFlow - Dashboard Banner | Banner (320×50) | Dashboard screen |
| FitFlow - History Banner | Banner (320×50) | History screen |
| FitFlow - Stats Banner | Banner (320×50) | Analytics screen |
| FitFlow - Workout Complete | Interstitial | Workout completion only |
| FitFlow - Premium Insights | Rewarded | Premium insight gate |
| FitFlow - Activity Feed Native | Native Advanced | Social feed |

---

## Step 3: Configure App IDs

### Android — `android/app/src/main/AndroidManifest.xml`

```xml
<manifest>
  <application>
    <!-- AdMob App ID -->
    <meta-data
      android:name="com.google.android.gms.ads.APPLICATION_ID"
      android:value="ca-app-pub-XXXXXXXXXXXXXXXX~XXXXXXXXXX"/>
    
    <!-- Required for Google UMP (GDPR consent) -->
    <meta-data
      android:name="com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT"
      android:value="true"/>
  </application>
  
  <!-- Required permissions -->
  <uses-permission android:name="android.permission.INTERNET"/>
  <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
</manifest>
```

### iOS — `ios/Runner/Info.plist`

```xml
<dict>
  <!-- AdMob App ID -->
  <key>GADApplicationIdentifier</key>
  <string>ca-app-pub-XXXXXXXXXXXXXXXX~XXXXXXXXXX</string>
  
  <!-- SKAdNetwork IDs for iOS 14+ -->
  <key>SKAdNetworkItems</key>
  <array>
    <dict>
      <key>SKAdNetworkIdentifier</key>
      <string>cstr6suwn9.skadnetwork</string>
    </dict>
    <!-- Add more SKAdNetwork IDs from AdMob dashboard -->
  </array>
  
  <!-- App Tracking Transparency (iOS 14+) -->
  <key>NSUserTrackingUsageDescription</key>
  <string>FitFlow would like to show you relevant ads. This helps keep the app free.</string>
</dict>
```

---

## Step 4: Update Ad Unit IDs in Flutter

Edit `flutter_app/lib/core/config/app_config.dart`:

```dart
// Replace test IDs with your real AdMob ad unit IDs:
static const String _androidBannerAdUnitId = 'ca-app-pub-XXXX/XXXX';
static const String _androidInterstitialAdUnitId = 'ca-app-pub-XXXX/XXXX';
static const String _androidRewardedAdUnitId = 'ca-app-pub-XXXX/XXXX';
static const String _androidNativeAdUnitId = 'ca-app-pub-XXXX/XXXX';

// iOS IDs:
static const String _iosBannerAdUnitId = 'ca-app-pub-XXXX/XXXX';
static const String _iosInterstitialAdUnitId = 'ca-app-pub-XXXX/XXXX';
static const String _iosRewardedAdUnitId = 'ca-app-pub-XXXX/XXXX';
static const String _iosNativeAdUnitId = 'ca-app-pub-XXXX/XXXX';
```

---

## Step 5: GDPR Consent (UMP SDK)

FitFlow uses Google's User Messaging Platform (UMP) for GDPR-compliant consent.

The consent flow is initialized in `AdManager.initializeConsent()` which is called in `main.dart`.

For EEA users:
1. On first launch, UMP shows a consent form
2. Users choose: **Accept all**, **Manage options**, or **Reject**
3. AdMob respects the consent choices automatically
4. Users can change consent at any time in **Settings → Privacy**

For CCPA (California):
- Add a "Do Not Sell My Personal Information" link in Settings
- Set `npa=1` tag if user opts out:

```dart
final extras = <String, String>{"npa": "1"};
final request = AdRequest(extras: extras);
```

---

## Ad Placement Rules (STRICTLY ENFORCED)

```
✅ ALLOWED                          ❌ NEVER
─────────────────────────────────   ──────────────────────────────
Dashboard (banner)                  During active workout
History page (banner + native)      Live workout screen
Statistics page (banner)            Lock-screen controls
Workout completion (interstitial)   Mid-workout pause screen
Premium insight gate (rewarded)     Any safety-critical moment
Social feed (native)
```

These rules are enforced in code via `AdManager._isWorkoutActive`.

---

## Ad Frequency Caps

| Ad Type | Max Frequency |
|---|---|
| Banner | Refreshes every 60 seconds |
| Interstitial | Max 1 per 5-minute session |
| Rewarded | No hard cap (user-initiated) |
| Native | 1 per scroll page (social feed) |

---

## Revenue Optimization Tips

1. **Mediation**: Add other networks (Meta Audience Network, AppLovin) via AdMob mediation for higher CPMs
2. **App Open Ads**: Show when user returns to app from background (but not from workout)
3. **Rewarded Interstitial**: Less intrusive than regular interstitial for workout completion
4. **User Segments**: Higher CPM for users in US/UK/AU/CA — these are your highest-value free users
5. **Smart Segmentation**: Track free vs. premium conversion rate by ad exposure frequency

---

## Testing

During development, always use test Ad Unit IDs (already set as defaults).

Enable test device:
```dart
MobileAds.instance.updateRequestConfiguration(
  RequestConfiguration(testDeviceIds: ['YOUR_DEVICE_HASH'])
);
```

Get device hash from Logcat:
```
I/Ads: Use RequestConfiguration.Builder.setTestDeviceIds(Arrays.asList("YOUR_DEVICE_HASH"))
```

---

## Expected Revenue (Rough Estimates)

| User Count | Avg DAU | Est. Monthly Ad Revenue |
|---|---|---|
| 1,000 MAU | 200 DAU | $50–150 |
| 10,000 MAU | 2,000 DAU | $500–1,500 |
| 100,000 MAU | 20,000 DAU | $5,000–15,000 |
| 1,000,000 MAU | 200,000 DAU | $50,000–150,000 |

*Estimates based on $0.50–1.50 eCPM for fitness apps in Tier 1 markets.*

Subscription revenue at 3% conversion adds ~$0.30/MAU/month additional.
