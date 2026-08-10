import 'package:hive_flutter/hive_flutter.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';

class HiveService {
  static const String devicesBoxName = 'devices';
  static const String scansBoxName = 'scans';
  static const String authBoxName = 'auth';

  Future<void> init() async {
    await Hive.initFlutter();
    
    // Register Adapters
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(DeviceModelAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(ScanModelAdapter());

    // Open Boxes
    await Hive.openBox<DeviceModel>(devicesBoxName);
    await Hive.openBox<ScanModel>(scansBoxName);
    await Hive.openBox(authBoxName);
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
    // If the scan has an ID, use it as the key, otherwise let Hive generate one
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

  Future<void> deleteDevice(String ipAddress) async {
    await _deviceBox.delete(ipAddress);
  }

  // Auth/Login persistence (Manual if needed, though Supabase handles it)
  Box get _authBox => Hive.box(authBoxName);

  Future<void> saveUserLogin(String email, String lastLogin) async {
    await _authBox.put('last_email', email);
    await _authBox.put('last_login_time', lastLogin);
  }

  String? getCachedEmail() => _authBox.get('last_email');

  Future<void> clearCache() async {
    await _deviceBox.clear();
    await _scanBox.clear();
  }
}
