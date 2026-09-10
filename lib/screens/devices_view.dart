import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/providers.dart';
import '../models/device_model.dart';
import '../models/scan_model.dart';
import '../core/device_utils.dart';

class DevicesView extends ConsumerStatefulWidget {
  const DevicesView({super.key});

  @override
  ConsumerState<DevicesView> createState() => _DevicesViewState();
}

class _DevicesViewState extends ConsumerState<DevicesView> {
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: ref.read(deviceSearchProvider));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(devicesStreamProvider);
    final currentFilter = ref.watch(deviceFilterProvider);
    final searchQuery = ref.watch(deviceSearchProvider);
    final selectedDevices = ref.watch(selectedDevicesProvider);
    final isSelectionMode = selectedDevices.isNotEmpty;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: isSelectionMode 
        ? AppBar(
            backgroundColor: theme.scaffoldBackgroundColor,
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.close_rounded, color: theme.colorScheme.onSurface),
              onPressed: () => ref.read(selectedDevicesProvider.notifier).state = {},
            ),
            title: Text(
              '${selectedDevices.length} selected',
              style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 18),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                onPressed: () => _confirmDeleteSelected(context, ref, selectedDevices),
              ),
            ],
          )
        : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Clear All (only when not in selection mode)
          if (!isSelectionMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 20, 25, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(), // Spacer
                PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'clear_all') _confirmClearAll(context, ref);
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'clear_all',
                      child: Text('Clear Device History', style: TextStyle(color: Colors.redAccent)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 10, 25, 0),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => ref.read(deviceSearchProvider.notifier).state = val,
              style: TextStyle(color: theme.colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: 'Search IP, hostname, or type...',
                hintStyle: TextStyle(color: theme.disabledColor),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(deviceSearchProvider.notifier).state = '';
                        },
                      )
                    : null,
                filled: true,
                fillColor: theme.cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              ),
            ),
          ),

          // Filters
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: _buildCategories(context, currentFilter),
          ),

          Expanded(
            child: devicesAsync.when(
              data: (devices) {
                final filteredDevices = devices.where((d) {
                  // Category Filter
                  bool matchesFilter = true;
                  if (currentFilter == 'Trusted') {
                    matchesFilter = d.isTrusted;
                  } else if (currentFilter == 'Unknown') {
                    matchesFilter = !d.isTrusted;
                  }
                  
                  if (!matchesFilter) return false;

                  // Search Filter
                  if (searchQuery.isEmpty) {
                    return true;
                  }
                  final query = searchQuery.toLowerCase();
                  return d.ipAddress.contains(query) || 
                         (d.deviceName?.toLowerCase().contains(query) ?? false) ||
                         d.deviceType.toLowerCase().contains(query);
                }).toList();

                if (filteredDevices.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.devices_other_rounded, size: 64, color: theme.disabledColor.withValues(alpha: 0.3)),
                        const SizedBox(height: 16),
                        Text(
                          searchQuery.isEmpty 
                            ? 'No $currentFilter devices found' 
                            : 'No devices matching "$searchQuery"', 
                          style: TextStyle(color: theme.disabledColor)
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: filteredDevices.length,
                  itemBuilder: (context, index) {
                    final d = filteredDevices[index];
                    final isSelected = selectedDevices.contains(d.ipAddress);
                    
                    return GestureDetector(
                      onLongPress: () {
                        if (!isSelectionMode) {
                          ref.read(selectedDevicesProvider.notifier).state = {d.ipAddress};
                        }
                      },
                          onTap: () {
                            if (isSelectionMode) {
                              final current = ref.read(selectedDevicesProvider);
                              if (current.contains(d.ipAddress)) {
                                ref.read(selectedDevicesProvider.notifier).state = current.where((id) => id != d.ipAddress).toSet();
                              } else {
                                ref.read(selectedDevicesProvider.notifier).state = {...current, d.ipAddress};
                              }
                            } else {
                              _showDeviceDetails(context, ref, d);
                            }
                          },
                      child: Stack(
                        children: [
                          Dismissible(
                            key: Key(d.ipAddress),
                            direction: isSelectionMode ? DismissDirection.none : DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 25),
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(25),
                              ),
                              child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
                            ),
                            confirmDismiss: (direction) async {
                              return await showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Remove Device'),
                                  content: Text('Are you sure you want to remove ${d.ipAddress} from your history?'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, true), 
                                      child: const Text('REMOVE', style: TextStyle(color: Colors.redAccent))
                                    ),
                                  ],
                                ),
                              );
                            },
                            onDismissed: (direction) async {
                              final supabase = ref.read(supabaseServiceProvider);
                              final hive = ref.read(hiveServiceProvider);
                              
                              // Remove from Hive first (Triggers box.watch if guest)
                              await hive.deleteDevice(d.ipAddress);
                              
                              if (d.id != null) {
                                await supabase.deleteDevice(d.id!);
                              }
                              
                              // Invalidate provider to force an immediate local refresh
                              ref.invalidate(devicesStreamProvider);
                              
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Device ${d.ipAddress} removed')),
                                );
                              }
                            },
                            child: _buildDeviceCard(context, d, isSelected),
                          ),
                          if (isSelected)
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.blueAccent,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.check, color: Colors.white, size: 18),
                              ),
                            ),
                        ],
                      ),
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

  Future<void> _confirmDeleteSelected(BuildContext context, WidgetRef ref, Set<String> selectedIps) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Selected'),
        content: Text('Are you sure you want to remove ${selectedIps.length} devices from your history?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('REMOVE', style: TextStyle(color: Colors.redAccent))
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final supabase = ref.read(supabaseServiceProvider);
      final hive = ref.read(hiveServiceProvider);
      final devices = ref.read(devicesStreamProvider).value ?? [];
      
      final selectedDevices = devices.where((d) => selectedIps.contains(d.ipAddress)).toList();
      final deviceIds = selectedDevices.map((d) => d.id).whereType<String>().toList();
      
      await hive.deleteDevices(selectedIps.toList());
      await supabase.deleteDevices(deviceIds);
      
      ref.read(selectedDevicesProvider.notifier).state = {};
      ref.invalidate(devicesStreamProvider);
    }
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Device History'),
        content: const Text('This will permanently remove all discovered devices from your history. Continue?'),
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
      
      await hive.clearAllDevices();
      await supabase.clearAllDevices();
      
      ref.invalidate(devicesStreamProvider);
    }
  }

  Future<void> _showEditDeviceDialog(BuildContext context, WidgetRef ref, DeviceModel device) async {
    final nameController = TextEditingController(text: device.deviceName);
    String selectedType = device.deviceType;
    final List<String> deviceTypes = [
      'Smartphone', 'Tablet', 'Laptop', 'Workstation', 'Server',
      'Router', 'Gateway', 'Modem', 'Switch', 'Access Point',
      'Smart TV', 'Media Streaming', 'Gaming Console',
      'Smart Speaker', 'IoT Camera', 'Doorbell', 'Smart Home Hub',
      'Printer', 'Storage (NAS)', 'Other IoT', 'Generic Device'
    ];

    if (!deviceTypes.contains(selectedType)) {
      deviceTypes.insert(0, selectedType);
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Edit Device Info'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Device Name',
                  hintText: 'e.g. My Phone',
                ),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Device Type'),
                items: deviceTypes.map((type) => DropdownMenuItem(
                  value: type,
                  child: Text(type, overflow: TextOverflow.ellipsis),
                )).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => selectedType = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
            TextButton(
              onPressed: () => Navigator.pop(context, true), 
              child: const Text('SAVE', style: TextStyle(fontWeight: FontWeight.bold))
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final updatedDevice = device.copyWith(
        deviceName: nameController.text.trim(),
        deviceType: selectedType,
      );
      
      final hive = ref.read(hiveServiceProvider);
      final supabase = ref.read(supabaseServiceProvider);

      await hive.saveDevices([updatedDevice]);
      if (updatedDevice.id != null) {
        await supabase.saveDevice(updatedDevice);
      }
      
      ref.invalidate(devicesStreamProvider);
    }
  }

  Widget _buildCategories(BuildContext context, String currentFilter) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Row(
        children: [
          _buildCategoryChip(context, 'All', currentFilter == 'All'),
          const SizedBox(width: 12),
          _buildCategoryChip(context, 'Trusted', currentFilter == 'Trusted'),
          const SizedBox(width: 12),
          _buildCategoryChip(context, 'Unknown', currentFilter == 'Unknown'),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(BuildContext context, String label, bool isSelected) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return GestureDetector(
      onTap: () => ref.read(deviceFilterProvider.notifier).state = label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor : theme.cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? primaryColor : theme.dividerColor.withValues(alpha: 0.1),
          ),
          boxShadow: [
             BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 5)),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : theme.textTheme.bodyMedium?.color,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceCard(BuildContext context, DeviceModel device, bool isSelected) {
    final theme = Theme.of(context);
    final isUnknown = !device.isTrusted;
    final primaryColor = theme.colorScheme.primary;
    
    return Container(
      key: ValueKey('card_${device.ipAddress}'),
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(25),
        border: isSelected ? Border.all(color: Colors.blueAccent, width: 2) : null,
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 15, offset: Offset(0, 8)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Device Icon Container
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isUnknown ? Colors.redAccent.withValues(alpha: 0.1) : primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              DeviceUtils.getIconForDeviceType(device.deviceType), 
              color: isUnknown ? Colors.redAccent : primaryColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 20),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        device.ipAddress,
                        style: GoogleFonts.jetBrainsMono(
                          color: theme.colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isUnknown) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'HIGH risk',
                          style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                    if (device.lastActivityStatus == 'Active') ...[
                      const SizedBox(width: 10),
                      _buildLivePulse(context, primaryColor),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  device.deviceName ?? 'Unknown Hostname',
                  style: TextStyle(
                    color: theme.textTheme.bodySmall?.color,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildTag(context, Icons.history_rounded, 'Seen ${DateFormat('HH:mm').format(device.lastSeen)}'),
                    _buildTag(context, Icons.lan_outlined, device.macAddress?.toUpperCase().substring(0, 8) ?? 'Unknown'),
                    _buildUsageTag(context, device),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Actions
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_note_rounded, color: Colors.blueAccent, size: 24),
                onPressed: () => _showEditDeviceDialog(context, ref, device),
                tooltip: 'Edit Device',
              ),
              IconButton(
                icon: Icon(
                  device.isTrusted ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded,
                  color: device.isTrusted ? primaryColor : Colors.grey,
                  size: 24,
                ),
                onPressed: () async {
                  final supabase = ref.read(supabaseServiceProvider);
                  final hive = ref.read(hiveServiceProvider);
                  final updatedDevice = device.copyWith(isTrusted: !device.isTrusted);
                  
                  // Save to Hive locally
                  await hive.saveDevices([updatedDevice]);
                  
                  // Save to Supabase if logged in
                  if (updatedDevice.id != null) {
                    await supabase.saveDevice(updatedDevice);
                  }
                  
                  // Refresh UI
                  ref.invalidate(devicesStreamProvider);
                  
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(updatedDevice.isTrusted ? 'Device trusted' : 'Device untrusted'),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  }
                },
                tooltip: device.isTrusted ? 'Untrust' : 'Trust',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTag(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.dividerColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: theme.textTheme.bodySmall?.color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: theme.textTheme.bodySmall?.color,
                fontSize: 10,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsageTag(BuildContext context, DeviceModel device) {
    final theme = Theme.of(context);
    final String usageText = device.estimatedUsageMB > 1000 
        ? '${(device.estimatedUsageMB / 1024).toStringAsFixed(1)} GB' 
        : '${device.estimatedUsageMB.round()} MB';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.data_usage_rounded, size: 12, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Text(
            usageText,
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void _showDeviceDetails(BuildContext context, WidgetRef ref, DeviceModel device) {
    final theme = Theme.of(context);
    final color = DeviceUtils.getColorForDeviceType(device.deviceType, theme);
    final vendor = DeviceUtils.getVendor(device.macAddress);
    final scans = ref.read(scansStreamProvider).value ?? [];
    final deviceScan = scans.firstWhere((s) => s.id == device.scanId, orElse: () => ScanModel(userId: '', scanTime: device.lastSeen, totalDevices: 0));

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: color.withValues(alpha: 0.1),
                  child: Icon(DeviceUtils.getIconForDeviceType(device.deviceType), color: color),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(device.deviceName ?? 'Unknown Host', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(device.ipAddress, style: GoogleFonts.jetBrainsMono(color: theme.disabledColor)),
                    ],
                  ),
                ),
                if (!device.isTrusted)
                   Container(
                     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                     decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                     child: const Text('RISK', style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                   )
              ],
            ),
            const SizedBox(height: 25),
            _detailRow(context, Icons.business, 'Manufacturer', vendor),
            _detailRow(context, Icons.settings_input_hdmi, 'Open Ports', device.openPorts.isEmpty ? 'None' : device.openPorts.join(', ')),
            _detailRow(context, Icons.history_rounded, 'Captured During', deviceScan.scanName ?? 'Initial Discovery'),
            _detailRow(context, Icons.access_time, 'Last Seen', DateFormat('HH:mm:ss, MMM dd').format(device.lastSeen)),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.1)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 16),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'This device was successfully captured and verified during the audit scan.',
                      style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: const Text('CLOSE'),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _detailRow(BuildContext context, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          const SizedBox(width: 15),
          Text('$label: ', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _buildLivePulse(BuildContext context, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            'LIVE',
            style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}
