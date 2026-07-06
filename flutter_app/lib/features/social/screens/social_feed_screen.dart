import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../ads/ad_manager.dart';

class SocialFeedScreen extends StatefulWidget {
  const SocialFeedScreen({super.key});
  @override State<SocialFeedScreen> createState()=>_SocialFeedScreenState();
}

class _SocialFeedScreenState extends State<SocialFeedScreen> {
  List<Map<String,dynamic>> _feed=[]; bool _loading=true;
  final _api=RunnerUpApiClient();
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { setState(()=>_loading=true); try { final r=await _api.dio.get('/social/feed'); setState(()=>_feed=(r.data as List).cast<Map<String,dynamic>>()); } catch(_){} setState(()=>_loading=false); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0D14),
    appBar: AppBar(title: const Text('Social'), actions:[IconButton(icon:const Icon(Icons.search),onPressed:(){})]),
    body: _loading ? const Center(child:CircularProgressIndicator(color:AppTheme.primary)) : RefreshIndicator(onRefresh:_load, color:AppTheme.primary, child: ListView.builder(
      physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(0,8,0,80), itemCount: _feed.length,
      itemBuilder:(ctx,i) {
        if(i>0 && i%5==0) return const Padding(padding:EdgeInsets.symmetric(horizontal:16,vertical:4),child:RunnerUpBannerAd());
        final idx=i; if(idx>=_feed.length) return const SizedBox.shrink();
        return _FeedCard(item:_feed[idx], onLike:()=>_like(_feed[idx]));
      },
    )),
  );
  Future<void> _like(Map<String,dynamic> item) async { try { await _api.dio.post('/workouts/${(item["workout"] as Map)["id"]}/like'); _load(); } catch(_){} }
}

class _FeedCard extends StatelessWidget {
  final Map<String,dynamic> item; final VoidCallback onLike;
  const _FeedCard({required this.item, required this.onLike});
  @override Widget build(BuildContext context) {
    final w=item['workout'] as Map<String,dynamic>; final u=item['user'] as Map<String,dynamic>;
    final type=w['activity_type'] as String?? 'running';
    final c=AppTheme.activityColors[type]??AppTheme.primary;
    return Container(margin:const EdgeInsets.fromLTRB(16,0,16,12),decoration:BoxDecoration(color:const Color(0xFF1A1F2E),borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFF374151))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.all(14),child:Row(children:[
        CircleAvatar(radius:18,backgroundColor:c.withOpacity(0.2),child:Text((u['display_name'] as String?? 'U')[0].toUpperCase(),style:TextStyle(color:c,fontWeight:FontWeight.w700))),
        const SizedBox(width:10),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(u['display_name'] as String?? '',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w600,fontSize:14)),Text(_ago(w['started_at'] as String?? ''),style:const TextStyle(color:Color(0xFF6B7280),fontSize:11))])),
        Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),decoration:BoxDecoration(color:c.withOpacity(0.12),borderRadius:BorderRadius.circular(10)),child:Text(type.replaceAll('_',' ').toUpperCase(),style:TextStyle(color:c,fontSize:9,fontWeight:FontWeight.w800,letterSpacing:0.8))),
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(14,0,14,10),child:Row(children:[
        if((w['distance_km'] as num?)?.toDouble()!=null&&(w['distance_km'] as num)>0)...[_S('${(w["distance_km"] as num).toStringAsFixed(1)} km','DISTANCE'),const SizedBox(width:20)],
        _S(_fmtDur((w['duration_seconds'] as num?)?.toInt()??0),'DURATION'),
      ])),
      if(w['ai_summary']!=null) Padding(padding:const EdgeInsets.fromLTRB(14,0,14,10),child:Text(w['ai_summary'] as String,style:const TextStyle(color:Color(0xFF9CA3AF),fontSize:12,height:1.4))),
      Padding(padding:const EdgeInsets.fromLTRB(8,4,8,8),child:Row(children:[IconButton(icon:const Icon(Icons.favorite_border,color:Color(0xFF6B7280),size:20),onPressed:onLike),Text('${w["likes_count"]??0}',style:const TextStyle(color:Color(0xFF6B7280),fontSize:12)),const SizedBox(width:16),const Icon(Icons.chat_bubble_outline,color:Color(0xFF6B7280),size:20),const SizedBox(width:4),Text('${w["comments_count"]??0}',style:const TextStyle(color:Color(0xFF6B7280),fontSize:12))])),
    ]));
  }
  String _fmtDur(int s){final m=s~/60;return m>=60?'${m~/60}h ${(m%60).toString().padLeft(2,"0")}m':'${m}min';}
  String _ago(String d){try{final diff=DateTime.now().difference(DateTime.parse(d));if(diff.inDays>0)return '${diff.inDays}d ago';if(diff.inHours>0)return '${diff.inHours}h ago';return '${diff.inMinutes}m ago';}catch(_){return '';}}
}
class _S extends StatelessWidget {
  final String v,l; const _S(this.v,this.l);
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(v,style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w700,fontFamily:'Rajdhani')),Text(l,style:const TextStyle(color:Color(0xFF6B7280),fontSize:10,letterSpacing:0.8))]);
}
