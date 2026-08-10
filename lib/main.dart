import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'services/hive_service.dart';
import 'services/notification_service.dart';
import 'screens/splash_screen.dart';
import 'core/providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Performance optimization: prevent runtime fetching if network is unstable
  GoogleFonts.config.allowRuntimeFetching = false;

  try {
    // Initialize Hive
    final hiveService = HiveService();
    await hiveService.init();

    // Initialize Notifications
    final notificationService = NotificationService();
    await notificationService.init();

    // Attempt to load .env
    await dotenv.load(fileName: "assets/.env");
    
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
    const ProviderScope(
      child: WifiAuditorApp(),
    ),
  );
}

class WifiAuditorApp extends ConsumerWidget {
  const WifiAuditorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);

    return MaterialApp(
      title: 'Wi-Fi Security Auditor',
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
      scaffoldBackgroundColor: isDark ? const Color(0xFF0B0E11) : const Color(0xFFF8F9FA),
      cardColor: isDark ? const Color(0xFF15191C) : Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: brightness,
        primary: primaryColor,
        secondary: const Color(0xFF0091EA),
        surface: isDark ? const Color(0xFF15191C) : Colors.white,
      ),
      textTheme: GoogleFonts.interTextTheme(
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: isDark ? Colors.white : const Color(0xFF1A1C1E),
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: isDark ? Colors.white : const Color(0xFF1A1C1E)),
      ),
      useMaterial3: true,
    );
  }
}
