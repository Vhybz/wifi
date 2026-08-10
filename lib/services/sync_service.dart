import 'package:flutter/foundation.dart';
import 'supabase_service.dart';
import 'hive_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class SyncService {
  final SupabaseService _supabase;
  final HiveService _hive;
  bool _isSyncing = false;

  SyncService(this._supabase, this._hive);

  void init() {
    // Listen for connection changes to trigger sync
    Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        performSync();
      }
    });
  }

  Future<void> performSync() async {
    if (_isSyncing || _supabase.currentUser == null) return;
    
    _isSyncing = true;
    debugPrint('Starting Background Sync...');

    try {
      // 1. Sync Pending Scans
      final pendingScans = _hive.getUnsyncedScans();
      for (var scan in pendingScans) {
        try {
          await _supabase.saveScan(scan);
          await _hive.saveScan(scan.copyWith(isSynced: true));
          debugPrint('Synced scan: ${scan.id}');
        } catch (e) {
          debugPrint('Failed to sync scan ${scan.id}: $e');
        }
      }

      // 2. Sync Pending Devices
      final pendingDevices = _hive.getUnsyncedDevices();
      if (pendingDevices.isNotEmpty) {
        try {
          await _supabase.saveDevices(pendingDevices);
          await _hive.saveDevices(pendingDevices.map((d) => d.copyWith(isSynced: true)).toList());
          debugPrint('Synced ${pendingDevices.length} devices');
        } catch (e) {
          debugPrint('Failed to sync devices: $e');
        }
      }
    } finally {
      _isSyncing = false;
      debugPrint('Sync Finished.');
    }
  }
}
