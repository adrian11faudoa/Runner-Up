import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';

class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});
  @override State<ChallengesScreen> createState()=>_ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  List<Map<String,dynamic>> _challenges=[]; bool _loading=true;
  final _api=RunnerUpApiClient();
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { setState(()=>_loading=true); try { final r=await _api.dio.get('/challenges'); setState(()=>_challenges=(r.data as List).cast<Map<String,dynamic>>()); } catch(_){} setState(()=>_loading=false); }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0D14),
    appBar: AppBar(title: const Text('Challenges')),
    body: _loading ? const Center(child: CircularProgressIndicator(color: AppTheme.primary)) : RefreshIndicator(onRefresh: _load, color: AppTheme.primary, child: ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(16,8,16,80), children: [
      const _SHead('ACTIVE CHALLENGES'),
      ..._challenges.where((c)=>c['joined']==true).map(_card),
      const SizedBox(height:16), const _SHead('AVAILABLE'),
      ..._challenges.where((c)=>c['joined']!=true).map(_card),
    ])),
  );

  Widget _card(Map<String,dynamic> c) {
    final prog=(c['progress'] as num?)?.toDouble()??0;
    final goal=(c['goal_value'] as num?)?.toDouble()??1;
    final pct=(prog/goal).clamp(0.0,1.0);
    final joined=c['joined']==true;
    return Container(margin: const EdgeInsets.only(bottom:10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color:const Color(0xFF1A1F2E),borderRadius:BorderRadius.circular(14),border:Border.all(color:joined?AppTheme.primary.withOpacity(0.3):const Color(0xFF374151))), child: Column(crossAxisAlignment:CrossAxisAlignment.start, children:[
      Row(children:[Text(c['badge_icon'] as String?? '🏆', style:const TextStyle(fontSize:24)), const SizedBox(width:10), Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(c['title'] as String?? '', style:const TextStyle(color:Colors.white,fontSize:15,fontWeight:FontWeight.w600)),Text(c['description'] as String?? '', style:const TextStyle(color:Color(0xFF9CA3AF),fontSize:12))])),
      if(!joined) GestureDetector(onTap:()=>_join(c['id'] as String), child: Container(padding: const EdgeInsets.symmetric(horizontal:12,vertical:6), decoration: BoxDecoration(color:AppTheme.primary.withOpacity(0.15),borderRadius:BorderRadius.circular(20),border:Border.all(color:AppTheme.primary.withOpacity(0.4))), child: const Text('JOIN', style:TextStyle(color:AppTheme.primary,fontSize:11,fontWeight:FontWeight.w800))))]),
      if(joined)...[const SizedBox(height:10),ClipRRect(borderRadius:BorderRadius.circular(3),child:LinearProgressIndicator(value:pct,backgroundColor:Colors.white.withOpacity(0.08),valueColor:const AlwaysStoppedAnimation(AppTheme.primary),minHeight:6)),const SizedBox(height:4),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('${prog.toStringAsFixed(1)} / ${goal.toStringAsFixed(0)} ${c["goal_type"]=="distance_km"?"km":""}', style:const TextStyle(color:Color(0xFF9CA3AF),fontSize:11)),Text('${c["days_left"]} days left', style:const TextStyle(color:AppTheme.primary,fontSize:11,fontWeight:FontWeight.w600))])],
    ]));
  }
  Future<void> _join(String id) async { try { await _api.dio.post('/challenges/$id/join'); _load(); } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString()),backgroundColor:AppTheme.zone5)); } }
}
class _SHead extends StatelessWidget {
  final String t; const _SHead(this.t);
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Text(t,style:const TextStyle(color:Color(0xFF6B7280),fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.5)));
}
