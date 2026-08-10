import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/providers.dart';
import '../models/device_model.dart';

class DevicesView extends ConsumerWidget {
  const DevicesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final currentFilter = ref.watch(deviceFilterProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(25.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Devices',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                    )
                  ],
                ),
                child: const Icon(Icons.filter_list, size: 22),
              ),
            ],
          ),
        ),
        _buildCategories(context, ref, currentFilter),
        const SizedBox(height: 20),
        Expanded(
          child: devicesAsync.when(
            data: (devices) {
              final filteredDevices = devices.where((d) {
                if (currentFilter == 'Trusted') return d.isTrusted;
                if (currentFilter == 'Unknown') return !d.isTrusted;
                return true;
              }).toList();

              if (filteredDevices.isEmpty) {
                return Center(child: Text('No $currentFilter devices found', style: const TextStyle(color: Colors.grey)));
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: filteredDevices.length,
                itemBuilder: (context, index) {
                  final d = filteredDevices[index];
                  return Dismissible(
                    key: Key(d.ipAddress),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      margin: const EdgeInsets.only(bottom: 15),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    onDismissed: (_) async {
                      final supabase = ref.read(supabaseServiceProvider);
                      final hive = ref.read(hiveServiceProvider);
                      await hive.deleteDevice(d.ipAddress);
                      if (d.id != null) {
                        await supabase.deleteDevice(d.id!);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Device ${d.ipAddress} deleted')),
                        );
                      }
                    },
                    child: _buildDeviceItem(context, ref, d),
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

  Widget _buildCategories(BuildContext context, WidgetRef ref, String currentFilter) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _buildCategoryChip(context, ref, 'All', currentFilter == 'All'),
          const SizedBox(width: 12),
          _buildCategoryChip(context, ref, 'Trusted', currentFilter == 'Trusted'),
          const SizedBox(width: 12),
          _buildCategoryChip(context, ref, 'Unknown', currentFilter == 'Unknown'),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(BuildContext context, WidgetRef ref, String label, bool isSelected) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: () => ref.read(deviceFilterProvider.notifier).state = label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor : Theme.of(context).cardColor,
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
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceItem(BuildContext context, WidgetRef ref, DeviceModel device) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final isUnknown = !device.isTrusted;
    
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
              color: isUnknown ? Colors.red.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              _getDeviceIcon(device.deviceType), 
              color: isUnknown ? Colors.red : Colors.blueGrey
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.ipAddress,
                  style: GoogleFonts.jetBrainsMono(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(device.deviceName ?? 'Generic Device', 
                  style: const TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
          ),
          InkWell(
            onTap: () {
              final supabase = ref.read(supabaseServiceProvider);
              supabase.saveDevice(device.copyWith(isTrusted: !device.isTrusted));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isUnknown
                    ? Colors.red.withValues(alpha: 0.1)
                    : primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                device.isTrusted ? 'Trusted' : 'Unknown',
                style: TextStyle(
                  color: isUnknown ? Colors.red : primaryColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
        ],
      ),
    );
  }

  IconData _getDeviceIcon(String type) {
    switch (type) {
      case 'Mobile': return Icons.phone_android_rounded;
      case 'Computer': return Icons.laptop_rounded;
      case 'Network Admin': return Icons.router_rounded;
      case 'IoT / Camera': return Icons.videocam_rounded;
      default: return Icons.devices_other_rounded;
    }
  }
}





