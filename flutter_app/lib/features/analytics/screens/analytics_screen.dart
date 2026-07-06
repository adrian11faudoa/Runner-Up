import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/theme/app_theme.dart';
import '../../ads/ad_manager.dart';
import '../../subscription/bloc/subscription_bloc.dart';
import '../bloc/analytics_bloc.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override State<AnalyticsScreen> createState()=>_AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  @override void initState() { super.initState(); context.read<AnalyticsBloc>().add(AnalyticsLoad()); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0D14),
    appBar: AppBar(title: const Text('Analytics'), actions: [BlocBuilder<AnalyticsBloc,AnalyticsState>(builder:(_, state){
      if(state is! AnalyticsLoaded) return const SizedBox.shrink();
      return Row(mainAxisSize: MainAxisSize.min, children: ['week','month','year'].map((p)=>GestureDetector(onTap:()=>context.read<AnalyticsBloc>().add(AnalyticsChangePeriod(p)), child: Container(padding: const EdgeInsets.symmetric(horizontal:8,vertical:4), margin: const EdgeInsets.only(left:4,right:8), decoration: BoxDecoration(color: state.period==p?AppTheme.primary:Colors.transparent, borderRadius: BorderRadius.circular(6)), child: Text(p[0].toUpperCase()+p.substring(1), style: TextStyle(color: state.period==p?Colors.black:const Color(0xFF9CA3AF), fontSize:11, fontWeight:FontWeight.w700))))).toList());
    })]),
    body: BlocBuilder<AnalyticsBloc,AnalyticsState>(builder:(context,state){
      if(state is AnalyticsLoading) return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
      if(state is AnalyticsError) return Center(child: Text(state.message, style: const TextStyle(color: Colors.white54)));
      if(state is AnalyticsLoaded) return _body(context, state);
      return const SizedBox.shrink();
    }),
  );

  Widget _body(BuildContext context, AnalyticsLoaded state) {
    final all=(state.summary['all_time'] as Map<String,dynamic>?)??{};
    final data=(state.trends['data'] as List<dynamic>?)??[];
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.8, children: [
        _Tile('TOTAL DISTANCE','${((all["distance_km"] as num?)?.toDouble()??0).toStringAsFixed(0)} km',AppTheme.primary),
        _Tile('VO2 MAX',state.summary['vo2max']!=null?'${state.summary["vo2max"]} ml/kg':'--',AppTheme.accentBlue),
        _Tile('WORKOUTS','${(all["workouts"] as num?)?.toInt()??0}',AppTheme.accent),
        _Tile('CALORIES','${((all["calories"] as num?)?.toInt()??0).toString()} kcal',const Color(0xFF10B981)),
      ]),
      const SizedBox(height:20),
      if(data.isNotEmpty)...[
        const Text('DISTANCE TREND', style: TextStyle(color:Color(0xFF6B7280),fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.5)),
        const SizedBox(height:12),
        SizedBox(height:150, child: BarChart(BarChartData(
          barGroups: data.asMap().entries.map((e)=>BarChartGroupData(x:e.key,barRods:[BarChartRodData(toY:(e.value['distance_km'] as num?)?.toDouble()??0,color:AppTheme.primary,width:14,borderRadius:BorderRadius.circular(4))])).toList(),
          gridData: FlGridData(show:true,drawVerticalLine:false,getDrawingHorizontalLine:(_)=>FlLine(color:Colors.white.withOpacity(0.05),strokeWidth:1)),
          titlesData: FlTitlesData(leftTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),topTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),rightTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),bottomTitles:AxisTitles(sideTitles:SideTitles(showTitles:true,reservedSize:22,getTitlesWidget:(v,_){final i=v.toInt(); return i>=0&&i<data.length?Text((data[i]['period'] as String??..'')?.substring(0,7)??'',style:const TextStyle(color:Color(0xFF6B7280),fontSize:9)):const SizedBox.shrink();}))),
          borderData: FlBorderData(show:false),
        ))),
        const SizedBox(height:20),
      ],
      const Text('HEART RATE ZONES', style: TextStyle(color:Color(0xFF6B7280),fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.5)),
      const SizedBox(height:12),
      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color:const Color(0xFF1A1F2E),borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFF374151))),
        child: Column(children: [['Zone 1 — Recovery',0.08,AppTheme.zone1],['Zone 2 — Aerobic',0.22,AppTheme.zone2],['Zone 3 — Tempo',0.35,AppTheme.zone3],['Zone 4 — Threshold',0.28,AppTheme.zone4],['Zone 5 — Max Effort',0.07,AppTheme.zone5]].map((z)=>Padding(padding: const EdgeInsets.only(bottom:10), child: Column(crossAxisAlignment:CrossAxisAlignment.start, children: [Row(children:[Expanded(child:Text(z[0] as String, style:const TextStyle(color:Color(0xFF9CA3AF),fontSize:12))),Text('${((z[1] as double)*100).toInt()}%', style:TextStyle(color:z[2] as Color,fontSize:12,fontWeight:FontWeight.w700))]),const SizedBox(height:4),ClipRRect(borderRadius:BorderRadius.circular(3),child:LinearProgressIndicator(value:z[1] as double,backgroundColor:Colors.white.withOpacity(0.08),valueColor:AlwaysStoppedAnimation(z[2] as Color),minHeight:6))]))).toList()),
      ),
      const SizedBox(height:16),
      BlocBuilder<SubscriptionBloc,SubscriptionState>(builder:(_,sub){
        if(sub is SubscriptionLoaded && sub.isPremium) return const SizedBox.shrink();
        return const RunnerUpBannerAd();
      }),
      const SizedBox(height:80),
    ]);
  }
}

class _Tile extends StatelessWidget {
  final String label, value; final Color color;
  const _Tile(this.label, this.value, this.color);
  @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color:const Color(0xFF1A1F2E),borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFF374151))), child: Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center, children:[Text(label,style:TextStyle(color:color.withOpacity(0.7),fontSize:9,fontWeight:FontWeight.w700,letterSpacing:1)),const SizedBox(height:4),Text(value,style:TextStyle(color:color,fontSize:20,fontWeight:FontWeight.w700,fontFamily:'Rajdhani',letterSpacing:-0.5))]));
}
