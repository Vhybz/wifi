import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'dart:math' as math;
import '../core/providers.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';

class InsightsView extends ConsumerWidget {
  const InsightsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final scansAsync = ref.watch(scansStreamProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: scansAsync.when(
        data: (scans) {
          if (scans.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.analytics_outlined, size: 64, color: theme.disabledColor.withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  const Text('No scan data for insights.', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('Perform your first scan to see trends.', style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: () {
                      ref.read(navHistoryProvider.notifier).push(0);
                      ref.read(navigationProvider.notifier).state = 0; // Go Home
                    },
                    child: const Text('GO TO DASHBOARD'),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDevicesOverTime(context, scans),
                const SizedBox(height: 25),
                devicesAsync.when(
                  data: (devices) => _buildDeviceTypes(context, devices),
                  loading: () => const _InsightsSkeleton(height: 200),
                  error: (err, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 25),
                devicesAsync.when(
                  data: (devices) => _buildMostActiveDevices(context, devices),
                  loading: () => const _InsightsSkeleton(height: 250),
                  error: (err, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading scans: $err')),
      ),
    );
  }

  Widget _buildDevicesOverTime(BuildContext context, List<ScanModel> scans) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    
    final displayScans = scans.length > 10 ? scans.sublist(scans.length - 10) : scans;
    
    final List<FlSpot> spots = [];
    if (displayScans.length == 1) {
      spots.add(const FlSpot(0, 0));
      spots.add(FlSpot(1, displayScans[0].totalDevices.toDouble()));
    } else {
      for (int i = 0; i < displayScans.length; i++) {
        spots.add(FlSpot(i.toDouble(), displayScans[i].totalDevices.toDouble()));
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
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
            children: [
              const Expanded(
                child: Text(
                  'Device Discovery Trend', 
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '${scans.last.totalDevices} Active', 
                    style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 35),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: (displayScans.map((s) => s.totalDevices).reduce(math.max).toDouble() + 2),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: theme.dividerColor.withValues(alpha: 0.05),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: const FlTitlesData(
                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (spot) => theme.cardColor,
                    getTooltipItems: (spots) => spots.map((s) => LineTooltipItem('${s.y.toInt()} Devices', TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 12))).toList(),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: primaryColor,
                    barWidth: 4,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                        radius: 4,
                        color: primaryColor,
                        strokeWidth: 2,
                        strokeColor: Colors.white,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [primaryColor.withValues(alpha: 0.2), Colors.transparent],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DateFormat('MMM dd').format(displayScans.first.scanTime), style: TextStyle(color: theme.disabledColor, fontSize: 10)),
              Text(DateFormat('MMM dd').format(displayScans.last.scanTime), style: TextStyle(color: theme.disabledColor, fontSize: 10)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildDeviceTypes(BuildContext context, List<DeviceModel> devices) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    Map<String, int> typeCounts = {};
    for (var d in devices) {
      String type = d.deviceType;
      if (type.contains('Mobile')) {
        type = 'Mobiles';
      } else if (type.contains('Workstation')) {
        type = 'Computers';
      } else if (type.contains('Router') || type.contains('Gateway')) {
        type = 'Infrastructure';
      } else {
        type = 'Other IoT';
      }
      
      typeCounts[type] = (typeCounts[type] ?? 0) + 1;
    }

    final sortedTypes = typeCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final colors = [primaryColor, const Color(0xFF0091EA), Colors.orangeAccent, Colors.purpleAccent];

    return Container(
      padding: const EdgeInsets.all(20),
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
          const Text('Inventory Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 25),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 140,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 4,
                      centerSpaceRadius: 35,
                      sections: sortedTypes.asMap().entries.map((e) {
                        return PieChartSectionData(
                          color: colors[e.key % colors.length],
                          value: e.value.value.toDouble(),
                          title: '',
                          radius: 15,
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: sortedTypes.asMap().entries.map((e) {
                    return _TypeIndicator(color: colors[e.key % colors.length], label: e.value.key, value: '${e.value.value}');
                  }).toList(),
                ),
              )
            ],
          )
        ],
      ),
    );
  }

  Widget _buildMostActiveDevices(BuildContext context, List<DeviceModel> devices) {
    final theme = Theme.of(context);
    final activeDevices = List<DeviceModel>.from(devices)..sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
    final displayList = activeDevices.length > 5 ? activeDevices.sublist(0, 5) : activeDevices;

    return Container(
      padding: const EdgeInsets.all(20),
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
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recently Online', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Icon(Icons.history_toggle_off_rounded, color: Colors.grey, size: 20),
            ],
          ),
          const SizedBox(height: 20),
          if (displayList.isEmpty)
            const Center(child: Text('No recent activity detected.', style: TextStyle(color: Colors.grey, fontSize: 12))),
          ...displayList.asMap().entries.map((e) => _buildActiveItem(context, '${e.key + 1}', e.value)),
        ],
      ),
    );
  }

  Widget _buildActiveItem(BuildContext context, String rank, DeviceModel device) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        children: [
          Text(rank, style: GoogleFonts.jetBrainsMono(color: theme.disabledColor, fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(device.deviceName ?? 'Unknown Host', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text(device.ipAddress, style: TextStyle(color: theme.disabledColor, fontSize: 11)),
              ],
            ),
          ),
          Text(DateFormat('HH:mm').format(device.lastSeen), style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.bold, color: theme.colorScheme.primary, fontSize: 12)),
        ],
      ),
    );
  }
}

class _TypeIndicator extends StatelessWidget {
  final Color color;
  final String label;
  final String value;
  const _TypeIndicator({required this.color, required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: TextStyle(color: theme.disabledColor, fontSize: 12), overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 10),
          Text(value, style: GoogleFonts.jetBrainsMono(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _InsightsSkeleton extends StatelessWidget {
  final double height;
  const _InsightsSkeleton({required this.height});
  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(30)),
    );
  }
}
