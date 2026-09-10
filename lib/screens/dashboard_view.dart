import 'package:flutter/material.dart';
import 'package:wifi/screens/scan_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fl_chart/fl_chart.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import 'speed_test_view.dart';
import 'alerts_view.dart';

class DashboardView extends ConsumerWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wifiInfo = ref.watch(wifiSsidProvider);
    final wifiProtocol = ref.watch(wifiProtocolProvider);
    final devicesAsync = ref.watch(devicesStreamProvider);
    final connectivity = ref.watch(connectivityProvider);
    final isScanning = ref.watch(scanningProvider);

    final isOffline = connectivity.value?.every((r) => r == ConnectivityResult.none) ?? false;

    return Scaffold(
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: SingleChildScrollView(
              key: ValueKey(isOffline),
              padding: const EdgeInsets.all(25.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isScanning) _buildOngoingScanBanner(context, ref),
                  _buildOfflineBanner(isOffline),
                  
                  wifiInfo.when(
                    data: (ssid) => _buildConnectionCard(
                      context, 
                      isOffline ? 'No Connection' : (ssid ?? 'Not Connected'),
                      isOffline ? null : wifiProtocol.value,
                    ),
                    loading: () => const _DashboardSkeleton(height: 100),
                    error: (err, stack) => _buildConnectionCard(context, 'Error', null),
                  ),
                  
                  const SizedBox(height: 30),
                  
                  devicesAsync.when(
                    data: (devices) => _buildSecurityScoreGauge(context, ref, devices, isOffline),
                    loading: () => const _DashboardSkeleton(height: 250),
                    error: (err, stack) => _buildSecurityScoreGauge(context, ref, [], isOffline),
                  ),
                  
                  const SizedBox(height: 30),
                  _buildSectionTitle(context, 'Network Activity'),
                  const SizedBox(height: 15),
                  _buildSecurityTrendChart(context, ref),
                  
                  const SizedBox(height: 30),
                  _buildQuickActions(context),
                  
                  const SizedBox(height: 30),
                  _buildSectionTitle(context, 'Bandwidth Analysis'),
                  const SizedBox(height: 15),
                  devicesAsync.when(
                    data: (devices) => _buildBandwidthDashboard(context, devices),
                    loading: () => const _DashboardSkeleton(height: 200),
                    error: (err, stack) => const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 30),
                  _buildSectionTitle(context, 'Active Stats'),
                  const SizedBox(height: 15),
                  devicesAsync.when(
                    data: (devices) => _buildQuickStats(context, ref, devices, isOffline),
                    loading: () => const _DashboardSkeleton(height: 100),
                    error: (err, stack) => _buildQuickStats(context, ref, [], isOffline),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOngoingScanBanner(BuildContext context, WidgetRef ref) {
    final devicesFound = ref.watch(scanDevicesFoundProvider);
    final isActiveDeep = ref.watch(isActiveDeepScanProvider);
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanView()));
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [primaryColor, primaryColor.withValues(alpha: 0.8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isActiveDeep ? 'Deep Network Scan Ongoing' : 'Network Scan Ongoing',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Found $devicesFound devices so far...',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineBanner(bool isOffline) {
    if (!isOffline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
      ),
      child: const Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: Colors.orange, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No internet connection. Some sync features may be limited.',
              style: TextStyle(color: Colors.orange, fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectionCard(BuildContext context, String ssid, String? protocol) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.wifi_rounded, color: primaryColor, size: 28),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Connected to', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12)),
                const SizedBox(height: 2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      ssid,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    if (protocol != null && protocol != 'Protected') ...[
                      const SizedBox(width: 10),
                      _buildProtocolBadge(context, protocol),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.check_circle_rounded, color: primaryColor, size: 20),
        ],
      ),
    );
  }

  Widget _buildProtocolBadge(BuildContext context, String protocol) {
    final theme = Theme.of(context);
    final isStrong = protocol == 'WPA3' || protocol == 'WPA2';
    final isCritical = protocol == 'WEP' || protocol == 'Open';
    
    final Color color = isStrong ? theme.colorScheme.primary : (isCritical ? Colors.redAccent : Colors.orangeAccent);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        protocol,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildSecurityScoreGauge(BuildContext context, WidgetRef ref, List<DeviceModel> devices, bool isOffline) {
    final analyzer = ref.read(securityAnalysisProvider);
    // Only watch the findings, not the whole async state
    final localDeviceFindings = ref.watch(localDeviceFindingsProvider).value ?? const [];
    final score = analyzer.calculateSecurityScore(devices, localDeviceFindings: localDeviceFindings);
    final findings = analyzer.analyzeNetwork(devices);
    final theme = Theme.of(context);

    final activeCount = isOffline ? 0 : devices.where((d) => d.lastActivityStatus == 'Active').length;
    final totalCount = devices.length;

    Color ratingColor = theme.colorScheme.primary;
    String label = 'Secure';
    if (score < 50) {
      ratingColor = Colors.redAccent;
      label = 'At Risk';
    } else if (score < 80) {
      ratingColor = Colors.orangeAccent;
      label = 'Warning';
    }

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Security Score', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              InkWell(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlertsView()));
                },
                child: Text(
                  'View Alerts >',
                  style: TextStyle(color: ratingColor, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 180,
                height: 180,
                child: CircularProgressIndicator(
                  value: score / 100,
                  strokeWidth: 12,
                  backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                  color: ratingColor,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$score',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 54,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  Text(label.toUpperCase(),
                      style: TextStyle(
                          color: ratingColor.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          letterSpacing: 1.5)),
                ],
              )
            ],
          ),
          const SizedBox(height: 35),
          _buildScoreFactor(context, 'Active Devices', '$activeCount', isOffline ? true : activeCount <= 15),
          const Divider(height: 20),
          _buildScoreFactor(context, 'Total History', '$totalCount', true),
          const Divider(height: 20),
          _buildScoreFactor(context, 'Active Threats', '${findings.length}', findings.isEmpty),
        ],
      ),
    );
  }

  Widget _buildScoreFactor(BuildContext context, String label, String value, bool isOk) {
    final theme = Theme.of(context);
    final color = isOk ? theme.colorScheme.primary : Colors.redAccent;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14)),
        Row(
          children: [
            Text(
              value,
              style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface, fontSize: 14),
            ),
            const SizedBox(width: 8),
            Icon(isOk ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded, 
                color: color, size: 16),
          ],
        )
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      height: 65,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryColor, const Color(0xFF0091EA)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TextButton.icon(
        onPressed: () {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanView()));
        },
        icon: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white),
        label: const Text(
          'Start Security Scan',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
    );
  }

  Widget _buildSecurityTrendChart(BuildContext context, WidgetRef ref) {
    final history = ref.watch(securityScoreHistoryProvider);
    if (history.isEmpty) return const SizedBox.shrink();
    
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    // To make a line chart work with a single point, we add a starting point at 100.0
    final List<FlSpot> spots = [];
    if (history.length == 1) {
      spots.add(const FlSpot(0, 100.0));
      spots.add(FlSpot(1, history[0]));
    } else {
      for (int i = 0; i < history.length; i++) {
        spots.add(FlSpot(i.toDouble(), history[i]));
      }
    }

    return Container(
      height: 180,
      padding: const EdgeInsets.fromLTRB(10, 20, 20, 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 105, // Slight padding at top
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: theme.dividerColor.withValues(alpha: 0.05),
              strokeWidth: 1,
            ),
          ),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: primaryColor,
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                  radius: 4,
                  color: primaryColor,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [primaryColor.withValues(alpha: 0.2), Colors.transparent],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (spot) => theme.cardColor,
              tooltipRoundedRadius: 8,
              getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
                return touchedBarSpots.map((barSpot) {
                  return LineTooltipItem(
                    'Score: ${barSpot.y.toInt()}',
                    TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                  );
                }).toList();
              },
            ),
          ),
        ),
      ),
    );
  }


  Widget _buildQuickStats(BuildContext context, WidgetRef ref, List<DeviceModel> devices, bool isOffline) {
    final untrustedCount = devices.where((d) => !d.isTrusted).length;
    final activeCount = isOffline ? 0 : devices.where((d) => d.lastActivityStatus == 'Active').length;
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildStatItem(
          context, 
          isOffline ? 'History' : 'Active', 
          isOffline ? '${devices.length}' : '$activeCount', 
          Icons.devices_rounded, 
          Colors.blue,
          onTap: () {
            ref.read(navHistoryProvider.notifier).push(2);
            ref.read(navigationProvider.notifier).state = 2; // Go to Devices tab
          },
        ),
        _buildStatItem(
          context, 
          'Alerts', 
          '$untrustedCount', 
          Icons.notifications_active_rounded, 
          Colors.redAccent,
          badge: untrustedCount > 0 ? '$untrustedCount' : null,
          onTap: () {
            ref.read(navHistoryProvider.notifier).push(4);
            ref.read(navigationProvider.notifier).state = 4; // Go to Alerts tab
          },
        ),
        _buildStatItem(
          context, 
          'Speed', 
          'Test', 
          Icons.speed_rounded, 
          Colors.orange,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SpeedTestView())),
        ),
      ],
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value, IconData icon, Color color, {String? badge, VoidCallback? onTap}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 5)),
                  ],
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              if (badge != null)
                Positioned(
                  right: -5,
                  top: -5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(10)),
                    child: Text(badge, style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                )
            ],
          ),
          const SizedBox(height: 10),
          Text(label, style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color)),
          if (value.isNotEmpty)
            Text(value, style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildBandwidthDashboard(BuildContext context, List<DeviceModel> devices) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    if (devices.isEmpty) return const SizedBox.shrink();

    // Sort by usage and get top 5
    final sortedDevices = List<DeviceModel>.from(devices)
      ..sort((a, b) => b.estimatedUsageMB.compareTo(a.estimatedUsageMB));
    final topDevices = sortedDevices.take(5).toList();
    final maxUsage = topDevices.isNotEmpty ? topDevices.first.estimatedUsageMB : 0.0;

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Top Data Consumers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: Text(
                  maxUsage == 0 ? 'Calibrating...' : 'Live', 
                  style: TextStyle(color: primaryColor, fontSize: 10, fontWeight: FontWeight.bold)
                ),
              ),
            ],
          ),
          const SizedBox(height: 25),
          if (maxUsage == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Column(
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor.withValues(alpha: 0.3)),
                    ),
                    const SizedBox(height: 15),
                    Text(
                      'Monitoring network activity...',
                      style: TextStyle(color: theme.disabledColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            ...topDevices.map((d) {
              final double percent = d.estimatedUsageMB / (maxUsage == 0 ? 1 : maxUsage);
              final String usageText = d.estimatedUsageMB > 1000 
                  ? '${(d.estimatedUsageMB / 1024).toStringAsFixed(2)} GB' 
                  : '${d.estimatedUsageMB.toStringAsFixed(1)} MB';

              return Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(d.deviceName ?? d.ipAddress, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        Text(usageText, style: GoogleFonts.jetBrainsMono(fontSize: 12, color: primaryColor, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: percent,
                        minHeight: 6,
                        backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          d.lastActivityStatus == 'Active' ? primaryColor : primaryColor.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  final double height;
  const _DashboardSkeleton({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
      ),
    );
  }
}
