import 'dart:io';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  Future<bool> requestInitialPermissions() async {
    Map<Permission, PermissionStatus> statuses = await [
      Permission.location,
      Permission.notification,
      if (Platform.isAndroid) Permission.nearbyWifiDevices,
    ].request();

    return statuses[Permission.location]!.isGranted &&
        statuses[Permission.notification]!.isGranted;
  }

  Future<bool> requestNetworkPermissions() async {
    if (Platform.isAndroid) {
      // Android 13+ requires NEARBY_WIFI_DEVICES for network info
      Map<Permission, PermissionStatus> statuses = await [
        Permission.location,
        Permission.nearbyWifiDevices,
      ].request();
      
      return statuses[Permission.location]!.isGranted || 
             statuses[Permission.nearbyWifiDevices]!.isGranted;
    } else if (Platform.isIOS) {
      // iOS requires Local Network permission which is triggered 
      // by the first network call, but we can check location
      return await Permission.location.request().isGranted;
    }
    return true; // Web or Desktop
  }

  Future<bool> checkPermissionStatus() async {
    bool location = await Permission.location.isGranted;
    bool notification = await Permission.notification.isGranted;
    
    if (Platform.isAndroid) {
      bool nearby = await Permission.nearbyWifiDevices.isGranted;
      return location && notification && nearby;
    }
    return location && notification;
  }
}
