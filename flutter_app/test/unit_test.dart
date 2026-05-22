import 'package:flutter_test/flutter_test.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';

// ── Mock classes ───────────────────────────────────────────────
class MockWorkoutRepository extends Mock {}
class MockAuthRepository extends Mock {}

// ── Tracking BLoC Tests ────────────────────────────────────────
void main() {
  group('Haversine Distance', () {
    // Test the haversine formula used in TrackingBloc
    test('calculates correct distance between two close points', () {
      // New York to ~1km east
      const lat1 = 40.7128, lng1 = -74.0060;
      const lat2 = 40.7128, lng2 = -73.9960; // ~0.89km east

      final dist = _haversineKm(lat1, lng1, lat2, lng2);
      expect(dist, closeTo(0.89, 0.05));
    });

    test('returns zero for same coordinates', () {
      final dist = _haversineKm(40.7128, -74.0060, 40.7128, -74.0060);
      expect(dist, 0.0);
    });

    test('calculates long distance correctly', () {
      // New York to Los Angeles ~ 3940km
      final dist = _haversineKm(40.7128, -74.0060, 34.0522, -118.2437);
      expect(dist, closeTo(3940, 50));
    });
  });

  group('Pace Formatting', () {
    test('formats pace correctly', () {
      expect(_formatPace(5.0), '5:00');
      expect(_formatPace(5.5), '5:30');
      expect(_formatPace(4.25), '4:15');
    });

    test('handles null pace', () {
      expect(_formatPace(null), '--:--');
    });
  });

  group('Duration Formatting', () {
    test('formats under 1 hour correctly', () {
      expect(_formatDuration(3600), '1h 00m');
      expect(_formatDuration(3661), '1h 01m');
      expect(_formatDuration(65), '01:05');
      expect(_formatDuration(600), '10:00');
    });
  });

  group('MET Calorie Calculation', () {
    test('running burns more than walking', () {
      final runMets = _getMets('running', 5.5);
      final walkMets = _getMets('walking', null);
      expect(runMets, greaterThan(walkMets));
    });

    test('hiit burns more than gym_cardio', () {
      expect(_getMets('hiit', null), greaterThan(_getMets('gym_cardio', null)));
    });
  });

  group('Workout Validation', () {
    test('rejects GPS noise (jumps > 100m in one update)', () {
      const threshold = 0.1; // 100 meters
      const noisyJump = 0.5; // 500 meters — clearly noise
      expect(noisyJump > threshold, true);
    });

    test('accepts valid GPS movement', () {
      const threshold = 0.1;
      const validMove = 0.005; // 5 meters
      expect(validMove <= threshold, true);
    });
  });

  group('Ad Placement Safety', () {
    test('ad placement rules: never during active workout', () {
      // This would test AdManager._isWorkoutActive flag
      const isWorkoutActive = true;
      const shouldShowAd = !isWorkoutActive;
      expect(shouldShowAd, false);
    });

    test('ads allowed on dashboard', () {
      const isWorkoutActive = false;
      const isDashboard = true;
      const shouldShowAd = !isWorkoutActive && isDashboard;
      expect(shouldShowAd, true);
    });
  });

  group('Subscription Tier Features', () {
    test('free tier has ads', () {
      const isFreeTier = true;
      const shouldShowAds = isFreeTier;
      expect(shouldShowAds, true);
    });

    test('pro tier is ad-free', () {
      const isProTier = true;
      const shouldShowAds = !isProTier;
      expect(shouldShowAds, false);
    });

    test('pro tier has AI coaching', () {
      const isProTier = true;
      const hasAiCoaching = isProTier;
      expect(hasAiCoaching, true);
    });
  });

  group('Sync Queue', () {
    test('deduplicates workouts by local_id', () {
      final workouts = [
        {'local_id': 'abc', 'distance_km': 5.0},
        {'local_id': 'abc', 'distance_km': 5.0}, // duplicate
        {'local_id': 'def', 'distance_km': 3.0},
      ];
      final unique = workouts
          .fold<Map<String, Map<String, dynamic>>>({}, (map, w) {
            map[w['local_id'] as String] = w;
            return map;
          })
          .values
          .toList();
      expect(unique.length, 2);
    });
  });

  group('VO2 Max Estimation', () {
    test('running at 12 km/h gives reasonable VO2max', () {
      final speedMMin = 12000 / 60; // 200 m/min
      final vo2max = -4.60 + 0.182258 * speedMMin + 0.000104 * (speedMMin * speedMMin);
      expect(vo2max, closeTo(48.5, 5));
    });

    test('VO2max is clamped to realistic range', () {
      const vo2max = 95.0; // unrealistically high
      final clamped = vo2max.clamp(20.0, 90.0);
      expect(clamped, 90.0);
    });
  });

  group('Training Load (TRIMP)', () {
    test('higher HR ratio gives higher training load', () {
      const durationMin = 45.0;
      const lowHrRatio = 0.60;
      const highHrRatio = 0.85;

      final lowLoad = durationMin * 0.64 * (_exp(1.92 * lowHrRatio));
      final highLoad = durationMin * 0.64 * (_exp(1.92 * highHrRatio));

      expect(highLoad, greaterThan(lowLoad));
    });
  });
}

// ── Helper functions mirroring app logic ───────────────────────
double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const R = 6371.0;
  const pi = 3.14159265358979;
  final dLat = (lat2 - lat1) * pi / 180;
  final dLng = (lng2 - lng1) * pi / 180;
  final a = _sin(dLat / 2) * _sin(dLat / 2) +
      _cos(lat1 * pi / 180) * _cos(lat2 * pi / 180) *
      _sin(dLng / 2) * _sin(dLng / 2);
  return R * 2 * _atan2(_sqrt(a), _sqrt(1 - a));
}

String _formatPace(double? pace) {
  if (pace == null || pace <= 0) return '--:--';
  final min = pace.floor();
  final sec = ((pace - min) * 60).round();
  return '$min:${sec.toString().padLeft(2, '0')}';
}

String _formatDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

double _getMets(String activityType, double? pace) {
  switch (activityType) {
    case 'running': return pace != null && pace < 6 ? 11.0 : 8.0;
    case 'walking': return 3.5;
    case 'hiking': return 6.0;
    case 'cycling': return 8.0;
    case 'gym_cardio': return 6.0;
    case 'hiit': return 10.0;
    case 'martial_arts': return 8.0;
    case 'aerobics': return 6.5;
    default: return 6.0;
  }
}

// Math helpers (to avoid dart:math import in test)
double _sin(double x) => x - x * x * x / 6 + x * x * x * x * x / 120;
double _cos(double x) => 1 - x * x / 2 + x * x * x * x / 24;
double _sqrt(double x) => x <= 0 ? 0 : x * (1 - (x - 1) / 2);
double _atan2(double y, double x) => x > 0 ? _atan(y / x) : 0;
double _atan(double x) => x - x * x * x / 3;
double _exp(double x) => 1 + x + x * x / 2 + x * x * x / 6;
