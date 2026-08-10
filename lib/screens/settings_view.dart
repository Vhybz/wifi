import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import 'login_screen.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseServiceProvider);
    final themeData = ref.watch(themeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        children: [
          // Section: Appearance
          _buildSectionHeader(context, 'APPEARANCE'),
          _buildThemeColorPicker(context, themeData),
          _buildSettingTile(
            context,
            'Dark Mode',
            Icons.dark_mode_outlined,
            trailing: Switch(
              value: themeData.isDarkMode,
              onChanged: (v) => themeData.toggleTheme(),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Section: Security
          _buildSectionHeader(context, 'SECURITY'),
          _buildSettingTile(
            context,
            'Auto-Scan Network',
            Icons.radar_rounded,
            trailing: Switch(value: true, onChanged: (v) {}),
          ),
          _buildSettingTile(
            context,
            'Push Notifications',
            Icons.notifications_active_outlined,
            trailing: Switch(value: true, onChanged: (v) {}),
          ),
          
          const SizedBox(height: 20),
          
          // Section: General
          _buildSectionHeader(context, 'GENERAL'),
          _buildSettingTile(context, 'Network History', Icons.history_rounded),
          _buildSettingTile(context, 'Privacy Policy', Icons.privacy_tip_outlined),
          _buildSettingTile(context, 'Help & Support', Icons.help_outline_rounded),
          
          const SizedBox(height: 40),
          
          // Sign Out Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ElevatedButton.icon(
              onPressed: () {
                ref.read(isGuestProvider.notifier).state = false;
                supabase.signOut();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
                foregroundColor: Colors.redAccent,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('SIGN OUT', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          
          const SizedBox(height: 50),
          Center(
            child: Opacity(
              opacity: 0.5,
              child: Column(
                children: [
                  Image.asset('assets/icon.png', height: 40),
                  const SizedBox(height: 10),
                  const Text('Wi-Fi Security Auditor', style: TextStyle(fontSize: 12)),
                  const Text('Version 1.0.0 (Build 42)', style: TextStyle(fontSize: 10)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(25, 0, 25, 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: Theme.of(context).colorScheme.primary,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildThemeColorPicker(BuildContext context, dynamic themeData) {
    final colors = [
      const Color(0xFF9575CD), // Purple
      const Color(0xFF00C853), // Green
      const Color(0xFF00B0FF), // Blue
      const Color(0xFFFF4081), // Pink
      const Color(0xFFFFAB40), // Orange
      const Color(0xFFE0E0E0), // Grey/Silver
    ];

    return Container(
      height: 70,
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: colors.length,
        itemBuilder: (context, index) {
          final color = colors[index];
          final isSelected = themeData.primaryColor.toARGB32() == color.toARGB32();

          return GestureDetector(
            onTap: () => themeData.setPrimaryColor(color),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: isSelected 
                  ? Border.all(color: Theme.of(context).colorScheme.onSurface, width: 3)
                  : null,
                boxShadow: [
                  if (isSelected)
                    BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 10, spreadRadius: 2)
                ],
              ),
              child: isSelected 
                ? const Icon(Icons.check, color: Colors.white) 
                : null,
            ),
          );
        },
      ),
    );
  }

  Widget _buildSettingTile(BuildContext context, String title, IconData icon, {Widget? trailing}) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: primaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: primaryColor, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: Colors.grey),
      onTap: trailing == null ? () {} : null,
    );
  }
}
