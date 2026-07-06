import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/auth_bloc.dart';
import '../../../core/theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (ctx, state) {
          if (state is AuthAuthenticated) ctx.go('/');
          if (state is AuthError) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(state.message), backgroundColor: AppTheme.zone5));
        },
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 40),
              const Text('RUNNER UP', style: TextStyle(fontFamily: 'Rajdhani', fontSize: 36, fontWeight: FontWeight.w800, color: AppTheme.primary, letterSpacing: 3)),
              const SizedBox(height: 8),
              const Text('Welcome back', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 16)),
              const SizedBox(height: 40),
              TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined, color: Color(0xFF9CA3AF)))),
              const SizedBox(height: 16),
              TextField(controller: _passCtrl, obscureText: _obscure, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF9CA3AF)), suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: const Color(0xFF9CA3AF)), onPressed: () => setState(() => _obscure = !_obscure)))),
              const SizedBox(height: 24),
              BlocBuilder<AuthBloc, AuthState>(
                builder: (ctx, state) => SizedBox(width: double.infinity, child: ElevatedButton(
                  onPressed: state is AuthLoading ? null : () => ctx.read<AuthBloc>().add(AuthLoginRequested(_emailCtrl.text.trim(), _passCtrl.text)),
                  child: state is AuthLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : const Text('LOG IN'),
                )),
              ),
              const SizedBox(height: 16),
              Center(child: TextButton(onPressed: () => context.go('/auth/login/register'), child: const Text("Don't have an account? Sign up", style: TextStyle(color: AppTheme.primary)))),
            ]),
          ),
        ),
      ),
    );
  }
}
