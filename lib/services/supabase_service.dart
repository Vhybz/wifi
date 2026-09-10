import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';
import '../core/constants.dart';
import 'hive_service.dart';

class SupabaseService {
  final HiveService? _hive;

  SupabaseService([this._hive]);

  SupabaseClient get _client {
    try {
      return Supabase.instance.client;
    } catch (e) {
      throw 'Supabase not initialized. Check your .env file.';
    }
  }

  User? get currentUser {
    try {
      return _client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<AuthResponse> signIn(String email, String password) async {
    final response = await _client.auth.signInWithPassword(email: email, password: password);
    if (response.user != null) {
      await _hive?.saveUserLogin(email, DateTime.now().toIso8601String());
    }
    return response;
  }

  Future<AuthResponse> signUp(String email, String password, {Map<String, dynamic>? data}) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: data,
    );
    if (response.user != null) {
      await _hive?.saveUserLogin(email, DateTime.now().toIso8601String());
    }
    return response;
  }

  Future<void> updateProfile({String? username, String? phone, String? dob}) async {
    final Map<String, dynamic> updates = {};
    if (username != null) updates['username'] = username;
    if (phone != null) updates['phone'] = phone;
    if (dob != null) updates['dob'] = dob;

    if (updates.isNotEmpty) {
      await _client.auth.updateUser(UserAttributes(data: updates));
    }
  }

  Future<void> signOut() async {
    await _hive?.clearCache();
    await _client.auth.signOut();
  }

  Future<List<DeviceModel>> getDevices() async {
    final user = currentUser;
    if (user == null) return [];
    
    final response = await _client
        .from(AppConstants.devicesTable)
        .select()
        .eq('user_id', user.id);
    
    return (response as List).map((json) => DeviceModel.fromJson(json)).toList();
  }

  Future<void> saveDevice(DeviceModel device) async {
    // Use upsert with onConflict to handle IP/User unique constraint
    await _client.from(AppConstants.devicesTable).upsert(
      device.toJson(),
      onConflict: 'user_id,ip_address',
    );
  }

  Future<void> saveDevices(List<DeviceModel> devices) async {
    if (devices.isEmpty) return;
    final jsonList = devices.map((d) => d.toJson()).toList();
    await _client.from(AppConstants.devicesTable).upsert(
      jsonList,
      onConflict: 'user_id,ip_address',
    );
  }

  Future<void> deleteDevice(String deviceId) async {
    await _client.from(AppConstants.devicesTable).delete().eq('id', deviceId);
  }

  Future<void> deleteDevices(List<String> deviceIds) async {
    if (deviceIds.isEmpty) return;
    await _client.from(AppConstants.devicesTable).delete().inFilter('id', deviceIds);
  }

  Future<void> clearAllDevices() async {
    final user = currentUser;
    if (user == null) return;
    await _client.from(AppConstants.devicesTable).delete().eq('user_id', user.id);
  }

  Future<ScanModel?> saveScan(ScanModel scan) async {
    try {
      final response = await _client
          .from(AppConstants.scansTable)
          .insert(scan.toJson())
          .select()
          .single();
      return ScanModel.fromJson(response);
    } catch (e) {
      debugPrint('Supabase saveScan error: $e');
      rethrow;
    }
  }

  Future<void> deleteScan(String id) async {
    await _client.from(AppConstants.scansTable).delete().eq('id', id);
  }

  Future<void> deleteScans(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client.from(AppConstants.scansTable).delete().inFilter('id', ids);
  }

  Future<void> clearAllScans() async {
    final user = currentUser;
    if (user == null) return;
    await _client.from(AppConstants.scansTable).delete().eq('user_id', user.id);
  }

  // Security Risk Reports
  Future<void> saveRiskReport(Map<String, dynamic> report) async {
    await _client.from('risk_reports').insert({
      'user_id': currentUser?.id,
      'report_data': report,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // Edge Function: Advanced Analysis
  Future<Map<String, dynamic>?> analyzeNetworkRemotely(List<Map<String, dynamic>> devices) async {
    try {
      final response = await _client.functions.invoke(
        'analyze-network',
        body: {'devices': devices},
      );
      return response.data as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Edge Function Error: $e');
      return null;
    }
  }

  // Edge Function: Device Classification
  Future<String?> classifyDevice(String ip, String? hostname, List<int> ports) async {
    try {
      final response = await _client.functions.invoke(
        'classify-device',
        body: {
          'ip': ip,
          'hostname': hostname,
          'ports': ports,
        },
      );
      return (response.data as Map<String, dynamic>)['classification'];
    } catch (e) {
      debugPrint('Classification Error: $e');
      return null;
    }
  }

  Future<String?> uploadAvatar(Uint8List bytes, String fileName) async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final fileExt = fileName.split('.').last.toLowerCase();
      final mimeType = fileExt == 'png' ? 'image/png' : 'image/jpeg';
      final path = '${user.id}/avatar_${DateTime.now().millisecondsSinceEpoch}.$fileExt';
      
      // Upload to 'avatars' bucket
      await _client.storage.from('avatars').uploadBinary(
        path, 
        bytes,
        fileOptions: FileOptions(
          cacheControl: '3600', 
          upsert: true,
          contentType: mimeType,
        ),
      );
      
      final url = _client.storage.from('avatars').getPublicUrl(path);
      
      // Update user metadata immediately so UI can react
      await _client.auth.updateUser(UserAttributes(data: {'avatar_url': url}));
      
      return url;
    } catch (e) {
      debugPrint('Supabase uploadAvatar error: $e');
      rethrow;
    }
  }

  Stream<List<Map<String, dynamic>>> subscribeToDevices() {
    final user = currentUser;
    if (user == null) return Stream.value([]);

    return _client
        .from(AppConstants.devicesTable)
        .stream(primaryKey: ['id'])
        .eq('user_id', user.id);
  }

  Stream<List<Map<String, dynamic>>> subscribeToScans() {
    final user = currentUser;
    if (user == null) return Stream.value([]);

    return _client
        .from(AppConstants.scansTable)
        .stream(primaryKey: ['id'])
        .eq('user_id', user.id)
        .order('scan_time', ascending: true);
  }
}
