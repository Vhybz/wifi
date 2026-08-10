import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import '../models/scan_model.dart';
import 'package:intl/intl.dart';

class MapView extends ConsumerWidget {
  const MapView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scansAsync = ref.watch(scansStreamProvider);
    final appTheme = Theme.of(context);

    return Scaffold(
      body: scansAsync.when(
        data: (scans) {
          // Filter scans that have coordinates
          final validScans = scans.where((s) => s.latitude != null && s.longitude != null).toList();

          if (validScans.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.map_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No scan locations recorded yet.'),
                  Text('Perform a scan with GPS enabled.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            );
          }

          // Center map on the latest scan
          final latestScan = validScans.last;
          final center = LatLng(latestScan.latitude!, latestScan.longitude!);

          return FlutterMap(
            options: MapOptions(
              initialCenter: center,
              initialZoom: 13.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.wifi_analyzer',
              ),
              MarkerLayer(
                markers: validScans.map((scan) {
                  return Marker(
                    point: LatLng(scan.latitude!, scan.longitude!),
                    width: 80,
                    height: 80,
                    child: GestureDetector(
                      onTap: () => _showScanDetails(context, scan),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: appTheme.colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                            ),
                            child: const Icon(Icons.wifi_tethering, color: Colors.white, size: 20),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black87,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${scan.totalDevices} Dev',
                              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error loading map: $err')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Trigger a fresh scan
          ref.read(navigationProvider.notifier).state = 0; // Go to Dashboard
          // Note: The user still needs to click "Scan Network" from Dashboard
        },
        child: const Icon(Icons.add_location_alt_outlined),
      ),
    );
  }

  void _showScanDetails(BuildContext context, ScanModel scan) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.location_on, color: Colors.blue),
                const SizedBox(width: 8),
                Text(
                  scan.scanName ?? 'Network Scan',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 10),
            _detailRow(Icons.calendar_today, 'Date', DateFormat('MMM dd, yyyy HH:mm').format(scan.scanTime)),
            _detailRow(Icons.devices, 'Devices Found', '${scan.totalDevices} devices'),
            _detailRow(Icons.place, 'Coordinates', '${scan.latitude?.toStringAsFixed(4)}, ${scan.longitude?.toStringAsFixed(4)}'),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CLOSE'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
