import 'package:flutter/material.dart';
import 'package:flutter_network_speed_test/flutter_network_speed_test.dart';
import 'package:google_fonts/google_fonts.dart';

class SpeedTestView extends StatefulWidget {
  const SpeedTestView({super.key});

  @override
  State<SpeedTestView> createState() => _SpeedTestViewState();
}

class _SpeedTestViewState extends State<SpeedTestView> {
  double _downloadRate = 0;
  double _uploadRate = 0;
  double _ping = 0;
  bool _isTesting = false;

  @override
  Widget build(BuildContext context) {
    final speedTestState = SpeedTestProvider.of(context);
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Internet Speed Test'),
        centerTitle: true,
      ),
      body: StreamBuilder<ProgressData>(
        stream: speedTestState.progressStream,
        builder: (context, snapshot) {
          final progress = snapshot.data;
          
          if (progress != null) {
             if (progress.type == SpeedTestType.download) {
               _downloadRate = progress.speed;
             } else if (progress.type == SpeedTestType.upload) {
               _uploadRate = progress.speed;
             } else if (progress.type == SpeedTestType.ping) {
               _ping = progress.speed;
             }
          }

          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(25.0),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  _buildSpeedGauge(primaryColor, progress),
                  const SizedBox(height: 40),
                  // Triple Results
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildResultCard('PING', _ping.toStringAsFixed(0), 'ms', Icons.timer_rounded, Colors.orange),
                      _buildResultCard('DOWNLOAD', _downloadRate.toStringAsFixed(1), 'Mbps', Icons.arrow_downward_rounded, Colors.blue),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: _buildResultCard('UPLOAD', _uploadRate.toStringAsFixed(1), 'Mbps', Icons.arrow_upward_rounded, Colors.green, fullWidth: true),
                  ),
                  const SizedBox(height: 40),
                  _buildActionButton(primaryColor, speedTestState),
                  const SizedBox(height: 30),
                  _buildInfoCard(primaryColor),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSpeedGauge(Color primaryColor, ProgressData? progress) {
    double displayValue = 0;
    String unit = 'Mbps';
    
    if (progress != null) {
      displayValue = progress.speed;
      if (progress.type == SpeedTestType.ping) unit = 'ms';
    } else {
      displayValue = _downloadRate > 0 ? _downloadRate : 0;
    }

    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: primaryColor.withValues(alpha: 0.1), width: 12),
        boxShadow: [
          BoxShadow(color: primaryColor.withValues(alpha: 0.05), blurRadius: 30, spreadRadius: 5),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              displayValue.toStringAsFixed(displayValue >= 100 ? 0 : 1),
              style: GoogleFonts.jetBrainsMono(
                fontSize: 54,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
            Text(
              unit,
              style: const TextStyle(color: Colors.grey, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (progress != null)
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: SizedBox(
                  width: 80,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(String label, String value, String unit, IconData icon, Color color, {bool fullWidth = false}) {
    return Container(
      width: fullWidth ? double.infinity : (MediaQuery.of(context).size.width - 70) / 2,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: color.withValues(alpha: 0.1), width: 1),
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
              Text(
                (value == '0' || value == '0.0') && _isTesting ? '...' : value, 
                style: GoogleFonts.jetBrainsMono(fontSize: 24, fontWeight: FontWeight.bold)
              ),
              const SizedBox(width: 4),
              Text(unit, style: const TextStyle(fontSize: 10, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(Color primaryColor, SpeedTestProviderState speedTestState) {
    return SizedBox(
      width: double.infinity,
      height: 65,
      child: ElevatedButton(
        onPressed: () {
          setState(() {
            _isTesting = true;
            _downloadRate = 0;
            _uploadRate = 0;
            _ping = 0;
          });
          speedTestState.startTest();
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 0,
        ),
        child: const Text(
          'START SPEED AUDIT',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2),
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
