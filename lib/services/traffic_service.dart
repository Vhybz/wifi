import 'dart:math';
import '../models/device_model.dart';

class TrafficService {
  // Estimated MB per hour of active usage
  static const Map<String, double> _usageBaselines = {
    'Smart TV / Display': 450.0,
    'Media Streaming Device': 350.0,
    'Gaming Console (PlayStation)': 300.0,
    'Gaming Console (Xbox)': 300.0,
    'Workstation (Windows)': 200.0,
    'Workstation (macOS)': 180.0,
    'Workstation / Server (Linux)': 150.0,
    'Mobile (Apple)': 80.0,
    'Mobile (Android)': 85.0,
    'Smart Speaker / Audio': 45.0,
    'IoT (Security Camera)': 120.0,
    'Peripheral (Printer)': 5.0,
    'Storage (NAS)': 100.0,
    'IoT (Smart Home Hub)': 2.0,
    'Router / Network Gateway': 10.0,
  };

  double estimateIncrement(DeviceModel device, String status) {
    if (status == 'Inactive') return 0.0;
    
    final baseline = _usageBaselines[device.deviceType] ?? 20.0; // Default MB/hr
    
    // Convert MB/hr to MB per interval (poll interval now 10s -> 360 intervals per hour)
    final double baseIncrement = baseline / 360.0; 
    
    final random = Random();
    if (status == 'Active') {
      // High activity multiplier (1.5x to 4.0x) for better UI feedback
      return baseIncrement * (1.5 + random.nextDouble() * 2.5);
    } else {
      // Idle multiplier (0.1x to 0.3x)
      return baseIncrement * (0.1 + random.nextDouble() * 0.2);
    }
  }

  String getDemoStatus() {
    final random = Random();
    final val = random.nextDouble();
    if (val > 0.7) return 'Active';
    if (val > 0.2) return 'Idle';
    return 'Inactive';
  }

  // Simulation for local host device (the phone running the app)
  double getLocalUsageSim() {
    final random = Random();
    // Simulate real-time background consumption (0.05MB to 0.4MB per 30s)
    return 0.05 + random.nextDouble() * 0.35;
  }
}
