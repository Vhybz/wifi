import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_network_speed_test/flutter_network_speed_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:workmanager/workmanager.dart';
import 'services/hive_service.dart';
import 'services/notification_service.dart';
import 'services/network_service.dart';
import 'screens/splash_screen.dart';
import 'core/providers.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final hive = HiveService();
      await hive.init();
      
      final network = NetworkService();
      final localIp = await network.getLocalIp();
      if (localIp == null) return true;
      
      final subnet = network.getSubnetSync(localIp);
      if (subnet == null) return true;

      final List<DiscoveredDevice> found = [];
      await for (final device in network.scanSubnet(subnet)) {
        found.add(device);
      }

      final cached = hive.getCachedDevices();
      final cachedIps = cached.map((d) => d.ipAddress).toSet();
      
      final newDevices = found.where((d) => !cachedIps.contains(d.ip)).toList();
      
      if (newDevices.isNotEmpty) {
        final notifications = NotificationService();
        await notifications.init();
        notifications.showSecurityAlert(
          'New Device Detected',
          '${newDevices.length} unknown device(s) joined your network.',
        );
      }
      
      return true;
    } catch (e) {
      return false;
    }
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable Edge-to-Edge
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  try {
    await Future.wait([
      HiveService().init(),
      NotificationService().init(),
      dotenv.load(fileName: "assets/.env"),
      Workmanager().initialize(callbackDispatcher),
    ]);
    
    // Register periodic task
    Workmanager().registerPeriodicTask(
      "wifi-scan-monitor",
      "periodicScan",
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
    );
    
    final url = dotenv.get('SUPABASE_URL', fallback: '');
    final anonKey = dotenv.get('SUPABASE_ANON_KEY', fallback: '');
    
    if (url.isNotEmpty && anonKey.isNotEmpty) {
      await Supabase.initialize(
        url: url,
        publishableKey: anonKey,
      );
    }
  } catch (e) {
    debugPrint('Critical Initialization Error: $e');
  }

  runApp(
    SpeedTestProvider(
      args: const SpeedTestArgs(duration: Duration(seconds: 15)),
      child: const ProviderScope(
        child: SecureNetApp(),
      ),
    ),
  );
}

class SecureNetApp extends ConsumerWidget {
  const SecureNetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final isDark = theme.isDarkMode;

    // Apply System UI Overlay Style based on theme
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    ));

    return MaterialApp(
      title: 'SecureNet',
      debugShowCheckedModeBanner: false,
      themeMode: theme.themeMode,
      theme: _buildTheme(Brightness.light, theme.primaryColor),
      darkTheme: _buildTheme(Brightness.dark, theme.primaryColor),
      home: const SplashScreen(),
    );
  }

  ThemeData _buildTheme(Brightness brightness, Color primaryColor) {
    final isDark = brightness == Brightness.dark;
    
    return ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: isDark ? const Color(0xFF000B1A) : const Color(0xFFF5F7FA),
      cardColor: isDark ? const Color(0xFF001529) : Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: brightness,
        primary: primaryColor, 
        secondary: const Color(0xFF0091EA),
        surface: isDark ? const Color(0xFF001529) : Colors.white,
      ),
      textTheme: GoogleFonts.interTextTheme(
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primaryColor.withValues(alpha: 0.03),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: isDark ? Colors.white : const Color(0xFF1A1C1E),
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(
          color: isDark ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF1A1C1E),
        ),
      ),
      useMaterial3: true,
    );
  }
}
