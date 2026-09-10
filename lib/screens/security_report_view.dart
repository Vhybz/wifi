import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import '../services/security_analysis_service.dart';
import '../services/backend_service.dart';
import '../services/external_api_service.dart';
import '../core/device_utils.dart';

class SecurityReportView extends ConsumerWidget {
  const SecurityReportView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final remoteReportAsync = ref.watch(remoteAnalysisProvider);
    final ipInfoAsync = ref.watch(publicIpInfoProvider);
    final shodanAsync = ref.watch(shodanInfoProvider);
    final localDeviceFindingsAsync = ref.watch(localDeviceFindingsProvider);
    
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security Audit Report'),
      ),
      body: devicesAsync.when(
        data: (devices) {
          final analyzer = ref.read(securityAnalysisProvider);
          final localFindings = analyzer.analyzeNetwork(devices);
          
          final localDeviceFindings = localDeviceFindingsAsync.value ?? [];
          final score = analyzer.calculateSecurityScore(devices, localDeviceFindings: localDeviceFindings);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Summary Card
                _buildSummaryCard(context, score, devices.length, localFindings, remoteReportAsync),
                const SizedBox(height: 30),

                // Network Environment Section (Real Data)
                _buildSectionTitle(context, 'Network Environment', Icons.language_rounded),
                const SizedBox(height: 15),
                _buildNetworkEnvironmentCard(context, ipInfoAsync, shodanAsync),
                
                const SizedBox(height: 30),

                // System Shield Section (New)
                _buildSectionTitle(context, 'System Shield', Icons.security_rounded),
                const SizedBox(height: 15),
                localDeviceFindingsAsync.when(
                  data: (findings) {
                    if (findings.isEmpty) {
                      return _buildEmptyState('Your system configuration appears optimal.');
                    }
                    return Column(
                      children: findings.map((f) => _buildVulnerabilityItem(context, f)).toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => _buildErrorState('Device analysis error: $err'),
                ),

                const SizedBox(height: 30),

                // Remote Backend Analysis Section (Advanced)
                _buildSectionTitle(context, 'Advanced Vulnerability Analysis', Icons.biotech_rounded),
                const SizedBox(height: 15),
                remoteReportAsync.when(
                  data: (report) {
                    if (report == null || report.findings.isEmpty) {
                      return _buildEmptyState('No advanced vulnerabilities found by the cloud engine.');
                    }
                    return Column(
                      children: report.findings.map((f) => _buildRemoteVulnerabilityItem(context, f)).toList(),
                    );
                  },
                  loading: () => const Center(child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(),
                  )),
                  error: (err, _) => _buildErrorState('Remote analysis unavailable: $err'),
                ),

                const SizedBox(height: 30),

                // Local Security Audit Section
                _buildSectionTitle(context, 'Local Security Findings', Icons.gpp_maybe_rounded),
                const SizedBox(height: 15),
                if (localFindings.isEmpty)
                  _buildEmptyState('No critical local vulnerabilities detected.')
                else
                  ...localFindings.map((f) => _buildVulnerabilityItem(context, f)),

                const SizedBox(height: 30),

                // Device Inventory Section
                _buildSectionTitle(context, 'Device Inventory', Icons.devices_other_rounded),
                const SizedBox(height: 15),
                if (devices.isEmpty)
                  _buildEmptyState('No devices detected. Please perform a fresh scan.')
                else
                  ...devices.map((d) => _buildDeviceItem(context, d)),
                
                const SizedBox(height: 40),
                Center(
                  child: Text(
                    'Report generated on ${DateFormat('MMM dd, yyyy · HH:mm').format(DateTime.now())}',
                    style: TextStyle(color: theme.disabledColor, fontSize: 12),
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

  Widget _buildNetworkEnvironmentCard(BuildContext context, AsyncValue<IpInfo?> ipInfo, AsyncValue<ShodanHostInfo?> shodan) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          ipInfo.when(
            data: (info) => _infoRow(Icons.public, 'Public IP', info?.ip ?? 'Detecting...'),
            loading: () => const LinearProgressIndicator(),
            error: (err, stack) => _infoRow(Icons.public, 'Public IP', 'Unavailable'),
          ),
          const Divider(height: 20),
          ipInfo.when(
            data: (info) => _infoRow(Icons.business, 'ISP / Org', info?.org ?? 'Unknown'),
            loading: () => const SizedBox.shrink(),
            error: (e, _) => const SizedBox.shrink(),
          ),
          const Divider(height: 20),
          shodan.when(
            data: (info) => Column(
              children: [
                _infoRow(
                  Icons.warning_amber_rounded, 
                  'External Exposure', 
                  info != null && info.ports.isNotEmpty ? '${info.ports.length} ports exposed' : 'None detected',
                  color: info != null && info.ports.isNotEmpty ? Colors.orangeAccent : Colors.green,
                ),
                if (info != null && info.vulnerabilities.isNotEmpty) ...[
                  const Divider(height: 20),
                  _infoRow(
                    Icons.bug_report_outlined, 
                    'Known CVEs', 
                    '${info.vulnerabilities.length} critical flaws',
                    color: Colors.redAccent,
                  ),
                ],
              ],
            ),
            loading: () => const SizedBox.shrink(),
            error: (e, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value, {Color? color}) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color ?? Colors.grey),
        const SizedBox(width: 15),
        Expanded(
          child: Text(
            label, 
            style: const TextStyle(fontSize: 13, color: Colors.grey),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value, 
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(BuildContext context, int score, int deviceCount, List<SecurityFinding> localFindings, AsyncValue<RemoteAnalysisReport?> remoteReportAsync) {
    final theme = Theme.of(context);
    Color scoreColor = theme.colorScheme.primary;
    if (score < 50) {
      scoreColor = Colors.redAccent;
    } else if (score < 80) {
      scoreColor = Colors.orangeAccent;
    }

    final localThreats = localFindings.length;
    final remoteThreats = remoteReportAsync.value?.findings.length ?? 0;
    final totalThreats = localThreats + remoteThreats;

    return Container(
      padding: const EdgeInsets.all(20),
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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Network Security Index', 
                      style: TextStyle(color: theme.disabledColor, fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    Text(
                      '$score/100',
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: scoreColor),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  decoration: BoxDecoration(
                    color: scoreColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    score >= 80 ? 'SECURE' : (score >= 50 ? 'WARNING' : 'CRITICAL'),
                    style: TextStyle(color: scoreColor, fontWeight: FontWeight.w900, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStat(context, 'Verified Devices', deviceCount.toString(), Icons.dns_rounded),
              _buildStat(context, 'Detected Risks', totalThreats.toString(), Icons.security_rounded),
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

  Widget _buildRemoteVulnerabilityItem(BuildContext context, RemoteSecurityFinding finding) {
    final theme = Theme.of(context);
    Color color = Colors.blueAccent;
    if (finding.severity == 'Critical') {
      color = Colors.redAccent;
    } else if (finding.severity == 'High') {
      color = Colors.orangeAccent;
    } else if (finding.severity == 'Medium') {
      color = Colors.orange;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.security_update_warning_rounded, color: color, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(finding.title, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(finding.description, style: TextStyle(fontSize: 13, color: theme.textTheme.bodyMedium?.color)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline, size: 16, color: Colors.green),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    finding.advice,
                    style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(finding.icon, color: finding.color),
              const SizedBox(width: 15),
              Expanded(
                child: Text(finding.title, style: TextStyle(fontWeight: FontWeight.bold, color: finding.color)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(finding.description, style: TextStyle(fontSize: 13, color: theme.textTheme.bodySmall?.color)),
          const SizedBox(height: 10),
          if (finding.remediationSteps.isNotEmpty) ...[
             const Text('REMEDIATION STEPS:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
             const SizedBox(height: 5),
             ...finding.remediationSteps.map((step) => Padding(
               padding: const EdgeInsets.only(bottom: 4),
               child: Row(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                   Expanded(child: Text(step, style: const TextStyle(fontSize: 11, height: 1.4))),
                 ],
               ),
             )),
             const SizedBox(height: 10),
          ],
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline, size: 14, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    finding.recommendation,
                    style: const TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.w500),
                  ),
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
                Text(
                  '${device.deviceName ?? 'Unknown Host'} • ${DeviceUtils.getVendor(device.macAddress)}', 
                  style: TextStyle(fontSize: 11, color: theme.disabledColor),
                  overflow: TextOverflow.ellipsis,
                ),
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

  Widget _buildErrorState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(message, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
    );
  }
}
