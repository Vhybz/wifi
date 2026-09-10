import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';

class PermissionService {
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  Future<bool> requestInitialPermissions() async {
    if (kIsWeb) return true;

    Map<Permission, PermissionStatus> statuses = await [
      Permission.location,
      Permission.notification,
      if (Platform.isAndroid) Permission.nearbyWifiDevices,
    ].request();

    return (statuses[Permission.location]?.isGranted ?? false) &&
        (statuses[Permission.notification]?.isGranted ?? false);
  }

  Future<bool> requestNetworkPermissions() async {
    if (kIsWeb) return true;

    if (Platform.isAndroid) {
      // Android 13+ requires NEARBY_WIFI_DEVICES for network info
      Map<Permission, PermissionStatus> statuses = await [
        Permission.location,
        Permission.nearbyWifiDevices,
      ].request();
      
      return (statuses[Permission.location]?.isGranted ?? false) || 
             (statuses[Permission.nearbyWifiDevices]?.isGranted ?? false);
    } else if (Platform.isIOS) {
      // iOS requires Local Network permission which is triggered 
      // by the first network call, but we can check location
      return await Permission.location.request().isGranted;
    }
    return true; // Desktop
  }

  Future<bool> checkPermissionStatus() async {
    if (kIsWeb) return true;

    bool location = await Permission.location.isGranted;
    bool notification = await Permission.notification.isGranted;
    
    if (Platform.isAndroid) {
      bool nearby = await Permission.nearbyWifiDevices.isGranted;
      return location && notification && nearby;
    }
    return location && notification;
  }
}
