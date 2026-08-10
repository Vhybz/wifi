import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';

class InsightsView extends ConsumerWidget {
  const InsightsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final scansAsync = ref.watch(scansStreamProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(25.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Insights',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 25),
          scansAsync.when(
            data: (scans) => _buildDevicesOverTime(context, scans),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
          ),
          const SizedBox(height: 25),
          devicesAsync.when(
            data: (devices) => _buildDeviceTypes(context, devices),
            loading: () => const SizedBox.shrink(),
            error: (err, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 25),
          devicesAsync.when(
            data: (devices) => _buildMostActiveDevices(context, devices),
            loading: () => const SizedBox.shrink(),
            error: (err, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildDevicesOverTime(BuildContext context, List<ScanModel> scans) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    
    // Take last 7 scans for the chart
    final displayScans = scans.length > 7 ? scans.sublist(scans.length - 7) : scans;
    
    final List<FlSpot> spots = displayScans.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.totalDevices.toDouble());
    }).toList();

    if (spots.isEmpty) {
      spots.add(const FlSpot(0, 0));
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Devices Over Time',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              Text(
                '${scans.isNotEmpty ? scans.last.totalDevices : 0} Devices',
                style: GoogleFonts.jetBrainsMono(
                    color: primaryColor,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 35),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: primaryColor,
                    barWidth: 4,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          primaryColor.withValues(alpha: 0.2),
                          primaryColor.withValues(alpha: 0.0),
                        ],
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
              Text(
                displayScans.isNotEmpty 
                    ? DateFormat('MMM dd').format(displayScans.first.scanTime) 
                    : 'No data',
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
              Text(
                displayScans.isNotEmpty 
                    ? DateFormat('MMM dd').format(displayScans.last.scanTime) 
                    : '',
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildDeviceTypes(BuildContext context, List<DeviceModel> devices) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    // Categorization logic based on hostname/device name
    int mobiles = 0;
    int computers = 0;
    int infrastructure = 0;
    int others = 0;

    for (var d in devices) {
      final name = (d.deviceName ?? d.ipAddress).toLowerCase();
      if (name.contains('phone') || name.contains('android') || name.contains('ios')) {
        mobiles++;
      } else if (name.contains('mac') || name.contains('pc') || name.contains('laptop') || name.contains('desktop')) {
        computers++;
      } else if (name.contains('router') || name.contains('gateway') || name.contains('dns')) {
        infrastructure++;
      } else {
        others++;
      }
    }

    if (devices.isEmpty) others = 1; // Default for empty state visualization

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Device Types', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 30),
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 320;
              return Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: SizedBox(
                      height: 140,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 6,
                          centerSpaceRadius: isNarrow ? 25 : 35,
                          sections: [
                            PieChartSectionData(color: primaryColor, value: mobiles.toDouble(), title: '', radius: 18),
                            PieChartSectionData(color: const Color(0xFF0091EA), value: computers.toDouble(), title: '', radius: 18),
                            PieChartSectionData(color: Colors.purpleAccent, value: infrastructure.toDouble(), title: '', radius: 18),
                            PieChartSectionData(color: Colors.orangeAccent, value: others.toDouble(), title: '', radius: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TypeIndicator(color: primaryColor, label: 'Mobiles', value: '$mobiles'),
                        _TypeIndicator(color: const Color(0xFF0091EA), label: 'Computers', value: '$computers'),
                        _TypeIndicator(color: Colors.purpleAccent, label: 'Infras.', value: '$infrastructure'),
                        _TypeIndicator(color: Colors.orangeAccent, label: 'Others', value: '$others'),
                      ],
                    ),
                  )
                ],
              );
            },
          )
        ],
      ),
    );
  }

  Widget _buildMostActiveDevices(BuildContext context, List<DeviceModel> devices) {
    // Sort by lastSeen descending
    final activeDevices = List<DeviceModel>.from(devices);
    activeDevices.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
    final displayList = activeDevices.length > 3 ? activeDevices.sublist(0, 3) : activeDevices;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recently Active',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              Icon(Icons.access_time_rounded, color: Theme.of(context).colorScheme.primary, size: 22),
            ],
          ),
          const SizedBox(height: 25),
          if (displayList.isEmpty)
            const Center(child: Text('No device activity recorded', style: TextStyle(color: Colors.grey, fontSize: 12))),
          for (int i = 0; i < displayList.length; i++)
            _buildActiveItem(
              context, 
              '${i + 1}', 
              displayList[i].deviceName ?? displayList[i].ipAddress, 
              DateFormat('HH:mm').format(displayList[i].lastSeen)
            ),
        ],
      ),
    );
  }

  Widget _buildActiveItem(BuildContext context, String rank, String name, String data) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        children: [
          Text(
            rank,
            style: GoogleFonts.jetBrainsMono(
                color: Colors.grey, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 20),
          Expanded(
              child:
                  Text(name, 
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500))),
          Text(
            data,
            style: GoogleFonts.jetBrainsMono(
                fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
    );
  }
}

class _TypeIndicator extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _TypeIndicator(
      {required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: GoogleFonts.jetBrainsMono(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
