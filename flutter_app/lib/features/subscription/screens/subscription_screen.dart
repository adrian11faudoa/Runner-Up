import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../bloc/subscription_bloc.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});
  @override State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _yearly = true;
  Map<String,dynamic>? _pricing;
  final _api = RunnerUpApiClient();

  @override void initState() { super.initState(); _loadPricing(); }

  Future<void> _loadPricing() async {
    try { final r=await _api.getPricing(); setState(()=>_pricing=r); } catch(_) {}
  }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0D14),
    appBar: AppBar(title: const Text('Go Pro'), actions: [BlocBuilder<SubscriptionBloc,SubscriptionState>(builder:(_,sub)=>sub is SubscriptionLoaded&&sub.isPremium?Container(margin:const EdgeInsets.only(right:16),padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),decoration:BoxDecoration(color:AppTheme.primary.withOpacity(0.15),borderRadius:BorderRadius.circular(20),border:Border.all(color:AppTheme.primary)),child:const Text('PRO ACTIVE',style:TextStyle(color:AppTheme.primary,fontSize:11,fontWeight:FontWeight.w800))):const SizedBox.shrink())]),
    body: BlocBuilder<SubscriptionBloc,SubscriptionState>(
      builder:(context,sub) {
        if(sub is SubscriptionLoaded&&sub.isPremium) return _proView(sub);
        return _paywall(context);
      },
    ),
  );

  Widget _paywall(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(24,20,24,40), children: [
      const Center(child: Icon(Icons.star_rounded, color: AppTheme.primary, size: 56)),
      const SizedBox(height:12),
      const Center(child: Text('Runner Up Pro', style: TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.w800,fontFamily:'Rajdhani'))),
      const SizedBox(height:4),
      const Center(child: Text('Unlock your full potential', style: TextStyle(color:Color(0xFF9CA3AF),fontSize:14))),
      const SizedBox(height:24),
      for(final f in ['Ad-free experience','AI coaching & training plans','Advanced analytics & VO2max','GPS heatmaps','Unlimited cloud backup','Priority support'])
        Padding(padding: const EdgeInsets.only(bottom:12), child: Row(children: [const Icon(Icons.check_circle_rounded,color:AppTheme.primary,size:20), const SizedBox(width:10), Text(f,style:const TextStyle(color:Colors.white,fontSize:15))])),
      const SizedBox(height:24),
      Row(children: [
        Expanded(child: GestureDetector(onTap:()=>setState(()=>_yearly=false), child: _PlanCard(title:'Monthly',price:'\$9.99',period:'/month',selected:!_yearly,badge:null))),
        const SizedBox(width:12),
        Expanded(child: GestureDetector(onTap:()=>setState(()=>_yearly=true), child: _PlanCard(title:'Yearly',price:'\$79.99',period:'/year',selected:_yearly,badge:'SAVE 33%'))),
      ]),
      const SizedBox(height:12),
      const Center(child: Text('7-day free trial · Cancel anytime', style: TextStyle(color:Color(0xFF6B7280),fontSize:12))),
      const SizedBox(height:24),
      ElevatedButton(onPressed:()=>_subscribe(context), child: Text(_yearly ? 'START FREE TRIAL · \$79.99/yr' : 'START FREE TRIAL · \$9.99/mo')),
      const SizedBox(height:16),
      const Center(child: Text('Secure payment via Stripe', style: TextStyle(color:Color(0xFF6B7280),fontSize:12))),
    ]);
  }

  Widget _proView(SubscriptionLoaded sub) {
    final renewal = sub.subscription?['current_period_end'] as String?;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color:AppTheme.primary.withOpacity(0.1),borderRadius:BorderRadius.circular(16),border:Border.all(color:AppTheme.primary.withOpacity(0.3))), child: Column(children: [
        const Icon(Icons.star_rounded, color: AppTheme.primary, size: 48),
        const SizedBox(height:8),
        Text('Pro ${sub.tier.replaceAll('_',' ')}', style: const TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.w700,fontFamily:'Rajdhani')),
        if(renewal!=null)...[const SizedBox(height:4), Text('Renews ${renewal.substring(0,10)}', style: const TextStyle(color:Color(0xFF9CA3AF),fontSize:13))],
      ])),
      const SizedBox(height:24),
      for(final f in sub.features.entries.where((e)=>e.value==true))
        Padding(padding: const EdgeInsets.only(bottom:8), child: Row(children: [const Icon(Icons.check_circle_rounded,color:AppTheme.primary,size:18), const SizedBox(width:8), Text(f.key.replaceAll('_',' '), style: const TextStyle(color:Colors.white,fontSize:14))])),
      const SizedBox(height:24),
      if(sub.subscription?['cancel_at_period_end']==true)
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color:AppTheme.accent.withOpacity(0.1),borderRadius:BorderRadius.circular(12),border:Border.all(color:AppTheme.accent.withOpacity(0.3))), child: const Text('Subscription cancels at period end.', style: TextStyle(color:AppTheme.accent)))
      else
        OutlinedButton(onPressed: ()=>_cancel(context), style: OutlinedButton.styleFrom(foregroundColor:AppTheme.zone5,side:const BorderSide(color:AppTheme.zone5)), child: const Text('Cancel Subscription')),
    ]);
  }

  Future<void> _subscribe(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Redirecting to payment...')));
  }

  Future<void> _cancel(BuildContext context) async {
    final confirm = await showDialog<bool>(context: context, builder: (_)=>AlertDialog(backgroundColor:const Color(0xFF1A1F2E),title:const Text('Cancel subscription?',style:TextStyle(color:Colors.white)),content:const Text('You\'ll keep Pro until the end of your billing period.',style:TextStyle(color:Color(0xFF9CA3AF))),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Keep Pro')),TextButton(onPressed:()=>Navigator.pop(context,true),style:TextButton.styleFrom(foregroundColor:AppTheme.zone5),child:const Text('Cancel'))]));
    if(confirm==true) { try { await _api.dio.post('/payments/cancel'); if(mounted) context.read<SubscriptionBloc>().add(SubscriptionCancelled()); } catch(_){} }
  }
}

class _PlanCard extends StatelessWidget {
  final String title, price, period; final bool selected; final String? badge;
  const _PlanCard({required this.title, required this.price, required this.period, required this.selected, this.badge});
  @override Widget build(BuildContext context) => AnimatedContainer(duration: const Duration(milliseconds: 200), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: selected?AppTheme.primary.withOpacity(0.12):const Color(0xFF1A1F2E), borderRadius: BorderRadius.circular(14), border: Border.all(color: selected?AppTheme.primary:const Color(0xFF374151), width: selected?2:1)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    if(badge!=null) Container(margin:const EdgeInsets.only(bottom:6),padding:const EdgeInsets.symmetric(horizontal:6,vertical:2),decoration:BoxDecoration(color:AppTheme.accent,borderRadius:BorderRadius.circular(6)),child:Text(badge!,style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w800))),
    Text(title, style: TextStyle(color: selected?Colors.white:const Color(0xFF9CA3AF), fontSize: 14, fontWeight: FontWeight.w700)),
    const SizedBox(height:4),
    RichText(text: TextSpan(children: [TextSpan(text: price, style: TextStyle(color: selected?AppTheme.primary:Colors.white, fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'Rajdhani')), TextSpan(text: period, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12))])),
  ]));
}
