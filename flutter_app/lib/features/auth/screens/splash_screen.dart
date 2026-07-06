import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/auth_bloc.dart';
import '../../../core/theme/app_theme.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (ctx, state) {
        if (state is AuthAuthenticated) ctx.go('/');
        if (state is AuthUnauthenticated) ctx.go('/auth/login');
      },
      child: const Scaffold(
        backgroundColor: Color(0xFF0A0D14),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('RUNNER UP', style: TextStyle(fontFamily: 'Rajdhani', fontSize: 40, fontWeight: FontWeight.w800, color: AppTheme.primary, letterSpacing: 4)),
            SizedBox(height: 24),
            CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2),
          ]),
        ),
      ),
    );
  }
}
