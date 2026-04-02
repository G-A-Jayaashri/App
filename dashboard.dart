import 'package:flutter/material.dart';
import 'package:smart_insole/dual_connect_page.dart';
import 'package:smart_insole/services/profile.dart';
import 'package:smart_insole/services/settings.dart';
import 'package:smart_insole/services/static_test.dart';
import 'package:smart_insole/pages/dynamic_test.dart';
import 'package:smart_insole/services/connection_service.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int _selectedNavIndex = 1; // 1 = Activity/Dashboard (current page)
  double _batteryPercentage = 75.0; // Mock battery percentage
  final ConnectionService _connectionService = ConnectionService();

  @override
  void initState() {
    super.initState();
    _connectionService.addListener(_updateState);
    _calculateBatteryPercentage();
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

  /// Calculate battery percentage from 3.3V pin reference
  /// Assuming Li-ion battery voltage range: 3.0V (0%) to 4.2V (100%)
  /// If 3.3V is the ADC reference, map readings accordingly
  void _calculateBatteryPercentage() {
    // Mock voltage reading from 3.3V pin (in millivolts)
    double voltageReading = 4050; // Example: 4.05V (about 75% charge)
    double minVoltage = 3000; // 3.0V = 0%
    double maxVoltage = 4200; // 4.2V = 100%

    double percentage =
        ((voltageReading - minVoltage) / (maxVoltage - minVoltage)) * 100;
    percentage = percentage.clamp(0, 100); // Ensure between 0-100

    setState(() {
      _batteryPercentage = percentage;
    });
  }

  void _navigateTo(int index) {
    setState(() {
      _selectedNavIndex = index;
    });

    switch (index) {
      case 0:
        // Home - Navigate to DualConnectPage
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const DualConnectPage()),
        );
        break;
      case 1:
        // Activity - Stay on current page (Dashboard)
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

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Color _getBatteryColor() {
    if (_batteryPercentage > 50) {
      return Colors.green;
    } else if (_batteryPercentage > 20) {
      return Colors.orange;
    } else {
      return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    bool leftConnected = _connectionService.leftInsole.connectionState ==
        BluetoothConnectionState.connected;
    bool rightConnected = _connectionService.rightInsole.connectionState ==
        BluetoothConnectionState.connected;

    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        title: const Text(
          'Dashboard',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.blue,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.blue.shade50,
        foregroundColor: Colors.blue,
        actions: [
          // Connection Status Icons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              children: [
                Icon(
                  Icons.bluetooth,
                  color: leftConnected ? Colors.blue : Colors.grey,
                  size: 20,
                ),
                Icon(
                  Icons.bluetooth,
                  color: rightConnected ? Colors.blue : Colors.grey,
                  size: 20,
                ),
              ],
            ),
          ),
          // Battery Indicator
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Center(
              child: Row(
                children: [
                  Icon(Icons.battery_full, color: _getBatteryColor()),
                  const SizedBox(width: 8),
                  Text(
                    '${_batteryPercentage.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _getBatteryColor(),
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  // Status Card
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'System Status',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Battery'),
                                  Text(
                                    '${_batteryPercentage.toStringAsFixed(1)}%',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: _getBatteryColor(),
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.battery_std,
                                size: 48,
                                color: _getBatteryColor(),
                              ),
                            ],
                          ),
                          const Divider(height: 32),
                          _buildConnectionStatusRow(
                            'Left Insole',
                            leftConnected,
                          ),
                          const SizedBox(height: 8),
                          _buildConnectionStatusRow(
                            'Right Insole',
                            rightConnected,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Test Buttons
                  const Text(
                    'Run Tests',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                        child: _buildTestButton(
                          label: 'Static Test',
                          icon: Icons.square,
                          color: Colors.indigo,
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const StaticTestPage(),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildTestButton(
                          label: 'Dynamic Test',
                          icon: Icons.trending_up,
                          color: Colors.deepOrange,
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const DynamicTestPage(),
                              ),
                            );
                          },
                        ),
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
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: _selectedNavIndex,
              onTap: _navigateTo,
              type: BottomNavigationBarType.fixed,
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

  Widget _buildConnectionStatusRow(String label, bool isConnected) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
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
            Text(
              isConnected ? 'Connected' : 'Disconnected',
              style: TextStyle(
                color: isConnected ? Colors.green : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTestButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 4,
      ),
      child: Column(
        children: [
          Icon(icon, size: 32),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
