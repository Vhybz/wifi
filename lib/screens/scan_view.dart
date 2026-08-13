import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'dart:math' as math;
import 'package:uuid/uuid.dart';
import '../core/providers.dart';
import '../services/network_service.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';
import '../services/security_analysis_service.dart';
import '../core/device_utils.dart';

import 'package:geolocator/geolocator.dart';

class ScanView extends ConsumerStatefulWidget {
  const ScanView({super.key});

  @override
  ConsumerState<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends ConsumerState<ScanView> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isScanning = false;
  bool _showSetup = true;
  bool _isDeepScan = false;
  bool _scanCancelled = false;
  Position? _currentPosition;
  bool _isFetchingLocation = false;
  final ValueNotifier<int> _devicesFoundNotifier = ValueNotifier<int>(0);
  final ValueNotifier<String> _currentRangeNotifier = ValueNotifier<String>('Initializing...');
  final Stopwatch _stopwatch = Stopwatch();
  final ValueNotifier<List<DiscoveredDevice>> _foundDevicesNotifier = ValueNotifier<List<DiscoveredDevice>>([]);
  final ValueNotifier<List<_DeviceDot>> _deviceDotsNotifier = ValueNotifier<List<_DeviceDot>>([]);

  Map<String, dynamic>? _scanSummary;
  Set<String> _knownIps = {};


  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    
    // Initialize from settings
    _isDeepScan = ref.read(scanDepthProvider) == 'Deep';
    _fetchLocationProactively();
  }

  Future<void> _fetchLocationProactively() async {
    setState(() => _isFetchingLocation = true);
    try {
      final permissions = ref.read(permissionServiceProvider);
      bool serviceEnabled = await permissions.isLocationServiceEnabled();
      if (serviceEnabled) {
        Position? pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 5),
        );
        if (mounted) setState(() => _currentPosition = pos);
      }
    } catch (_) {}
    if (mounted) setState(() => _isFetchingLocation = false);
  }

  void _runScan() {
    final mode = ref.read(scanModeProvider);
    if (mode == 'Demo') {
      _startDemoScan();
    } else {
      _startRealScan();
    }
  }

  Future<void> _startDemoScan() async {
    setState(() {
      _isScanning = true;
      _devicesFoundNotifier.value = 0;
      _stopwatch.reset();
      _stopwatch.start();
      _deviceDotsNotifier.value = [];
      _foundDevicesNotifier.value = [];
    });

    final random = math.Random();
    final List<DiscoveredDevice> demoDevices = [
      DiscoveredDevice(ip: '192.168.1.1', hostname: 'Main Router', openPorts: [80, 443], deviceType: 'Router'),
      DiscoveredDevice(ip: '192.168.1.15', hostname: 'Work Laptop', openPorts: [22, 3389], deviceType: 'Laptop'),
      DiscoveredDevice(ip: '192.168.1.22', hostname: 'Smart TV', openPorts: [8008, 1900], deviceType: 'TV'),
      DiscoveredDevice(ip: '192.168.1.100', hostname: 'Unknown IoT', openPorts: [23], deviceType: 'IoT'),
    ];

    if (_isDeepScan) {
      demoDevices.addAll([
        DiscoveredDevice(ip: '10.0.0.5', hostname: 'Deep Storage', openPorts: [445], deviceType: 'NAS'),
        DiscoveredDevice(ip: '172.16.0.10', hostname: 'Legacy Switch', openPorts: [], deviceType: 'Infrastructure'),
      ]);
    }

    for (var i = 0; i < demoDevices.length; i++) {
      if (!mounted || _scanCancelled) break;
      await Future.delayed(Duration(seconds: 1 + random.nextInt(3)));
      
      if (_scanCancelled) break;
      
      final device = demoDevices[i];
      final angle = random.nextDouble() * 2 * math.pi;
      final radius = 40 + random.nextDouble() * 80;
      final x = math.cos(angle) * radius;
      final y = math.sin(angle) * radius;

      _devicesFoundNotifier.value = i + 1;
      _foundDevicesNotifier.value = demoDevices.sublist(0, i + 1);
      _deviceDotsNotifier.value = [
        ..._deviceDotsNotifier.value,
        _DeviceDot(offset: Offset(x, y), isSecure: device.openPorts.isEmpty || !device.openPorts.contains(23))
      ];
      _currentRangeNotifier.value = 'Found ${device.hostname}...';
    }

    _stopwatch.stop();
    if (!mounted) return;

    // If cancelled but no devices found, just return to setup
    if (_scanCancelled && _foundDevicesNotifier.value.isEmpty) {
      setState(() {
        _isScanning = false;
        _showSetup = true;
      });
      return;
    }

    setState(() => _isScanning = false);
    
    // Save Demo Data (Only what was found if cancelled)
    final hive = ref.read(hiveServiceProvider);
    final scanId = const Uuid().v4();
    final userId = ref.read(supabaseServiceProvider).currentUser?.id ?? 'demo_user';
    
    final discoveredDemo = _foundDevicesNotifier.value;
    
    // Mock location (e.g. New York)
    const double lat = 40.7128;
    const double lon = -74.0060;

    final devices = discoveredDemo.map((d) => DeviceModel(
      userId: userId,
      ipAddress: d.ip,
      macAddress: '00:11:22:33:44:55',
      deviceName: d.hostname,
      isTrusted: false,
      lastSeen: DateTime.now(),
      openPorts: d.openPorts,
      deviceType: d.deviceType,
      scanId: scanId,
      isSynced: false,
    )).toList();

    final scan = ScanModel(
      id: scanId,
      userId: userId,
      scanTime: DateTime.now(),
      totalDevices: discoveredDemo.length,
      location: 'New York, NY (Demo)',
      scanName: 'Demo Audit Scan',
      latitude: lat,
      longitude: lon,
      isSynced: false,
      riskScore: 85,
    );

    await hive.saveScan(scan);
    await hive.saveDevices(devices);
    
    // Refresh streams to show new data
    ref.invalidate(devicesStreamProvider);
    ref.invalidate(scansStreamProvider);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demo Scan saved to local cache')));
    }
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  Future<void> _startRealScan() async {
    if (!mounted) return;
    final permissions = ref.read(permissionServiceProvider);
    final network = ref.read(networkServiceProvider);
    final supabaseInstance = ref.read(supabaseServiceProvider);

    // 1. Check Location Services
    bool serviceEnabled = await permissions.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        final enable = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Enable Location'),
            content: const Text('Location services are required to capture precise coordinates for your scan map. Would you like to enable them now?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('NO, SCAN WITHOUT')),
              TextButton(
                onPressed: () async {
                  Navigator.pop(context, true);
                  await Geolocator.openLocationSettings();
                }, 
                child: const Text('ENABLE SETTINGS', style: TextStyle(fontWeight: FontWeight.bold))
              ),
            ],
          ),
        );
        
        // Give the user a moment to toggle and come back
        if (enable == true) {
          await Future.delayed(const Duration(seconds: 2));
          serviceEnabled = await permissions.isLocationServiceEnabled();
        }
      }
    }

    // 2. Check Permissions
    bool hasPermission = await permissions.requestNetworkPermissions();
    if (!hasPermission) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permissions required')));
      setState(() => _showSetup = true);
      return;
    }

    String? localIp = await network.getLocalIp();
    if (localIp == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No network detected')));
      setState(() => _showSetup = true);
      return;
    }

    final subnets = await network.getAllSubnets(deep: _isDeepScan);
    if (subnets.isEmpty) {
      setState(() => _showSetup = true);
      return;
    }

    String locationName = 'Unknown Location';
    double? lat, long;

    // Use proactive position if available, otherwise try one last quick fetch
    Position? finalPos = _currentPosition;
    if (finalPos == null) {
      try {
        finalPos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        );
      } catch (_) {
        finalPos = await Geolocator.getLastKnownPosition();
      }
    }

    if (finalPos != null) {
      lat = finalPos.latitude;
      long = finalPos.longitude;
      locationName = '${lat.toStringAsFixed(4)}, ${long.toStringAsFixed(4)}';
    }

    // Capture currently known IPs before scan starts to detect new arrivals
    final hive = ref.read(hiveServiceProvider);
    _knownIps = hive.getCachedDevices().map((d) => d.ipAddress).toSet();

    setState(() {
      _isScanning = true;
      _showSetup = false;
      _scanCancelled = false;
      _scanSummary = null;
      _devicesFoundNotifier.value = 0;
      _stopwatch.reset();
      _stopwatch.start();
      _deviceDotsNotifier.value = [];
      _foundDevicesNotifier.value = [];
    });

    List<DiscoveredDevice> foundDevices = [];
    final Set<String> discoveredIps = {};
    
    try {
      for (var subnet in subnets) {
        if (!mounted || _scanCancelled) break;
        _currentRangeNotifier.value = 'Scanning $subnet.x...';

        await for (final device in network.scanSubnet(subnet, deep: _isDeepScan)) {
          if (!mounted || _scanCancelled) break;
          if (discoveredIps.contains(device.ip)) continue;
          
          discoveredIps.add(device.ip);
          foundDevices.add(device);
          
          final random = math.Random();
          final angle = random.nextDouble() * 2 * math.pi;
          final radius = 40 + random.nextDouble() * 80;
          final x = math.cos(angle) * radius;
          final y = math.sin(angle) * radius;

          _devicesFoundNotifier.value = foundDevices.length;
          _foundDevicesNotifier.value = List.from(foundDevices);
          _deviceDotsNotifier.value = [
            ..._deviceDotsNotifier.value,
            _DeviceDot(offset: Offset(x, y), isSecure: device.openPorts.isEmpty)
          ];
        }
      }
    } catch (e) { debugPrint('Scan Error: $e'); }

    _stopwatch.stop();
    if (!mounted) return;

    // If cancelled but no devices found, just return to setup
    if (_scanCancelled && foundDevices.isEmpty) {
      setState(() {
        _isScanning = false;
        _showSetup = true;
      });
      return;
    }

    // Immediately stop the scanning animation once network discovery is done
    setState(() => _isScanning = false);

    final analyzer = ref.read(securityAnalysisProvider);
    final isGuest = ref.read(isGuestProvider);

    String? scanName;
    if (!isGuest) {
      final nameController = TextEditingController(text: 'Scan ${DateFormat('MMM dd, HH:mm').format(DateTime.now())}');
      scanName = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Save Audit Scan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Found ${foundDevices.length} devices. Give this location a name.', style: const TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 15),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  hintText: 'e.g. Home Office',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: Colors.grey.withValues(alpha: 0.05),
                ),
                autofocus: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, nameController.text), 
              child: const Text('SAVE & FINISH', style: TextStyle(fontWeight: FontWeight.bold))
            ),
          ],
        ),
      );
    }

    if (!mounted) return;
    
    // Start processing and saving everything immediately
    final notificationService = ref.read(notificationServiceProvider);

    final String scanId = const Uuid().v4();

    final cachedDevices = hive.getCachedDevices();
    final trustedIps = cachedDevices.where((d) => d.isTrusted).map((d) => d.ipAddress).toSet();

    final devices = foundDevices.map((d) => DeviceModel(
      userId: supabaseInstance.currentUser?.id ?? 'offline_user',
      ipAddress: d.ip,
      macAddress: d.macAddress,
      deviceName: d.hostname,
      isTrusted: trustedIps.contains(d.ip),
      lastSeen: DateTime.now(),
      openPorts: d.openPorts,
      deviceType: d.deviceType,
      scanId: scanId,
      isSynced: false,
    )).toList();

    final localFindings = analyzer.analyzeNetwork(devices, knownIps: _knownIps);
    final localDeviceFindings = ref.read(localDeviceFindingsProvider).value ?? [];
    int riskScore = analyzer.calculateSecurityScore(devices, localDeviceFindings: localDeviceFindings, knownIps: _knownIps);

    // Call Advanced Backend Analysis if available
    try {
      final backendService = ref.read(backendServiceProvider);
      final remoteReport = await backendService.analyzeNetwork(devices);
      if (remoteReport != null) {
        // Penalize score for remote findings too
        riskScore = (riskScore - (remoteReport.findings.length * 10)).clamp(0, 100);
      }
    } catch (e) {
      debugPrint('Backend analysis during scan failed: $e');
    }

    setState(() {
      _scanSummary = {
        'count': foundDevices.length,
        'risk': riskScore,
        'threats': localFindings.length,
        'time': _stopwatch.elapsed.inSeconds,
      };
    });

    final scan = ScanModel(
      id: scanId,
      userId: supabaseInstance.currentUser?.id ?? 'offline_user',
      scanTime: DateTime.now(),
      totalDevices: foundDevices.length,
      location: locationName,
      scanName: scanName,
      latitude: lat,
      longitude: long,
      isSynced: false,
      riskScore: riskScore,
    );

    // Always save to local Hive so map and history work for everyone
    await hive.saveScan(scan);
    await hive.saveDevices(devices);

    for (var finding in localFindings) {
      if (finding.severity == 'Critical') notificationService.showSecurityAlert(finding.title, finding.description);
    }

    // Only sync to Supabase if not a guest and user is logged in
    if (!isGuest && supabaseInstance.currentUser != null) {
      try {
        await supabaseInstance.saveScan(scan);
        if (devices.isNotEmpty) await supabaseInstance.saveDevices(devices);
        await hive.saveScan(scan.copyWith(isSynced: true));
        await hive.saveDevices(devices.map((d) => d.copyWith(isSynced: true)).toList());
      } catch (e) { 
        debugPrint('Sync error: $e'); 
      }
    }

    if (mounted) {
      if (isGuest) {
        _showGuestReport(context, localFindings, foundDevices.length);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Scan results saved successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          )
        );
        
        // Finalize and return user to a state where they can see data
        Future.delayed(const Duration(milliseconds: 1500), () async {
          if (mounted) {
            // Force a re-fetch from Hive to ensure persistence is solid before navigating
            ref.read(hiveServiceProvider).getCachedScans();
            
            // Force a refresh of the streams to ensure new data appears immediately
            ref.invalidate(devicesStreamProvider);
            ref.invalidate(scansStreamProvider);
            
            // Navigate back to the main container
            Navigator.pop(context);
            
            // Optional: Move them to the History tab automatically to see the result
            ref.read(navHistoryProvider.notifier).push(3);
            ref.read(navigationProvider.notifier).state = 3; 
          }
        });
      }
    }
  }

  void _showGuestReport(BuildContext context, List<SecurityFinding> findings, int deviceCount) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(color: theme.scaffoldBackgroundColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
        padding: const EdgeInsets.all(25),
        child: Column(
          children: [
            const Text('Guest Security Report', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Expanded(
              child: findings.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 60),
                        const SizedBox(height: 15),
                        const Text('Network Secure', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        Text('No vulnerabilities found in $deviceCount devices.', style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: findings.length,
                    itemBuilder: (context, idx) => ListTile(
                      leading: Icon(findings[idx].icon, color: findings[idx].color),
                      title: Text(findings[idx].title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(findings[idx].description),
                    ),
                  ),
            ),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: () { Navigator.pop(context); Navigator.pop(context); },
                child: const Text('BACK TO DASHBOARD'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_showSetup ? 'Scan Setup' : 'Network Scan', style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _showSetup ? _buildSetupScreen(context) : _buildScanScreen(context),
    );
  }

  Widget _buildSetupScreen(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.all(25.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Choose Scan Depth',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            'Select how thorough you want the network audit to be.',
            style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14),
          ),
          const SizedBox(height: 30),
          _buildScanTypeCard(
            context,
            title: 'Normal Scan',
            subtitle: 'Quickly audit your current local network subnets.',
            icon: Icons.speed_rounded,
            isSelected: !_isDeepScan,
            onTap: () => setState(() => _isDeepScan = false),
          ),
          const SizedBox(height: 20),
          _buildScanTypeCard(
            context,
            title: 'Deep Scan',
            subtitle: 'Extensive search across common private IP ranges. Takes longer but finds more.',
            icon: Icons.biotech_rounded,
            isSelected: _isDeepScan,
            onTap: () => setState(() => _isDeepScan = true),
          ),
          const SizedBox(height: 30),
          
          // GPS Status indicator
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: (_currentPosition != null) ? Colors.green.withValues(alpha: 0.05) : Colors.orange.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: (_currentPosition != null) ? Colors.green.withValues(alpha: 0.2) : Colors.orange.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(
                  (_currentPosition != null) ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
                  color: (_currentPosition != null) ? Colors.green : Colors.orange,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (_currentPosition != null) ? 'Location Captured' : (_isFetchingLocation ? 'Acquiring GPS Signal...' : 'Location Not Found'),
                        style: TextStyle(
                          fontSize: 12, 
                          fontWeight: FontWeight.bold,
                          color: (_currentPosition != null) ? Colors.green : Colors.orange
                        ),
                      ),
                      Text(
                        (_currentPosition != null) 
                          ? 'Precise coordinates ready for map mapping.' 
                          : 'Maps may be unavailable for this scan result.',
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                if (_currentPosition == null && !_isFetchingLocation)
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    onPressed: _fetchLocationProactively,
                  )
              ],
            ),
          ),
          
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              onPressed: () {
                setState(() => _showSetup = false);
                _runScan();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              child: const Text('START AUDIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildScanTypeCard(BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: isSelected ? primaryColor : theme.dividerColor.withValues(alpha: 0.1),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected ? primaryColor.withValues(alpha: 0.1) : theme.dividerColor.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: isSelected ? primaryColor : Colors.grey, size: 30),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isSelected ? primaryColor : theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _buildScanScreen(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 30),
              ValueListenableBuilder<List<_DeviceDot>>(
                valueListenable: _deviceDotsNotifier,
                builder: (context, dots, _) => _RadarView(
                  isScanning: _isScanning,
                  controller: _controller,
                  deviceDots: dots,
                  primaryColor: primaryColor,
                ),
              ),
              const SizedBox(height: 50),
              ValueListenableBuilder<String>(
                valueListenable: _currentRangeNotifier,
                builder: (context, range, _) => Text(
                  range,
                  style: GoogleFonts.jetBrainsMono(
                    color: theme.textTheme.bodySmall?.color,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _StopwatchText(
                stopwatch: _stopwatch,
                isScanning: _isScanning,
                primaryColor: primaryColor,
              ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(
                    context,
                    'Devices',
                    _devicesFoundNotifier,
                    Icons.devices_rounded,
                    primaryColor,
                  ),
                  _buildStatItem(
                    context,
                    'Status',
                    ValueNotifier(_isDeepScan ? 'Deep Search' : 'Normal Search'),
                    Icons.security_rounded,
                    primaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 50),
              if (_scanSummary != null)
                _buildSummaryCard(context, _scanSummary!),
              _buildStopButton(),
              const SizedBox(height: 30),
            ],
          ),
        ),
        _buildDiscoveredSliverList(),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );
  }

  Widget _buildDiscoveredSliverList() {
    return ValueListenableBuilder<List<DiscoveredDevice>>(
      valueListenable: _foundDevicesNotifier,
      builder: (context, devices, _) {
        if (devices.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

        final theme = Theme.of(context);
        
        return SliverMainAxisGroup(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'DISCOVERED DEVICES',
                  style: TextStyle(
                    color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.5),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 15)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final d = devices[devices.length - 1 - index];
                    return _buildDiscoveredTile(context, d);
                  },
                  childCount: devices.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDiscoveredTile(BuildContext context, DiscoveredDevice device) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final deviceIcon = DeviceUtils.getIconForDeviceType(device.deviceType);
    final bool isNew = _knownIps.isNotEmpty && !_knownIps.contains(device.ip);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: isNew ? Border.all(color: Colors.orangeAccent.withValues(alpha: 0.3), width: 1) : null,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isNew ? Colors.orangeAccent.withValues(alpha: 0.1) : primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(deviceIcon, color: isNew ? Colors.orangeAccent : primaryColor, size: 20),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      device.ip,
                      style: GoogleFonts.jetBrainsMono(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (isNew) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text(
                          'NEW',
                          style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  device.hostname ?? 'Unknown Host',
                  style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (device.openPorts.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orangeAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${device.openPorts.length} Ports',
                style: const TextStyle(color: Colors.orangeAccent, fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatItem(BuildContext context, String label, ValueListenable<dynamic> notifier, IconData icon, Color color) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      width: (MediaQuery.of(context).size.width - 60) / 2,
      decoration: BoxDecoration(color: theme.cardColor, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10)]),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 10),
          ValueListenableBuilder(
            valueListenable: notifier,
            builder: (context, val, _) => Text('$val', style: GoogleFonts.jetBrainsMono(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 20)),
          ),
          Text(label, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildStopButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: SizedBox(
        width: double.infinity,
        height: 60,
        child: OutlinedButton(
          onPressed: () {
            if (_isScanning) {
              setState(() {
                _scanCancelled = true;
                // We don't pop here, _startRealScan will handle finishing and saving
              });
            } else {
              Navigator.pop(context);
            }
          },
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.redAccent),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
          child: Text(
            _isScanning ? 'STOP & SAVE' : 'RETURN', 
            style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, Map<String, dynamic> summary) {
    final theme = Theme.of(context);
    final riskColor = summary['risk'] < 50 ? Colors.redAccent : (summary['risk'] < 80 ? Colors.orangeAccent : Colors.green);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 25),
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        children: [
          const Text('SCAN SUMMARY', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1.2, color: Colors.grey)),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSummaryStat(context, '${summary['count']}', 'Devices', Icons.devices),
              _buildSummaryStat(context, '${summary['threats']}', 'Threats', Icons.gpp_maybe, color: summary['threats'] > 0 ? Colors.redAccent : Colors.green),
              _buildSummaryStat(context, '${summary['risk']}%', 'Safety', Icons.security, color: riskColor),
            ],
          ),
          const Divider(height: 40),
          Text(
            'Scan completed in ${summary['time']} seconds',
            style: TextStyle(color: theme.disabledColor, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryStat(BuildContext context, String value, String label, IconData icon, {Color? color}) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, color: color ?? theme.colorScheme.primary, size: 24),
        const SizedBox(height: 8),
        Text(value, style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.bold, fontSize: 18)),
        Text(label, style: TextStyle(color: theme.disabledColor, fontSize: 10)),
      ],
    );
  }
}

class _DeviceDot {
  final Offset offset;
  final bool isSecure;
  _DeviceDot({required this.offset, required this.isSecure});
}

class _StopwatchText extends StatefulWidget {
  final Stopwatch stopwatch;
  final bool isScanning;
  final Color primaryColor;
  const _StopwatchText({required this.stopwatch, required this.isScanning, required this.primaryColor});
  @override
  State<_StopwatchText> createState() => _StopwatchTextState();
}

class _StopwatchTextState extends State<_StopwatchText> {
  Timer? _timer;
  @override
  void initState() { super.initState(); if (widget.isScanning) _startTimer(); }
  @override
  void didUpdateWidget(_StopwatchText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isScanning && !oldWidget.isScanning) {
      _startTimer();
    } else if (!widget.isScanning && oldWidget.isScanning) {
      _timer?.cancel();
    }
  }
  void _startTimer() { _timer?.cancel(); _timer = Timer.periodic(const Duration(milliseconds: 100), (timer) { if (mounted) setState(() {}); }); }
  @override
  void dispose() { _timer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final d = widget.stopwatch.elapsed;
    return Text("${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}", 
      style: GoogleFonts.jetBrainsMono(fontSize: 48, fontWeight: FontWeight.bold, color: widget.primaryColor));
  }
}

class _RadarView extends StatelessWidget {
  final bool isScanning;
  final AnimationController controller;
  final List<_DeviceDot> deviceDots;
  final Color primaryColor;
  const _RadarView({required this.isScanning, required this.controller, required this.deviceDots, required this.primaryColor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        // Static Background Circles
        RepaintBoundary(
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (double r in [250.0, 170.0, 90.0])
                Container(
                  width: r,
                  height: r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.dividerColor.withValues(alpha: 0.1)),
                  ),
                ),
              Icon(Icons.wifi, size: 40, color: primaryColor),
            ],
          ),
        ),
        
        // Animating Sweep
        if (isScanning)
          RepaintBoundary(
            child: RotationTransition(
              turns: controller,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [primaryColor.withValues(alpha: 0.2), Colors.transparent],
                    stops: const [0.0, 0.25],
                  ),
                ),
              ),
            ),
          ),
        
        // Dynamic Dots
        ...deviceDots.map((dot) => Positioned(
          left: 125 + dot.offset.dx - 4,
          top: 125 + dot.offset.dy - 4,
          child: RepaintBoundary(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dot.isSecure ? Colors.green : Colors.redAccent,
                boxShadow: [
                  BoxShadow(
                    color: (dot.isSecure ? Colors.green : Colors.redAccent).withValues(alpha: 0.5),
                    blurRadius: 5,
                  )
                ],
              ),
            ),
          ),
        )),
      ],
    );
  }
}
