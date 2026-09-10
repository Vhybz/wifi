import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/providers.dart';
import '../models/scan_model.dart';
import '../models/device_model.dart';
import '../core/device_utils.dart';
import 'scan_detail_view.dart';

class ScansView extends ConsumerWidget {
  const ScansView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scansAsync = ref.watch(scansStreamProvider);
    final devicesAsync = ref.watch(devicesStreamProvider);
    final selectedScans = ref.watch(selectedScansProvider);
    final isSelectionMode = selectedScans.isNotEmpty;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: isSelectionMode 
        ? AppBar(
            backgroundColor: theme.scaffoldBackgroundColor,
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.close_rounded, color: theme.colorScheme.onSurface),
              onPressed: () => ref.read(selectedScansProvider.notifier).state = {},
            ),
            title: Text(
              '${selectedScans.length} selected',
              style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 18),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                onPressed: () => _confirmDeleteSelected(context, ref, selectedScans),
              ),
            ],
          )
        : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header (Matching Settings Layout)
          if (!isSelectionMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 60, 25, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scan History',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Past network assessments',
                      style: TextStyle(
                        color: theme.textTheme.bodySmall?.color,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  icon: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(Icons.more_vert_rounded, color: primaryColor, size: 26),
                  ),
                  onSelected: (val) {
                    if (val == 'clear_all') _confirmClearAll(context, ref);
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'clear_all',
                      child: Text('Clear All Scans', style: TextStyle(color: Colors.redAccent)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: scansAsync.when(
              data: (scans) {
                if (scans.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 64, color: theme.disabledColor.withValues(alpha: 0.3)),
                        const SizedBox(height: 16),
                        Text('No scans recorded yet', style: TextStyle(color: theme.disabledColor)),
                      ],
                    ),
                  );
                }

                final sortedScans = List<ScanModel>.from(scans)
                  ..sort((a, b) => b.scanTime.compareTo(a.scanTime));

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 30),
                  itemCount: sortedScans.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 15),
                        child: _buildSectionTitle(context, 'RECENT SCANS'),
                      );
                    }

                    final scan = sortedScans[index - 1];
                    final scanId = scan.id ?? scan.scanTime.toIso8601String();
                    final devices = devicesAsync.value ?? [];
                    final scanDevices = devices.where((d) => d.scanId == scan.id).toList();
                    final isSelected = selectedScans.contains(scanId);
                    
                    return GestureDetector(
                      onLongPress: () {
                        if (!isSelectionMode) {
                          ref.read(selectedScansProvider.notifier).state = {scanId};
                        }
                      },
                      onTap: () {
                        if (isSelectionMode) {
                          final current = ref.read(selectedScansProvider);
                          if (current.contains(scanId)) {
                            ref.read(selectedScansProvider.notifier).state = current.where((id) => id != scanId).toSet();
                          } else {
                            ref.read(selectedScansProvider.notifier).state = {...current, scanId};
                          }
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ScanDetailView(scan: scan),
                            ),
                          );
                        }
                      },
                      child: Stack(
                        children: [
                          Dismissible(
                            key: Key(scanId),
                            direction: isSelectionMode ? DismissDirection.none : DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 25),
                              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(25),
                              ),
                              child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
                            ),
                            onDismissed: (direction) async {
                              final supabase = ref.read(supabaseServiceProvider);
                              final hive = ref.read(hiveServiceProvider);
                              
                              if (scan.id != null) {
                                await hive.deleteScan(scan.id!);
                                await supabase.deleteScan(scan.id!);
                              }
                              
                              ref.invalidate(scansStreamProvider);
                            },
                            child: _buildScanTile(context, ref, scan, scanDevices, isSelected),
                          ),
                          if (isSelected)
                            Positioned(
                              top: 15,
                              right: 25,
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.blueAccent,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.check, color: Colors.white, size: 20),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSelected(BuildContext context, WidgetRef ref, Set<String> selectedIds) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Selected'),
        content: Text('Are you sure you want to delete ${selectedIds.length} scans?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('DELETE', style: TextStyle(color: Colors.redAccent))
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final supabase = ref.read(supabaseServiceProvider);
      final hive = ref.read(hiveServiceProvider);
      
      await hive.deleteScans(selectedIds.toList());
      await supabase.deleteScans(selectedIds.toList());
      
      ref.read(selectedScansProvider.notifier).state = {};
      ref.invalidate(scansStreamProvider);
    }
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All History'),
        content: const Text('This will permanently delete all scan records. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('CLEAR ALL', style: TextStyle(color: Colors.redAccent))
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final supabase = ref.read(supabaseServiceProvider);
      final hive = ref.read(hiveServiceProvider);
      
      await hive.clearAllScans();
      await supabase.clearAllScans();
      
      ref.invalidate(scansStreamProvider);
    }
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Text(
        title,
        style: TextStyle(
          color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.5),
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildScanTile(BuildContext context, WidgetRef ref, ScanModel scan, List<DeviceModel> scanDevices, bool isSelected) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final analyzer = ref.read(securityAnalysisProvider);
    final score = scan.riskScore;
    
    final findings = analyzer.analyzeNetwork(scanDevices);
    final criticalCount = findings.where((f) => f.severity == 'Critical').length;
    
    Color scoreColor = primaryColor;
    String riskLevel = 'SECURE';
    if (score < 50) {
      scoreColor = Colors.redAccent;
      riskLevel = 'HIGH RISK';
    } else if (score < 80) {
      scoreColor = Colors.orangeAccent;
      riskLevel = 'MEDIUM RISK';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        border: isSelected ? Border.all(color: Colors.blueAccent, width: 2) : null,
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Score in box (matching setting icon box style)
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  '$score',
                  style: TextStyle(color: scoreColor, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      riskLevel,
                      style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${scan.totalDevices} devices · $criticalCount critical findings',
                      style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    DateFormat('MMM dd').format(scan.scanTime),
                    style: TextStyle(color: theme.disabledColor, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 20),
                ],
              ),
            ],
          ),
          if (scanDevices.isNotEmpty) ...[
            const SizedBox(height: 15),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: scanDevices.map((d) => _buildMiniTag(context, d)).take(3).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMiniTag(BuildContext context, DeviceModel device) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.dividerColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            DeviceUtils.getIconForDeviceType(device.deviceType),
            size: 12,
            color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 6),
          Text(
            device.deviceName ?? device.ipAddress,
            style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
