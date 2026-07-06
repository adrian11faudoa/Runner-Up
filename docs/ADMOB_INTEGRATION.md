# Runner Up AdMob Integration Guide

## Step 1: Create AdMob Account & Register App
1. Go to admob.google.com
2. Apps → Add App → select platform → name it "Runner Up"
3. Note App ID: `ca-app-pub-XXXXXXXX~XXXXXXXXXX`

## Step 2: Create Ad Units (4 per platform)
| Name | Format | Placement |
|---|---|---|
| Runner Up Banner | Banner 320×50 | Dashboard/History/Stats |
| Workout Complete | Interstitial | After workout |
| Premium Insight | Rewarded | Insight unlock |
| Activity Feed | Native Advanced | Social feed |

## Step 3: Configure Android
**AndroidManifest.xml:**
```xml
<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="ca-app-pub-xxx~xxx"/>
```

## Step 4: Configure iOS
**Info.plist:**
```xml
<key>GADApplicationIdentifier</key><string>ca-app-pub-xxx~xxx</string>
<key>NSUserTrackingUsageDescription</key><string>Runner Up uses this to show relevant ads.</string>
```

## Step 5: Update Ad Unit IDs
Edit `flutter_app/lib/core/config/app_config.dart` with real ad unit IDs.

## Ad Placement Rules (STRICTLY ENFORCED)
```
✅ ALLOWED                     ❌ NEVER
──────────────────────         ──────────────────────────
Dashboard (banner)             During active workout
History (banner + native)      Live workout screen
Stats (banner)                 Workout pause screen
Workout complete (interstitial)
Social feed (native, 1/5 items)
Premium insight (rewarded)
```

`AdManager._isWorkoutActive` flag is set by `TrackingBloc`. Ads are never shown when this is true.

## Frequency Caps
| Format | Cap |
|---|---|
| Banner | Auto-refresh 60s |
| Interstitial | 1 per 5 minutes |
| Rewarded | No cap (user-initiated) |
| Native | 1 per 5 feed items |

## GDPR Consent
`AdManager.initializeConsent()` uses Google UMP SDK — called at startup in `main.dart`.

## Revenue Estimates
| Free MAU | Monthly Ad Revenue |
|---|---|
| 10,000 | $300–1,000 |
| 100,000 | $3,000–10,000 |
| 1,000,000 | $30,000–100,000 |

*$0.50–1.50 eCPM for fitness apps in Tier 1 markets.*
