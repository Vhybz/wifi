import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive/hive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/backend_service.dart';
import '../services/supabase_service.dart';
import '../services/network_service.dart';
import '../services/permission_service.dart';
import '../services/hive_service.dart';
import '../services/security_analysis_service.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';
import '../services/external_api_service.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';
import '../models/device_dot.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'theme_provider.dart';
import '../services/traffic_service.dart';
import 'dart:math' as math;

final scanningProvider = StateProvider<bool>((ref) => false);
final scanCancelledProvider = StateProvider<bool>((ref) => false);
final scanProgressProvider = StateProvider<double>((ref) => 0.0);
final scanStatusMessageProvider = StateProvider<String>((ref) => '');
final scanDevicesFoundProvider = StateProvider<int>((ref) => 0);
final isActiveDeepScanProvider = StateProvider<bool>((ref) => false);
final scanDiscoveredDevicesProvider = StateProvider<List<DiscoveredDevice>>((ref) => []);
final scanDiscoveredDotsProvider = StateProvider<List<DeviceDot>>((ref) => []);
final scanSummaryProvider = StateProvider<Map<String, dynamic>?>((ref) => null);
final scanStartTimeProvider = StateProvider<DateTime?>((ref) => null);

void resetAppScanState(WidgetRef ref) {
  ref.invalidate(scanningProvider);
  ref.invalidate(scanCancelledProvider);
  ref.invalidate(scanProgressProvider);
  ref.invalidate(scanStatusMessageProvider);
  ref.invalidate(scanDevicesFoundProvider);
  ref.invalidate(isActiveDeepScanProvider);
  ref.invalidate(scanDiscoveredDevicesProvider);
  ref.invalidate(scanDiscoveredDotsProvider);
  ref.invalidate(scanSummaryProvider);
  ref.invalidate(scanStartTimeProvider);
  ref.invalidate(devicesStreamProvider);
  ref.invalidate(scansStreamProvider);
  ref.invalidate(topologySelectedScanIdProvider);
}

final trafficServiceProvider = Provider<TrafficService>((ref) {
  return TrafficService();
});

final networkTrafficProvider = StreamProvider<void>((ref) async* {
  final network = ref.watch(networkServiceProvider);
  final traffic = ref.watch(trafficServiceProvider);
  final hive = ref.read(hiveServiceProvider);
  final scanMode = ref.watch(scanModeProvider);

  while (true) {
    final devices = hive.getCachedDevices();
    if (devices.isNotEmpty) {
      final List<DeviceModel> updatedDevices = [];
      final localIp = await network.getLocalIp();

      for (var device in devices) {
        String status = 'Inactive';
        double increment = 0.0;

        if (scanMode == 'Demo') {
          status = traffic.getDemoStatus();
          increment = traffic.estimateIncrement(device, status);
        } else {
          if (device.ipAddress == localIp) {
            status = 'Active';
            increment = traffic.getLocalUsageSim();
          } else {
            status = await network.checkActivity(device.ipAddress);
            increment = traffic.estimateIncrement(device, status);
          }
        }

        updatedDevices.add(device.copyWith(
          lastActivityStatus: status,
          estimatedUsageMB: device.estimatedUsageMB + increment,
        ));
      }

      await hive.saveDevices(updatedDevices);
    }
    
    await Future.delayed(const Duration(seconds: 10));
    yield null;
  }
});

final deviceInfoProvider = Provider<DeviceInfoPlugin>((ref) {
  return DeviceInfoPlugin();
});

final deviceInfoAsyncProvider = FutureProvider<BaseDeviceInfo>((ref) async {
  final plugin = ref.read(deviceInfoProvider);
  return await plugin.deviceInfo;
});

final localDeviceFindingsProvider = FutureProvider<List<SecurityFinding>>((ref) async {
  final deviceInfoAsync = ref.watch(deviceInfoAsyncProvider);
  final analyzer = ref.read(securityAnalysisProvider);
  
  final info = deviceInfoAsync.value;
  if (info == null) return [];
  return await analyzer.analyzeLocalDevice(info);
});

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

final externalApiServiceProvider = Provider<ExternalApiService>((ref) {
  final ipInfoToken = dotenv.get('IPINFO_TOKEN', fallback: '');
  final shodanApiKey = dotenv.get('SHODAN_API_KEY', fallback: '');
  return ExternalApiService(
    ipInfoToken: ipInfoToken,
    shodanApiKey: shodanApiKey,
  );
});

final connectivityProvider = StreamProvider<List<ConnectivityResult>>((ref) {
  return Connectivity().onConnectivityChanged;
});

final themeProvider = ChangeNotifierProvider<ThemeProvider>((ref) {
  final hive = ref.watch(hiveServiceProvider);
  return ThemeProvider(hive);
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange;
});

final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.value?.session?.user ?? Supabase.instance.client.auth.currentUser;
});

final wifiSsidProvider = FutureProvider<String?>((ref) async {
  final network = ref.watch(networkServiceProvider);
  return await network.getWifiName();
});

final wifiProtocolProvider = FutureProvider<String>((ref) async {
  final network = ref.watch(networkServiceProvider);
  return await network.getWifiSecurityProtocol();
});

final publicIpProvider = FutureProvider<String?>((ref) async {
  final externalApi = ref.watch(externalApiServiceProvider);
  return await externalApi.getPublicIp();
});

final publicIpInfoProvider = FutureProvider<IpInfo?>((ref) async {
  final publicIp = ref.watch(publicIpProvider).value;
  if (publicIp == null) return null;
  
  final externalApi = ref.watch(externalApiServiceProvider);
  return await externalApi.fetchIpInfo(publicIp);
});

final shodanInfoProvider = FutureProvider<ShodanHostInfo?>((ref) async {
  final publicIp = ref.watch(publicIpProvider).value;
  if (publicIp == null) return null;
  
  final externalApi = ref.watch(externalApiServiceProvider);
  return await externalApi.fetchShodanInfo(publicIp);
});

final remoteAnalysisProvider = FutureProvider.autoDispose<RemoteAnalysisReport?>((ref) async {
  final devicesAsync = ref.watch(devicesStreamProvider);
  final backend = ref.watch(backendServiceProvider);
  
  if (devicesAsync.value == null || devicesAsync.value!.isEmpty) return null;
  
  return await backend.analyzeNetwork(devicesAsync.value!);
});

final devicesStreamProvider = StreamProvider<List<DeviceModel>>((ref) async* {
  final supabase = ref.watch(supabaseServiceProvider);
  final hive = ref.read(hiveServiceProvider);
  final user = ref.watch(currentUserProvider);

  // 1. Yield initial cached data from Hive
  yield hive.getCachedDevices();

  // 2. Watch local Hive box for any changes (deletions, additions, sync updates)
  final box = Hive.box<DeviceModel>('devices');
  final localStream = box.watch().map((_) => hive.getCachedDevices());

  // Background Sync from Supabase
  if (user != null) {
    supabase.subscribeToDevices().listen((list) async {
      final devices = list.map((json) => DeviceModel.fromJson(json)).toList();
      await hive.saveDevices(devices);
    }).onError((e) => debugPrint('Supabase Devices Stream Error: $e'));
  }

  yield* localStream;
});

final scansStreamProvider = StreamProvider<List<ScanModel>>((ref) async* {
  final supabase = ref.watch(supabaseServiceProvider);
  final hive = ref.read(hiveServiceProvider);
  final user = ref.watch(currentUserProvider);

  // 1. Yield initial cached data from Hive
  yield hive.getCachedScans();

  // 2. Watch local Hive box for any changes
  final box = Hive.box<ScanModel>('scans');
  final localStream = box.watch().map((_) => hive.getCachedScans());

  // Background Sync from Supabase
  if (user != null) {
    supabase.subscribeToScans().listen((list) async {
      final scans = list.map((json) => ScanModel.fromJson(json)).toList();
      for (var s in scans) {
        await hive.saveScan(s.copyWith(isSynced: true));
      }
    }).onError((e) => debugPrint('Supabase Scans Stream Error: $e'));
  }

  yield* localStream;
});

final deviceFilterProvider = StateProvider<String>((ref) => 'All');
final deviceSearchProvider = StateProvider<String>((ref) => '');
final selectedDevicesProvider = StateProvider<Set<String>>((ref) => {});

final alertFilterProvider = StateProvider<String>((ref) => 'All');

final navigationProvider = StateProvider<int>((ref) => 0);

final navHistoryProvider = StateNotifierProvider<NavHistoryNotifier, List<int>>((ref) {
  return NavHistoryNotifier();
});

class NavHistoryNotifier extends StateNotifier<List<int>> {
  NavHistoryNotifier() : super([0]);

  void push(int index) {
    if (state.last == index) return;
    state = [...state, index];
  }

  int? pop() {
    if (state.length <= 1) return null;
    final newState = List<int>.from(state);
    newState.removeLast();
    state = newState;
    return state.last;
  }
}

final selectedScansProvider = StateProvider<Set<String>>((ref) => {});

final topologySelectedScanIdProvider = StateProvider<String?>((ref) => null);

final securityScoreHistoryProvider = Provider<List<double>>((ref) {
  final scansAsync = ref.watch(scansStreamProvider);
  
  return scansAsync.when(
    data: (scans) {
      if (scans.isEmpty) {
        // Default to 100 if no scans yet
        return [100.0];
      }
      return scans.map((s) => s.riskScore.toDouble()).toList();
    },
    loading: () => [],
    error: (err, stack) => [],
  );
});

final isGuestProvider = StateProvider<bool>((ref) => false);

final scanIntervalProvider = StateProvider<int>((ref) {
  final hive = ref.read(hiveServiceProvider);
  return hive.getScanInterval();
});

final scanModeProvider = StateProvider<String>((ref) {
  final hive = ref.read(hiveServiceProvider);
  return hive.getScanMode();
});

final scanDepthProvider = StateProvider<String>((ref) {
  final hive = ref.read(hiveServiceProvider);
  return hive.getScanDepth();
});

final notificationsEnabledProvider = StateProvider<bool>((ref) {
  final hive = ref.read(hiveServiceProvider);
  return hive.getNotificationsEnabled();
});

final dailySummaryEnabledProvider = StateProvider<bool>((ref) {
  final hive = ref.read(hiveServiceProvider);
  return hive.getDailySummaryEnabled();
});

final ignoredAlertsProvider = StateProvider<Set<String>>((ref) {
  final hive = ref.read(hiveServiceProvider);
  return hive.getIgnoredAlerts().toSet();
});

final alertCountProvider = Provider<int>((ref) {
  final devicesAsync = ref.watch(devicesStreamProvider);
  final localFindingsAsync = ref.watch(localDeviceFindingsProvider);
  final analyzer = ref.read(securityAnalysisProvider);
  final ignoredAlerts = ref.watch(ignoredAlertsProvider);

  return devicesAsync.when(
    data: (devices) {
      final wifiProtocol = ref.watch(wifiProtocolProvider).value;
      final networkFindings = analyzer.analyzeNetwork(devices, wifiProtocol: wifiProtocol);
      final localFindings = localFindingsAsync.value ?? [];
      
      final allFindings = [...networkFindings, ...localFindings];
      
      // Only count alerts that aren't ignored
      final activeAlerts = allFindings.where((f) {
        final alertId = '${f.title}_${f.description}';
        return !ignoredAlerts.contains(alertId);
      }).toList();

      return activeAlerts.length;
    },
    loading: () => 0,
    error: (err, stack) => 0,
  );
});
