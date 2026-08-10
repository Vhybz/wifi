import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../services/backend_service.dart';
import '../services/supabase_service.dart';
import '../services/network_service.dart';
import '../services/permission_service.dart';
import '../services/hive_service.dart';
import '../services/security_analysis_service.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';
import 'theme_provider.dart';

final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  final hive = ref.watch(hiveServiceProvider);
  return SupabaseService(hive);
});

final hiveServiceProvider = Provider<HiveService>((ref) {
  return HiveService();
});

final securityAnalysisProvider = Provider<SecurityAnalysisService>((ref) {
  return SecurityAnalysisService();
});

final backendServiceProvider = Provider<BackendService>((ref) {
  final baseUrl = dotenv.get('BACKEND_URL', fallback: 'http://localhost:8000');
  return BackendService(baseUrl: baseUrl);
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final networkServiceProvider = Provider<NetworkService>((ref) {
  return NetworkService();
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return PermissionService();
});

final syncServiceProvider = Provider<SyncService>((ref) {
  final supabase = ref.watch(supabaseServiceProvider);
  final hive = ref.watch(hiveServiceProvider);
  return SyncService(supabase, hive);
});

final themeProvider = ChangeNotifierProvider<ThemeProvider>((ref) {
  return ThemeProvider();
});

final wifiSsidProvider = FutureProvider<String?>((ref) async {
  final network = ref.watch(networkServiceProvider);
  return await network.getWifiName();
});

final devicesStreamProvider = StreamProvider<List<DeviceModel>>((ref) async* {
  final supabase = ref.watch(supabaseServiceProvider);
  final hive = ref.watch(hiveServiceProvider);
  final isGuest = ref.watch(isGuestProvider);

  // Yield cached data first
  yield hive.getCachedDevices();

  // If guest, stop here
  if (isGuest) return;

  // Then subscribe to remote updates and sync to Hive
  try {
    await for (final list in supabase.subscribeToDevices()) {
      final devices = list.map((json) => DeviceModel.fromJson(json)).toList();
      await hive.saveDevices(devices);
      yield devices;
    }
  } catch (e) {
    debugPrint('Supabase Realtime Error: $e');
    // Continue showing cached data on error
  }
});

final scansStreamProvider = StreamProvider<List<ScanModel>>((ref) async* {
  final supabase = ref.watch(supabaseServiceProvider);
  final hive = ref.watch(hiveServiceProvider);
  final isGuest = ref.watch(isGuestProvider);

  // Yield cached data first
  yield hive.getCachedScans();

  // If guest, stop here
  if (isGuest) return;

  // Then subscribe to remote updates and sync to Hive
  try {
    await for (final list in supabase.subscribeToScans()) {
      final scans = list.map((json) => ScanModel.fromJson(json)).toList();
      for (var s in scans) {
        await hive.saveScan(s);
      }
      yield scans;
    }
  } catch (e) {
    debugPrint('Supabase Realtime Error: $e');
    // Continue showing cached data on error
  }
});

final deviceFilterProvider = StateProvider<String>((ref) => 'All');
final alertFilterProvider = StateProvider<String>((ref) => 'All');

final navigationProvider = StateProvider<int>((ref) => 0);

final securityScoreHistoryProvider = Provider<List<double>>((ref) {
  final scansAsync = ref.watch(scansStreamProvider);
  final analyzer = ref.read(securityAnalysisProvider);
  final devicesAsync = ref.watch(devicesStreamProvider);
  
  return scansAsync.when(
    data: (scans) {
      // In a real app, we'd store the score in the ScanModel. 
      // For now, let's just use the current score as the latest data point
      // and generate some mock historical data for visualization.
      final currentScore = analyzer.calculateSecurityScore(devicesAsync.asData?.value ?? []);
      return [75.0, 82.0, 78.0, 85.0, currentScore.toDouble()];
    },
    loading: () => [80.0],
    error: (_, __) => [70.0],
  );
});

final isGuestProvider = StateProvider<bool>((ref) => false);

final alertCountProvider = Provider<int>((ref) {
  final devicesAsync = ref.watch(devicesStreamProvider);
  return devicesAsync.when(
    data: (devices) {
      int count = 0;
      for (var d in devices) {
        if (d.openPorts.contains(23)) {
          count++;
        } else if (d.openPorts.isNotEmpty) {
          count++;
        }
        if (!d.isTrusted) {
          count++;
        }
      }
      return count;
    },
    loading: () => 0,
    error: (err, stack) => 0,
  );
});
