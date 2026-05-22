import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/tracking/screens/live_workout_screen.dart';
import '../../features/tracking/screens/workout_summary_screen.dart';
import '../../features/history/screens/history_screen.dart';
import '../../features/analytics/screens/analytics_screen.dart';
import '../../features/challenges/screens/challenges_screen.dart';
import '../../features/social/screens/social_feed_screen.dart';
import '../../features/ai_coaching/screens/ai_coaching_screen.dart';
import '../../features/subscription/screens/subscription_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../widgets/main_shell.dart';

class AppRouter {
  static GoRouter router(AuthState authState) {
    return GoRouter(
      initialLocation: '/splash',
      redirect: (context, state) {
        final isAuthenticated = authState is AuthAuthenticated;
        final isSplash = state.matchedLocation == '/splash';
        final isAuth = state.matchedLocation.startsWith('/auth');

        if (isSplash) return null;
        if (!isAuthenticated && !isAuth) return '/auth/login';
        if (isAuthenticated && isAuth) return '/';
        return null;
      },
      routes: [
        // Splash
        GoRoute(
          path: '/splash',
          builder: (_, __) => const SplashScreen(),
        ),

        // Auth flow
        GoRoute(
          path: '/auth/login',
          builder: (_, __) => const LoginScreen(),
          routes: [
            GoRoute(
              path: 'register',
              builder: (_, __) => const RegisterScreen(),
            ),
          ],
        ),

        // Main shell with bottom nav
        ShellRoute(
          builder: (context, state, child) => MainShell(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (_, __) => const DashboardScreen(),
            ),
            GoRoute(
              path: '/history',
              builder: (_, __) => const HistoryScreen(),
            ),
            GoRoute(
              path: '/analytics',
              builder: (_, __) => const AnalyticsScreen(),
            ),
            GoRoute(
              path: '/challenges',
              builder: (_, __) => const ChallengesScreen(),
            ),
            GoRoute(
              path: '/social',
              builder: (_, __) => const SocialFeedScreen(),
            ),
          ],
        ),

        // Standalone screens (no bottom nav)
        GoRoute(
          path: '/workout/live',
          builder: (context, state) {
            final activityType = state.extra as String? ?? 'running';
            return LiveWorkoutScreen(activityType: activityType);
          },
        ),
        GoRoute(
          path: '/workout/summary',
          builder: (context, state) {
            final workout = state.extra as Map<String, dynamic>? ?? {};
            return WorkoutSummaryScreen(workout: workout);
          },
        ),
        GoRoute(
          path: '/workout/:id',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return WorkoutSummaryScreen(workout: {'id': id});
          },
        ),
        GoRoute(
          path: '/ai-coaching',
          builder: (_, __) => const AiCoachingScreen(),
        ),
        GoRoute(
          path: '/subscription',
          builder: (_, __) => const SubscriptionScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, __) => const SettingsScreen(),
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.white54),
              const SizedBox(height: 16),
              Text(
                'Page not found',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/'),
                child: const Text('Go Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
