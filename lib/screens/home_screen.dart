import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import 'dashboard_view.dart';
import 'devices_view.dart';
import 'scans_view.dart';
import 'alerts_view.dart';
import 'insights_view.dart';
import 'map_view.dart';
import 'topology_view.dart';
import 'settings_view.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Initialize Background Sync
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(syncServiceProvider).init();
      ref.read(syncServiceProvider).performSync();
    });
  }

  final List<Widget> _views = [
    const DashboardView(),
    const TopologyView(),
    const DevicesView(),
    const ScansView(),
    const AlertsView(),
    const InsightsView(),
    const MapView(),
    const SettingsView(),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(navigationProvider);
    final alertCount = ref.watch(alertCountProvider);
    final theme = ref.watch(themeProvider);
    final supabase = ref.watch(supabaseServiceProvider);
    final appTheme = Theme.of(context);

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(70),
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: AppBar(
              centerTitle: true,
              elevation: 0,
              backgroundColor: appTheme.scaffoldBackgroundColor.withValues(alpha: 0.7),
              leading: Builder(
                builder: (context) => Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: appTheme.colorScheme.onSurface.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.menu_rounded, 
                        color: appTheme.colorScheme.onSurface, 
                        size: 24),
                    ),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                ),
              ),
              title: Text(
                'Wi-Fi Auditor',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: appTheme.colorScheme.onSurface,
                ),
              ),
              actions: [
                // Theme Toggle
                IconButton(
                  onPressed: () => theme.toggleTheme(),
                  icon: Icon(
                    theme.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                    color: appTheme.colorScheme.onSurface.withValues(alpha: 0.6),
                    size: 22,
                  ),
                ),
                // Profile Quick Link
                Padding(
                  padding: const EdgeInsets.only(right: 16, left: 4),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: appTheme.colorScheme.primary.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: appTheme.colorScheme.primary.withValues(alpha: 0.1),
                        child: Icon(Icons.person_outline, 
                          size: 18, 
                          color: appTheme.colorScheme.primary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      drawer: _buildImprovedDrawer(context, theme, supabase, selectedIndex, alertCount),
      body: SafeArea(
        child: _views[selectedIndex],
      ),
    );
  }

  Widget _buildImprovedDrawer(BuildContext context, dynamic theme, dynamic supabase, int selectedIndex, int alertCount) {
    final user = supabase.currentUser;
    final appTheme = Theme.of(context);

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.65,
      backgroundColor: appTheme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildHeader(context, user),
                  const SizedBox(height: 20),
                  _buildMenuItem(0, Icons.dashboard_rounded, 'Dashboard', selectedIndex),
                  _buildMenuItem(1, Icons.hub_rounded, 'Device Map', selectedIndex),
                  _buildMenuItem(2, Icons.devices_rounded, 'Devices', selectedIndex),
                  _buildMenuItem(3, Icons.history_rounded, 'Scans', selectedIndex),
                  _buildMenuItem(4, Icons.notifications_active_rounded, 'Alerts', selectedIndex, 
                      badge: alertCount > 0 ? alertCount.toString() : null),
                  _buildMenuItem(5, Icons.analytics_rounded, 'Insights', selectedIndex),
                  _buildMenuItem(6, Icons.map_rounded, 'GPS History', selectedIndex),
                  _buildMenuItem(7, Icons.settings_suggest_rounded, 'Settings', selectedIndex),
                ],
              ),
            ),
          ),
          const Divider(indent: 20, endIndent: 20),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
            leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            title: const Text(
              'Sign Out',
              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
            ),
            onTap: () {
              ref.read(isGuestProvider.notifier).state = false;
              supabase.signOut();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, dynamic user) {
    final isGuest = ref.watch(isGuestProvider);
    final appTheme = Theme.of(context);
    final metadata = user?.userMetadata ?? {};
    final firstName = metadata['first_name'] ?? '';
    final surname = metadata['surname'] ?? '';
    
    String displayName = 'Guest Auditor';
    String displayEmail = 'Scanning active...';

    if (!isGuest && user != null) {
      displayName = firstName.isNotEmpty ? '$firstName $surname' : (user.email?.split('@')[0] ?? 'Security Auditor');
      displayEmail = user.email ?? '';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(25, 60, 25, 30),
      decoration: BoxDecoration(
        color: appTheme.colorScheme.primary.withValues(alpha: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Material(
                elevation: 2,
                shape: const CircleBorder(),
                color: Colors.white,
                child: const Padding(
                  padding: EdgeInsets.all(2.0),
                  child: CircleAvatar(
                    radius: 35,
                    backgroundColor: Colors.white,
                    backgroundImage: AssetImage('assets/icon.png'),
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isGuest ? Colors.grey.withValues(alpha: 0.1) : Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isGuest ? 'GUEST' : 'PRO',
                  style: TextStyle(
                    color: isGuest ? Colors.grey : Colors.orange, 
                    fontWeight: FontWeight.bold, 
                    fontSize: 10
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            displayName,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          Text(
            displayEmail,
            style: TextStyle(fontSize: 14, color: appTheme.textTheme.bodySmall?.color),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(int index, IconData icon, String title, int selectedIndex, {String? badge}) {
    final isSelected = selectedIndex == index;
    final appTheme = Theme.of(context);
    final primaryColor = appTheme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
      child: InkWell(
        onTap: () {
          ref.read(navigationProvider.notifier).state = index;
          Navigator.pop(context);
        },
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? primaryColor.withValues(alpha: 0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 24,
                color: isSelected ? primaryColor : Colors.grey,
              ),
              const SizedBox(width: 20),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? primaryColor : appTheme.textTheme.bodyLarge?.color,
                ),
              ),
              const Spacer(),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected ? primaryColor : Colors.redAccent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
