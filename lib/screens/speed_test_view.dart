import 'package:flutter/material.dart';
import 'dart:async';
import 'package:speed_test_dart/speed_test_dart.dart';
import 'package:speed_test_dart/classes/server.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class SpeedTestView extends StatefulWidget {
  const SpeedTestView({super.key});

  @override
  State<SpeedTestView> createState() => _SpeedTestViewState();
}

class _SpeedTestViewState extends State<SpeedTestView> {
  final SpeedTestDart speedTest = SpeedTestDart();
  List<Server> bestServersList = [];

  double _downloadRate = 0;
  double _uploadRate = 0;
  bool _isTesting = false;
  String _status = 'Ready to test';

  Future<void> _setBestServers() async {
    setState(() {
      _status = 'Finding best servers...';
      _isTesting = true;
    });
    
    try {
      final settings = await speedTest.getSettings().timeout(const Duration(seconds: 10));
      
      if (settings.servers.isEmpty) {
        throw Exception('No speed test servers found in settings.');
      }

      final servers = await speedTest.getBestServers(
        servers: settings.servers,
      ).timeout(const Duration(seconds: 10));

      if (servers.isEmpty) {
        throw Exception('Could not identify best servers for your location.');
      }

      setState(() {
        bestServersList = servers;
        _status = 'Ready to begin';
      });
    } catch (e) {
      setState(() {
        _status = 'Initialization Error: $e';
        _isTesting = false;
      });
      debugPrint('Speed Test Init Error: $e');
    }
  }

  Future<void> _startTest() async {
    final connectivityResults = await Connectivity().checkConnectivity();
    if (connectivityResults.contains(ConnectivityResult.none)) {
      setState(() {
        _status = 'Error: No internet connection';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _downloadRate = 0;
      _uploadRate = 0;
      _status = 'Connecting...';
    });

    try {
      if (bestServersList.isEmpty) {
        await _setBestServers();
      }

      if (bestServersList.isEmpty) {
        setState(() {
          _status = 'Connection failed: No servers reachable';
          _isTesting = false;
        });
        return;
      }

      // Test Download
      setState(() {
        _status = 'Testing Download Speed...';
      });
      final downloadRate = await speedTest.testDownloadSpeed(
        servers: bestServersList,
      ).timeout(const Duration(seconds: 30));

      setState(() {
        _downloadRate = downloadRate;
        _status = 'Testing Upload Speed...';
      });

      // Test Upload
      final uploadRate = await speedTest.testUploadSpeed(
        servers: bestServersList,
      ).timeout(const Duration(seconds: 30));

      setState(() {
        _uploadRate = uploadRate;
        _status = 'Test Complete';
        _isTesting = false;
      });
    } catch (e) {
      String errorMessage = e.toString();
      if (e is TimeoutException) {
        errorMessage = 'Test timed out. Check your connection.';
      }
      
      setState(() {
        _status = 'Error: $errorMessage';
        _isTesting = false;
      });
      debugPrint('Speed Test Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Internet Speed Test'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(25.0),
          child: Column(
            children: [
              const SizedBox(height: 20),
              _buildSpeedGauge(primaryColor),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildResultCard('DOWNLOAD', _downloadRate.toStringAsFixed(1), 'Mbps', Icons.arrow_downward_rounded, Colors.blue),
                  _buildResultCard('UPLOAD', _uploadRate.toStringAsFixed(1), 'Mbps', Icons.arrow_upward_rounded, Colors.green),
                ],
              ),
              const SizedBox(height: 40),
              Text(
                _status,
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
              const SizedBox(height: 40),
              _buildActionButton(primaryColor),
              const SizedBox(height: 30),
              _buildInfoCard(primaryColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpeedGauge(Color primaryColor) {
    double displayValue = 0;
    if (_isTesting) {
      if (_status.contains('Download')) {
        displayValue = _downloadRate;
      } else if (_status.contains('Upload')) {
        displayValue = _uploadRate;
      }
    } else {
      displayValue = _downloadRate > 0 ? _downloadRate : 0;
    }

    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: primaryColor.withValues(alpha: 0.1), width: 15),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              displayValue.toStringAsFixed(1),
              style: GoogleFonts.jetBrainsMono(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
            const Text(
              'Mbps',
              style: TextStyle(color: Colors.grey, fontSize: 18),
            ),
            if (_isTesting)
              const Padding(
                padding: EdgeInsets.only(top: 15),
                child: SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(String label, String value, String unit, IconData icon, Color color) {
    return Container(
      width: (MediaQuery.of(context).size.width - 70) / 2,
      padding: const EdgeInsets.all(20),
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
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 12),
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: GoogleFonts.jetBrainsMono(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(width: 4),
              Text(unit, style: const TextStyle(fontSize: 10, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(Color primaryColor) {
    return SizedBox(
      width: double.infinity,
      height: 65,
      child: ElevatedButton(
        onPressed: _isTesting ? null : _startTest,
        style: ElevatedButton.styleFrom(
          backgroundColor: _status.contains('Error') ? Colors.redAccent : primaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 0,
        ),
        child: Text(
          _isTesting 
              ? 'TESTING...' 
              : (_status.contains('Error') ? 'RETRY TEST' : 'START SPEED TEST'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2),
        ),
      ),
    );
  }

  Widget _buildInfoCard(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: primaryColor.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(Icons.speed_rounded, color: primaryColor.withValues(alpha: 0.5), size: 30),
          const SizedBox(width: 15),
          const Expanded(
            child: Text(
              'For the most accurate results, avoid using other network-intensive apps during the test.',
              style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
