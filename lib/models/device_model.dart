import 'package:hive/hive.dart';

part 'device_model.g.dart';

@HiveType(typeId: 0)
class DeviceModel {
  @HiveField(0)
  final String? id;
  @HiveField(1)
  final String userId;
  @HiveField(2)
  final String ipAddress;
  @HiveField(3)
  final String? deviceName;
  @HiveField(4)
  final bool isTrusted;
  @HiveField(5)
  final DateTime lastSeen;
  @HiveField(6)
  final List<int> openPorts;
  @HiveField(7)
  final String deviceType;
  @HiveField(8)
  final String? scanId;
  @HiveField(9)
  final bool isSynced;
  @HiveField(10)
  final String? macAddress;

  DeviceModel({
    this.id,
    required this.userId,
    required this.ipAddress,
    this.deviceName,
    this.isTrusted = false,
    required this.lastSeen,
    this.openPorts = const [],
    this.deviceType = 'Generic Device',
    this.scanId,
    this.isSynced = false,
    this.macAddress,
  });

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: json['id'],
      userId: json['user_id'],
      ipAddress: json['ip_address'],
      deviceName: json['device_name'],
      isTrusted: json['is_trusted'] ?? false,
      lastSeen: DateTime.parse(json['last_seen']),
      openPorts: json['open_ports'] != null 
          ? List<int>.from(json['open_ports']) 
          : [],
      deviceType: json['device_type'] ?? 'Generic Device',
      scanId: json['scan_id'],
      isSynced: json['is_synced'] ?? true, // Remote data is always synced
      macAddress: json['mac_address'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'ip_address': ipAddress,
      'mac_address': macAddress,
      'device_name': deviceName,
      'is_trusted': isTrusted,
      'last_seen': lastSeen.toIso8601String(),
      'open_ports': openPorts,
      'device_type': deviceType,
      'scan_id': scanId,
    };
  }

  DeviceModel copyWith({
    String? id,
    String? userId,
    String? ipAddress,
    String? deviceName,
    bool? isTrusted,
    DateTime? lastSeen,
    List<int>? openPorts,
    String? deviceType,
    String? scanId,
    bool? isSynced,
    String? macAddress,
  }) {
    return DeviceModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      ipAddress: ipAddress ?? this.ipAddress,
      deviceName: deviceName ?? this.deviceName,
      isTrusted: isTrusted ?? this.isTrusted,
      lastSeen: lastSeen ?? this.lastSeen,
      openPorts: openPorts ?? this.openPorts,
      deviceType: deviceType ?? this.deviceType,
      scanId: scanId ?? this.scanId,
      isSynced: isSynced ?? this.isSynced,
      macAddress: macAddress ?? this.macAddress,
    );
  }
}
