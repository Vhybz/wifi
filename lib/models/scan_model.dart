import 'package:hive/hive.dart';

part 'scan_model.g.dart';

@HiveType(typeId: 1)
class ScanModel {
  @HiveField(0)
  final String? id;
  @HiveField(1)
  final String userId;
  @HiveField(2)
  final DateTime scanTime;
  @HiveField(3)
  final int totalDevices;
  @HiveField(4)
  final String? location;
  @HiveField(5)
  final String? scanName;
  @HiveField(6)
  final double? latitude;
  @HiveField(7)
  final double? longitude;
  @HiveField(8)
  final bool isSynced;
  @HiveField(9)
  final int riskScore;

  ScanModel({
    this.id,
    required this.userId,
    required this.scanTime,
    required this.totalDevices,
    this.location,
    this.scanName,
    this.latitude,
    this.longitude,
    this.isSynced = false,
    this.riskScore = 100,
  });

  factory ScanModel.fromJson(Map<String, dynamic> json) {
    return ScanModel(
      id: json['id'],
      userId: json['user_id'],
      scanTime: DateTime.parse(json['scan_time']),
      totalDevices: json['total_devices'],
      location: json['location'],
      scanName: json['scan_name'],
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      isSynced: json['is_synced'] ?? true, 
      riskScore: json['risk_score'] ?? 100,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'scan_time': scanTime.toIso8601String(),
      'total_devices': totalDevices,
      'location': location,
      'scan_name': scanName,
      'latitude': latitude,
      'longitude': longitude,
      'risk_score': riskScore,
    };
  }

  ScanModel copyWith({
    String? id,
    String? userId,
    DateTime? scanTime,
    int? totalDevices,
    String? location,
    String? scanName,
    double? latitude,
    double? longitude,
    bool? isSynced,
    int? riskScore,
  }) {
    return ScanModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      scanTime: scanTime ?? this.scanTime,
      totalDevices: totalDevices ?? this.totalDevices,
      location: location ?? this.location,
      scanName: scanName ?? this.scanName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isSynced: isSynced ?? this.isSynced,
      riskScore: riskScore ?? this.riskScore,
    );
  }
}
