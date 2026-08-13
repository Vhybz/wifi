import 'package:hive_flutter/hive_flutter.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';

class HiveService {
  static const String devicesBoxName = 'devices';
  static const String scansBoxName = 'scans';
  static const String authBoxName = 'auth';
  static const String settingsBoxName = 'settings';
  static const String ignoredAlertsBoxName = 'ignored_alerts';

  Future<void> init() async {
    await Hive.initFlutter();
    
    // Register Adapters
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(DeviceModelAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(ScanModelAdapter());

    // Open Boxes
    await Hive.openBox<DeviceModel>(devicesBoxName);
    await Hive.openBox<ScanModel>(scansBoxName);
    await Hive.openBox(authBoxName);
    await Hive.openBox(settingsBoxName);
    await Hive.openBox<String>(ignoredAlertsBoxName);
  }

  // Device Operations
  Box<DeviceModel> get _deviceBox => Hive.box<DeviceModel>(devicesBoxName);

  Future<void> saveDevices(List<DeviceModel> devices) async {
    final Map<String, DeviceModel> deviceMap = {
      for (var d in devices) d.ipAddress: d
    };
    await _deviceBox.putAll(deviceMap);
  }

  List<DeviceModel> getCachedDevices() {
    return _deviceBox.values.toList();
  }

  List<DeviceModel> getUnsyncedDevices() {
    return _deviceBox.values.where((d) => !d.isSynced).toList();
  }

  // Scan Operations
  Box<ScanModel> get _scanBox => Hive.box<ScanModel>(scansBoxName);

  Future<void> saveScan(ScanModel scan) async {
    if (scan.id != null) {
      await _scanBox.put(scan.id, scan);
    } else {
      await _scanBox.add(scan);
    }
  }

  List<ScanModel> getCachedScans() {
    return _scanBox.values.toList();
  }

  List<ScanModel> getUnsyncedScans() {
    return _scanBox.values.where((s) => !s.isSynced).toList();
  }

  Future<void> deleteScan(String id) async {
    await _scanBox.delete(id);
  }

  Future<void> deleteScans(List<String> ids) async {
    await _scanBox.deleteAll(ids);
  }

  Future<void> clearAllScans() async {
    await _scanBox.clear();
  }

  Future<void> deleteDevice(String ipAddress) async {
    await _deviceBox.delete(ipAddress);
  }

  Future<void> deleteDevices(List<String> ipAddresses) async {
    await _deviceBox.deleteAll(ipAddresses);
  }

  Future<void> clearAllDevices() async {
    await _deviceBox.clear();
  }

  // Auth/Login persistence (Manual if needed, though Supabase handles it)
  Box get _authBox => Hive.box(authBoxName);

  Future<void> saveUserLogin(String email, String lastLogin) async {
    await _authBox.put('last_email', email);
    await _authBox.put('last_login_time', lastLogin);
  }

  String? getCachedEmail() => _authBox.get('last_email');

  // Settings Operations
  Box get _settingsBox => Hive.box(settingsBoxName);

  Future<void> setScanInterval(int hours) async => await _settingsBox.put('scan_interval', hours);
  int getScanInterval() => _settingsBox.get('scan_interval', defaultValue: 0);

  Future<void> setScanMode(String mode) async => await _settingsBox.put('scan_mode', mode);
  String getScanMode() => _settingsBox.get('scan_mode', defaultValue: 'Real');

  Future<void> setScanDepth(String depth) async => await _settingsBox.put('scan_depth', depth);
  String getScanDepth() => _settingsBox.get('scan_depth', defaultValue: 'Normal');

  Future<void> setNotificationsEnabled(bool enabled) async => await _settingsBox.put('notifications_enabled', enabled);
  bool getNotificationsEnabled() => _settingsBox.get('notifications_enabled', defaultValue: true);

  Future<void> setDailySummaryEnabled(bool enabled) async => await _settingsBox.put('daily_summary_enabled', enabled);
  bool getDailySummaryEnabled() => _settingsBox.get('daily_summary_enabled', defaultValue: false);

  Future<void> setThemeColor(int colorValue) async => await _settingsBox.put('theme_color', colorValue);
  int getThemeColor() => _settingsBox.get('theme_color', defaultValue: 0xFF00E5FF);

  // Ignored Alerts Operations
  Box<String> get _ignoredBox => Hive.box<String>(ignoredAlertsBoxName);

  Future<void> ignoreAlert(String alertId) async => await _ignoredBox.put(alertId, alertId);
  Future<void> unignoreAlert(String alertId) async => await _ignoredBox.delete(alertId);
  List<String> getIgnoredAlerts() => _ignoredBox.values.toList();
  Future<void> clearIgnoredAlerts() async => await _ignoredBox.clear();

  Future<void> clearCache() async {
    // Only clear settings/auth if needed, usually we keep these
    // But since the user asked for clear all, we can clear settings too if desired
  }
}
