import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';

class DeviceConnection {
  final String name;
  String macAddress;
  final String serviceUuid;
  final String characteristicUuid;

  BluetoothDevice? device;
  BluetoothConnectionState connectionState =
      BluetoothConnectionState.disconnected;
  StreamSubscription<BluetoothConnectionState>? connectionStateSubscription;
  StreamSubscription<List<int>>? characteristicSubscription;
  String receivedData = 'No data';
  List<double> voltages = List.filled(8, 0.0);
  List<double> baselineVoltages = List.filled(8, 0.0);
  List<double> rawWeights = List.filled(8, 0.0);
  List<double> baselineWeights = List.filled(8, 0.0);
  List<double> weights = List.filled(8, 0.0);
  bool isConnecting = false;

  DeviceConnection({
    required this.name,
    required this.macAddress,
    required this.serviceUuid,
    required this.characteristicUuid,
  });

  void calibrate() {
    for (int i = 0; i < 8; i++) {
      baselineVoltages[i] = voltages[i];
      baselineWeights[i] = rawWeights[i];
    }
  }

  void dispose() {
    connectionStateSubscription?.cancel();
    characteristicSubscription?.cancel();
  }
}

/// Global service to share device connections across pages
class ConnectionService extends ChangeNotifier {
  static final ConnectionService _instance = ConnectionService._internal();

  factory ConnectionService() {
    return _instance;
  }

  ConnectionService._internal() {
    _init();
  }

  final DeviceConnection rightInsole = DeviceConnection(
    name: 'Right Insole',
    macAddress: 'A8:42:E3:C8:51:1A',
    serviceUuid: '4fafc201-1fb5-459e-8fcc-c5c9c331914b',
    characteristicUuid: 'beb5483e-36e1-4688-b7f5-ea07361b26a8',
  );

  final DeviceConnection leftInsole = DeviceConnection(
    name: 'Left Insole',
    macAddress: '00:4B:12:35:0D:56',
    serviceUuid: '4fafc201-1fb5-459e-8fcc-c5c9c331914b',
    characteristicUuid: 'beb5483e-36e1-4688-b7f5-ea07361b26a8',
  );

  static const double ADS_RESOLUTION = 32767.0;
  static const double GAIN_VOLTAGE = 2048.0;
  static const double smoothingFactor = 0.2; // EMA smoothing factor (0.1 to 0.3)

  void _init() {
    FlutterBluePlus.adapterState.listen((state) {
      notifyListeners();
    });
  }

  void calibrateAll() {
    leftInsole.calibrate();
    rightInsole.calibrate();
    notifyListeners();
  }

  Future<bool> checkPermissions() async {
    final bluetoothStatus = await Permission.bluetooth.request();
    final bluetoothScanStatus = await Permission.bluetoothScan.request();
    final bluetoothConnectStatus = await Permission.bluetoothConnect.request();
    final locationStatus = await Permission.locationWhenInUse.request();

    return bluetoothStatus.isGranted &&
        bluetoothScanStatus.isGranted &&
        bluetoothConnectStatus.isGranted &&
        locationStatus.isGranted;
  }

  bool _isScanning = false;
  final Set<String> _pendingMacAddresses = {};

  Future<void> scanAndConnectBoth() async {
    if (leftInsole.isConnecting || rightInsole.isConnecting) return;

    leftInsole.isConnecting = true;
    rightInsole.isConnecting = true;
    leftInsole.receivedData = 'Preparing connection...';
    rightInsole.receivedData = 'Preparing connection...';
    notifyListeners();

    // Ensure Bluetooth adapter is on
    try {
      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        leftInsole.receivedData = 'Turning on Bluetooth...';
        rightInsole.receivedData = 'Turning on Bluetooth...';
        notifyListeners();
        await FlutterBluePlus.turnOn();
        await FlutterBluePlus.adapterState
            .firstWhere(
              (s) => s == BluetoothAdapterState.on,
              orElse: () => BluetoothAdapterState.off,
            )
            .timeout(const Duration(seconds: 10));
      }
    } catch (e) {
      leftInsole.isConnecting = false;
      rightInsole.isConnecting = false;
      leftInsole.receivedData = 'Bluetooth unavailable: $e';
      rightInsole.receivedData = 'Bluetooth unavailable: $e';
      notifyListeners();
      return;
    }

    // Location service check for Android
    if (await Geolocator.isLocationServiceEnabled() == false) {
      leftInsole.isConnecting = false;
      rightInsole.isConnecting = false;
      leftInsole.receivedData = 'Location services disabled.';
      rightInsole.receivedData = 'Location services disabled.';
      notifyListeners();
      return;
    }

    _pendingMacAddresses.add(leftInsole.macAddress.toUpperCase());
    _pendingMacAddresses.add(rightInsole.macAddress.toUpperCase());
    leftInsole.receivedData = 'Scanning...';
    rightInsole.receivedData = 'Scanning...';
    notifyListeners();

    try {
      _isScanning = true;
      // Start the scan
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 20));

      StreamSubscription scanSubscription = FlutterBluePlus.scanResults.listen((
        results,
      ) async {
        for (ScanResult r in results) {
          String mac = r.device.remoteId.str.toUpperCase();
          if (_pendingMacAddresses.contains(mac)) {
            _pendingMacAddresses.remove(mac);

            DeviceConnection targetInsole =
                (mac == leftInsole.macAddress.toUpperCase())
                    ? leftInsole
                    : rightInsole;

            if (targetInsole.isConnecting && targetInsole.device == null) {
              targetInsole.device = r.device;
              targetInsole.receivedData = 'Device found! Connecting...';
              notifyListeners();

              if (_pendingMacAddresses.isEmpty) {
                await FlutterBluePlus.stopScan();
              }

              await _connectToDevice(targetInsole);
            }
          }
        }
      });

      // Wait for the scan to finish
      await FlutterBluePlus.isScanning.firstWhere((scanning) => !scanning);
      await scanSubscription.cancel();
      _isScanning = false;

      // Check for timeouts
      if (leftInsole.device == null && leftInsole.isConnecting) {
        leftInsole.isConnecting = false;
        leftInsole.receivedData = 'Left insole not found.';
        _pendingMacAddresses.remove(leftInsole.macAddress.toUpperCase());
      }
      if (rightInsole.device == null && rightInsole.isConnecting) {
        rightInsole.isConnecting = false;
        rightInsole.receivedData = 'Right insole not found.';
        _pendingMacAddresses.remove(rightInsole.macAddress.toUpperCase());
      }
      notifyListeners();
    } catch (e) {
      _isScanning = false;
      leftInsole.isConnecting = false;
      rightInsole.isConnecting = false;
      leftInsole.receivedData = 'Scan failed: $e';
      rightInsole.receivedData = 'Scan failed: $e';
      _pendingMacAddresses.clear();
      notifyListeners();
    }
  }

  Future<void> scanAndConnect(DeviceConnection insole) async {
    if (insole.isConnecting) return;

    insole.isConnecting = true;
    insole.receivedData = 'Preparing connection...';
    notifyListeners();

    // Ensure Bluetooth adapter is on
    try {
      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        insole.receivedData = 'Turning on Bluetooth...';
        notifyListeners();
        await FlutterBluePlus.turnOn();
        await FlutterBluePlus.adapterState
            .firstWhere(
              (s) => s == BluetoothAdapterState.on,
              orElse: () => BluetoothAdapterState.off,
            )
            .timeout(const Duration(seconds: 10));
      }
    } catch (e) {
      insole.isConnecting = false;
      insole.receivedData = 'Bluetooth unavailable: $e';
      notifyListeners();
      return;
    }

    // Location service check for Android
    if (await Geolocator.isLocationServiceEnabled() == false) {
      insole.isConnecting = false;
      insole.receivedData = 'Location services disabled. Please enable them.';
      notifyListeners();
      return;
    }

    _pendingMacAddresses.add(insole.macAddress.toUpperCase());
    insole.receivedData = 'Scanning for ${insole.name}...';
    notifyListeners();

    if (_isScanning) {
      // Already scanning, just wait for the device to be found by the existing scan
      _waitForDevice(insole);
      return;
    }

    try {
      _isScanning = true;
      bool anyDeviceFound = false;

      // Start the scan
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 20));

      StreamSubscription scanSubscription = FlutterBluePlus.scanResults.listen((
        results,
      ) async {
        for (ScanResult r in results) {
          String mac = r.device.remoteId.str.toUpperCase();
          if (_pendingMacAddresses.contains(mac)) {
            _pendingMacAddresses.remove(mac);

            // Find which insole this is
            DeviceConnection targetInsole =
                (mac == leftInsole.macAddress.toUpperCase())
                ? leftInsole
                : rightInsole;

            if (targetInsole.isConnecting && targetInsole.device == null) {
              anyDeviceFound = true;
              targetInsole.device = r.device;
              targetInsole.receivedData = 'Device found! Connecting...';
              notifyListeners();

              // We don't stop the scan immediately if there are other pending addresses
              if (_pendingMacAddresses.isEmpty) {
                await FlutterBluePlus.stopScan();
              }

              await _connectToDevice(targetInsole);
            }
          }
        }
      });

      // Wait for the scan to finish (timeout or manual stop)
      await FlutterBluePlus.isScanning.firstWhere((scanning) => !scanning);
      await scanSubscription.cancel();
      _isScanning = false;

      // Check if our insole was found
      if (insole.device == null && insole.isConnecting) {
        insole.isConnecting = false;
        insole.receivedData = 'Device not found: ${insole.macAddress}';
        _pendingMacAddresses.remove(insole.macAddress.toUpperCase());
        notifyListeners();
      }
    } catch (e) {
      _isScanning = false;
      insole.isConnecting = false;
      insole.receivedData = 'Scan failed: $e';
      _pendingMacAddresses.remove(insole.macAddress.toUpperCase());
      notifyListeners();
    }
  }

  Future<void> _waitForDevice(DeviceConnection insole) async {
    // This helper just waits up to 20 seconds for the device to be populated by the main scan loop
    int attempts = 0;
    while (insole.device == null && insole.isConnecting && attempts < 40) {
      await Future.delayed(const Duration(milliseconds: 500));
      attempts++;
    }

    if (insole.device == null && insole.isConnecting) {
      insole.isConnecting = false;
      insole.receivedData = 'Discovery timeout: ${insole.macAddress}';
      _pendingMacAddresses.remove(insole.macAddress.toUpperCase());
      notifyListeners();
    }
  }

  Future<void> _connectToDevice(DeviceConnection insole) async {
    if (insole.device == null) {
      insole.isConnecting = false;
      insole.receivedData = 'Device reference is null. Scan again.';
      notifyListeners();
      return;
    }

    insole.connectionStateSubscription?.cancel();
    insole.connectionStateSubscription = insole.device!.connectionState.listen((
      state,
    ) async {
      insole.connectionState = state;

      if (state == BluetoothConnectionState.connected) {
        insole.isConnecting = false;
        insole.receivedData = 'Connected! Discovering services...';
        notifyListeners();
        await _discoverServices(insole);
      } else if (state == BluetoothConnectionState.disconnected) {
        if (insole.isConnecting) {
          insole.receivedData = 'Disconnected. Retrying...';
        } else {
          insole.receivedData = 'Disconnected from ${insole.name}';
        }
        notifyListeners();
      }
    });

    try {
      insole.receivedData = 'Connecting to ${insole.name}...';
      notifyListeners();

      await insole.device!
          .connect(autoConnect: false)
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw TimeoutException('Connection timeout after 15 seconds');
            },
          );
    } on TimeoutException {
      insole.isConnecting = false;
      insole.receivedData = 'Connection timeout. Device not responding.';
      notifyListeners();
      insole.device?.disconnect();
    } catch (e) {
      insole.isConnecting = false;
      insole.receivedData = 'Connection error: $e';
      notifyListeners();
    }
  }

  Future<void> _discoverServices(DeviceConnection insole) async {
    if (insole.device == null ||
        insole.connectionState != BluetoothConnectionState.connected) {
      insole.receivedData = 'Device disconnected before service discovery';
      notifyListeners();
      return;
    }

    try {
      insole.receivedData = 'Discovering services...';
      notifyListeners();

      List<BluetoothService> services = await insole.device!
          .discoverServices()
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw TimeoutException('Service discovery timeout');
            },
          );

      bool serviceFound = false;
      for (BluetoothService service in services) {
        if (service.uuid.str.toLowerCase() ==
            insole.serviceUuid.toLowerCase()) {
          for (BluetoothCharacteristic characteristic
              in service.characteristics) {
            if (characteristic.uuid.str.toLowerCase() ==
                insole.characteristicUuid.toLowerCase()) {
              serviceFound = true;

              if (characteristic.properties.notify) {
                insole.receivedData = 'Setting up notifications...';
                notifyListeners();

                await characteristic.setNotifyValue(true);
                insole.characteristicSubscription?.cancel();
                insole.characteristicSubscription = characteristic
                    .onValueReceived
                    .listen((value) {
                      insole.receivedData = _processReceivedData(insole, value);
                      notifyListeners();
                    });

                insole.receivedData = 'Ready - Waiting for data...';
                notifyListeners();
              } else if (characteristic.properties.read) {
                insole.receivedData = 'Reading characteristic...';
                notifyListeners();

                List<int> value = await characteristic.read();
                insole.receivedData = _processReceivedData(insole, value);
                notifyListeners();
              }
              return;
            }
          }
        }
      }

      if (!serviceFound) {
        insole.receivedData =
            'Service or characteristic not found.\nService UUID: ${insole.serviceUuid}\nCharacteristic UUID: ${insole.characteristicUuid}';
        notifyListeners();
      }
    } on TimeoutException catch (e) {
      insole.receivedData = 'Service discovery timeout: $e';
      notifyListeners();
      insole.device?.disconnect();
    } catch (e) {
      insole.receivedData = 'Service discovery error: $e';
      notifyListeners();
    }
  }

  String _processReceivedData(DeviceConnection insole, List<int> data) {
    if (data.length < 17) {
      return 'Incomplete data: ${data.length} bytes. Expected 17.';
    }

    final side = String.fromCharCode(data[0]);
    final bool isRight = side.toUpperCase() == 'R';
    final StringBuffer buffer = StringBuffer();
    buffer.writeln('Side: $side');

    List<double> currentVoltages = [];
    List<double> currentRawWeights = [];
    List<double> currentWeights = [];

    for (int i = 0; i < 8; i++) {
      int msb = data[1 + i * 2];
      int lsb = data[2 + i * 2];
      int adcVal = (msb << 8) | lsb;

      if (adcVal > 32767) {
        adcVal -= 65536;
      }

      double rawVmv = (adcVal / ADS_RESOLUTION) * GAIN_VOLTAGE;

      // Apply EMA filter: St = alpha * Yt + (1 - alpha) * St-1
      // If previous value is 0, initialize with current raw value to avoid slow ramp-up
      double vMv = insole.voltages[i] == 0
          ? rawVmv
          : (smoothingFactor * rawVmv) +
              ((1 - smoothingFactor) * insole.voltages[i]);

      currentVoltages.add(vMv);

      // Calculate Raw Weight using the provided equations: y = mx + c
      // x is the current voltage (vMv)
      double rawWeight = 0.0;

      if (isRight) {
        // RIGHT INSOLE Equations (R1-R8)
        switch (i) {
          case 0: rawWeight = 0.953 * vMv - 14.76; break; // R1
          case 1: rawWeight = 0.953 * vMv - 14.76; break; // R2
          case 2: rawWeight = 1.254 * vMv + 299.19; break; // R3
          case 3: rawWeight = 0.672 * vMv + 111.66; break; // R4
          case 4: rawWeight = 2.266 * vMv + 297.37; break; // R5
          case 5: rawWeight = 0.903 * vMv + 295.57; break; // R6
          case 6: rawWeight = 1.043 * vMv + 302.34; break; // R7
          case 7: rawWeight = 0.953 * vMv - 14.76; break; // R8
          default: rawWeight = 0.0;
        }
      } else {
        // LEFT INSOLE Equations (L1-L8)
        switch (i) {
          case 0: rawWeight = 0.767 * vMv - 230.79; break; // L1
          case 1: rawWeight = 1.466 * vMv - 444.05; break; // L2
          case 2: rawWeight = 0.825 * vMv - 249.02; break; // L3
          case 3: rawWeight = 0.515 * vMv - 154.15; break; // L4
          case 4: rawWeight = 0.706 * vMv - 209.66; break; // L5
          case 5: rawWeight = 0.538 * vMv - 160.93; break; // L6
          case 6: rawWeight = 0.618 * vMv - 186.77; break; // L7
          case 7: rawWeight = 0.767 * vMv - 230.79; break; // L8
          default: rawWeight = 0.0;
        }
      }

      currentRawWeights.add(rawWeight);

      // Calculate Calibrated Weight: Raw Weight - Baseline Weight
      double calibratedWeight = rawWeight - insole.baselineWeights[i];

      // Ensure calibrated weight is not negative
      if (calibratedWeight < 0) calibratedWeight = 0;
      currentWeights.add(calibratedWeight);

      buffer.writeln(
        'S${i + 1}: ${vMv.toStringAsFixed(1)}mV | ${calibratedWeight.toStringAsFixed(2)}kg',
      );
    }

    insole.voltages = currentVoltages;
    insole.rawWeights = currentRawWeights;
    insole.weights = currentWeights;

    return buffer.toString();
  }

  @override
  void dispose() {
    leftInsole.dispose();
    rightInsole.dispose();
    super.dispose();
  }
}
