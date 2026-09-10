import '../models/device_model.dart';
import 'network_service.dart';
import 'package:flutter/material.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

class SecurityFinding {
  final String title;
  final String description;
  final String recommendation;
  final String severity; // 'Critical', 'High', 'Warning', 'Info'
  final IconData icon;
  final Color color;
  final String? category; // 'Network', 'Device', 'Cloud'
  final List<String> remediationSteps;

  SecurityFinding({
    required this.title,
    required this.description,
    required this.recommendation,
    required this.severity,
    required this.icon,
    required this.color,
    this.category = 'Network',
    this.remediationSteps = const [],
  });
}

class SecurityAnalysisService {
  static const int tooManyDevicesThreshold = 15;

  List<SecurityFinding> analyzeNetwork(List<DeviceModel> devices, {Set<String>? knownIps, String? wifiProtocol}) {
    final List<SecurityFinding> findings = [];

    // -1. Protocol Analysis
    if (wifiProtocol != null) {
      if (wifiProtocol == 'WEP') {
        findings.add(SecurityFinding(
          title: 'Critical: Insecure WEP Protocol',
          description: 'Your network is using WEP, which is highly vulnerable to hacking.',
          recommendation: 'Change your Wi-Fi security setting to WPA2 or WPA3 immediately.',
          severity: 'Critical',
          icon: Icons.gpp_bad_rounded,
          color: Colors.red,
          remediationSteps: [
            'Access your router settings via browser.',
            'Go to Wireless Security.',
            'Select WPA2-PSK (AES) or WPA3-SAE.',
            'Update your password.'
          ],
        ));
      } else if (wifiProtocol == 'WPA') {
        findings.add(SecurityFinding(
          title: 'Weak Protocol: WPA Detected',
          description: 'WPA is an outdated security standard with known vulnerabilities.',
          recommendation: 'Upgrade to WPA2 or WPA3 for better protection.',
          severity: 'Warning',
          icon: Icons.warning_rounded,
          color: Colors.orange,
          remediationSteps: [
            'Access router settings.',
            'Change security mode to WPA2 or higher.'
          ],
        ));
      } else if (wifiProtocol.contains('WPS')) {
         findings.add(SecurityFinding(
          title: 'WPS Vulnerability Risk',
          description: 'WPS (Wi-Fi Protected Setup) is active. It can be exploited to bypass passwords.',
          recommendation: 'Disable WPS in your router settings.',
          severity: 'Warning',
          icon: Icons.power_off_rounded,
          color: Colors.orange,
          remediationSteps: [
            'Log into router admin panel.',
            'Find "WPS" under Wireless settings.',
            'Toggle WPS to "Disabled".'
          ],
        ));
      } else if (wifiProtocol == 'Open') {
        findings.add(SecurityFinding(
          title: 'Unsecured Open Network',
          description: 'Your Wi-Fi has no password. Anyone can join and intercept your traffic.',
          recommendation: 'Enable WPA2/WPA3 encryption immediately.',
          severity: 'Critical',
          icon: Icons.no_encryption_rounded,
          color: Colors.red,
          remediationSteps: [
            'Open router admin page.',
            'Enable Wireless Security.',
            'Choose a strong WPA2/WPA3 password.'
          ],
        ));
      }
    }

    // 0. Detect New Unauthorized Devices
    if (knownIps != null && knownIps.isNotEmpty) {
      final newDevices = devices.where((d) => !knownIps.contains(d.ipAddress)).toList();
      if (newDevices.isNotEmpty) {
        findings.add(SecurityFinding(
          title: 'New Unauthorized Device Detected',
          description: '${newDevices.length} device(s) joined your network that haven\'t been seen before.',
          recommendation: 'Review the "NEW" devices in your list. If you don\'t recognize them, they may be intruders.',
          severity: 'High',
          icon: Icons.gpp_maybe_rounded,
          color: Colors.orangeAccent,
          remediationSteps: [
            'Locate devices marked as "NEW" in the scan results.',
            'Identify if they belong to you (e.g., a guest\'s phone).',
            'If unrecognized, consider changing your Wi-Fi password.',
            'Enable MAC filtering on your router for better control.'
          ],
        ));
      }
    }

    // 1. Check for Telnet (Vulnerability #6: Legacy Protocols)
    for (var device in devices) {
      if (device.openPorts.contains(23)) {
        findings.add(SecurityFinding(
          title: 'Critical: Insecure Telnet Protocol',
          description: 'Telnet is active on ${device.ipAddress}. It transmits data in cleartext.',
          recommendation: 'Disable Telnet in settings. Use SSH (Port 22) for all remote management.',
          severity: 'Critical',
          icon: Icons.security,
          color: Colors.red,
          remediationSteps: [
            'Log in to the device\'s web interface.',
            'Navigate to Service or Management settings.',
            'Locate the Telnet toggle and switch it to OFF.',
            'Enable SSH if remote access is required.'
          ],
        ));
      }
    }

    // 2. High Device Density (Vulnerability #8: Intruder Detection)
    if (devices.length > tooManyDevicesThreshold) {
      findings.add(SecurityFinding(
        title: 'High Device Density',
        description: 'Detected ${devices.length} devices on a home network. High traffic can lead to bottlenecks or signal interference.',
        recommendation: 'Verify all connected hardware. If you see unknown devices, change your Wi-Fi password immediately and consider using a mesh system.',
        severity: 'Warning',
        icon: Icons.people_outline,
        color: Colors.orange,
        remediationSteps: [
          'Go to the "Devices" tab and review the list.',
          'Identify any devices you don\'t recognize.',
          'If unknown devices exist, change your Wi-Fi SSID and Password.',
          'Enable MAC filtering on your router to allow only known hardware.'
        ],
      ));
    }

    // 3. Router Security (Vulnerability #2: Router Infrastructure)
    final router = devices.firstWhere(
      (d) => d.deviceType.toLowerCase().contains('router') || d.ipAddress.endsWith('.1'),
      orElse: () => devices.isNotEmpty ? devices.first : DeviceModel(userId: '', ipAddress: '', lastSeen: DateTime.now()),
    );
    
    if (router.ipAddress.isNotEmpty) {
       // Vulnerability #7: Unencrypted Admin Panel
       if (router.openPorts.contains(80) && !router.openPorts.contains(443)) {
        findings.add(SecurityFinding(
          title: 'Unencrypted Router Admin',
          description: 'Your router (${router.ipAddress}) uses unencrypted HTTP for management.',
          recommendation: 'Log into your router and enable "HTTPS" or "Force SSL" for the administration panel.',
          severity: 'Warning',
          icon: Icons.lock_open_rounded,
          color: Colors.orange,
          remediationSteps: [
            'Access router at http://${router.ipAddress}',
            'Go to Advanced > Administration.',
            'Look for "Web Management" or "Access Control".',
            'Change protocol from HTTP to HTTPS.'
          ],
        ));
      }
    }

    for (var device in devices) {
      bool isRouter = device.deviceType.toLowerCase().contains('router') || device.ipAddress.endsWith('.1');

      // 4. Vulnerability #3: BadBOX / Malware (Callback ports)
      if (device.openPorts.contains(5555) || device.openPorts.contains(9999) || device.openPorts.contains(37215)) {
        findings.add(SecurityFinding(
          title: 'Potential Backdoor / Mirai Detected',
          description: 'Device ${device.ipAddress} has ports (5555/9999/37215) associated with remote shells or known IoT botnets like Mirai open.',
          recommendation: 'Disconnect this device and run a deep security scan. If it is a streaming box, perform a factory reset.',
          severity: 'Critical',
          icon: Icons.bug_report_rounded,
          color: Colors.red,
          remediationSteps: [
            'Power off the affected device immediately.',
            'Perform a hardware factory reset (usually a small pinhole button).',
            'Update the device firmware to the latest version.',
            'Change any default passwords on the device.'
          ],
        ));
      }

      // 5. Vulnerability #1: Exposed Media/IoT Services
      if (device.openPorts.contains(3389)) { // RDP
        findings.add(SecurityFinding(
          title: 'Remote Desktop Exposed',
          description: 'RDP (Port 3389) is open on ${device.ipAddress}.',
          recommendation: 'Close Port 3389 immediately. Use a VPN if you need remote access.',
          severity: 'High',
          icon: Icons.desktop_windows_outlined,
          color: Colors.redAccent,
          remediationSteps: [
            'Search for "Remote Desktop settings" in Windows.',
            'Toggle "Enable Remote Desktop" to OFF.',
            'Alternatively, block Port 3389 in your Router\'s Firewall settings.',
            'If remote access is needed, use a secure VPN tunnel instead.'
          ],
        ));
      }
      
      if (device.openPorts.contains(1900) || device.openPorts.contains(5000)) { // UPnP
        findings.add(SecurityFinding(
          title: 'UPnP Service Active',
          description: 'Universal Plug and Play is active on ${device.ipAddress}.',
          recommendation: isRouter 
            ? 'Disable UPnP in your router settings to prevent automated port openings.'
            : 'Disable "Network Discovery" on this device if not needed.',
          severity: 'Warning',
          icon: Icons.settings_input_component,
          color: Colors.orange,
          remediationSteps: [
            'For Routers: Navigate to Advanced > NAT Forwarding > UPnP and disable it.',
            'For PCs: Disable "Network Discovery" in Sharing settings.',
            'UPnP can allow malware to open ports without your permission.'
          ],
        ));
      }
    }

    // 6. Vulnerability #5: Hostname Spoofing
    final hostnames = devices.map((d) => d.deviceName).where((n) => n != null && n.isNotEmpty).toList();
    final duplicates = hostnames.fold<Map<String, int>>({}, (map, name) {
      map[name!] = (map[name] ?? 0) + 1;
      return map;
    }).entries.where((e) => e.value > 1).map((e) => e.key).toList();

    if (duplicates.isNotEmpty) {
      findings.add(SecurityFinding(
        title: 'Hostname Spoofing Alert',
        description: 'Multiple devices claim the name "${duplicates.first}".',
        recommendation: 'Audit your devices list. An attacker might be impersonating a trusted device on your network.',
        severity: 'Critical',
        icon: Icons.masks_rounded,
        color: Colors.red,
        remediationSteps: [
          'Compare the MAC addresses of devices sharing the same name.',
          'Identify which one is the legitimate hardware.',
          'Block the unrecognized MAC address in your router.',
          'Update your Wi-Fi password to kick off potential intruders.'
        ],
      ));
    }

    // 7. Vulnerability #8: Lack of Network Segmentation
    final hasIoT = devices.any((d) => d.deviceType.toLowerCase().contains('iot') || d.deviceType.toLowerCase().contains('camera'));
    final hasWork = devices.any((d) => d.deviceType.toLowerCase().contains('workstation') || d.deviceType.toLowerCase().contains('computer'));
    if (hasIoT && hasWork) {
       findings.add(SecurityFinding(
        title: 'Flat Network Vulnerability',
        description: 'IoT devices are visible to your private workstations.',
        recommendation: 'Isolate IoT hardware (cameras, bulbs) on a separate "Guest" Wi-Fi network.',
        severity: 'Info',
        icon: Icons.layers_clear_rounded,
        color: Colors.blueAccent,
        remediationSteps: [
          'Create a "Guest Network" in your Router settings.',
          'Move all IoT devices (TVs, Bulbs, Cameras) to this Guest network.',
          'Ensure the "Allow guests to see each other" setting is OFF.',
          'This prevents an infected IoT device from accessing your PC.'
        ],
      ));
    }

    return findings;
  }

  // 8. Vulnerability #4: Android System RCEs (Local Device Check)
  Future<List<SecurityFinding>> analyzeLocalDevice(BaseDeviceInfo deviceInfo) async {
    final List<SecurityFinding> findings = [];
    try {
      if (!kIsWeb && deviceInfo is AndroidDeviceInfo) {
        final patchDateStr = deviceInfo.version.securityPatch;
        if (patchDateStr != null) {
          final patchDate = DateTime.tryParse(patchDateStr);
          if (patchDate != null) {
            final days = DateTime.now().difference(patchDate).inDays;
            if (days > 90) {
              findings.add(SecurityFinding(
                title: 'Critical System Vulnerability',
                description: 'Your Android security patch is $days days old ($patchDateStr).',
                recommendation: 'Install the latest System Updates immediately to block known RCE exploits.',
                severity: 'Critical',
                icon: Icons.system_update_rounded,
                color: Colors.red,
                category: 'Device',
                remediationSteps: [
                  'Open your device "Settings".',
                  'Navigate to "System" or "About Phone".',
                  'Tap on "System Update" or "Software Update".',
                  'Download and install any available security patches.'
                ],
              ));
            }
          }
        }
      }
    } catch (_) {}
    return findings;
  }

  List<SecurityFinding> analyzeDiscoveredDevices(List<DiscoveredDevice> devices) {
    // Mapping DiscoveredDevice to a temporary model for analysis
    final tempModels = devices.map((d) => DeviceModel(
      userId: 'temp',
      ipAddress: d.ip,
      deviceName: d.hostname,
      lastSeen: DateTime.now(),
      openPorts: d.openPorts,
      deviceType: d.deviceType,
    )).toList();
    
    return analyzeNetwork(tempModels);
  }

  int calculateSecurityScore(List<DeviceModel> devices, {List<SecurityFinding> localDeviceFindings = const [], Set<String>? knownIps, String? wifiProtocol}) {
    if (devices.isEmpty && wifiProtocol == null) {
      return 100;
    }
    
    int score = 100;
    final findings = analyzeNetwork(devices, knownIps: knownIps, wifiProtocol: wifiProtocol);

    for (var f in findings) {
      if (f.severity == 'Critical') {
        score -= 20;
      } else if (f.severity == 'High') {
        score -= 15;
      } else if (f.severity == 'Warning') {
        score -= 10;
      } else {
        score -= 5;
      }
    }

    for (var f in localDeviceFindings) {
      if (f.severity == 'Critical') {
        score -= 25;
      } else {
        score -= 10;
      }
    }

    return score.clamp(0, 100);
  }
}
