import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../ads/ad_manager.dart';
import '../../analytics/bloc/analytics_bloc.dart';
import '../../tracking/models/workout_model.dart';
import '../../subscription/bloc/subscription_bloc.dart';
import '../widgets/stat_summary_card.dart';
import '../widgets/recent_workout_tile.dart';
import '../widgets/streak_banner.dart';
import '../widgets/quick_start_sheet.dart';
import '../bloc/dashboard_bloc.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    context.read<DashboardBloc>().add(DashboardLoad());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildAppBar(context),
              if (state is DashboardLoaded) ...[
                _buildStreakBanner(state),
                _buildWeeklyStats(state),
                _buildStartWorkoutButton(),
                _buildRecentWorkouts(state),
                _buildAchievements(state),
                _buildAdBanner(),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ] else
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(
                    color: AppTheme.primary,
                  )),
                ),
            ],
          );
        },
      ),
    );
  }

  // ── App Bar ───────────────────────────────────────────────────
  SliverAppBar _buildAppBar(BuildContext context) {
    return SliverAppBar(
      floating: true,
      snap: true,
      backgroundColor: const Color(0xFF0A0D14),
      title: Row(
        children: [
          Text(
            'FITFLOW',
            style: TextStyle(
              fontFamily: 'Rajdhani',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => context.push('/notifications'),
            child: Stack(
              children: [
                const Icon(Icons.notifications_outlined, color: Colors.white70),
                Positioned(
                  right: 0, top: 0,
                  child: Container(
                    width: 8, height: 8,
                    decoration: const BoxDecoration(
                      color: AppTheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          GestureDetector(
            onTap: () => context.push('/profile'),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: AppTheme.primary.withOpacity(0.2),
              child: const Text('AR',
                style: TextStyle(
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Streak Banner ─────────────────────────────────────────────
  SliverToBoxAdapter _buildStreakBanner(DashboardLoaded state) {
    if (state.streakDays < 2) return const SliverToBoxAdapter(child: SizedBox.shrink());
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: StreakBanner(days: state.streakDays),
      ),
    );
  }

  // ── Weekly Stats ──────────────────────────────────────────────
  SliverToBoxAdapter _buildWeeklyStats(DashboardLoaded state) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _greeting(),
              style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              state.displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFamily: 'Rajdhani',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: StatSummaryCard(
                    label: 'THIS WEEK',
                    primaryValue: '${state.weekWorkouts}',
                    primaryUnit: 'runs',
                    secondaryValue: '${state.weekDistanceKm.toStringAsFixed(1)} km',
                    color: AppTheme.primary,
                    icon: Icons.directions_run,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatSummaryCard(
                    label: 'THIS MONTH',
                    primaryValue: '${state.monthDistanceKm.toStringAsFixed(0)}',
                    primaryUnit: 'km',
                    secondaryValue: '${state.monthWorkouts} workouts',
                    color: AppTheme.accentBlue,
                    icon: Icons.calendar_month,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Start Workout Button ──────────────────────────────────────
  SliverToBoxAdapter _buildStartWorkoutButton() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: GestureDetector(
          onTap: () => _showQuickStartSheet(context),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primary, Color(0xFF00A851)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.play_arrow_rounded, color: Colors.black, size: 24),
                SizedBox(width: 8),
                Text(
                  'START WORKOUT',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    fontFamily: 'Rajdhani',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Recent Workouts ───────────────────────────────────────────
  SliverToBoxAdapter _buildRecentWorkouts(DashboardLoaded state) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'RECENT ACTIVITY',
                  style: TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                GestureDetector(
                  onTap: () => context.push('/history'),
                  child: const Text(
                    'See all',
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...state.recentWorkouts.map((w) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: RecentWorkoutTile(
              workout: w,
              onTap: () => context.push('/workout/${w.id}'),
            ),
          )),
          if (state.recentWorkouts.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.directions_run, color: Color(0xFF374151), size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'No workouts yet',
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap Start Workout to begin',
                      style: TextStyle(color: Color(0xFF374151), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Achievements ──────────────────────────────────────────────
  SliverToBoxAdapter _buildAchievements(DashboardLoaded state) {
    if (state.recentAchievements.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Text(
              'ACHIEVEMENTS',
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ),
          SizedBox(
            height: 80,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: state.recentAchievements.length,
              itemBuilder: (ctx, i) {
                final ach = state.recentAchievements[i];
                return Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1F2E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF374151)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(ach.icon ?? '🏅', style: const TextStyle(fontSize: 24)),
                      const SizedBox(height: 4),
                      Text(
                        ach.title,
                        style: const TextStyle(
                          color: Color(0xFF9CA3AF),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Ad Banner (Free users only) ───────────────────────────────
  SliverToBoxAdapter _buildAdBanner() {
    return SliverToBoxAdapter(
      child: BlocBuilder<SubscriptionBloc, SubscriptionState>(
        builder: (context, state) {
          if (state is SubscriptionLoaded && state.isPremium) {
            return const SizedBox.shrink();
          }
          return const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: FitFlowBannerAd(),
          );
        },
      ),
    );
  }

  // ── Quick Start Bottom Sheet ──────────────────────────────────
  void _showQuickStartSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const QuickStartSheet(),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
