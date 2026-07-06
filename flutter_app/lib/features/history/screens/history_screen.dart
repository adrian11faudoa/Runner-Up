import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../ads/ad_manager.dart';
import '../../dashboard/widgets/dashboard_widgets.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String? _type; List<Map<String,dynamic>> _workouts=[]; bool _loading=true;
  final _api=RunnerUpApiClient();
  final _activities=['running','walking','cycling','hiking','hiit','gym_cardio'];

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(()=>_loading=true);
    try { final d=await _api.getWorkouts(activityType:_type,limit:50); setState(()=>_workouts=d.cast<Map<String,dynamic>>()); } catch(_) {}
    setState(()=>_loading=false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(title: const Text('Activity History'), actions: [IconButton(icon: const Icon(Icons.filter_list), onPressed: (){})]),
      body: Column(children: [
        SizedBox(height: 44, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          _Chip(label:'All', selected:_type==null, onTap:(){setState(()=>_type=null); _load();}),
          ..._activities.map((a)=>_Chip(label:a[0].toUpperCase()+a.substring(1).replaceAll('_',' '), selected:_type==a, color:AppTheme.activityColors[a], onTap:(){setState(()=>_type=a); _load();})),
        ])),
        const Padding(padding: EdgeInsets.symmetric(horizontal:16,vertical:4), child: RunnerUpBannerAd()),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : _workouts.isEmpty
            ? const Center(child: Text('No workouts yet', style: TextStyle(color: Colors.white54)))
            : RefreshIndicator(onRefresh: _load, color: AppTheme.primary, child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16,8,16,80),
                physics: const BouncingScrollPhysics(),
                itemCount: _workouts.length,
                itemBuilder: (ctx,i)=>Padding(padding: const EdgeInsets.only(bottom:8), child: RecentWorkoutTile(workout: _workouts[i], onTap:()=>context.push('/workout/${_workouts[i]["id"]}'))),
              ))),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label; final bool selected; final Color? color; final VoidCallback onTap;
  const _Chip({required this.label, required this.selected, required this.onTap, this.color});
  @override Widget build(BuildContext context) {
    final c=color??AppTheme.primary;
    return GestureDetector(onTap: onTap, child: Container(margin: const EdgeInsets.only(right:8), padding: const EdgeInsets.symmetric(horizontal:14,vertical:6), decoration: BoxDecoration(color: selected?c:const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(20), border: Border.all(color: selected?c:const Color(0xFF374151))), child: Text(label, style: TextStyle(color: selected?Colors.black:const Color(0xFF9CA3AF), fontSize:12, fontWeight:FontWeight.w700))));
  }
}
