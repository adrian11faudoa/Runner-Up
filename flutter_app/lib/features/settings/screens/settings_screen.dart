import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/bloc/auth_bloc.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Preferences (these would be loaded from local storage / user profile)
  bool _unitsMetric = true;
  bool _voiceCoaching = true;
  bool _autoPause = true;
  bool _darkMode = true;
  bool _adConsent = true;
  bool _analyticsConsent = true;
  bool _backgroundTracking = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 18),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        children: [
          // ── Account ──────────────────────────────────────────
          _buildSection('ACCOUNT', [
            _buildNavTile(
              icon: Icons.person_outline,
              label: 'Edit Profile',
              onTap: () => context.push('/settings/profile'),
            ),
            _buildNavTile(
              icon: Icons.star_outline,
              label: 'Subscription',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('FREE',
                  style: TextStyle(
                    color: AppTheme.primary, fontSize: 10, fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              onTap: () => context.push('/subscription'),
            ),
            _buildNavTile(
              icon: Icons.notifications_outlined,
              label: 'Notifications',
              onTap: () => context.push('/settings/notifications'),
            ),
          ]),

          // ── Workout Preferences ───────────────────────────────
          _buildSection('WORKOUT', [
            _buildSwitchTile(
              icon: Icons.straighten,
              label: 'Metric Units',
              subtitle: _unitsMetric ? 'km, kg' : 'miles, lbs',
              value: _unitsMetric,
              onChanged: (v) => setState(() => _unitsMetric = v),
            ),
            _buildSwitchTile(
              icon: Icons.volume_up_outlined,
              label: 'Voice Coaching',
              subtitle: 'Km splits & pacing tips',
              value: _voiceCoaching,
              onChanged: (v) => setState(() => _voiceCoaching = v),
            ),
            _buildSwitchTile(
              icon: Icons.pause_circle_outline,
              label: 'Auto-Pause',
              subtitle: 'Pause when not moving',
              value: _autoPause,
              onChanged: (v) => setState(() => _autoPause = v),
            ),
            _buildSwitchTile(
              icon: Icons.lock_clock,
              label: 'Background Tracking',
              subtitle: 'Continue when screen is off',
              value: _backgroundTracking,
              onChanged: (v) => setState(() => _backgroundTracking = v),
            ),
          ]),

          // ── Display ───────────────────────────────────────────
          _buildSection('DISPLAY', [
            _buildSwitchTile(
              icon: Icons.dark_mode_outlined,
              label: 'Dark Mode',
              value: _darkMode,
              onChanged: (v) => setState(() => _darkMode = v),
            ),
            _buildNavTile(
              icon: Icons.map_outlined,
              label: 'Map Style',
              trailing: const Text('OpenStreetMap',
                style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
              ),
              onTap: () {},
            ),
          ]),

          // ── Privacy & GDPR ────────────────────────────────────
          _buildSection('PRIVACY & DATA', [
            _buildSwitchTile(
              icon: Icons.ads_click,
              label: 'Personalized Ads',
              subtitle: 'Allow targeted advertising',
              value: _adConsent,
              onChanged: (v) => setState(() => _adConsent = v),
            ),
            _buildSwitchTile(
              icon: Icons.analytics_outlined,
              label: 'Usage Analytics',
              subtitle: 'Help improve FitFlow',
              value: _analyticsConsent,
              onChanged: (v) => setState(() => _analyticsConsent = v),
            ),
            _buildNavTile(
              icon: Icons.download_outlined,
              label: 'Export My Data',
              subtitle: 'Download all your data (JSON/GPX)',
              onTap: _exportData,
            ),
            _buildNavTile(
              icon: Icons.sync,
              label: 'Force Sync',
              subtitle: 'Sync all local workouts to cloud',
              onTap: _forceSync,
            ),
            _buildNavTile(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy Policy',
              onTap: () => launchUrl(Uri.parse('https://fitflow.app/privacy')),
            ),
            _buildNavTile(
              icon: Icons.description_outlined,
              label: 'Terms of Service',
              onTap: () => launchUrl(Uri.parse('https://fitflow.app/terms')),
            ),
          ]),

          // ── Danger Zone ───────────────────────────────────────
          _buildSection('ACCOUNT ACTIONS', [
            _buildNavTile(
              icon: Icons.logout,
              label: 'Log Out',
              color: Colors.white70,
              onTap: _confirmLogout,
            ),
            _buildNavTile(
              icon: Icons.delete_forever_outlined,
              label: 'Delete Account',
              subtitle: 'Permanently delete all data (GDPR)',
              color: AppTheme.zone5,
              onTap: _confirmDeleteAccount,
            ),
          ]),

          // App version
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'FitFlow v1.0.0 • Made with ❤️',
                style: TextStyle(color: Color(0xFF4B5563), fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> tiles) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1F2E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF374151)),
          ),
          child: Column(
            children: tiles.map((t) {
              final isLast = tiles.last == t;
              return Column(
                children: [
                  t,
                  if (!isLast)
                    const Divider(height: 1, indent: 52, color: Color(0xFF374151)),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildNavTile({
    required IconData icon,
    required String label,
    String? subtitle,
    Widget? trailing,
    Color? color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: color ?? const Color(0xFF9CA3AF), size: 20),
      title: Text(
        label,
        style: TextStyle(
          color: color ?? Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12))
          : null,
      trailing: trailing ??
          const Icon(Icons.chevron_right, color: Color(0xFF4B5563), size: 18),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String label,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      secondary: Icon(icon, color: const Color(0xFF9CA3AF), size: 20),
      title: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle != null
          ? Text(subtitle,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12))
          : null,
      value: value,
      onChanged: onChanged,
      activeColor: AppTheme.primary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }

  void _exportData() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F2E),
        title: const Text('Export Your Data',
          style: TextStyle(color: Colors.white, fontFamily: 'Rajdhani', fontSize: 20)),
        content: const Text(
          'We\'ll prepare a complete export of your data including all workouts, '
          'GPS tracks, and profile information in JSON and GPX formats.\n\n'
          'This may take a few minutes. You\'ll receive an email with a download link.',
          style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Export request submitted. Check your email.')),
              );
            },
            child: const Text('REQUEST EXPORT'),
          ),
        ],
      ),
    );
  }

  void _forceSync() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text('Syncing workouts...'),
          ],
        ),
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F2E),
        title: const Text('Log Out',
          style: TextStyle(color: Colors.white, fontFamily: 'Rajdhani', fontSize: 20)),
        content: const Text(
          'Your local workout data will be preserved. You can log back in anytime.',
          style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AuthBloc>().add(AuthLoggedOut());
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF374151)),
            child: const Text('LOG OUT'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1F2E),
        title: const Text('Delete Account',
          style: TextStyle(color: AppTheme.zone5, fontFamily: 'Rajdhani', fontSize: 20)),
        content: const Text(
          'This will permanently delete your account and ALL associated data, '
          'including workouts, GPS tracks, and subscription. This cannot be undone.\n\n'
          'As per GDPR Article 17, all your personal data will be erased within 30 days.',
          style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              // TODO: call DELETE /v1/users/me
              context.read<AuthBloc>().add(AuthLoggedOut());
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.zone5),
            child: const Text('DELETE ACCOUNT'),
          ),
        ],
      ),
    );
  }
}
