import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import 'package:google_fonts/google_fonts.dart';

class TopologyView extends ConsumerWidget {
  const TopologyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF1A1C2E), // Dark background from image
      body: devicesAsync.when(
        data: (devices) {
          if (devices.isEmpty) {
            return const Center(
              child: Text('No devices found. Run a scan first.', 
                style: TextStyle(color: Colors.white54)),
            );
          }

          final sortedDevices = _sortDevices(devices);

          return AnimationLimiter(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
              child: Center(
                child: Wrap(
                  spacing: 20,
                  runSpacing: 30,
                  alignment: WrapAlignment.center,
                  children: List.generate(
                    sortedDevices.length,
                    (int index) {
                      return AnimationConfiguration.staggeredList(
                        position: index,
                        duration: const Duration(milliseconds: 600),
                        child: SlideAnimation(
                          verticalOffset: 50.0,
                          child: FadeInAnimation(
                            child: ScaleAnimation(
                              child: _DeviceNode(device: sortedDevices[index]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  List<DeviceModel> _sortDevices(List<DeviceModel> devices) {
    final sorted = List<DeviceModel>.from(devices);
    sorted.sort((a, b) {
      if (a.deviceType.contains('Router')) return -1;
      if (b.deviceType.contains('Router')) return 1;
      return 0;
    });
    return sorted;
  }
}

class _DeviceNode extends StatelessWidget {
  final DeviceModel device;

  const _DeviceNode({required this.device});

  @override
  Widget build(BuildContext context) {
    final themeData = _getDeviceTheme();
    
    return Container(
      width: 170,
      padding: const EdgeInsets.all(1.5), // For the glowing border effect
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            themeData.color.withValues(alpha: 0.5),
            Colors.transparent,
            themeData.color.withValues(alpha: 0.2),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: themeData.color.withValues(alpha: 0.1),
            blurRadius: 10,
            spreadRadius: 2,
          )
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2D45), // Card background
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon Container
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: themeData.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(themeData.icon, color: themeData.color, size: 24),
            ),
            const SizedBox(width: 12),
            // Text Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _getSimplifiedName(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    device.ipAddress,
                    style: GoogleFonts.jetBrainsMono(
                      color: Colors.white54,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getSimplifiedName() {
    if (device.deviceName != null && device.deviceName!.isNotEmpty) {
      return device.deviceName!;
    }
    if (device.deviceType.contains('Router')) return 'Router';
    if (device.deviceType.contains('Mobile')) return 'Phone';
    if (device.deviceType.contains('Workstation')) return 'Laptop';
    if (device.deviceType.contains('TV')) return 'Smart TV';
    return 'Unknown';
  }

  _DeviceNodeTheme _getDeviceTheme() {
    final type = device.deviceType.toLowerCase();
    final name = (device.deviceName ?? '').toLowerCase();
    
    if (type.contains('router') || name.contains('router')) {
      return _DeviceNodeTheme(Icons.router_rounded, const Color(0xFF00D1FF)); // Blue
    }
    if (type.contains('mobile') || type.contains('phone') || name.contains('phone')) {
      return _DeviceNodeTheme(Icons.smartphone_rounded, const Color(0xFF81C784)); // Green
    }
    if (type.contains('workstation') || type.contains('laptop') || name.contains('laptop')) {
      return _DeviceNodeTheme(Icons.laptop_chromebook_rounded, const Color(0xFF4DB6AC)); // Teal
    }
    if (type.contains('tv') || name.contains('tv')) {
      return _DeviceNodeTheme(Icons.tv_rounded, const Color(0xFFFFB74D)); // Orange
    }
    
    return _DeviceNodeTheme(Icons.devices_other_rounded, const Color(0xFFE57373)); // Red/Pink for Unknown
  }
}

class _DeviceNodeTheme {
  final IconData icon;
  final Color color;
  _DeviceNodeTheme(this.icon, this.color);
}
