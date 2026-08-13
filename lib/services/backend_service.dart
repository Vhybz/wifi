import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/device_model.dart';

class RemoteSecurityFinding {
  final String title;
  final String description;
  final String severity;
  final String advice;
  final String? vendor;

  RemoteSecurityFinding({
    required this.title,
    required this.description,
    required this.severity,
    required this.advice,
    this.vendor,
  });

  factory RemoteSecurityFinding.fromJson(Map<String, dynamic> json) {
    return RemoteSecurityFinding(
      title: json['title'],
      description: json['description'],
      severity: json['severity'],
      advice: json['advice'],
      vendor: json['vendor'],
    );
  }
}

class RemoteAnalysisReport {
  final String overallRisk;
  final List<RemoteSecurityFinding> findings;
  final int deviceCount;

  RemoteAnalysisReport({
    required this.overallRisk,
    required this.findings,
    required this.deviceCount,
  });

  factory RemoteAnalysisReport.fromJson(Map<String, dynamic> json) {
    return RemoteAnalysisReport(
      overallRisk: json['overall_risk'],
      findings: (json['findings'] as List)
          .map((f) => RemoteSecurityFinding.fromJson(f))
          .toList(),
      deviceCount: json['device_count'],
    );
  }
}

class BackendService {
  final String baseUrl; // e.g., 'http://10.0.2.2:8000' for Android Emulator

  BackendService({required this.baseUrl});

  Future<RemoteAnalysisReport?> analyzeNetwork(List<DeviceModel> devices) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/analyze'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'devices': devices.map((d) => {
            'ip_address': d.ipAddress,
            'mac_address': d.macAddress,
            'device_name': d.deviceName,
            'open_ports': d.openPorts,
            'device_type': d.deviceType,
          }).toList(),
        }),
      );

      if (response.statusCode == 200) {
        return RemoteAnalysisReport.fromJson(jsonDecode(response.body));
      } else {
        debugPrint('Backend error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      debugPrint('Backend connection failed: $e');
      return null;
    }
  }
}
