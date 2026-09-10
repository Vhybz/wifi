import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseServiceProvider);
    final user = supabase.currentUser;
    final isGuest = ref.watch(isGuestProvider);
    final hive = ref.watch(hiveServiceProvider);
    
    final scanInterval = ref.watch(scanIntervalProvider);
    final scanMode = ref.watch(scanModeProvider);
    final scanDepth = ref.watch(scanDepthProvider);
    final notificationsEnabled = ref.watch(notificationsEnabledProvider);

    final metadata = user?.userMetadata ?? {};
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    
    final firstName = metadata['first_name'] ?? (isGuest ? 'Guest' : 'User');
    final surname = metadata['surname'] ?? (isGuest ? 'Auditor' : '');
    final email = user?.email ?? (isGuest ? 'Guest Session' : 'Scanning active...');
    final phone = metadata['phone'] ?? 'Not provided'; 
    final location = metadata['location'] ?? 'Not detected'; 
    final isEmailVerified = user?.emailConfirmedAt != null || isGuest;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile Card
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 10)),
                  ],
                ),
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 35,
                              backgroundColor: primaryColor.withValues(alpha: 0.1),
                              backgroundImage: metadata['avatar_url'] != null ? NetworkImage(metadata['avatar_url']) : null,
                              child: metadata['avatar_url'] == null ? Text(
                                firstName.isNotEmpty ? firstName[0].toUpperCase() : 'U',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ) : null,
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$firstName $surname',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    email,
                                    style: TextStyle(
                                      color: theme.textTheme.bodySmall?.color,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (!isEmailVerified)
                                        _buildBadge('Email not verified', Colors.redAccent.withValues(alpha: 0.1), Colors.redAccent),
                                      _buildBadge(isGuest ? 'Guest Access' : 'Protected', primaryColor.withValues(alpha: 0.1), primaryColor),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (!isEmailVerified) ...[
                          const SizedBox(height: 15),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orangeAccent.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline_rounded, color: Colors.orangeAccent, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Please verify your email to secure your account data.',
                                    style: TextStyle(color: Colors.orangeAccent, fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 25),
                        if (!isEmailVerified)
                          TextButton.icon(
                            onPressed: () {},
                            icon: Icon(Icons.email_outlined, size: 18, color: primaryColor),
                            label: Text(
                              'Resend verification email',
                              style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
                            ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        const SizedBox(height: 20),
                        Text(
                          'Phone: $phone',
                          style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Location: $location',
                          style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                        ),
                      ],
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                        icon: const Icon(Icons.edit_rounded, color: Colors.blueAccent, size: 22),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const ProfileScreen()),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 35),
            _buildSectionTitle(context, 'APPEARANCE'),
            const SizedBox(height: 15),
            _buildThemePicker(context, ref),

            const SizedBox(height: 35),
            _buildSectionTitle(context, 'SECURITY PREFERENCES'),
            const SizedBox(height: 15),
            _buildSettingTile(
              context,
              icon: Icons.access_time_rounded,
              title: 'Scan interval',
              subtitle: 'How often to automatically scan',
              value: scanInterval == 0 ? 'Manual only' : 'Every $scanInterval hours',
              onTap: () => _showIntervalDialog(context, ref, scanInterval),
            ),
            _buildSettingTile(
              context,
              icon: Icons.qr_code_scanner_rounded,
              title: 'Default scan mode',
              subtitle: 'Real or demo scan data',
              value: '$scanMode Mode',
              onTap: () => _showScanModeDialog(context, ref, scanMode),
            ),
            _buildSettingTile(
              context,
              icon: Icons.biotech_rounded,
              title: 'Default scan depth',
              subtitle: 'Choose default engine depth',
              value: '$scanDepth Scan',
              onTap: () => _showScanDepthDialog(context, ref, scanDepth),
            ),

            const SizedBox(height: 35),
            _buildSectionTitle(context, 'NOTIFICATIONS'),
            const SizedBox(height: 15),
            _buildSettingTile(
              context,
              icon: Icons.notifications_rounded,
              title: 'Enable notifications',
              subtitle: 'Receive security alerts',
              isSwitch: true,
              switchValue: notificationsEnabled,
              onChanged: (val) {
                ref.read(notificationsEnabledProvider.notifier).state = val;
                hive.setNotificationsEnabled(val);
              },
            ),
            _buildSettingTile(
              context,
              icon: Icons.calendar_today_rounded,
              title: 'Daily security summary',
              subtitle: 'Get one report every morning',
              isSwitch: true,
              switchValue: ref.watch(dailySummaryEnabledProvider),
              onChanged: (val) {
                ref.read(dailySummaryEnabledProvider.notifier).state = val;
                hive.setDailySummaryEnabled(val);
              },
            ),

            const SizedBox(height: 35),
            _buildSectionTitle(context, 'ACCOUNT'),
            const SizedBox(height: 15),
            _buildSettingTile(
              context,
              icon: Icons.verified_user_rounded,
              title: 'Privacy and data',
              subtitle: 'Control what gets stored and synced',
              onTap: () => _showPrivacySettings(context, ref),
            ),
            _buildSettingTile(
              context,
              icon: Icons.info_outline_rounded,
              title: 'About SecureNet',
              subtitle: 'Version 1.0.0+1',
              onTap: () => _showAboutDialog(context),
            ),
            _buildSettingTile(
              context,
              icon: Icons.logout_rounded,
              title: 'Log out',
              subtitle: 'Sign out of your SecureNet account',
              color: Colors.redAccent,
              onTap: () {
                _confirmSignOut(context, ref, supabase);
              },
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'SecureNet',
      applicationVersion: '1.0.0+1',
      applicationIcon: Image.asset('assets/icon1.png', width: 50, height: 50, errorBuilder: (context, error, stackTrace) => const Icon(Icons.wifi_lock_rounded, size: 50, color: Colors.blueAccent)),
      children: [
        const Text('SecureNet is a comprehensive network security auditor designed to protect your home and office environment.'),
        const SizedBox(height: 10),
        const Text('Developed for advanced vulnerability detection and real-time monitoring.'),
      ],
    );
  }

  Future<void> _showPrivacySettings(BuildContext context, WidgetRef ref) async {
    final hive = ref.read(hiveServiceProvider);
    final supabase = ref.read(supabaseServiceProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Privacy & Data Control', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text('Manage your data footprint and synchronization preferences.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 25),
            
            _buildActionItem(
              context,
              title: 'Clear Local Cache',
              subtitle: 'Removes all saved scans and devices from this device.',
              icon: Icons.cleaning_services_rounded,
              onTap: () async {
                final confirm = await _confirmAction(context, 'Clear Local Cache?', 'This will wipe your local history. Remote data will remain safe.');
                if (confirm) {
                  await hive.clearCache();
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Local cache cleared')));
                  }
                }
              },
            ),
            
            _buildActionItem(
              context,
              title: 'Delete History from Cloud',
              subtitle: 'Permanently deletes all your records from SecureNet servers.',
              icon: Icons.cloud_off_rounded,
              color: Colors.redAccent,
              onTap: () async {
                final confirm = await _confirmAction(context, 'Delete Cloud Data?', 'This action is irreversible. All your scan history will be gone.');
                if (confirm) {
                  await supabase.clearAllScans();
                  await supabase.clearAllDevices();
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cloud history deleted')));
                  }
                }
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildActionItem(BuildContext context, {required String title, required String subtitle, required IconData icon, required VoidCallback onTap, Color? color}) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: (color ?? Colors.blue).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color ?? Colors.blue, size: 20),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      contentPadding: EdgeInsets.zero,
    );
  }

  Future<bool> _confirmAction(BuildContext context, String title, String content) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('CONFIRM')),
        ],
      ),
    ) ?? false;
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref, dynamic supabase) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to log out of SecureNet?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('LOG OUT', style: TextStyle(color: Colors.redAccent))
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ref.read(isGuestProvider.notifier).state = false;
      resetAppScanState(ref);
      await supabase.signOut();
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _showIntervalDialog(BuildContext context, WidgetRef ref, int current) async {
    final hive = ref.read(hiveServiceProvider);
    final intervals = [0, 1, 4, 8, 12, 24];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Scan Interval'),
        content: SizedBox(
          width: double.maxFinite,
          child: RadioGroup<int>(
            groupValue: current,
            onChanged: (newVal) {
              if (newVal != null) {
                ref.read(scanIntervalProvider.notifier).state = newVal;
                hive.setScanInterval(newVal);
                Navigator.pop(context);
              }
            },
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: intervals.length,
              itemBuilder: (context, index) {
                final val = intervals[index];
                return RadioListTile<int>(
                  title: Text(val == 0 ? 'Manual (Disabled)' : 'Every $val hours'),
                  value: val,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showScanModeDialog(BuildContext context, WidgetRef ref, String current) async {
    final hive = ref.read(hiveServiceProvider);
    final modes = ['Real', 'Demo'];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Scan Mode'),
        content: RadioGroup<String>(
          groupValue: current,
          onChanged: (val) {
            if (val != null) {
              ref.read(scanModeProvider.notifier).state = val;
              hive.setScanMode(val);
              Navigator.pop(context);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: modes.map((mode) => RadioListTile<String>(
              title: Text('$mode Mode'),
              subtitle: Text(mode == 'Real' ? 'Uses actual network discovery' : 'Simulated data for testing'),
              value: mode,
            )).toList(),
          ),
        ),
      ),
    );
  }

  Future<void> _showScanDepthDialog(BuildContext context, WidgetRef ref, String current) async {
    final hive = ref.read(hiveServiceProvider);
    final depths = ['Normal', 'Deep'];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Default Scan Depth'),
        content: RadioGroup<String>(
          groupValue: current,
          onChanged: (val) {
            if (val != null) {
              ref.read(scanDepthProvider.notifier).state = val;
              hive.setScanDepth(val);
              Navigator.pop(context);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: depths.map((depth) => RadioListTile<String>(
              title: Text('$depth Scan'),
              subtitle: Text(depth == 'Normal' ? 'Basic subnet discovery' : 'Intensive IP range & port audit'),
              value: depth,
            )).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(String label, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Text(
        title,
        style: TextStyle(
          color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.5),
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSettingTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    String? value,
    bool isSwitch = false,
    bool switchValue = false,
    VoidCallback? onTap,
    ValueChanged<bool>? onChanged,
    Color? color,
  }) {
    final theme = Theme.of(context);
    final primaryColor = color ?? theme.colorScheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: primaryColor, size: 24),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: color ?? theme.colorScheme.onSurface, 
                      fontSize: 16, 
                      fontWeight: FontWeight.w600
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (isSwitch)
              Switch(
                value: switchValue,
                onChanged: onChanged,
                activeThumbColor: primaryColor,
              )
            else ...[
              if (value != null)
                Text(
                  value,
                  style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                ),
              if (onTap != null) ...[
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: color?.withValues(alpha: 0.5) ?? Colors.grey, size: 20),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildThemePicker(BuildContext context, WidgetRef ref) {
    final themeProviderState = ref.watch(themeProvider);
    final theme = Theme.of(context);
    
    final List<Color> themeColors = [
      const Color(0xFF00E5FF), // Cyan (Original)
      const Color(0xFF6200EA), // Deep Purple
      const Color(0xFF2962FF), // Royal Blue
      const Color(0xFF00C853), // Emerald Green
      const Color(0xFFFF6D00), // Sunset Orange
      const Color(0xFFFF1744), // Rose Red
      const Color(0xFFF50057), // Pink Accent
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Accent Color',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 15),
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 15),
              itemCount: themeColors.length,
              itemBuilder: (context, index) {
                final color = themeColors[index];
                final isSelected = themeProviderState.primaryColor == color;
                
                return GestureDetector(
                  onTap: () => ref.read(themeProvider.notifier).setPrimaryColor(color),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? theme.colorScheme.onSurface : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: isSelected 
                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                      : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
