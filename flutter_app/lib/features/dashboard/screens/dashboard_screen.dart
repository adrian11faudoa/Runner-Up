import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../ads/ad_manager.dart';
import '../../subscription/bloc/subscription_bloc.dart';
import '../bloc/dashboard_bloc.dart';
import '../widgets/dashboard_widgets.dart';
import '../widgets/quick_start_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override void initState() { super.initState(); context.read<DashboardBloc>().add(DashboardLoad()); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(floating: true, snap: true, backgroundColor: const Color(0xFF0A0D14), title: Row(children: [
                const Text('RUNNER UP', style: TextStyle(fontFamily: 'Rajdhani', fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.primary, letterSpacing: 2)),
                const Spacer(),
                GestureDetector(onTap: () => context.push('/settings'), child: const Icon(Icons.settings_outlined, color: Colors.white70)),
              ])),
              if (state is DashboardLoaded) ...[
                if (state.streakDays >= 2) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16,4,16,0), child: StreakBanner(days: state.streakDays))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16,16,16,0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Good morning', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(state.displayName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani')),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: StatSummaryCard(label:'THIS WEEK',primaryValue:'${state.weekWorkouts}',primaryUnit:'runs',secondaryValue:'${state.weekDistanceKm.toStringAsFixed(1)} km',color:AppTheme.primary,icon:Icons.directions_run)),
                    const SizedBox(width: 10),
                    Expanded(child: StatSummaryCard(label:'THIS MONTH',primaryValue:'${state.monthDistanceKm.toStringAsFixed(0)}',primaryUnit:'km',secondaryValue:'${state.monthWorkouts} workouts',color:AppTheme.accentBlue,icon:Icons.calendar_month)),
                  ]),
                ]))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16,16,16,0), child: GestureDetector(
                  onTap: () => showModalBottomSheet(context: context, backgroundColor: Colors.transparent, isScrollControlled: true, builder: (_) => const QuickStartSheet()),
                  child: Container(decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppTheme.primary, Color(0xFF00A851)], begin: Alignment.centerLeft, end: Alignment.centerRight), borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: AppTheme.primary.withOpacity(0.3), blurRadius: 20, offset: const Offset(0,8))]), padding: const EdgeInsets.symmetric(vertical: 18), child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.play_arrow_rounded, color: Colors.black, size: 24), SizedBox(width: 8), Text('START WORKOUT', style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1.5, fontFamily: 'Rajdhani'))])),
                ))),
                SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.fromLTRB(16,24,16,10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('RECENT ACTIVITY', style: TextStyle(color: Color(0xFF6B7280), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                    GestureDetector(onTap: () => context.go('/history'), child: const Text('See all', style: TextStyle(color: AppTheme.primary, fontSize: 13, fontWeight: FontWeight.w600))),
                  ])),
                  ...state.recentWorkouts.map((w) => Padding(padding: const EdgeInsets.fromLTRB(16,0,16,8), child: RecentWorkoutTile(workout: w, onTap: () => context.push('/workout/${w["id"]}')))),
                  if (state.recentWorkouts.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Column(children: [Icon(Icons.directions_run, color: Color(0xFF374151), size: 48), SizedBox(height: 12), Text('No workouts yet', style: TextStyle(color: Color(0xFF6B7280), fontSize: 16))]))),
                ])),
                SliverToBoxAdapter(child: BlocBuilder<SubscriptionBloc, SubscriptionState>(
                  builder: (_, sub) {
                    if (sub is SubscriptionLoaded && sub.isPremium) return const SizedBox.shrink();
                    return const Padding(padding: EdgeInsets.fromLTRB(16,16,16,0), child: RunnerUpBannerAd());
                  },
                )),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ] else SliverFillRemaining(child: Center(child: state is DashboardError ? Text(state.message, style: const TextStyle(color: Colors.white54)) : const CircularProgressIndicator(color: AppTheme.primary))),
            ],
          );
        },
      ),
    );
  }
}
