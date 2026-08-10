import 'dart:async';
import 'package:flutter/material.dart';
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
import '../services/backend_service.dart';

import 'package:geolocator/geolocator.dart';

class ScanView extends ConsumerStatefulWidget {
  const ScanView({super.key});

  @override
  ConsumerState<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends ConsumerState<ScanView>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  
  bool _isScanning = false;
  final ValueNotifier<int> _devicesFoundNotifier = ValueNotifier<int>(0);
  final ValueNotifier<String> _currentRangeNotifier = ValueNotifier<String>('Initializing...');
  final Stopwatch _stopwatch = Stopwatch();
  final ValueNotifier<List<DiscoveredDevice>> _foundDevicesNotifier = ValueNotifier<List<DiscoveredDevice>>([]);
  final ValueNotifier<List<_DeviceDot>> _deviceDotsNotifier = ValueNotifier<List<_DeviceDot>>([]);
  final ValueNotifier<RemoteAnalysisReport?> _analysisReportNotifier = ValueNotifier<RemoteAnalysisReport?>(null);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    
    // Start scan automatically after a small delay to let UI settle
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startRealScan();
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
    final supabase = ref.read(supabaseServiceProvider);

    bool hasPermission = await permissions.requestNetworkPermissions();
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Permissions required for network scanning'), duration: Duration(seconds: 4)),
        );
      }
      return;
    }

    // Check if location services are enabled for geolocator
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enable location services for scan history'), duration: Duration(seconds: 4)),
        );
      }
    }

    String? localIp = await network.getLocalIp();
    if (localIp == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No network connection detected'), duration: Duration(seconds: 4)),
        );
      }
      return;
    }

    final subnets = await network.getAllSubnets();
    if (subnets.isEmpty) return;

    String locationName = 'Unknown Location';
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low
      );
      locationName = '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
    } catch (_) {}

    setState(() {
      _isScanning = true;
      _devicesFoundNotifier.value = 0;
      _currentRangeNotifier.value = subnets.length > 1 
          ? 'Scanning ${subnets.length} IP Classes...'
          : '${subnets.first}.1 - ${subnets.first}.254';
      _stopwatch.reset();
      _stopwatch.start();
      _deviceDotsNotifier.value = [];
      _foundDevicesNotifier.value = [];
    });

    // The UI updates for the stopwatch are now handled by the _StopwatchText widget
    // to prevent full-page rebuilds every 100ms.

    List<DiscoveredDevice> foundDevices = [];
    final Set<String> discoveredIps = {};
    
    try {
      for (var subnet in subnets) {
        if (!mounted) break;
        
        // Update range text for user
        _currentRangeNotifier.value = 'Scanning $subnet.x...';

        await for (final device in network.scanSubnet(subnet)) {
          if (!mounted) break;
          if (discoveredIps.contains(device.ip)) continue;
          
          discoveredIps.add(device.ip);
          foundDevices.add(device);
          
          // Calculate a random position for the radar dot
          final random = math.Random();
          final angle = random.nextDouble() * 2 * math.pi;
          final radius = 30 + random.nextDouble() * 90; // Between 30 and 120
          final x = math.cos(angle) * radius;
          final y = math.sin(angle) * radius;

          _devicesFoundNotifier.value = foundDevices.length;
          _foundDevicesNotifier.value = List.from(foundDevices);
          _deviceDotsNotifier.value = [
            ..._deviceDotsNotifier.value,
            _DeviceDot(
              offset: Offset(x, y),
              isSecure: device.openPorts.isEmpty,
            )
          ];
        }
      }
    } catch (e) {
      debugPrint('Scan Error: $e');
    }

    _stopwatch.stop();

    if (!mounted) return;

    setState(() {
      _isScanning = false;
    });

    final isGuest = ref.read(isGuestProvider);

    String? scanName;
    if (!isGuest) {
      // Prompt for scan name
      final nameController = TextEditingController(
        text: 'Scan ${DateFormat('MMM dd, HH:mm').format(DateTime.now())}',
      );

      scanName = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Save Scan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter a name for this scan result:'),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  hintText: 'e.g. Home Office',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, nameController.text),
              child: const Text('SAVE'),
            ),
          ],
        ),
      );
    }

    if (!mounted) return;

    // Save scan to database (Skip if Guest)
    final hive = ref.read(hiveServiceProvider);
    final notificationService = ref.read(notificationServiceProvider);
    final analyzer = ref.read(securityAnalysisProvider);

    double? lat, long;
    if (!isGuest) {
      try {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low
        );
        lat = position.latitude;
        long = position.longitude;
      } catch (_) {}
    }

    final String scanId = const Uuid().v4();

    final scan = ScanModel(
      id: scanId,
      userId: supabase.currentUser?.id ?? 'offline_user',
      scanTime: DateTime.now(),
      totalDevices: foundDevices.length,
      location: locationName,
      scanName: scanName,
      latitude: lat,
      longitude: long,
      isSynced: false,
    );

    if (!isGuest) {
      // Cache to Hive immediately
      await hive.saveScan(scan);
    }

    // Get existing trusted devices to carry over status
    final cachedDevices = hive.getCachedDevices();
    final trustedIps = cachedDevices.where((d) => d.isTrusted).map((d) => d.ipAddress).toSet();

    final devices = foundDevices.map((d) => DeviceModel(
      userId: supabase.currentUser?.id ?? 'offline_user',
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

    // Call Python Backend for Advanced Analysis
    final backendService = ref.read(backendServiceProvider);
    final remoteReport = await backendService.analyzeNetwork(devices);
    _analysisReportNotifier.value = remoteReport;

    // Perform security analysis for notifications
    final findings = analyzer.analyzeNetwork(devices);
    for (var finding in findings) {
      if (finding.severity == 'Critical') {
        notificationService.showSecurityAlert(
          finding.title,
          finding.description,
        );
      }
    }

    if (!isGuest) {
      // Check for new devices (not in cache)
      final cachedDevices = hive.getCachedDevices();
      final cachedIps = cachedDevices.map((d) => d.ipAddress).toSet();
      for (var device in devices) {
        if (!cachedIps.contains(device.ipAddress)) {
          notificationService.showSecurityAlert(
            'New Device Detected',
            '${device.deviceName ?? device.ipAddress} joined your network.',
          );
        }
      }

      // Cache to Hive immediately
      await hive.saveDevices(devices);

      // Sync to Supabase if logged in
      if (supabase.currentUser != null) {
        try {
          await supabase.saveScan(scan);
          if (devices.isNotEmpty) {
            await supabase.saveDevices(devices);
          }
          
          // Mark as synced if success
          await hive.saveScan(scan.copyWith(isSynced: true));
          await hive.saveDevices(devices.map((d) => d.copyWith(isSynced: true)).toList());
        } catch (e) {
          debugPrint('Supabase sync error (Scan will remain offline): $e');
        }
      }
    }

    if (mounted) {
      if (isGuest) {
        // Show Guest Report Summary
        _showGuestReport(context, findings, foundDevices.length);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scan Completed! Found ${foundDevices.length} devices.'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'VIEW',
              onPressed: () {
                if (Navigator.canPop(context)) {
                  ref.read(navigationProvider.notifier).state = 1; // Go to Devices
                  Navigator.pop(context);
                }
              },
            ),
          ),
        );
        
        // Auto-navigate back after a short delay if devices were found
        if (foundDevices.isNotEmpty) {
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted && ModalRoute.of(context)?.isCurrent == true) {
              ref.read(navigationProvider.notifier).state = 1; // Go to Devices
              Navigator.pop(context);
            }
          });
        }
      }
    }
  }

  void _showGuestReport(BuildContext context, List<SecurityFinding> findings, int deviceCount) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 25),
            const Text(
              'Guest Security Report',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              'This scan data will not be saved.',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const Divider(height: 40),
            Row(
              children: [
                _buildReportStat('Devices', deviceCount.toString(), Icons.devices),
                const SizedBox(width: 15),
                _buildReportStat('Alerts', findings.length.toString(), Icons.warning_amber_rounded),
              ],
            ),
            const SizedBox(height: 25),
            const Text(
              'Findings',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            Expanded(
              child: findings.isEmpty 
                ? const Center(child: Text('No security issues found!'))
                : ListView.builder(
                    itemCount: findings.length,
                    itemBuilder: (context, idx) {
                      final f = findings[idx];
                      return ListTile(
                        leading: Icon(f.icon, color: f.color),
                        title: Text(f.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(f.description),
                      );
                    },
                  ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context); // Close BottomSheet
                  Navigator.pop(context); // Go back to Dashboard
                },
                child: const Text('BACK TO DASHBOARD'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportStat(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.blue),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final cardColor = Theme.of(context).cardColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Network'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 30),
              ValueListenableBuilder<List<_DeviceDot>>(
                valueListenable: _deviceDotsNotifier,
                builder: (context, dots, _) {
                  return _RadarView(
                    isScanning: _isScanning,
                    controller: _controller,
                    deviceDots: dots,
                    primaryColor: primaryColor,
                    hasRouter: _foundDevicesNotifier.value.any((d) => d.deviceType == 'Router / Network Gateway'),
                  );
                },
              ),
              const SizedBox(height: 40),
              Text(
                _isScanning ? 'Scanning your network...' : 'Scan Complete',
                style: const TextStyle(fontSize: 18, color: Colors.grey),
              ),
              ValueListenableBuilder<String>(
                valueListenable: _currentRangeNotifier,
                builder: (context, range, _) {
                  return Text(
                    range,
                    style: GoogleFonts.jetBrainsMono(
                        color: Colors.grey, fontSize: 14),
                  );
                },
              ),
              const SizedBox(height: 20),
              _StopwatchText(stopwatch: _stopwatch, isScanning: _isScanning, primaryColor: primaryColor),
              const SizedBox(height: 30),
              // Stats
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: _devicesFoundNotifier,
                    builder: (context, count, _) {
                      return _buildStatItem('Devices Found', count.toString(), Icons.devices, primaryColor, cardColor);
                    },
                  ),
                  _buildStatItem('Scan Time', 'Active', Icons.timer, primaryColor, cardColor),
                ],
              ),
              const SizedBox(height: 30),
              _buildStopButton(),
              const SizedBox(height: 30),
              
              // Vulnerabilities and results
              ValueListenableBuilder<RemoteAnalysisReport?>(
                valueListenable: _analysisReportNotifier,
                builder: (context, report, _) {
                  if (report == null) return const SizedBox.shrink();

                  return Column(
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Vulnerability Report (Backend)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: report.overallRisk == 'High Risk' 
                              ? Colors.red.withValues(alpha: 0.1) 
                              : (report.overallRisk == 'Medium Risk' ? Colors.orange.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1)),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: report.overallRisk == 'High Risk' ? Colors.red : (report.overallRisk == 'Medium Risk' ? Colors.orange : Colors.green),
                            width: 1
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              report.overallRisk == 'High Risk' ? Icons.gpp_bad : (report.overallRisk == 'Medium Risk' ? Icons.report_problem : Icons.gpp_good),
                              color: report.overallRisk == 'High Risk' ? Colors.red : (report.overallRisk == 'Medium Risk' ? Colors.orange : Colors.green),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Overall Status: ${report.overallRisk}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: report.overallRisk == 'High Risk' ? Colors.red : (report.overallRisk == 'Medium Risk' ? Colors.orange : Colors.green),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: report.findings.length,
                        itemBuilder: (context, index) {
                          final f = report.findings[index];
                          return _RemoteFindingItem(finding: f);
                        },
                      ),
                      const SizedBox(height: 30),
                    ],
                  );
                },
              ),

              ValueListenableBuilder<List<DiscoveredDevice>>(
                valueListenable: _foundDevicesNotifier,
                builder: (context, list, _) {
                  if (list.isEmpty) return const SizedBox.shrink();
                  
                  final findings = ref.read(securityAnalysisProvider).analyzeDiscoveredDevices(list);

                  return Column(
                    children: [
                      if (findings.isNotEmpty) ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Security Vulnerabilities',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.redAccent),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: findings.length,
                          itemBuilder: (context, index) {
                            final finding = findings[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _VulnerabilityItem(finding: finding),
                            );
                          },
                        ),
                        const SizedBox(height: 30),
                      ],
                      _buildRouterSection(primaryColor, list),
                      const SizedBox(height: 20),
                      if (list.any((d) => d.deviceType != 'Router / Network Gateway')) ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Discovered Devices',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: list.where((d) => d.deviceType != 'Router / Network Gateway').length,
                          itemBuilder: (context, index) {
                            final otherDevices = list.where((d) => d.deviceType != 'Router / Network Gateway').toList();
                            final device = otherDevices[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _DeviceListItem(device: device, primaryColor: primaryColor),
                            );
                          },
                        ),
                        const SizedBox(height: 20),
                      ],
                    ],
                  );
                },
              ),
              _buildTipCard(primaryColor),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouterSection(Color primaryColor, List<DiscoveredDevice> list) {
    final routers = list.where((d) => d.deviceType == 'Router / Network Gateway').toList();
    if (routers.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Network Gateway',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 10),
        ...routers.map((router) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryColor, primaryColor.withValues(alpha: 0.8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.3),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.router_rounded, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      router.hostname ?? 'Primary Router',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      router.ip,
                      style: GoogleFonts.jetBrainsMono(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.check_circle, color: Colors.white),
            ],
          ),
        )),
      ],
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color primaryColor, Color cardColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      width: (MediaQuery.of(context).size.width - 60) / 2,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: primaryColor, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.grey)),
                Text(value,
                    style: GoogleFonts.jetBrainsMono(
                        fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildStopButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.pop(context),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.red, width: 1.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(vertical: 18),
        ),
        icon: const Icon(Icons.stop_rounded, color: Colors.red),
        label: Text(_isScanning ? 'Stop Scan' : 'Back to Dashboard',
            style: const TextStyle(
                color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
      ),
    );
  }

  Widget _buildTipCard(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: primaryColor.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline, color: primaryColor, size: 30),
          const SizedBox(width: 15),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pro Tip', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  'Regular scans help you keep your network safe from intruders.',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(
            Icons.router_outlined,
            size: 35,
            color: primaryColor.withValues(alpha: 0.3),
          ),
        ],
      ),
    );
  }
}

class _DeviceDot {
  final Offset offset;
  final bool isSecure;

  _DeviceDot({required this.offset, required this.isSecure});
}

class _RemoteFindingItem extends StatelessWidget {
  final RemoteSecurityFinding finding;

  const _RemoteFindingItem({required this.finding});

  @override
  Widget build(BuildContext context) {
    final color = finding.severity == 'Critical' 
        ? Colors.red 
        : (finding.severity == 'High' ? Colors.deepOrange : (finding.severity == 'Medium' ? Colors.orange : Colors.blue));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ExpansionTile(
        leading: Icon(Icons.security_update_warning, color: color),
        title: Text(finding.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text('Severity: ${finding.severity}', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Description:', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(finding.description),
                const SizedBox(height: 12),
                const Text('Actionable Advice:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                Text(finding.advice, style: const TextStyle(color: Colors.green)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceListItem extends StatelessWidget {
  final DiscoveredDevice device;
  final Color primaryColor;

  const _DeviceListItem({required this.device, required this.primaryColor});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: primaryColor.withValues(alpha: 0.1),
          child: Icon(Icons.devices, color: primaryColor, size: 20),
        ),
        title: Text(device.hostname ?? 'Unknown Device', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(device.ip, style: GoogleFonts.jetBrainsMono(fontSize: 12)),
            Text(device.deviceType, style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
          ],
        ),
        trailing: device.openPorts.isNotEmpty 
          ? const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 20)
          : const Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
      ),
    );
  }
}

class _VulnerabilityItem extends StatelessWidget {
  final SecurityFinding finding;

  const _VulnerabilityItem({required this.finding});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: finding.color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: finding.color.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(finding.icon, color: finding.color, size: 24),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  finding.title,
                  style: TextStyle(fontWeight: FontWeight.bold, color: finding.color),
                ),
                Text(
                  finding.description,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StopwatchText extends StatefulWidget {
  final Stopwatch stopwatch;
  final bool isScanning;
  final Color primaryColor;

  const _StopwatchText({
    required this.stopwatch,
    required this.isScanning,
    required this.primaryColor,
  });

  @override
  State<_StopwatchText> createState() => _StopwatchTextState();
}

class _StopwatchTextState extends State<_StopwatchText> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.isScanning) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(_StopwatchText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isScanning && !oldWidget.isScanning) {
      _startTimer();
    } else if (!widget.isScanning && oldWidget.isScanning) {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _formatDuration(widget.stopwatch.elapsed),
      style: GoogleFonts.jetBrainsMono(
        fontSize: 45,
        fontWeight: FontWeight.bold,
        color: widget.primaryColor,
      ),
    );
  }
}

class _RadarCircles extends StatelessWidget {
  const _RadarCircles();

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final borderColor = primaryColor.withValues(alpha: 0.1);
    
    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Center(
        child: Container(
          width: 170,
          height: 170,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 1.5),
          ),
          child: Center(
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarScanner extends StatelessWidget {
  const _RadarScanner();

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    
    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          center: Alignment.center,
          startAngle: 0.0,
          endAngle: math.pi * 2,
          colors: [
            primaryColor.withValues(alpha: 0.3),
            Colors.transparent,
          ],
          stops: const [0.0, 0.25],
        ),
      ),
    );
  }
}

class _RadarView extends StatelessWidget {
  final bool isScanning;
  final AnimationController controller;
  final List<_DeviceDot> deviceDots;
  final Color primaryColor;
  final bool hasRouter;

  const _RadarView({
    required this.isScanning,
    required this.controller,
    required this.deviceDots,
    required this.primaryColor,
    this.hasRouter = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        const _RadarCircles(),
        if (isScanning)
          RepaintBoundary(
            child: RotationTransition(
              turns: controller,
              child: const _RadarScanner(),
            ),
          ),
        // Device Dots
        for (var dot in deviceDots)
          Positioned(
            left: 125 + dot.offset.dx - 4,
            top: 125 + dot.offset.dy - 4,
            child: _PulseDot(isSecure: dot.isSecure),
          ),
        
        // Center Icon (Switches to Router if found)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: Icon(
            hasRouter ? Icons.router_rounded : Icons.wifi, 
            key: ValueKey(hasRouter),
            size: 40, 
            color: hasRouter ? Colors.green : primaryColor
          ),
        ),

        // Floating Router Indicator if found
        if (hasRouter)
          Positioned(
            top: 10,
            right: 10,
            child: TweenAnimationBuilder(
              duration: const Duration(milliseconds: 800),
              tween: Tween<double>(begin: 0, end: 1),
              builder: (context, double value, child) {
                return Transform.scale(
                  scale: value,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Colors.green.withValues(alpha: 0.3), blurRadius: 10, spreadRadius: 2)
                      ],
                    ),
                    child: const Icon(Icons.router_outlined, color: Colors.white, size: 16),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _PulseDot extends StatefulWidget {
  final bool isSecure;
  const _PulseDot({required this.isSecure});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isSecure ? Colors.green : Colors.red;
    return ScaleTransition(
      scale: CurvedAnimation(parent: _anim, curve: Curves.elasticOut),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.5),
              blurRadius: 5,
              spreadRadius: 2,
            )
          ],
        ),
      ),
    );
  }
}
