import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dart_ping/dart_ping.dart';
import 'package:multicast_dns/multicast_dns.dart';
import 'package:wifi_scan/wifi_scan.dart';

class DiscoveredDevice {
  final String ip;
  final String? macAddress;
  final String? hostname;
  final List<int> openPorts;
  final String deviceType;

  DiscoveredDevice({
    required this.ip,
    this.macAddress,
    this.hostname,
    this.openPorts = const [],
    this.deviceType = 'Unknown',
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiscoveredDevice && runtimeType == other.runtimeType && ip == other.ip;

  @override
  int get hashCode => ip.hashCode;
}

class NetworkService {
  final NetworkInfo _networkInfo = NetworkInfo();
  final Connectivity _connectivity = Connectivity();

  Stream<List<ConnectivityResult>> get onNetworkChanged => _connectivity.onConnectivityChanged;

  Future<String?> getLocalIp() async {
    if (kIsWeb) {
      return null;
    }
    try {
      final ip = await _networkInfo.getWifiIP();
      if (ip == null || ip == '0.0.0.0' || ip == '127.0.0.1') {
        return null;
      }
      return ip;
    } catch (e) {
      return null;
    }
  }

  Future<String?> getWifiName() async {
    if (kIsWeb) {
      return 'Browser_Session (Security Restricted)';
    }
    try {
      final name = await _networkInfo.getWifiName();
      return name?.replaceAll('"', '');
    } catch (e) {
      return 'No Permission';
    }
  }

  Future<String> getWifiSecurityProtocol() async {
    if (kIsWeb) return 'Standard';
    
    try {
      final canScan = await WiFiScan.instance.canGetScannedResults();
      if (canScan != CanGetScannedResults.yes) return 'Protected';

      final results = await WiFiScan.instance.getScannedResults();
      final currentBssid = await _networkInfo.getWifiBSSID();
      
      if (currentBssid == null) return 'Protected';

      final currentNetwork = results.firstWhere(
        (n) => n.bssid.toLowerCase() == currentBssid.toLowerCase(),
        orElse: () => results.firstWhere(
          (n) => n.level > -50, // Fallback to strongest signal if BSSID match fails
          orElse: () => throw Exception(),
        ),
      );

      return _parseProtocol(currentNetwork.capabilities);
    } catch (_) {
      return 'WPA2'; // Sensible default
    }
  }

  String _parseProtocol(String capabilities) {
    final caps = capabilities.toUpperCase();
    if (caps.contains('WPA3')) return 'WPA3';
    if (caps.contains('WPA2')) return 'WPA2';
    if (caps.contains('WPA')) return 'WPA';
    if (caps.contains('WEP')) return 'WEP';
    if (caps.contains('WPS')) return 'WPA2 (WPS)';
    return 'Open';
  }

  String? getSubnetSync(String ip) {
    if (ip.isEmpty || !ip.contains('.')) {
      return null;
    }
    return ip.substring(0, ip.lastIndexOf('.'));
  }

  Future<List<String>> getAllSubnets({bool deep = false}) async {
    final List<String> subnets = [];
    
    // 1. Detect from all network interfaces (Supports Class A, B, C)
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );

      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          final ip = addr.address;
          final subnet = getSubnetSync(ip);
          if (subnet != null && !subnets.contains(subnet)) {
            subnets.add(subnet);
          }
        }
      }
    } catch (_) {}

    // 2. Fallback to WiFi Info if Interface list failed
    if (subnets.isEmpty) {
      final wifiIp = await getLocalIp();
      if (wifiIp != null) {
        final subnet = getSubnetSync(wifiIp);
        if (subnet != null) {
          subnets.add(subnet);
        }
      }
    }

    // 3. Common private classes (Deep Discovery)
    if (deep) {
      final common = ['192.168.0', '192.168.1', '10.0.0', '172.16.0', '172.31.0', '192.168.8', '192.168.100'];
      for (var c in common) {
        if (!subnets.contains(c)) subnets.add(c);
      }
    }

    return subnets;
  }

  Stream<DiscoveredDevice> scanSubnet(String subnet, {bool deep = false}) async * {
    if (kIsWeb) {
      return;
    }

    final Set<String> discoveredIps = {};

    // 0. Include the Local IP itself if not already there
    final localIp = await getLocalIp();
    if (localIp != null && localIp.startsWith(subnet)) {
      final device = await _probeDevice(localIp, deep: deep);
      if (device != null) {
        discoveredIps.add(localIp);
        yield device;
      }
    }

    // 1. mDNS Discovery
    final mdnsDevices = _scanMDNS();
    await for (final device in mdnsDevices) {
      if (device.ip.startsWith(subnet) && !discoveredIps.contains(device.ip)) {
        discoveredIps.add(device.ip);
        yield device;
      }
    }

    // 2. High-speed parallel sweep
    const int batchSize = 30; // Reduced for stability
    for (int i = 1; i < 255; i += batchSize) {
      final List<Future<DiscoveredDevice?>> probes = [];
      for (int j = i; j < i + batchSize && j < 255; j++) {
        final ip = '$subnet.$j';
        if (!discoveredIps.contains(ip)) {
          probes.add(_probeDevice(ip, deep: deep));
        }
      }

      final results = await Future.wait(probes);
      for (final device in results) {
        if (device != null && !discoveredIps.contains(device.ip)) {
          discoveredIps.add(device.ip);
          yield device;
        }
      }
    }
  }

  Stream<DiscoveredDevice> _scanMDNS() async* {
    final List<String> serviceNames = [
      '_googlecast._tcp.local',
      '_airplay._tcp.local',
      '_http._tcp.local',
      '_https._tcp.local',
      '_printer._tcp.local',
      '_ipp._tcp.local',
      '_smb._tcp.local',
      '_ftp._tcp.local',
      '_ssh._tcp.local',
      '_workstation._tcp.local',
      '_spotify-connect._tcp.local',
    ];

    final MDnsClient client = MDnsClient();
    try {
      await client.start();
      for (var name in serviceNames) {
        try {
          await for (final PtrResourceRecord ptr in client
              .lookup<PtrResourceRecord>(ResourceRecordQuery.serverPointer(name))
              .timeout(const Duration(seconds: 1), onTimeout: (sink) => sink.close())) {
            await for (final SrvResourceRecord srv in client
                .lookup<SrvResourceRecord>(ResourceRecordQuery.service(ptr.domainName))
                .timeout(const Duration(milliseconds: 500), onTimeout: (sink) => sink.close())) {
              await for (final IPAddressResourceRecord ip in client
                  .lookup<IPAddressResourceRecord>(ResourceRecordQuery.addressIPv4(srv.target))
                  .timeout(const Duration(milliseconds: 500), onTimeout: (sink) => sink.close())) {
                
                String cleanName = srv.target.replaceAll('.local', '');
                if (cleanName.contains('.')) {
                  cleanName = cleanName.substring(0, cleanName.indexOf('.'));
                }

                yield DiscoveredDevice(
                  ip: ip.address.address,
                  macAddress: null, // mDNS doesn't directly provide MAC
                  hostname: cleanName,
                  deviceType: _guessDeviceType(ip.address.address, cleanName, []),
                );
              }
            }
          }
        } catch (_) {}
      }
    } catch (_) {
    } finally {
      client.stop();
    }
  }

  Future<DiscoveredDevice?> _probeDevice(String ip, {bool deep = false}) async {
    try {
      // 1. Initial Connectivity Check (Fast Path)
      // Check just one extremely common port first to see if the device is responsive
      bool isResponsive = false;
      try {
        final socket = await Socket.connect(ip, 80, timeout: const Duration(milliseconds: 500));
        isResponsive = true;
        socket.destroy();
      } catch (_) {
        try {
          final socket = await Socket.connect(ip, 443, timeout: const Duration(milliseconds: 500));
          isResponsive = true;
          socket.destroy();
        } catch (_) {
          try {
            // Check common dev/admin ports too
            final socket = await Socket.connect(ip, 8080, timeout: const Duration(milliseconds: 500));
            isResponsive = true;
            socket.destroy();
          } catch (_) {}
        }
      }

      if (!isResponsive) {
        // Fallback to Ping if ports are closed
        final ping = Ping(ip, count: 1, timeout: 2);
        final response = await ping.stream.first.timeout(const Duration(milliseconds: 1500));
        isResponsive = response.response != null && response.response!.ip != null;
      }
      
      if (!isResponsive && deep) {
         // In deep mode, try one more common IoT/Service port
         try {
           final socket = await Socket.connect(ip, 22, timeout: const Duration(milliseconds: 500));
           isResponsive = true;
           socket.destroy();
         } catch (_) {}
      }

      if (isResponsive) {
        // 2. Security Port Check (Fingerprinting)
        final openPorts = await _checkCommonPorts(ip, deep: deep);
        
        String? hostname = await _resolveHostname(ip);
        String? serverHeader;
        
        // If it's a web-enabled device, get title and server headers
        if (openPorts.contains(80) || openPorts.contains(443)) {
          final webInfo = await _getWebDeviceInfo(ip, openPorts.contains(443));
          if (webInfo != null) {
            hostname ??= webInfo['title'];
            serverHeader = webInfo['server'];
          }
        }

        return DiscoveredDevice(
          ip: ip,
          macAddress: null, // Would require native ARP implementation
          hostname: hostname,
          openPorts: openPorts,
          deviceType: _guessDeviceType(ip, hostname, openPorts, serverHeader),
        );
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, String>?> _getWebDeviceInfo(String ip, bool isHttps) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 1);
      final scheme = isHttps ? 'https' : 'http';
      final request = await client.getUrl(Uri.parse('$scheme://$ip/'));
      final response = await request.close();
      
      final server = response.headers.value('server') ?? '';
      
      if (response.statusCode == 200) {
        final contents = await response.transform(const Utf8Decoder()).join();
        final match = RegExp(r'<title>(.*?)<\/title>', caseSensitive: false).firstMatch(contents);
        return {
          'title': (match != null && match.group(1) != null) ? match.group(1)!.trim() : '',
          'server': server,
        };
      }
      return {'title': '', 'server': server};
    } catch (_) {}
    return null;
  }

  Future<String?> _resolveHostname(String ip) async {
    try {
      final addresses = await InternetAddress.lookup(ip).timeout(const Duration(milliseconds: 500));
      if (addresses.isNotEmpty && addresses.first.host != ip) {
        String host = addresses.first.host;
        // Clean up common suffixes
        return host.replaceAll('.local', '').replaceAll('.home', '').replaceAll('.lan', '');
      }
    } catch (_) {}
    return null;
  }

  Future<List<int>> _checkCommonPorts(String ip, {bool deep = false}) async {
    // Extended discovery ports
    final List<int> criticalPorts = [
      21,   // FTP
      22,   // SSH
      23,   // Telnet
      53,   // DNS
      80,   // HTTP
      137,  // NetBIOS
      139,  // SMB
      443,  // HTTPS
      445,  // SMB
      548,  // AFP (Apple Filing)
      554,  // RTSP (IP Cameras)
      631,  // IPP (Printing)
      1883, // MQTT (IoT)
      3074, // Xbox
      3389, // RDP
      3478, // PlayStation
      5000, // Synology/UPnP
      8008, // Chromecast
      8080, // HTTP Proxy
      9100, // JetDirect (Printing)
      32400 // Plex Media Server
    ];

    if (deep) {
      criticalPorts.addAll([
        25, 110, 143, 993, 995, // Email
        1433, 3306, 5432, // Databases
        5900, 5901, // VNC
        8081, 8443, 8888, // Dev Ports
        10000, 20000 // Webmin/Config
      ]);
    }

    final List<int> open = [];

    final List<Future<void>> tasks = criticalPorts.toSet().map((port) async {
      try {
        final socket = await Socket.connect(ip, port, timeout: const Duration(milliseconds: 400));
        open.add(port);
        socket.destroy();
      } catch (_) {}
    }).toList();

    await Future.wait(tasks);
    return open;
  }

  String _guessDeviceType(String ip, String? hostname, List<int> ports, [String? serverHeader]) {
    final name = (hostname ?? '').toLowerCase();
    final server = (serverHeader ?? '').toLowerCase();
    
    // 0. Primary Indicators (Keywords)
    final allInfo = '$name $server'.toLowerCase();

    // 1. Network Infrastructure
    if (ip.endsWith('.1') || ip.endsWith('.254') || allInfo.contains('router') || allInfo.contains('gateway') || 
        allInfo.contains('modem') || allInfo.contains('tplink') || allInfo.contains('asuswrt') || allInfo.contains('microhttpd')) {
      return 'Router / Network Gateway';
    }
    if (allInfo.contains('switch') || allInfo.contains('ap-') || allInfo.contains('bridge') || 
        allInfo.contains('ubnt') || allInfo.contains('unifi') || allInfo.contains('mikrotik')) {
      return 'Network Infrastructure';
    }

    // 2. Mobile Devices
    if (allInfo.contains('iphone') || allInfo.contains('ios') || allInfo.contains('ipad') || allInfo.contains('apple-watch')) {
      return 'Mobile (Apple)';
    }
    if (allInfo.contains('android') || allInfo.contains('galaxy') || allInfo.contains('pixel') || allInfo.contains('oneplus') || 
        allInfo.contains('redmi') || allInfo.contains('huawei') || allInfo.contains('xiaomi')) {
      return 'Mobile (Android)';
    }
    
    // 3. Computers
    if (allInfo.contains('macbook') || allInfo.contains('mac-') || allInfo.contains('imac')) {
      return 'Workstation (macOS)';
    }
    if (allInfo.contains('pc') || allInfo.contains('desktop') || allInfo.contains('laptop') || allInfo.contains('win-') || 
        allInfo.contains('surface') || allInfo.contains('dell') || allInfo.contains('hp-') || ports.contains(3389)) {
      return 'Workstation (Windows)';
    }
    if (allInfo.contains('linux') || allInfo.contains('ubuntu') || allInfo.contains('debian') || 
        allInfo.contains('raspberry') || allInfo.contains('apache') || allInfo.contains('nginx')) {
      return 'Workstation / Server (Linux)';
    }

    // 4. Entertainment & Media
    if (allInfo.contains('tv') || allInfo.contains('bravia') || allInfo.contains('samsung') || allInfo.contains('roku') || allInfo.contains('lg-')) {
      return 'Smart TV / Display';
    }
    if (allInfo.contains('chromecast') || allInfo.contains('firestick') || allInfo.contains('shield') || 
        allInfo.contains('apple-tv') || allInfo.contains('plex') || ports.contains(8008) || ports.contains(32400)) {
      return 'Media Streaming Device';
    }
    if (allInfo.contains('playstation') || allInfo.contains('ps4') || allInfo.contains('ps5') || ports.contains(3478)) {
      return 'Gaming Console (PlayStation)';
    }
    if (allInfo.contains('xbox') || ports.contains(3074)) {
      return 'Gaming Console (Xbox)';
    }
    if (allInfo.contains('nintendo') || allInfo.contains('switch')) {
      return 'Gaming Console (Nintendo)';
    }
    if (allInfo.contains('sonos') || allInfo.contains('speaker') || allInfo.contains('echo') || allInfo.contains('alexa')) {
      return 'Smart Speaker / Audio';
    }

    // 5. IoT & Smart Home
    if (allInfo.contains('cam') || allInfo.contains('doorbell') || allInfo.contains('security') || 
        allInfo.contains('hikvision') || allInfo.contains('ring') || ports.contains(554)) {
      return 'IoT (Security Camera)';
    }
    if (allInfo.contains('hue') || allInfo.contains('aqara') || allInfo.contains('tuya') || allInfo.contains('smart-')) {
      return 'IoT (Smart Home Hub)';
    }
    if (allInfo.contains('print') || allInfo.contains('hp-') || allInfo.contains('epson') || 
        allInfo.contains('canon') || allInfo.contains('brother') || ports.contains(9100) || ports.contains(631)) {
      return 'Peripheral (Printer)';
    }

    // 6. Storage & Servers
    if (allInfo.contains('nas') || allInfo.contains('synology') || allInfo.contains('qnap') || ports.contains(548) || ports.contains(2049)) {
      return 'Storage (NAS)';
    }

    // 7. Refined Fallbacks based on common port signatures
    if (ports.contains(3389)) {
      return 'Remote Desktop (Windows)';
    }
    if (ports.contains(22)) {
      return 'Network Device (Linux/SSH)';
    }
    if (ports.contains(445) || ports.contains(139)) {
      return 'File Sharing Host (Windows/SMB)';
    }
    if (ports.contains(80) || ports.contains(443) || ports.contains(8080)) {
      return 'Web-Enabled Device / Admin';
    }
    if (ports.contains(53)) {
      return 'Network Service (DNS)';
    }
    
    // 8. Heuristic Fallback
    if (ip.endsWith('.1')) {
      return 'Router / Primary Gateway';
    }
    if (ports.isNotEmpty) {
      return 'Active Network Service';
    }
    
    return 'Active Network Device';
  }

  Future<String> checkActivity(String ip) async {
    try {
      // Perform a very fast probe to check for "liveness"
      final stopwatch = Stopwatch()..start();
      final socket = await Socket.connect(ip, 80, timeout: const Duration(milliseconds: 100));
      stopwatch.stop();
      socket.destroy();
      
      // If response is extremely fast (< 20ms), it's likely very active
      if (stopwatch.elapsedMilliseconds < 20) {
        return 'Active';
      }
      return 'Idle';
    } catch (_) {
      // Try ICMP Ping for non-web devices
      try {
        final ping = Ping(ip, count: 1, timeout: 1);
        final response = await ping.stream.first.timeout(const Duration(milliseconds: 300));
        if (response.response != null && response.response!.ip != null) {
          return 'Idle';
        }
      } catch (_) {}
    }
    return 'Inactive';
  }

}
