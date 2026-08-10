import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fl_chart/fl_chart.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import 'scan_view.dart';
import 'speed_test_view.dart';

class DashboardView extends ConsumerWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final wifiInfo = ref.watch(wifiSsidProvider);
    final devicesAsync = ref.watch(devicesStreamProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildOfflineBanner(),
          _buildHeader(context),
          const SizedBox(height: 30),
          wifiInfo.when(
            data: (ip) => _buildConnectionCard(context, ip ?? 'Unknown Network', primaryColor),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => _buildConnectionCard(context, 'No connection', primaryColor),
          ),
          const SizedBox(height: 30),
          devicesAsync.when(
            data: (devices) => _buildSecurityScoreGauge(context, ref, devices, primaryColor),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => _buildSecurityScoreGauge(context, ref, [], primaryColor),
          ),
          const SizedBox(height: 30),
          _buildSecurityTrendChart(context, ref),
          const SizedBox(height: 30),
          _buildScanButton(context, primaryColor),
          const SizedBox(height: 30),
          devicesAsync.when(
            data: (devices) => _buildQuickStats(context, ref, devices),
            loading: () => const SizedBox.shrink(),
            error: (err, stack) => _buildQuickStats(context, ref, []),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return StreamBuilder<List<ConnectivityResult>>(
      stream: Connectivity().onConnectivityChanged,
      builder: (context, snapshot) {
        final results = snapshot.data ?? [];
        final isOffline = results.isEmpty || results.contains(ConnectivityResult.none);
        
        if (!isOffline) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
          ),
          child: const Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: Colors.orange, size: 20),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Working Offline. Data will sync when you are back online.',
                  style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dashboard',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const Text(
              'Wi-Fi Security Auditor',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
        const Icon(Icons.notifications_none, size: 28),
      ],
    );
  }

  Widget _buildConnectionCard(BuildContext context, String ip, Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.wifi, color: primaryColor, size: 30),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Connected to',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
                Text(
                  ip,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: primaryColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text('Active Connection',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSecurityScoreGauge(BuildContext context, WidgetRef ref, List<DeviceModel> devices, Color primaryColor) {
    final analyzer = ref.read(securityAnalysisProvider);
    final score = analyzer.calculateSecurityScore(devices);
    final findings = analyzer.analyzeNetwork(devices);

    String rating = 'Excellent';
    Color ratingColor = primaryColor;
    if (score < 50) {
      rating = 'Critical';
      ratingColor = Colors.red;
    } else if (score < 80) {
      rating = 'Good';
      ratingColor = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Security Score',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              TextButton(
                  onPressed: () => ref.read(navigationProvider.notifier).state = 3,
                  child: const Text('View Alerts >',
                      style: TextStyle(color: Colors.grey))),
            ],
          ),
          const SizedBox(height: 20),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 160,
                height: 160,
                child: CircularProgressIndicator(
                  value: score / 100,
                  strokeWidth: 15,
                  backgroundColor: Colors.grey.withValues(alpha: 0.1),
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
                      fontSize: 50,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const Text('/100', style: TextStyle(color: Colors.grey)),
                  Text(rating,
                      style: TextStyle(
                          color: ratingColor,
                          fontWeight: FontWeight.bold)),
                ],
              )
            ],
          ),
          const SizedBox(height: 30),
          _buildScoreFactor(context, 'Total Devices', '${devices.length}', devices.length <= 15, primaryColor, isWarning: devices.length > 15),
          _buildScoreFactor(context, 'Security Alerts', '${findings.length}', findings.isEmpty, primaryColor, isError: findings.any((f) => f.severity == 'Critical'), isWarning: findings.isNotEmpty),
        ],
      ),
    );
  }

  Widget _buildScoreFactor(BuildContext context, String label, String value,
      bool isOk, Color primaryColor,
      {bool isWarning = false, bool isError = false}) {
    Color statusColor = Colors.grey;
    IconData statusIcon = Icons.check_circle;

    if (isOk) {
      statusColor = primaryColor;
      statusIcon = Icons.check_circle;
    } else if (isWarning) {
      statusColor = Colors.orange;
      statusIcon = Icons.warning;
    } else if (isError) {
      statusColor = Colors.red;
      statusIcon = Icons.error;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Row(
            children: [
              Text(
                value,
                style: GoogleFonts.jetBrainsMono(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Icon(statusIcon, color: statusColor, size: 18),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildSecurityTrendChart(BuildContext context, WidgetRef ref) {
    final history = ref.watch(securityScoreHistoryProvider);
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Container(
      height: 200,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Security Trend',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: history.asMap().entries.map((e) {
                      return FlSpot(e.key.toDouble(), e.value);
                    }).toList(),
                    isCurved: true,
                    color: primaryColor,
                    barWidth: 4,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          primaryColor.withValues(alpha: 0.3),
                          primaryColor.withValues(alpha: 0.0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanButton(BuildContext context, Color primaryColor) {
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
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: TextButton.icon(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ScanView()),
          );
        },
        icon: const Icon(Icons.search, color: Colors.white),
        label: const Text(
          'Scan Network',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
    );
  }

  Widget _buildQuickStats(BuildContext context, WidgetRef ref, List<DeviceModel> devices) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildStatItem(
            context, 'Devices', '${devices.length}', Icons.devices_rounded, Colors.blueAccent,
            onTap: () => ref.read(navigationProvider.notifier).state = 1),
        _buildStatItem(context, 'Alerts', '${devices.where((d) => !d.isTrusted).length}', Icons.notifications_active_rounded, Colors.red,
            badge: devices.where((d) => !d.isTrusted).isNotEmpty ? '${devices.where((d) => !d.isTrusted).length}' : null,
            onTap: () => ref.read(navigationProvider.notifier).state = 3),
        _buildStatItem(context, 'Insights', '', Icons.analytics_rounded, Colors.purple,
            onTap: () => ref.read(navigationProvider.notifier).state = 4),
        _buildStatItem(context, 'Speed Test', '', Icons.speed_rounded, Colors.orange,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SpeedTestView()),
              );
            }),
      ],
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value,
      IconData icon, Color color,
      {String? badge, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon, color: color),
              ),
              if (badge != null)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(badge,
                        style:
                            const TextStyle(fontSize: 10, color: Colors.white)),
                  ),
                )
            ],
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          if (value.isNotEmpty)
            Text(
              value,
              style: GoogleFonts.jetBrainsMono(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }
}
