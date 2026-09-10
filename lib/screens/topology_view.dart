import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'dart:math' as math;
import '../core/providers.dart';
import '../models/device_model.dart';
import '../core/device_utils.dart';

class TopologyView extends ConsumerStatefulWidget {
  const TopologyView({super.key});

  @override
  ConsumerState<TopologyView> createState() => _TopologyViewState();
}

class _TopologyViewState extends ConsumerState<TopologyView> with TickerProviderStateMixin {
  late TransformationController _transformationController;
  late AnimationController _pulseController;
  late AnimationController _centerController;
  Animation<Matrix4>? _centerAnimation;
  bool _isCentered = false;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    
    _centerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    
    _centerController.addListener(() {
      if (_centerAnimation != null) {
        _transformationController.value = _centerAnimation!.value;
      }
    });
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _pulseController.dispose();
    _centerController.dispose();
    super.dispose();
  }

  void _animateToCenter() {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    const double canvasSize = 3000.0;
    const Offset center = Offset(canvasSize / 2, canvasSize / 2);
    
    final double initialScale = 0.7;
    final x = (screenWidth / 2) - (center.dx * initialScale);
    final y = (screenHeight / 2) - (center.dy * initialScale);
    
    final targetMatrix = Matrix4.identity()
      ..setTranslationRaw(x, y, 0)
      ..scaleByDouble(initialScale, initialScale, 1.0, 1.0);

    _centerAnimation = Matrix4Tween(
      begin: _transformationController.value,
      end: targetMatrix,
    ).animate(CurvedAnimation(
      parent: _centerController,
      curve: Curves.easeInOutCubic,
    ));

    _centerController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final scansAsync = ref.watch(scansStreamProvider);
    final selectedScanId = ref.watch(topologySelectedScanIdProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: true,
        child: scansAsync.when(
          data: (scans) {
            if (scans.isEmpty) return _buildEmptyState(theme);
            
            // Sort scans by time descending
            final sortedScans = List.from(scans)..sort((a, b) => b.scanTime.compareTo(a.scanTime));
            final latestScan = sortedScans.first;
            final currentScan = scans.firstWhere((s) => s.id == selectedScanId, orElse: () => latestScan);
  
            return devicesAsync.when(
              data: (allDevices) {
                //Resilient filtering: try matching by scanId, fallback to latest seen if no scanId found
                List<DeviceModel> devices = allDevices.where((d) => d.scanId == currentScan.id).toList();
                
                // Fallback 1: Match by scanTime proximity
                if (devices.isEmpty) {
                  devices = allDevices.where((d) => 
                    d.lastSeen.difference(currentScan.scanTime).inMinutes.abs() < 10
                  ).toList();
                }

                // Fallback 2: If this is the latest scan and we still have nothing, 
                // show everything in the box as a "Current State" topology.
                if (devices.isEmpty && currentScan.id == latestScan.id) {
                  devices = allDevices;
                }
  
                if (devices.isEmpty) {
                  return Stack(
                    children: [
                      _buildEmptyState(theme, 'No device records found for this topology.'),
                      _buildScanSelector(theme, sortedScans, currentScan.id),
                    ],
                  );
                }
  
                return _buildNetworkCanvas(context, devices, theme, currentScan, sortedScans);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Device Error: $err')),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Scan Error: $err')),
        ),
      ),
    );
  }

  Widget _buildNetworkCanvas(BuildContext context, List<DeviceModel> devices, ThemeData theme, dynamic currentScan, List<dynamic> allScans) {
    // 1. Separate Router from Nodes
    final DeviceModel router = devices.firstWhere(
      (d) => d.deviceType.toLowerCase().contains('router') || d.ipAddress.endsWith('.1'),
      orElse: () => devices.first,
    );

    final otherNodes = devices.where((d) => d.ipAddress != router.ipAddress).toList();
    
    // 2. Canvas Config
    const double canvasSize = 3000.0; // Slightly larger for spread
    const Offset center = Offset(canvasSize / 2, canvasSize / 2);

    // 3. Auto-centering logic
    if (!_isCentered) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _animateToCenter();
        if (mounted) setState(() => _isCentered = true);
      });
    }

    return Stack(
      children: [
        // Background Grid
        Positioned.fill(
          child: CustomPaint(painter: _GridPainter(color: theme.dividerColor.withValues(alpha: 0.05))),
        ),

        // Interactive Viewport
        InteractiveViewer(
          transformationController: _transformationController,
          constrained: false,
          boundaryMargin: const EdgeInsets.all(500),
          minScale: 0.1,
          maxScale: 2.5,
          // Removed invalid initialScale parameter
          child: SizedBox(
            width: canvasSize,
            height: canvasSize,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Draw Connection Lines First
                CustomPaint(
                  size: const Size(canvasSize, canvasSize),
                  painter: _ConnectionPainter(
                    center: center,
                    nodeCount: otherNodes.length,
                    color: theme.colorScheme.primary.withValues(alpha: 0.2),
                  ),
                ),

                // Draw Devices (Other Nodes)
                ...List.generate(otherNodes.length, (index) {
                  final angle = (index * 2 * math.pi) / otherNodes.length;
                  const radius = 250.0;
                  final x = center.dx + radius * math.cos(angle);
                  final y = center.dy + radius * math.sin(angle);
                  
                  return Positioned(
                    left: x - 50,
                    top: y - 70,
                    child: _NodeWidget(
                      device: otherNodes[index], 
                      onTap: () => _showDeviceDetails(otherNodes[index], currentScan.scanName),
                    ),
                  );
                }),

                // Draw Router (Center)
                Positioned(
                  left: center.dx - 60,
                  top: center.dy - 80,
                  child: _NodeWidget(
                    device: router, 
                    isRouter: true, 
                    pulse: _pulseController,
                    onTap: () => _showDeviceDetails(router, currentScan.scanName),
                  ),
                ),
              ],
            ),
          ),
        ),

        // UI Overlays (Stay static)
        _buildScanSelector(theme, allScans, currentScan.id),
        _buildResetButton(theme),
        _buildLegend(theme),
      ],
    );
  }

  Widget _buildScanSelector(ThemeData theme, List<dynamic> scans, String? selectedId) {
    return Positioned(
      top: 20,
      left: 0,
      right: 0,
      child: SizedBox(
        height: 70,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: scans.length,
          itemBuilder: (context, index) {
            final scan = scans[index];
            final isSelected = scan.id == selectedId;
            
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  ref.read(topologySelectedScanIdProvider.notifier).state = scan.id;
                  setState(() => _isCentered = false); // Re-center for new topology
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? theme.colorScheme.primary : theme.cardColor.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: isSelected ? theme.colorScheme.primary : theme.dividerColor.withValues(alpha: 0.1),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isSelected ? 0.15 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        scan.scanName ?? 'Recent Scan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        DateFormat('MMM dd, HH:mm').format(scan.scanTime),
                        style: TextStyle(
                          fontSize: 10,
                          color: isSelected ? Colors.white.withValues(alpha: 0.8) : theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildResetButton(ThemeData theme) {
    return Positioned(
      top: 20,
      right: 20,
      child: FloatingActionButton.small(
        onPressed: () {
          setState(() => _isCentered = false); // This will trigger the post-frame centering again
        },
        backgroundColor: theme.cardColor,
        child: Icon(Icons.center_focus_strong_rounded, color: theme.colorScheme.primary),
      ),
    );
  }

  Widget _buildLegend(ThemeData theme) {
    return Positioned(
      bottom: 25,
      left: 25,
      right: 25,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: theme.cardColor.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.dividerColor.withValues(alpha: 0.1)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.pinch_rounded, size: 16, color: Colors.grey),
              SizedBox(width: 10),
              Text('Pinch to Zoom · Drag to Move · Tap Nodes', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  void _showDeviceDetails(DeviceModel device, String? scanName) {
    final theme = Theme.of(context);
    final color = DeviceUtils.getColorForDeviceType(device.deviceType, theme);
    final vendor = DeviceUtils.getVendor(device.macAddress);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: color.withValues(alpha: 0.1),
                  child: Icon(DeviceUtils.getIconForDeviceType(device.deviceType), color: color),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(device.deviceName ?? 'Unknown Host', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(device.ipAddress, style: GoogleFonts.jetBrainsMono(color: theme.disabledColor)),
                    ],
                  ),
                ),
                if (!device.isTrusted)
                   Container(
                     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                     decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(10)),
                     child: const Text('RISK', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                   )
              ],
            ),
            const SizedBox(height: 25),
            _detailRow(Icons.business, 'Manufacturer', vendor),
            _detailRow(Icons.settings_input_hdmi, 'Open Ports', device.openPorts.isEmpty ? 'None' : device.openPorts.join(', ')),
            _detailRow(Icons.history_rounded, 'Audit Scan', scanName ?? 'Recent Audit'),
            _detailRow(Icons.access_time, 'Detected', DateFormat('HH:mm:ss').format(device.lastSeen)),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.1)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 16),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'This device was successfully captured during this network audit.',
                      style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: const Text('CLOSE'),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          const SizedBox(width: 15),
          Text('$label: ', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, [String msg = 'No scans recorded yet.']) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.hub_outlined, size: 64, color: theme.disabledColor.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          Text(msg, style: TextStyle(color: theme.disabledColor)),
        ],
      ),
    );
  }
}

class _NodeWidget extends StatelessWidget {
  final DeviceModel device;
  final bool isRouter;
  final Animation<double>? pulse;
  final VoidCallback onTap;

  const _NodeWidget({required this.device, this.isRouter = false, this.pulse, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = DeviceUtils.getColorForDeviceType(device.deviceType, theme);
    final icon = DeviceUtils.getIconForDeviceType(device.deviceType);
    final isUnknown = !device.isTrusted;
    
    // Boarder color logic based on user request:
    // 1. Router (Source of internet) -> Green
    // 2. Untrusted -> Red
    // 3. Trusted -> Blue
    final Color borderColor = isRouter 
        ? Colors.green 
        : (isUnknown ? Colors.redAccent : Colors.blueAccent);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              if (isRouter && pulse != null)
                AnimatedBuilder(
                  animation: pulse!,
                  builder: (context, child) => Container(
                    width: 80 + (pulse!.value * 30),
                    height: 80 + (pulse!.value * 30),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.green.withValues(alpha: 0.1 * (1 - pulse!.value)),
                    ),
                  ),
                ),
              Container(
                width: isRouter ? 90 : 75,
                height: isRouter ? 90 : 75,
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor, 
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(color: borderColor.withValues(alpha: 0.1), blurRadius: 10, spreadRadius: 2)
                  ],
                ),
                child: Icon(icon, color: color, size: isRouter ? 36 : 28),
              ),
              if (isUnknown)
                Positioned(
                  top: 0,
                  right: 0,
                  child: CircleAvatar(radius: 10, backgroundColor: Colors.redAccent, child: Icon(Icons.priority_high, size: 12, color: Colors.white)),
                )
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: theme.cardColor.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.1)),
            ),
            child: Column(
              children: [
                Text(
                  device.deviceName ?? 'Unknown Host',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  device.ipAddress,
                  style: GoogleFonts.jetBrainsMono(fontSize: 8, color: theme.disabledColor),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  _GridPainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..strokeWidth = 1;
    const step = 50.0;
    for (double i = 0; i < size.width; i += step) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double i = 0; i < size.height; i += step) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
  }
  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class _ConnectionPainter extends CustomPainter {
  final Offset center;
  final int nodeCount;
  final Color color;
  _ConnectionPainter({required this.center, required this.nodeCount, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < nodeCount; i++) {
      final angle = (i * 2 * math.pi) / nodeCount;
      const radius = 250.0;
      final end = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(center, end, paint);
    }
  }
  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
