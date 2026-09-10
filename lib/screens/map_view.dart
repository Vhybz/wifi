import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import '../models/scan_model.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';

class MapView extends ConsumerStatefulWidget {
  const MapView({super.key});

  @override
  ConsumerState<MapView> createState() => _MapViewState();
}

class _MapViewState extends ConsumerState<MapView> with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late AnimationController _pulseController;
  bool _isMapReady = false;
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _fetchUserLocation();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
        timeLimit: const Duration(seconds: 5),
      );
      if (mounted) {
        setState(() => _userPosition = pos);
        if (_isMapReady && ref.read(scansStreamProvider).value?.isEmpty == true) {
          _mapController.move(LatLng(pos.latitude, pos.longitude), 13.0);
        }
      }
    } catch (_) {}
  }

  void _refreshData() {
    ref.invalidate(scansStreamProvider);
    ref.invalidate(devicesStreamProvider);
    _fetchUserLocation();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Refreshing map data...'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scansAsync = ref.watch(scansStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: scansAsync.when(
        data: (scans) {
          final validScans = scans.where((s) => s.latitude != null && s.longitude != null).toList();

          if (validScans.isEmpty && _userPosition == null) {
            return _buildEmptyState(context);
          }

          final LatLng initialCenter = validScans.isNotEmpty
              ? LatLng(validScans.last.latitude!, validScans.last.longitude!)
              : LatLng(_userPosition?.latitude ?? 0, _userPosition?.longitude ?? 0);

          return Stack(
            children: [
              _buildMap(validScans, initialCenter, isDark),
              _buildTopOverlays(validScans.length, theme),
              _buildBottomStats(validScans, theme),
              _buildFloatingActions(initialCenter, theme),
            ],
          );
        },
        loading: () => _buildLoadingState(theme),
        error: (err, stack) => _buildErrorState(err.toString(), theme),
      ),
    );
  }

  Widget _buildMap(List<ScanModel> scans, LatLng center, bool isDark) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 13.0,
        onMapReady: () => setState(() => _isMapReady = true),
      ),
      children: [
        // Midnight/Dark Theme Filter
        ColorFiltered(
          colorFilter: isDark
              ? const ColorFilter.matrix([
                  -0.2126, -0.7152, -0.0722, 0, 255,
                  -0.2126, -0.7152, -0.0722, 0, 255,
                  -0.2126, -0.7152, -0.0722, 0, 255,
                  0, 0, 0, 1, 0,
                ])
              : const ColorFilter.mode(Colors.transparent, BlendMode.multiply),
          child: TileLayer(
            urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
            subdomains: const ['a', 'b', 'c'],
            userAgentPackageName: 'com.example.wifi',
          ),
        ),
        
        // Marker Layer with Pulse
        MarkerLayer(
          markers: scans.map((scan) {
            final isLatest = scan == scans.last;
            return Marker(
              point: LatLng(scan.latitude!, scan.longitude!),
              width: 100,
              height: 100,
              child: _PulsingMarker(
                scan: scan,
                isLatest: isLatest,
                pulse: _pulseController,
                onTap: () => _showScanDetails(context, scan),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTopOverlays(int count, ThemeData theme) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 20,
      left: 20,
      right: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: theme.cardColor.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.1)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10)],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_moon_rounded, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text(
                  '$count Secure Points',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _refreshData,
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: theme.cardColor, shape: BoxShape.circle),
              child: Icon(Icons.refresh_rounded, color: theme.colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomStats(List<ScanModel> scans, ThemeData theme) {
    if (scans.isEmpty) return const SizedBox.shrink();
    
    final int totalDevices = scans.fold(0, (sum, item) => sum + item.totalDevices);
    final avgRisk = scans.isEmpty ? 0 : (scans.fold(0, (sum, item) => sum + item.riskScore) / scans.length).round();

    return Positioned(
      bottom: 30,
      left: 20,
      right: 20,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.1)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _statMini(Icons.wifi_find_rounded, 'Locations', '${scans.length}', theme),
            _statMini(Icons.devices_rounded, 'Devices', '$totalDevices', theme),
            _statMini(Icons.security_rounded, 'Avg. Safety', '$avgRisk%', theme),
          ],
        ),
      ),
    );
  }

  Widget _statMini(IconData icon, String label, String val, ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(height: 5),
        Text(val, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        Text(label, style: TextStyle(color: theme.disabledColor, fontSize: 10)),
      ],
    );
  }

  Widget _buildFloatingActions(LatLng center, ThemeData theme) {
    return Positioned(
      bottom: 140,
      right: 20,
      child: Column(
        children: [
          FloatingActionButton.small(
            heroTag: 'gps',
            onPressed: () => _mapController.move(center, 15.0),
            backgroundColor: theme.cardColor,
            child: Icon(Icons.my_location_rounded, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'zoom_in',
            onPressed: () => _mapController.move(_mapController.camera.center, _mapController.camera.zoom + 1),
            backgroundColor: theme.cardColor,
            child: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder(
              duration: const Duration(seconds: 2),
              tween: Tween<double>(begin: 0, end: 1),
              builder: (context, double val, child) {
                return Container(
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.05 * val),
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.1 * val), width: 2),
                  ),
                  child: Icon(Icons.map_outlined, size: 80, color: theme.colorScheme.primary.withValues(alpha: val)),
                );
              },
            ),
            const SizedBox(height: 32),
            const Text(
              'No Network Points Detected',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.5),
            ),
            const SizedBox(height: 12),
            Text(
              'Audit your connection to map its geographical security footprint.',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.disabledColor, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              onPressed: () => ref.read(navigationProvider.notifier).state = 0,
              icon: const Icon(Icons.radar_rounded),
              label: const Text('START FIRST AUDIT'),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
            const SizedBox(height: 15),
            TextButton(
              onPressed: _refreshData,
              child: const Text('RETRY SYNC'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(strokeWidth: 2, color: theme.colorScheme.primary),
          const SizedBox(height: 24),
          const Text('Establishing Satellite Link...', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 64),
            const SizedBox(height: 20),
            const Text('Map Synchronization Failed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 10),
            Text(error, textAlign: TextAlign.center, style: TextStyle(color: theme.disabledColor, fontSize: 12)),
            const SizedBox(height: 30),
            TextButton.icon(onPressed: _refreshData, icon: const Icon(Icons.refresh), label: const Text('RETRY CONNECTION')),
          ],
        ),
      ),
    );
  }

  void _showScanDetails(BuildContext context, ScanModel scan) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(30),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(35)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.location_on_rounded, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scan.scanName ?? 'Unknown Network',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        DateFormat('MMM dd, yyyy • HH:mm').format(scan.scanTime),
                        style: TextStyle(color: theme.disabledColor, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
            _detailRow(context, Icons.devices_other_rounded, 'Detected Devices', '${scan.totalDevices} units'),
            _detailRow(context, Icons.gps_fixed_rounded, 'Coordinates', '${scan.latitude?.toStringAsFixed(4)}, ${scan.longitude?.toStringAsFixed(4)}'),
            _detailRow(context, Icons.verified_user_rounded, 'Safety Score', '${scan.riskScore}%'),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Text('DONE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(BuildContext context, IconData icon, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary.withValues(alpha: 0.5)),
          const SizedBox(width: 20),
          Text('$label:', style: TextStyle(color: theme.disabledColor, fontSize: 14)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }
}

class _PulsingMarker extends StatelessWidget {
  final ScanModel scan;
  final bool isLatest;
  final Animation<double> pulse;
  final VoidCallback onTap;

  const _PulsingMarker({required this.scan, required this.isLatest, required this.pulse, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = scan.riskScore < 50 ? Colors.redAccent : (scan.riskScore < 80 ? Colors.orangeAccent : theme.colorScheme.primary);

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isLatest)
            AnimatedBuilder(
              animation: pulse,
              builder: (context, child) {
                return Container(
                  width: 40 + (pulse.value * 40),
                  height: 40 + (pulse.value * 40),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.3 * (1 - pulse.value)),
                  ),
                );
              },
            ),
          Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 10, spreadRadius: 2)],
            ),
            child: const Icon(Icons.wifi_tethering_rounded, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}
