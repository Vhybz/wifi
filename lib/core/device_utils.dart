import 'package:flutter/material.dart';
import 'mac_vendor_db.dart';

class DeviceUtils {
  static String getVendor(String? mac) {
    return MacVendorDb.getVendor(mac);
  }

  static IconData getIconForDeviceType(String type) {
    final t = type.toLowerCase();
    
    // Infrastructure
    if (t.contains('router') || t.contains('gateway') || t.contains('modem')) {
      return Icons.router_rounded;
    }
    if (t.contains('infrastructure') || t.contains('switch') || t.contains('access point')) {
      return Icons.settings_input_component_rounded;
    }
    
    // Mobile
    if (t.contains('mobile') || t.contains('phone') || t.contains('iphone') || t.contains('android')) {
      return Icons.smartphone_rounded;
    }
    if (t.contains('tablet') || t.contains('ipad')) {
      return Icons.tablet_android_rounded;
    }
    if (t.contains('watch')) {
      return Icons.watch_rounded;
    }
    
    // Computing
    if (t.contains('macbook') || t.contains('laptop') || t.contains('surface')) {
      return Icons.laptop_mac_rounded;
    }
    if (t.contains('workstation') || t.contains('desktop') || t.contains('pc')) {
      return Icons.desktop_windows_rounded;
    }
    if (t.contains('server') || t.contains('linux')) {
      return Icons.dns_rounded;
    }
    
    // Entertainment
    if (t.contains('tv') || t.contains('display')) {
      return Icons.tv_rounded;
    }
    if (t.contains('media') || t.contains('streaming') || t.contains('chromecast') || t.contains('firestick')) {
      return Icons.settings_input_antenna_rounded;
    }
    if (t.contains('gaming') || t.contains('playstation') || t.contains('xbox') || t.contains('nintendo') || t.contains('console')) {
      return Icons.sports_esports_rounded;
    }
    if (t.contains('speaker') || t.contains('audio') || t.contains('echo') || t.contains('alexa') || t.contains('sonos')) {
      return Icons.speaker_group_rounded;
    }
    
    // IoT
    if (t.contains('camera') || t.contains('cam') || t.contains('doorbell') || t.contains('hikvision')) {
      return Icons.videocam_rounded;
    }
    if (t.contains('iot') || t.contains('hub') || t.contains('smart-') || t.contains('hue')) {
      return Icons.hub_rounded;
    }
    if (t.contains('print')) {
      return Icons.print_rounded;
    }
    if (t.contains('storage') || t.contains('nas') || t.contains('synology')) {
      return Icons.storage_rounded;
    }
    
    // Default
    return Icons.devices_other_rounded;
  }

  static Color getColorForDeviceType(String type, ThemeData theme) {
    final t = type.toLowerCase();
    final primary = theme.colorScheme.primary;
    
    if (t.contains('router') || t.contains('gateway')) return primary;
    if (t.contains('mobile') || t.contains('phone')) return Colors.blueAccent;
    if (t.contains('laptop') || t.contains('workstation') || t.contains('desktop')) return Colors.orangeAccent;
    if (t.contains('camera') || t.contains('iot')) return Colors.teal;
    if (t.contains('tv') || t.contains('media')) return Colors.purpleAccent;
    
    return Colors.blueGrey;
  }
}
