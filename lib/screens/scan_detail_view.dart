import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';
import '../services/security_analysis_service.dart';
import '../core/device_utils.dart';

class ScanDetailView extends ConsumerWidget {
  final ScanModel scan;
  const ScanDetailView({super.key, required this.scan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final theme = Theme.of(context);
    final analyzer = ref.read(securityAnalysisProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(scan.scanName ?? 'Scan Details'),
      ),
      body: devicesAsync.when(
        data: (allDevices) {
          final scanDevices = allDevices.where((d) => d.scanId == scan.id).toList();
          final findings = analyzer.analyzeNetwork(scanDevices);
          final score = scan.riskScore;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryCard(context, score, scanDevices.length, findings),
                const SizedBox(height: 30),
                
                _buildSectionTitle(context, 'Security Findings', Icons.gpp_maybe_rounded),
                const SizedBox(height: 15),
                if (findings.isEmpty)
                  _buildEmptyState('No critical vulnerabilities detected in this scan.')
                else
                  ...findings.map((f) => _buildVulnerabilityItem(context, f)),

                const SizedBox(height: 30),
                _buildSectionTitle(context, 'Recommendations', Icons.tips_and_updates_rounded),
                const SizedBox(height: 15),
                if (findings.isEmpty)
                  _buildEmptyState('Your network configuration for this scan appears secure.')
                else
                  ...findings.map((f) => _buildRecommendationItem(context, f)),

                const SizedBox(height: 30),
                _buildSectionTitle(context, 'Devices Discovered', Icons.devices_other_rounded),
                const SizedBox(height: 15),
                if (scanDevices.isEmpty)
                  _buildEmptyState('No device data available for this scan.')
                else
                  ...scanDevices.map((d) => _buildDeviceItem(context, d)),
                
                const SizedBox(height: 40),
                Center(
                  child: Column(
                    children: [
                      Text(
                        'Scan Location: ${scan.location}',
                        style: TextStyle(color: theme.disabledColor, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Date: ${DateFormat('MMM dd, yyyy · HH:mm').format(scan.scanTime)}',
                        style: TextStyle(color: theme.disabledColor, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, int score, int deviceCount, List<SecurityFinding> findings) {
    final theme = Theme.of(context);
    Color scoreColor = theme.colorScheme.primary;
    if (score < 50) {
      scoreColor = Colors.redAccent;
    } else if (score < 80) {
      scoreColor = Colors.orangeAccent;
    }

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Risk Index', style: TextStyle(color: theme.disabledColor, fontSize: 14)),
                  Text(
                    '$score/100',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: scoreColor),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  score >= 80 ? 'SECURE' : (score >= 50 ? 'WARNING' : 'CRITICAL'),
                  style: TextStyle(color: scoreColor, fontWeight: FontWeight.w900, fontSize: 12),
                ),
              ),
            ],
          ),
          const Divider(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStat(context, 'Devices', deviceCount.toString(), Icons.dns_rounded),
              _buildStat(context, 'Risks', findings.length.toString(), Icons.security_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStat(BuildContext context, String label, String value, IconData icon) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, color: theme.colorScheme.primary, size: 24),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(color: theme.disabledColor, fontSize: 12)),
      ],
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 10),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildVulnerabilityItem(BuildContext context, SecurityFinding finding) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: finding.color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: finding.color.withValues(alpha: 0.1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(finding.icon, color: finding.color, size: 20),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(finding.title, style: TextStyle(fontWeight: FontWeight.bold, color: finding.color, fontSize: 14)),
                const SizedBox(height: 4),
                Text(finding.description, style: TextStyle(fontSize: 13, color: theme.textTheme.bodySmall?.color)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationItem(BuildContext context, SecurityFinding finding) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.green.withValues(alpha: 0.1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, size: 20, color: Colors.green),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fix for: ${finding.title}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 13)),
                const SizedBox(height: 6),
                Text(
                  finding.recommendation,
                  style: const TextStyle(fontSize: 12, color: Colors.green),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceItem(BuildContext context, DeviceModel device) {
    final theme = Theme.of(context);
    final deviceIcon = DeviceUtils.getIconForDeviceType(device.deviceType);
    final deviceColor = DeviceUtils.getColorForDeviceType(device.deviceType, theme);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: deviceColor.withValues(alpha: 0.1),
            child: Icon(deviceIcon, size: 16, color: deviceColor),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(device.ipAddress, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text(device.deviceName ?? 'Unknown Host', style: TextStyle(fontSize: 12, color: theme.disabledColor)),
              ],
            ),
          ),
          if (!device.isTrusted)
            const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 18),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(message, style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
    );
  }
}
