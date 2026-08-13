import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class IpInfo {
  final String ip;
  final String city;
  final String region;
  final String country;
  final String loc;
  final String org;
  final String timezone;

  IpInfo({
    required this.ip,
    required this.city,
    required this.region,
    required this.country,
    required this.loc,
    required this.org,
    required this.timezone,
  });

  factory IpInfo.fromJson(Map<String, dynamic> json) {
    return IpInfo(
      ip: json['ip'] ?? 'Unknown',
      city: json['city'] ?? 'Unknown',
      region: json['region'] ?? 'Unknown',
      country: json['country'] ?? 'Unknown',
      loc: json['loc'] ?? '0,0',
      org: json['org'] ?? 'Unknown ISP',
      timezone: json['timezone'] ?? 'UTC',
    );
  }
}

class ShodanHostInfo {
  final List<int> ports;
  final List<String> hostnames;
  final List<String> vulnerabilities;
  final String isp;

  ShodanHostInfo({
    required this.ports,
    required this.hostnames,
    required this.vulnerabilities,
    required this.isp,
  });

  factory ShodanHostInfo.fromJson(Map<String, dynamic> json) {
    return ShodanHostInfo(
      ports: List<int>.from(json['ports'] ?? []),
      hostnames: List<String>.from(json['hostnames'] ?? []),
      vulnerabilities: List<String>.from(json['vulns'] ?? []),
      isp: json['isp'] ?? 'Unknown',
    );
  }
}

class ExternalApiService {
  final String? ipInfoToken;
  final String? shodanApiKey;

  ExternalApiService({this.ipInfoToken, this.shodanApiKey});

  Future<String?> getPublicIp() async {
    try {
      final response = await http.get(Uri.parse('https://api.ipify.org'));
      if (response.statusCode == 200) {
        return response.body;
      }
    } catch (e) {
      debugPrint('Error getting public IP: $e');
    }
    return null;
  }

  Future<IpInfo?> fetchIpInfo(String ip) async {
    try {
      final url = ipInfoToken != null && ipInfoToken!.isNotEmpty
          ? 'https://ipinfo.io/$ip?token=$ipInfoToken'
          : 'https://ipinfo.io/$ip/json';
      
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return IpInfo.fromJson(jsonDecode(response.body));
      }
    } catch (e) {
      debugPrint('Error fetching IPinfo: $e');
    }
    return null;
  }

  Future<ShodanHostInfo?> fetchShodanInfo(String ip) async {
    if (shodanApiKey == null || shodanApiKey!.isEmpty) return null;
    
    try {
      final response = await http.get(
        Uri.parse('https://api.shodan.io/shodan/host/$ip?key=$shodanApiKey'),
      );
      if (response.statusCode == 200) {
        return ShodanHostInfo.fromJson(jsonDecode(response.body));
      }
    } catch (e) {
      debugPrint('Error fetching Shodan info: $e');
    }
    return null;
  }
}
