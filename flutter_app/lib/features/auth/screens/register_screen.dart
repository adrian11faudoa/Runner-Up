import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _gdpr = false, _ad = false, _loading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(title: const Text('Create Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _nameCtrl, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Display Name', prefixIcon: Icon(Icons.person_outline, color: Color(0xFF9CA3AF)))),
          const SizedBox(height: 16),
          TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined, color: Color(0xFF9CA3AF)))),
          const SizedBox(height: 16),
          TextField(controller: _passCtrl, obscureText: true, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline, color: Color(0xFF9CA3AF)))),
          const SizedBox(height: 24),
          CheckboxListTile(value: _gdpr, onChanged: (v) => setState(() => _gdpr = v ?? false), title: const Text('I agree to Privacy Policy and Terms of Service', style: TextStyle(color: Colors.white, fontSize: 13)), activeColor: AppTheme.primary, contentPadding: EdgeInsets.zero),
          CheckboxListTile(value: _ad, onChanged: (v) => setState(() => _ad = v ?? false), title: const Text('Allow personalized ads (optional)', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13)), activeColor: AppTheme.primary, contentPadding: EdgeInsets.zero),
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: (!_gdpr || _loading) ? null : _register, child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : const Text('CREATE ACCOUNT'))),
        ]),
      ),
    );
  }

  Future<void> _register() async {
    setState(() => _loading = true);
    try {
      await RunnerUpApiClient().register(email: _emailCtrl.text.trim(), password: _passCtrl.text, displayName: _nameCtrl.text.trim(), gdprConsent: _gdpr, adConsent: _ad);
      if (mounted) context.go('/');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.zone5));
    } finally { if (mounted) setState(() => _loading = false); }
  }
}
