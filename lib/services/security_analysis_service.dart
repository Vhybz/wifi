import '../models/device_model.dart';
import 'network_service.dart';
import 'package:flutter/material.dart';

class SecurityFinding {
  final String title;
  final String description;
  final String severity; // 'Critical', 'Warning', 'Info'
  final IconData icon;
  final Color color;

  SecurityFinding({
    required this.title,
    required this.description,
    required this.severity,
    required this.icon,
    required this.color,
  });
}

class SecurityAnalysisService {
  static const int tooManyDevicesThreshold = 15;

  List<SecurityFinding> analyzeNetwork(List<DeviceModel> devices) {
    final List<SecurityFinding> findings = [];

    // 1. Check for Telnet (Port 23)
    for (var device in devices) {
      if (device.openPorts.contains(23)) {
        findings.add(SecurityFinding(
          title: 'Critical: Insecure Protocol',
          description: 'Telnet is active on ${device.ipAddress}. This protocol transmits data in plain text.',
          severity: 'Critical',
          icon: Icons.security,
          color: Colors.red,
        ));
      }
    }

    // 2. Check for too many devices
    if (devices.length > tooManyDevicesThreshold) {
      findings.add(SecurityFinding(
        title: 'High Device Density',
        description: 'Detected ${devices.length} devices. Unusual for typical home networks; check for unauthorized users.',
        severity: 'Warning',
        icon: Icons.people_outline,
        color: Colors.orange,
      ));
    }

    // 3. Check for unknown devices
    final unknownCount = devices.where((d) => !d.isTrusted).length;
    if (unknownCount > 0) {
      findings.add(SecurityFinding(
        title: 'Suspicious Devices',
        description: 'Detected $unknownCount untrusted device(s) on your network.',
        severity: 'Warning',
        icon: Icons.warning_amber_rounded,
        color: Colors.orange,
      ));
    }

    // 4. Basic encryption check (Heuristic: Router only allowing HTTP)
    final router = devices.firstWhere(
      (d) => d.deviceType == 'Router / Gateway',
      orElse: () => devices.isNotEmpty ? devices.first : DeviceModel(userId: '', ipAddress: '', lastSeen: DateTime.now()),
    );
    
    if (router.ipAddress.isNotEmpty && router.openPorts.contains(80) && !router.openPorts.contains(443)) {
      findings.add(SecurityFinding(
        title: 'Weak Admin Encryption',
        description: 'Router web interface (${router.ipAddress}) supports HTTP but not HTTPS.',
        severity: 'Warning',
        icon: Icons.lock_open_rounded,
        color: Colors.orange,
      ));
    }

    // 5. Check for common vulnerable ports
    for (var device in devices) {
      if (device.openPorts.contains(21)) { // FTP
        findings.add(SecurityFinding(
          title: 'Legacy Protocol Found',
          description: 'FTP (Port 21) is open on ${device.ipAddress}. Consider using SFTP.',
          severity: 'Warning',
          icon: Icons.folder_open,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.contains(3389)) { // RDP
        findings.add(SecurityFinding(
          title: 'Remote Access Exposure',
          description: 'Remote Desktop (Port 3389) is exposed on ${device.ipAddress}.',
          severity: 'Warning',
          icon: Icons.desktop_windows_outlined,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.contains(23)) {
         // Already handled in point 1
      }
      if (device.openPorts.contains(1900) || device.openPorts.contains(5000)) {
        findings.add(SecurityFinding(
          title: 'UPnP Exposure',
          description: 'Universal Plug and Play (UPnP) is active on ${device.ipAddress}. It can expose devices to the internet.',
          severity: 'Warning',
          icon: Icons.settings_input_component,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.contains(445) || device.openPorts.contains(139)) {
        findings.add(SecurityFinding(
          title: 'SMB Exposure',
          description: 'SMB File Sharing is open on ${device.ipAddress}. If not properly configured, it can lead to data leaks.',
          severity: 'Info',
          icon: Icons.folder_shared,
          color: Colors.blueAccent,
        ));
      }
      if (device.openPorts.length > 5) {
        findings.add(SecurityFinding(
          title: 'Excessive Open Ports',
          description: 'Device ${device.ipAddress} has ${device.openPorts.length} open ports. Each open port is a potential entry point.',
          severity: 'Warning',
          icon: Icons.lan_outlined,
          color: Colors.orange,
        ));
      }
    }

    return findings;
  }

  List<SecurityFinding> analyzeDiscoveredDevices(List<DiscoveredDevice> devices) {
    final List<SecurityFinding> findings = [];

    // 1. Check for Telnet (Port 23)
    for (var device in devices) {
      if (device.openPorts.contains(23)) {
        findings.add(SecurityFinding(
          title: 'Critical: Insecure Protocol',
          description: 'Telnet is active on ${device.ip}. This protocol transmits data in plain text.',
          severity: 'Critical',
          icon: Icons.security,
          color: Colors.red,
        ));
      }
    }

    // 2. Check for too many devices
    if (devices.length > tooManyDevicesThreshold) {
      findings.add(SecurityFinding(
        title: 'High Device Density',
        description: 'Detected ${devices.length} devices. Unusual for typical networks.',
        severity: 'Warning',
        icon: Icons.people_outline,
        color: Colors.orange,
      ));
    }

    // 4. Basic encryption check (Heuristic: Router only allowing HTTP)
    final DiscoveredDevice router = devices.firstWhere(
      (d) => d.deviceType == 'Router / Network Gateway',
      orElse: () => devices.isNotEmpty ? devices.first : DiscoveredDevice(ip: ''),
    );
    
    if (router.ip.isNotEmpty) {
      if (router.openPorts.contains(80) && !router.openPorts.contains(443)) {
        findings.add(SecurityFinding(
          title: 'Weak Admin Encryption',
          description: 'Router web interface (${router.ip}) supports HTTP but not HTTPS.',
          severity: 'Warning',
          icon: Icons.lock_open_rounded,
          color: Colors.orange,
        ));
      }
      if (!router.openPorts.contains(53)) {
        findings.add(SecurityFinding(
          title: 'DNS Resolution Issue',
          description: 'Your gateway (${router.ip}) has port 53 closed. This could lead to connectivity issues.',
          severity: 'Info',
          icon: Icons.dns_outlined,
          color: Colors.blueAccent,
        ));
      }
    }

    // 5. Check for common vulnerable ports
    for (var device in devices) {
      if (device.openPorts.contains(21)) { // FTP
        findings.add(SecurityFinding(
          title: 'Legacy Protocol Found',
          description: 'FTP (Port 21) is open on ${device.ip}. Consider using SFTP.',
          severity: 'Warning',
          icon: Icons.folder_open,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.contains(3389)) { // RDP
        findings.add(SecurityFinding(
          title: 'Remote Access Exposure',
          description: 'Remote Desktop (Port 3389) is exposed on ${device.ip}.',
          severity: 'Warning',
          icon: Icons.desktop_windows_outlined,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.contains(1900) || device.openPorts.contains(5000)) {
        findings.add(SecurityFinding(
          title: 'UPnP Exposure',
          description: 'Universal Plug and Play (UPnP) is active on ${device.ip}.',
          severity: 'Warning',
          icon: Icons.settings_input_component,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.contains(445) || device.openPorts.contains(139)) {
        findings.add(SecurityFinding(
          title: 'SMB Exposure',
          description: 'SMB File Sharing is open on ${device.ip}.',
          severity: 'Info',
          icon: Icons.folder_shared,
          color: Colors.blueAccent,
        ));
      }
      if (device.openPorts.contains(53) && device.deviceType != 'Router / Network Gateway') {
        findings.add(SecurityFinding(
          title: 'DNS Server Detected',
          description: 'Device ${device.ip} is running a DNS service, which is unusual for non-router devices.',
          severity: 'Warning',
          icon: Icons.dns_outlined,
          color: Colors.orange,
        ));
      }
      if (device.openPorts.length > 5) {
        findings.add(SecurityFinding(
          title: 'Excessive Open Ports',
          description: 'Device ${device.ip} has ${device.openPorts.length} open ports.',
          severity: 'Warning',
          icon: Icons.lan_outlined,
          color: Colors.orange,
        ));
      }
    }

    return findings;
  }

  int calculateSecurityScore(List<DeviceModel> devices) {
    int score = 100;
    final findings = analyzeNetwork(devices);

    for (var finding in findings) {
      if (finding.severity == 'Critical') score -= 25;
      if (finding.severity == 'Warning') score -= 10;
      if (finding.severity == 'Info') score -= 5;
    }

    return score.clamp(0, 100);
  }
}
