import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:smart_insole/services/connection_service.dart';

class StaticTestPage extends StatefulWidget {
  const StaticTestPage({super.key});

  @override
  State<StaticTestPage> createState() => _StaticTestPageState();
}

class _StaticTestPageState extends State<StaticTestPage> {
  final ConnectionService _connectionService = ConnectionService();

  @override
  void initState() {
    super.initState();
    _connectionService.addListener(_updateState);
  }

  @override
  void dispose() {
    _connectionService.removeListener(_updateState);
    super.dispose();
  }

  void _updateState() {
    if (mounted) {
      setState(() {});
    }
  }

  bool _isConnected(DeviceConnection? insole) {
    if (insole == null) return false;
    return insole.connectionState == BluetoothConnectionState.connected;
  }

  @override
  Widget build(BuildContext context) {
    final leftInsole = _connectionService.leftInsole;
    final rightInsole = _connectionService.rightInsole;

    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        title: const Text("Static Test - Live Data"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        elevation: 4,
        actions: [
          IconButton(
            icon: const Icon(Icons.exposure_zero),
            onPressed: () {
              _connectionService.calibrateAll();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Zero calibration completed.')),
              );
            },
            tooltip: 'Zero Calibrate',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildInsoleDataCard(leftInsole, "Left Insole", Colors.blue),
                  const SizedBox(height: 24),
                  _buildInsoleDataCard(
                    rightInsole,
                    "Right Insole",
                    Colors.deepOrange,
                  ),
                ],
              ),
            ),
          ),
          // Close Button
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
                label: const Text('Exit Test'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsoleDataCard(
    DeviceConnection insole,
    String title,
    Color accentColor,
  ) {
    bool connected = _isConnected(insole);

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: connected ? Colors.green.shade300 : Colors.grey.shade300,
            width: 2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      color: connected ? Colors.green : Colors.grey,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: connected ? Colors.green.shade100 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      connected ? "LIVE" : "DISCONNECTED",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: connected ? Colors.green.shade700 : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              if (!connected)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 30),
                    child: Column(
                      children: [
                        Icon(Icons.sensors_off, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        const Text(
                          "No live data available.\nPlease connect your insole in the Home page.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    Table(
                      columnWidths: const {
                        0: FlexColumnWidth(1),
                        1: FlexColumnWidth(2),
                        2: FlexColumnWidth(2),
                      },
                      children: [
                        TableRow(
                          children: [
                            _tableHeader("Sensor"),
                            _tableHeader("Voltage"),
                            _tableHeader("Weight"),
                          ],
                        ),
                        for (int i = 0; i < 8; i++)
                          TableRow(
                            children: [
                              _tableCell("S${i + 1}"),
                              _tableCell(
                                "${insole.voltages[i].toStringAsFixed(1)} mV",
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "${insole.weights[i].toStringAsFixed(2)} kg",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    LinearProgressIndicator(
                                      value: (insole.weights[i] / 20.0).clamp(0.0, 1.0),
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                                      minHeight: 4,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.indigo.shade100),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Total Weight:",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.indigo,
                            ),
                          ),
                          Text(
                            "${insole.weights.reduce((a, b) => a + b).toStringAsFixed(2)} kg",
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              color: Colors.indigo,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tableHeader(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade700,
          fontSize: 12,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _tableCell(String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        value,
        style: TextStyle(
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          fontSize: 14,
          color: Colors.black87,
        ),
      ),
    );
  }
}
