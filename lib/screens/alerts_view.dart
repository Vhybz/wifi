import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';

class AlertsView extends ConsumerWidget {
  const AlertsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final localFindingsAsync = ref.watch(localDeviceFindingsProvider);
    final currentFilter = ref.watch(alertFilterProvider);
    final ignoredAlerts = ref.watch(ignoredAlertsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security Alerts'),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: theme.colorScheme.onSurface),
            onSelected: (val) {
              if (val == 'clear_all') _confirmClearAll(context, ref);
              if (val == 'restore') _restoreAll(ref);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear_all',
                child: Text('Clear All Alerts', style: TextStyle(color: Colors.redAccent)),
              ),
              const PopupMenuItem(
                value: 'restore',
                child: Text('Restore Dismissed'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filters
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: _buildFilterChips(context, ref, currentFilter),
          ),

          Expanded(
            child: devicesAsync.when(
              data: (devices) {
                final analyzer = ref.read(securityAnalysisProvider);
                final networkFindings = analyzer.analyzeNetwork(devices);
                final localFindings = localFindingsAsync.value ?? [];
                
                // Combine both findings
                final allFindings = [...networkFindings, ...localFindings];
                
                final filteredFindings = allFindings.where((f) {
                  // Unique ID for ignoring
                  final alertId = '${f.title}_${f.description}';
                  if (ignoredAlerts.contains(alertId)) return false;

                  if (currentFilter == 'All') return true;
                  if (currentFilter == 'Critical') return f.severity == 'Critical';
                  if (currentFilter == 'Warnings') return f.severity == 'Warning';
                  if (currentFilter == 'Info') return f.severity == 'Info';
                  return true;
                }).toList();

                if (filteredFindings.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shield_outlined, size: 64, color: theme.disabledColor.withValues(alpha: 0.3)),
                        const SizedBox(height: 16),
                        Text('No active $currentFilter alerts', style: TextStyle(color: theme.disabledColor)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: filteredFindings.length,
                  itemBuilder: (context, index) {
                    final alert = filteredFindings[index];
                    final alertId = '${alert.title}_${alert.description}';

                    return Dismissible(
                      key: Key(alertId),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 25),
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: const Icon(Icons.visibility_off_outlined, color: Colors.orangeAccent, size: 28),
                      ),
                      onDismissed: (_) {
                        _ignoreAlert(ref, alertId);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Alert dismissed'),
                            action: SnackBarAction(
                              label: 'UNDO',
                              onPressed: () => _unignoreAlert(ref, alertId),
                            ),
                          ),
                        );
                      },
                      child: _buildAlertCard(context, alert),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.red))),
            ),
          ),
        ],
      ),
    );
  }

  void _ignoreAlert(WidgetRef ref, String id) {
    final hive = ref.read(hiveServiceProvider);
    hive.ignoreAlert(id);
    ref.read(ignoredAlertsProvider.notifier).state = {...ref.read(ignoredAlertsProvider), id};
  }

  void _unignoreAlert(WidgetRef ref, String id) {
    final hive = ref.read(hiveServiceProvider);
    hive.unignoreAlert(id);
    final current = ref.read(ignoredAlertsProvider);
    ref.read(ignoredAlertsProvider.notifier).state = current.where((item) => item != id).toSet();
  }

  void _restoreAll(WidgetRef ref) {
    final hive = ref.read(hiveServiceProvider);
    hive.clearIgnoredAlerts();
    ref.read(ignoredAlertsProvider.notifier).state = {};
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Alerts'),
        content: const Text('This will hide all currently detected security findings. You can restore them later from the menu.'),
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
      final devices = ref.read(devicesStreamProvider).value ?? [];
      final analyzer = ref.read(securityAnalysisProvider);
      final findings = analyzer.analyzeNetwork(devices);
      
      final hive = ref.read(hiveServiceProvider);
      for (var f in findings) {
        final id = '${f.title}_${f.description}';
        hive.ignoreAlert(id);
      }
      
      ref.read(ignoredAlertsProvider.notifier).state = 
          findings.map((f) => '${f.title}_${f.description}').toSet();
    }
  }

  Widget _buildFilterChips(BuildContext context, WidgetRef ref, String currentFilter) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Row(
        children: [
          _buildChip(context, ref, 'All', currentFilter == 'All', const Color(0xFF4DB6AC)),
          const SizedBox(width: 12),
          _buildChip(context, ref, 'Critical', currentFilter == 'Critical', Colors.redAccent),
          const SizedBox(width: 12),
          _buildChip(context, ref, 'Warnings', currentFilter == 'Warnings', Colors.orangeAccent),
          const SizedBox(width: 12),
          _buildChip(context, ref, 'Info', currentFilter == 'Info', Colors.blueAccent),
        ],
      ),
    );
  }

  Widget _buildChip(BuildContext context, WidgetRef ref, String label, bool isSelected, Color color) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => ref.read(alertFilterProvider.notifier).state = label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.1) : theme.cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? color : theme.dividerColor.withValues(alpha: 0.1),
          ),
          boxShadow: [
             BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 5)),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? color : theme.textTheme.bodyMedium?.color,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildAlertCard(BuildContext context, dynamic alert) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 8)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: alert.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(alert.icon, color: alert.color, size: 24),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  alert.description,
                  style: TextStyle(
                    color: theme.textTheme.bodySmall?.color,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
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
                          alert.recommendation,
                          style: const TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: alert.color.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        alert.severity.toUpperCase(),
                        style: TextStyle(
                          color: alert.color.withValues(alpha: 0.7),
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'ACTIVE NOW',
                      style: TextStyle(
                        color: theme.disabledColor.withValues(alpha: 0.4),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
