import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../subscription/bloc/subscription_bloc.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16,8,16,80), children: [
        _Section('ACCOUNT', [
          _Tile(icon:Icons.person_outline, label:'Profile', onTap:(){}),
          _Tile(icon:Icons.star_outlined, label:'Subscription', onTap:()=>context.push('/subscription'), trailing: BlocBuilder<SubscriptionBloc,SubscriptionState>(builder:(_,sub)=>sub is SubscriptionLoaded&&sub.isPremium?Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),decoration:BoxDecoration(color:AppTheme.primary.withOpacity(0.15),borderRadius:BorderRadius.circular(10),border:Border.all(color:AppTheme.primary.withOpacity(0.4))),child:const Text('PRO',style:TextStyle(color:AppTheme.primary,fontSize:10,fontWeight:FontWeight.w800))):const SizedBox.shrink())),
        ]),
        _Section('PREFERENCES', [
          _Tile(icon:Icons.straighten, label:'Units', subtitle:'Metric (km)', onTap:(){}),
          _Tile(icon:Icons.record_voice_over_outlined, label:'Voice Coaching', onTap:(){}, trailing:const _Switch(value:true)),
          _Tile(icon:Icons.pause_circle_outline, label:'Auto-Pause', onTap:(){}, trailing:const _Switch(value:true)),
        ]),
        _Section('PRIVACY & DATA', [
          _Tile(icon:Icons.download_outlined, label:'Export My Data', subtitle:'GDPR Article 20', onTap:()=>_exportData(context)),
          _Tile(icon:Icons.privacy_tip_outlined, label:'Privacy Policy', onTap:(){}),
          _Tile(icon:Icons.delete_outline, label:'Delete Account', subtitle:'Permanent — cannot be undone', onTap:()=>_deleteAccount(context), labelColor:AppTheme.zone5),
        ]),
        _Section('APP', [
          _Tile(icon:Icons.info_outline, label:'About Runner Up', onTap:(){}),
          _Tile(icon:Icons.star_rate_outlined, label:'Rate the App', onTap:(){}),
          _Tile(icon:Icons.bug_report_outlined, label:'Report a Bug', onTap:(){}),
        ]),
        const SizedBox(height:16),
        SizedBox(width:double.infinity, child:OutlinedButton.icon(
          onPressed:()=>context.read<AuthBloc>().add(AuthLoggedOut()),
          icon:const Icon(Icons.logout, size:18), label:const Text('LOG OUT'),
          style:OutlinedButton.styleFrom(foregroundColor:AppTheme.zone5,side:const BorderSide(color:AppTheme.zone5)),
        )),
      ]),
    );
  }

  Future<void> _exportData(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Preparing export...')));
    try { await RunnerUpApiClient().dio.get('/users/me/export'); if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Export email sent!'),backgroundColor:AppTheme.primary)); } catch(e) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Error: $e'),backgroundColor:AppTheme.zone5)); }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await showDialog<bool>(context:context,builder:(_)=>AlertDialog(backgroundColor:const Color(0xFF1A1F2E),title:const Text('Delete Account?',style:TextStyle(color:Colors.white)),content:const Text('This will permanently delete all your data. This cannot be undone.',style:TextStyle(color:Color(0xFF9CA3AF))),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(context,true),style:TextButton.styleFrom(foregroundColor:AppTheme.zone5),child:const Text('DELETE FOREVER'))]));
    if(ok==true&&context.mounted) { try { await RunnerUpApiClient().dio.delete('/users/me'); if(context.mounted) context.read<AuthBloc>().add(AuthLoggedOut()); } catch(_){} }
  }
}

class _Section extends StatelessWidget {
  final String title; final List<Widget> children;
  const _Section(this.title, this.children);
  @override Widget build(BuildContext context) => Column(crossAxisAlignment:CrossAxisAlignment.start, children: [Padding(padding:const EdgeInsets.fromLTRB(0,20,0,8),child:Text(title,style:const TextStyle(color:Color(0xFF6B7280),fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.5))),Container(decoration:BoxDecoration(color:const Color(0xFF1A1F2E),borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFF374151))),child:Column(children:children.indexed.map((e)=>[e.$2,if(e.$1<children.length-1) const Divider(height:1,color:Color(0xFF374151))]).expand((e)=>e).toList()))]);
}

class _Tile extends StatelessWidget {
  final IconData icon; final String label; final String? subtitle; final VoidCallback onTap; final Widget? trailing; final Color? labelColor;
  const _Tile({required this.icon, required this.label, required this.onTap, this.subtitle, this.trailing, this.labelColor});
  @override Widget build(BuildContext context) => ListTile(leading:Icon(icon,color:Colors.white70,size:20),title:Text(label,style:TextStyle(color:labelColor??Colors.white,fontSize:14)),subtitle:subtitle!=null?Text(subtitle!,style:const TextStyle(color:Color(0xFF6B7280),fontSize:12)):null,trailing:trailing??const Icon(Icons.chevron_right,color:Color(0xFF4B5563),size:18),onTap:onTap,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:2));
}

class _Switch extends StatelessWidget {
  final bool value; const _Switch({required this.value});
  @override Widget build(BuildContext context) => Switch(value:value,onChanged:(_){},activeColor:AppTheme.primary,trackColor:WidgetStateProperty.resolveWith((s)=>s.contains(WidgetState.selected)?AppTheme.primary.withOpacity(0.3):const Color(0xFF374151)));
}
