import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../subscription/bloc/subscription_bloc.dart';

class AiCoachingScreen extends StatefulWidget {
  const AiCoachingScreen({super.key});
  @override State<AiCoachingScreen> createState() => _AiCoachingScreenState();
}

class _AiCoachingScreenState extends State<AiCoachingScreen> {
  Map<String,dynamic>? _data; bool _loading = false;
  final _api = RunnerUpApiClient();

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(()=>_loading=true);
    try { final r=await _api.dio.post('/ai/recommendations',data:{'available_days':4}); setState(()=>_data=r.data as Map<String,dynamic>); } catch(_) {}
    setState(()=>_loading=false);
  }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0D14),
    appBar: AppBar(title: const Text('AI Coach'), actions: [Padding(padding: const EdgeInsets.only(right:16), child: Container(padding: const EdgeInsets.symmetric(horizontal:10,vertical:4), decoration: BoxDecoration(color:AppTheme.accentBlue.withOpacity(0.15),borderRadius:BorderRadius.circular(10),border:Border.all(color:AppTheme.accentBlue.withOpacity(0.3))), child: const Text('PRO', style: TextStyle(color:AppTheme.accentBlue,fontSize:11,fontWeight:FontWeight.w800))))]),
    body: BlocBuilder<SubscriptionBloc, SubscriptionState>(
      builder: (context, sub) {
        if (sub is SubscriptionLoaded && !sub.isPremium) return _paywall(context);
        if (_loading) return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
        return _content();
      },
    ),
  );

  Widget _paywall(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.psychology_outlined, color: AppTheme.accentBlue, size: 64),
    const SizedBox(height:16),
    const Text('AI Coaching', style: TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w700,fontFamily:'Rajdhani')),
    const SizedBox(height:8),
    const Text('Get personalized training plans, pacing advice, and fatigue analysis powered by AI.', textAlign:TextAlign.center, style:TextStyle(color:Color(0xFF9CA3AF),fontSize:14,height:1.5)),
    const SizedBox(height:24),
    ElevatedButton(onPressed:()=>Navigator.pushNamed(context,'/subscription'), child: const Text('UPGRADE TO PRO')),
  ])));

  Widget _content() {
    final recs=(_data?['recommendations'] as List<dynamic>?)??[];
    final overview=_data?['weekly_overview'] as String?;
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(16,8,16,80), children: [
      if(overview!=null)...[_Card(tag:'WEEKLY OVERVIEW',title:'Your Plan',description:overview,color:AppTheme.accentBlue), const SizedBox(height:12)],
      const Text("TODAY'S RECOMMENDATIONS", style: TextStyle(color:Color(0xFF6B7280),fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.5)),
      const SizedBox(height:10),
      ...recs.map((r){ final rec=r as Map<String,dynamic>; return Padding(padding: const EdgeInsets.only(bottom:10), child: _Card(tag:rec['activity_type']?.toString().toUpperCase()??'',title:rec['title'] as String?? '',description:rec['description'] as String?? '',color:AppTheme.primary,extras:[if(rec['duration_minutes']!=null)'${rec["duration_minutes"]} min',if(rec['intensity']!=null)(rec['intensity'] as String).toUpperCase(),if(rec['estimated_calories']!=null)'~${rec["estimated_calories"]} kcal'])); }),
      const SizedBox(height:16),
      OutlinedButton.icon(onPressed:_load, icon:const Icon(Icons.refresh,size:16), label:const Text('REFRESH RECOMMENDATIONS')),
    ]);
  }
}

class _Card extends StatelessWidget {
  final String tag, title, description; final Color color; final List<String> extras;
  const _Card({required this.tag, required this.title, required this.description, required this.color, this.extras=const[]});
  @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color:color.withOpacity(0.06),borderRadius:BorderRadius.circular(14),border:Border.all(color:color.withOpacity(0.25))), child: Column(crossAxisAlignment:CrossAxisAlignment.start, children: [
    if(tag.isNotEmpty) Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:2),margin:const EdgeInsets.only(bottom:6),decoration:BoxDecoration(color:color.withOpacity(0.15),borderRadius:BorderRadius.circular(10)),child:Text(tag,style:TextStyle(color:color,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:0.8))),
    Text(title, style: const TextStyle(color:Colors.white,fontSize:15,fontWeight:FontWeight.w600)),
    const SizedBox(height:6),
    Text(description, style: const TextStyle(color:Color(0xFF9CA3AF),fontSize:13,height:1.5)),
    if(extras.isNotEmpty)...[const SizedBox(height:8), Wrap(spacing:8, children: extras.map((e)=>Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),decoration:BoxDecoration(color:Colors.white.withOpacity(0.06),borderRadius:BorderRadius.circular(6)),child:Text(e,style:const TextStyle(color:Color(0xFF9CA3AF),fontSize:11)))).toList())],
  ]));
}
