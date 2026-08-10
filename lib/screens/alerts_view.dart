import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/providers.dart';

class AlertsView extends ConsumerWidget {
  const AlertsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final currentFilter = ref.watch(alertFilterProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(25.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Alerts',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const Icon(Icons.more_vert),
            ],
          ),
        ),
        _buildFilterChips(context, ref, currentFilter),
        const SizedBox(height: 20),
        Expanded(
          child: devicesAsync.when(
            data: (devices) {
              final analyzer = ref.read(securityAnalysisProvider);
              final findings = analyzer.analyzeNetwork(devices);
              final filteredFindings = findings.where((f) {
                if (currentFilter == 'All') return true;
                return f.severity == currentFilter || (currentFilter == 'Warnings' && f.severity == 'Warning');
              }).toList();

              if (filteredFindings.isEmpty) {
                return Center(child: Text('No active $currentFilter alerts', style: const TextStyle(color: Colors.grey)));
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: filteredFindings.length,
                itemBuilder: (context, index) {
                  final alert = filteredFindings[index];
                  return _buildAlertItem(
                    context,
                    alert.title,
                    alert.description,
                    'Active Now',
                    alert.icon,
                    alert.color,
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips(BuildContext context, WidgetRef ref, String currentFilter) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _buildChip(context, ref, 'All', currentFilter == 'All', Theme.of(context).colorScheme.primary),
          _buildChip(context, ref, 'Critical', currentFilter == 'Critical', Colors.red),
          _buildChip(context, ref, 'Warnings', currentFilter == 'Warnings', Colors.orange),
          _buildChip(context, ref, 'Info', currentFilter == 'Info', Colors.blueAccent),
        ],
      ),
    );
  }

  Widget _buildChip(BuildContext context, WidgetRef ref, String label, bool isSelected, Color color) {
    return GestureDetector(
      onTap: () => ref.read(alertFilterProvider.notifier).state = label,
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.1) : Theme.of(context).cardColor,
          border: Border.all(color: isSelected ? color : Colors.transparent),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            if (!isSelected)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        child: Row(
          children: [
            if (isSelected) ...[
              Container(
                  width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 10),
            ],
            Text(label,
                style: TextStyle(
                    color: isSelected ? color : Colors.grey,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertItem(
      BuildContext context, String title, String subtitle, String time, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  subtitle,
                  style: GoogleFonts.jetBrainsMono(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Text(time,
                    style: const TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
        ],
      ),
    );
  }
}
