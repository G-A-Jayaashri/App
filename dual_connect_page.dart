import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:smart_insole/services/auth_service.dart';
import 'package:smart_insole/login.dart';
import 'package:smart_insole/services/dashboard.dart';
import 'package:smart_insole/services/profile.dart';
import 'package:smart_insole/services/settings.dart';
import 'package:smart_insole/services/connection_service.dart';

class DualConnectPage extends StatefulWidget {
  const DualConnectPage({super.key});

  @override
  State<DualConnectPage> createState() => _DualConnectPageState();
}

class _DualConnectPageState extends State<DualConnectPage>
    with TickerProviderStateMixin {
  int _selectedNavIndex = 0; // 0 = Home (current page)
  late TextEditingController _rightMacController;
  late TextEditingController _leftMacController;
  final ConnectionService _connectionService = ConnectionService();

  @override
  void dispose() {
    _rightMacController.dispose();
    _leftMacController.dispose();
    _connectionService.removeListener(_updateState);
    super.dispose();
  }

  void _updateState() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _connectionService.addListener(_updateState);
    _rightMacController = TextEditingController(
      text: _connectionService.rightInsole.macAddress,
    );
    _leftMacController = TextEditingController(
      text: _connectionService.leftInsole.macAddress,
    );
  }

  Future<void> _checkPermissionsAndConnect(DeviceConnection insole) async {
    bool granted = await _connectionService.checkPermissions();
    if (granted) {
      _connectionService.scanAndConnect(insole);
    } else {
      _showSnackBar('Permissions denied. Cannot connect to BLE device.');
    }
  }

  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _navigateTo(int index) {
    setState(() {
      _selectedNavIndex = index;
    });

    switch (index) {
      case 0:
        // Home - Stay on current page
        break;
      case 1:
        // Activity - Navigate to Dashboard
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const Dashboard()),
        );
        break;
      case 2:
        // Profile - Navigate to ProfilePage
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const ProfilePage()),
        );
        break;
      case 3:
        // Settings - Navigate to SettingsPage
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const SettingsPage()),
        );
        break;
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    await AuthService.logout();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Insole Connect',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.blue,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _handleLogout(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                children: [
                  // Scan & Connect Both Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _connectionService.scanAndConnectBoth();
                      },
                      icon: const Icon(Icons.bluetooth_searching, color: Colors.white),
                      label: const Text(
                        'Scan & Connect Both Insoles',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Zero Calibration Section
                  _buildCalibrationCard(),
                  const SizedBox(height: 24),

                  // MAC Address Input Section
                  _buildSectionTitle('Device Configuration'),
                  const SizedBox(height: 16),

                  // Left Insole Configuration
                  _buildInsoleConfigCard(
                    insole: _connectionService.leftInsole,
                    macController: _leftMacController,
                    isLeft: true,
                  ),
                  const SizedBox(height: 16),

                  // Right Insole Configuration
                  _buildInsoleConfigCard(
                    insole: _connectionService.rightInsole,
                    macController: _rightMacController,
                    isLeft: false,
                  ),
                  const SizedBox(height: 40),

                  // Status Section Title
                  _buildSectionTitle('Device Status'),
                  const SizedBox(height: 16),

                  // Left & Right Insole Status Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatusCard(_connectionService.leftInsole),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatusCard(_connectionService.rightInsole),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Bottom Navigation Bar
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Colors.grey.shade200, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: _selectedNavIndex,
              onTap: _navigateTo,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: Colors.blue,
              unselectedItemColor: Colors.grey,
              backgroundColor: Colors.white,
              elevation: 0,
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
                BottomNavigationBarItem(
                  icon: Icon(Icons.show_chart),
                  label: 'Activity',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person),
                  label: 'Profile',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.settings),
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalibrationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.shade200, width: 1),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Warning: Zero calibration must be done BEFORE putting on the shoe.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                _connectionService.calibrateAll();
                _showSnackBar('Zero calibration completed.');
              },
              icon: const Icon(Icons.exposure_zero, color: Colors.white),
              label: const Text(
                'Zero Calibration',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildInsoleConfigCard({
    required DeviceConnection insole,
    required TextEditingController macController,
    required bool isLeft,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Device Name
          Text(
            insole.name,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.blue.shade600,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 12),

          // MAC Address Input
          TextField(
            controller: macController,
            decoration: InputDecoration(
              labelText: 'MAC Address',
              hintText: '00:1A:2B:3C:4D:5E',
              prefixIcon: const Icon(Icons.developer_board),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.blue, width: 2),
              ),
            ),
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),

          // Connect Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                // Update the insole MAC address
                insole.macAddress = macController.text;
                // Connect to the insole
                _checkPermissionsAndConnect(insole);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                insole.isConnecting ? 'Connecting...' : 'Connect',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(DeviceConnection insole) {
    bool isConnected =
        insole.connectionState == BluetoothConnectionState.connected;
    double battery = 85; // Mock battery percentage
    double signal = 95; // Mock signal strength

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Device Name
          Text(
            insole.name.split(' ')[0],
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade800,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 12),

          // Status Indicator
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isConnected ? Colors.green : Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isConnected ? 'Connected' : 'Disconnected',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isConnected ? Colors.green : Colors.grey,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Connection Log / Status Text
          Text(
            insole.receivedData,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade600,
              fontStyle: FontStyle.italic,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),

          // Battery
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.battery_full,
                    size: 16,
                    color: _getBatteryColor(battery),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${battery.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
              // Signal
              Row(
                children: [
                  Icon(Icons.signal_cellular_alt, size: 16, color: Colors.blue),
                  const SizedBox(width: 6),
                  Text(
                    '${signal.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getBatteryColor(double percentage) {
    if (percentage > 50) return Colors.green;
    if (percentage > 20) return Colors.orange;
    return Colors.red;
  }
}
