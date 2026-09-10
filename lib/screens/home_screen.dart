import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import 'dashboard_view.dart';
import 'devices_view.dart';
import 'scans_view.dart';
import 'map_view.dart';
import 'settings_view.dart';
import 'alerts_view.dart';
import 'insights_view.dart';
import 'topology_view.dart';
import 'security_report_view.dart';
import 'profile_screen.dart';
import 'login_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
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
    const SecurityReportView(),
    const ProfileScreen(),
    const SettingsView(),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(navigationProvider);
    final user = ref.watch(currentUserProvider);
    final avatarUrl = user?.userMetadata?['avatar_url'];
    
    // Initialize background services
    ref.watch(networkTrafficProvider);

    final effectiveIndex = selectedIndex >= _views.length ? 0 : selectedIndex;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        
        final history = ref.read(navHistoryProvider.notifier);
        final lastIndex = history.pop();
        
        if (lastIndex != null) {
          ref.read(navigationProvider.notifier).state = lastIndex;
        } else {
          // If no history and we are not on Dashboard, go to Dashboard
          if (selectedIndex != 0) {
            ref.read(navigationProvider.notifier).state = 0;
          } else {
            // Already on Dashboard, stay in app
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Swipe back or use Home to minimize.'),
                duration: Duration(seconds: 1),
              ),
            );
          }
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _buildDrawer(context, user, avatarUrl),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          title: Text(
            _getTitle(effectiveIndex),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(
                ref.watch(themeProvider).isDarkMode 
                    ? Icons.light_mode_rounded 
                    : Icons.dark_mode_rounded,
              ),
              onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
            ),
            if (effectiveIndex == 0) // Show on Dashboard
              Padding(
                padding: const EdgeInsets.only(right: 15.0),
                child: GestureDetector(
                  onTap: () {
                    ref.read(navHistoryProvider.notifier).push(8);
                    ref.read(navigationProvider.notifier).state = 8; // Profile tab
                  },
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) 
                        ? NetworkImage(avatarUrl) 
                        : null,
                    child: (avatarUrl == null || avatarUrl.isEmpty)
                        ? const Icon(Icons.person_rounded, size: 18, color: Colors.grey)
                        : null,
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          bottom: true,
          child: _views[effectiveIndex],
        ),
      ),
    );
  }

  String _getTitle(int index) {
    switch (index) {
      case 0: return 'Dashboard';
      case 1: return 'Topology';
      case 2: return 'Devices';
      case 3: return 'Scan History';
      case 4: return 'Alerts';
      case 5: return 'Insights';
      case 6: return 'Maps';
      case 7: return 'Security Report';
      case 8: return 'Profile';
      case 9: return 'Settings';
      default: return 'SecureNet';
    }
  }

  Widget _buildDrawer(BuildContext context, dynamic user, String? avatarUrl) {
    final theme = Theme.of(context);
    final selectedIndex = ref.watch(navigationProvider);
    final isGuest = ref.watch(isGuestProvider);
    final alertCount = ref.watch(alertCountProvider);
    
    final firstName = user?.userMetadata?['first_name'] ?? (isGuest ? 'Guest' : 'User');
    final surname = user?.userMetadata?['surname'] ?? (isGuest ? 'Auditor' : '');
    final email = user?.email ?? (isGuest ? 'Guest Session' : 'Scanning active...');

    return Drawer(
      backgroundColor: Theme.of(context).drawerTheme.backgroundColor,
      width: MediaQuery.of(context).size.width * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Section with subtle theme background
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.colorScheme.primary.withValues(alpha: 0.08),
                  theme.colorScheme.primary.withValues(alpha: 0.02),
                  theme.drawerTheme.backgroundColor ?? Colors.transparent,
                ],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(25, 60, 25, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () {
                        ref.read(navHistoryProvider.notifier).push(8);
                        ref.read(navigationProvider.notifier).state = 8;
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.1), width: 2),
                          boxShadow: [
                            BoxShadow(color: theme.colorScheme.primary.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 5))
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 35,
                          backgroundColor: theme.cardColor,
                          backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) 
                              ? NetworkImage(avatarUrl) 
                              : null,
                          child: (avatarUrl == null || avatarUrl.isEmpty)
                              ? Icon(Icons.person_outline_rounded, color: theme.colorScheme.primary.withValues(alpha: 0.5), size: 30)
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 25),
                Text(
                  '$firstName\n$surname',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  email,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                ),
              ],
            ),
          ),

          // Menu Items
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildDrawerItem(0, Icons.grid_view_rounded, 'Dashboard', selectedIndex),
                  _buildDrawerItem(1, Icons.hub_outlined, 'Topology', selectedIndex),
                  _buildDrawerItem(2, Icons.desktop_windows_outlined, 'Devices', selectedIndex),
                  _buildDrawerItem(3, Icons.history_rounded, 'Scan History', selectedIndex),
                  _buildDrawerItem(4, Icons.notifications_none_rounded, 'Alerts', selectedIndex, 
                    badge: alertCount > 0 ? alertCount.toString() : null), 
                  _buildDrawerItem(5, Icons.analytics_outlined, 'Insights', selectedIndex),
                  _buildDrawerItem(6, Icons.map_outlined, 'Maps', selectedIndex),
                  _buildDrawerItem(7, Icons.gpp_maybe_rounded, 'Security Report', selectedIndex),
                  _buildDrawerItem(8, Icons.person_outline_rounded, 'Profile', selectedIndex),
                  _buildDrawerItem(9, Icons.settings_outlined, 'Settings', selectedIndex),
                ],
              ),
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 25),
            child: Divider(color: Colors.black12, thickness: 1),
          ),

          // Sign Out
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
            leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            title: const Text(
              'Sign Out',
              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 16),
            ),
            onTap: () async {
              ref.read(isGuestProvider.notifier).state = false;
              resetAppScanState(ref);
              await ref.read(supabaseServiceProvider).signOut();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(int index, IconData icon, String title, int selectedIndex, {String? badge}) {
    final theme = Theme.of(context);
    final isSelected = index == selectedIndex;
    final primaryColor = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
      child: InkWell(
        onTap: () {
          ref.read(navHistoryProvider.notifier).push(index);
          ref.read(navigationProvider.notifier).state = index;
          Navigator.pop(context);
        },
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? primaryColor.withValues(alpha: 0.08) : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 24,
                    color: isSelected ? primaryColor : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 20),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                      color: isSelected ? primaryColor : theme.colorScheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
            if (isSelected)
              Positioned(
                left: 0,
                top: 12,
                bottom: 12,
                child: Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
