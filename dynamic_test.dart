import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:excel/excel.dart' as excel;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_insole/services/connection_service.dart';

// --- MODEL ---
class DailyWeightLog {
  final String date;
  final double averageWeight;

  DailyWeightLog({required this.date, required this.averageWeight});

  Map<String, dynamic> toJson() => {
    'date': date,
    'averageWeight': averageWeight,
  };

  factory DailyWeightLog.fromJson(Map<String, dynamic> json) =>
      DailyWeightLog(date: json['date'], averageWeight: json['averageWeight']);
}

class WeightSample {
  final double time;
  final double leftWeight;
  final double rightWeight;
  final double totalWeight;

  WeightSample({
    required this.time,
    required this.leftWeight,
    required this.rightWeight,
    required this.totalWeight,
  });
}

// --- PAGE ---
class DynamicTestPage extends StatefulWidget {
  const DynamicTestPage({super.key});

  @override
  State<DynamicTestPage> createState() => _DynamicTestPageState();
}

class _DynamicTestPageState extends State<DynamicTestPage> {
  // Live weight data for the charts (Time vs Weight)
  final List<FlSpot> _leftLiveWeightSpots = [];
  final List<FlSpot> _rightLiveWeightSpots = [];
  double _currentTime = 0.0;
  double _currentLeftWeight = 0.0;
  double _currentRightWeight = 0.0;
  double _peakWeight = 0.0;

  // Logging
  bool _isLogging = false;
  final List<WeightSample> _logData = [];

  // Daily statistics
  final List<double> _allWeightsToday = [];
  double _todayAverage = 0.0;
  List<DailyWeightLog> _dailyLogs = [];

  // Connection Service
  final ConnectionService _connectionService = ConnectionService();
  final Stopwatch _stopwatch = Stopwatch();

  // Storage
  static const String _storageKey = 'daily_weight_logs';

  @override
  void initState() {
    super.initState();
    _loadDailyLogs();
    _stopwatch.start();
    _connectionService.addListener(_onConnectionChanged);
  }

  @override
  void dispose() {
    _connectionService.removeListener(_onConnectionChanged);
    _stopwatch.stop();
    _saveTodayAverage(); // Final save on exit
    super.dispose();
  }

  // --- REAL-TIME DATA HANDLING ---
  void _onConnectionChanged() {
    if (!mounted) return;

    double leftWeight = _connectionService.leftInsole.weights.reduce((a, b) => a + b);
    double rightWeight = _connectionService.rightInsole.weights.reduce((a, b) => a + b);
    double totalWeight = leftWeight + rightWeight;

    _processNewData(leftWeight, rightWeight);
  }

  void _processNewData(double leftWeight, double rightWeight) {
    setState(() {
      _currentTime = _stopwatch.elapsedMilliseconds / 1000.0;
      _currentLeftWeight = leftWeight;
      _currentRightWeight = rightWeight;
      double totalWeight = leftWeight + rightWeight;

      if (totalWeight > _peakWeight) {
        _peakWeight = totalWeight;
      }

      // Add to live charts
      _leftLiveWeightSpots.add(FlSpot(_currentTime, leftWeight));
      _rightLiveWeightSpots.add(FlSpot(_currentTime, rightWeight));

      // Limit to last 100 points to keep chart performant
      if (_leftLiveWeightSpots.length > 100) {
        _leftLiveWeightSpots.removeAt(0);
      }
      if (_rightLiveWeightSpots.length > 100) {
        _rightLiveWeightSpots.removeAt(0);
      }

      // Logging
      if (_isLogging) {
        _logData.add(WeightSample(
          time: _currentTime,
          leftWeight: leftWeight,
          rightWeight: rightWeight,
          totalWeight: totalWeight,
        ));
      }

      // Add to daily average calculation (total weight)
      _allWeightsToday.add(totalWeight);
      _todayAverage =
          _allWeightsToday.reduce((a, b) => a + b) / _allWeightsToday.length;
    });

    // Save daily average occasionally
    if (_allWeightsToday.length % 10 == 0) {
      _saveTodayAverage();
    }
  }

  // --- LOGGING HELPERS ---
  void _toggleLogging() {
    if (_isLogging) {
      _stopAndSaveLog();
    } else {
      setState(() {
        _logData.clear();
        _isLogging = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Data logging started")),
      );
    }
  }

  Future<void> _stopAndSaveLog() async {
    setState(() {
      _isLogging = false;
    });

    if (_logData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No data to save")),
      );
      return;
    }

    try {
      final excelDoc = excel.Excel.createExcel();
      excel.Sheet sheetObject = excelDoc['Weight Log'];
      excelDoc.delete('Sheet1'); // Remove default sheet

      // Add Header
      sheetObject.appendRow([
        excel.TextCellValue('Time (s)'),
        excel.TextCellValue('Left Weight (kg)'),
        excel.TextCellValue('Right Weight (kg)'),
        excel.TextCellValue('Total Weight (kg)'),
      ]);

      // Add Data
      for (var sample in _logData) {
        sheetObject.appendRow([
          excel.DoubleCellValue(sample.time),
          excel.DoubleCellValue(sample.leftWeight),
          excel.DoubleCellValue(sample.rightWeight),
          excel.DoubleCellValue(sample.totalWeight),
        ]);
      }

      // Save file
      final directory = await getApplicationDocumentsDirectory();
      final String timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final String filePath = '${directory.path}/weight_log_$timestamp.xlsx';
      
      final fileBytes = excelDoc.encode();
      if (fileBytes != null) {
        File(filePath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(fileBytes);
        
        // Save the file path to shared preferences for the settings page to find
        await _saveLogFilePath(filePath);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Log saved to $filePath"),
              action: SnackBarAction(
                label: "Share",
                onPressed: () => Share.shareXFiles([XFile(filePath)]),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to save log: $e")),
        );
      }
    }
  }

  Future<void> _saveLogFilePath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> logs = prefs.getStringList('exported_logs') ?? [];
    logs.add(path);
    // Keep only last 10 logs
    if (logs.length > 10) logs.removeAt(0);
    await prefs.setStringList('exported_logs', logs);
  }

  // --- STORAGE HELPERS ---
  Future<void> _loadDailyLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final String? logsJson = prefs.getString(_storageKey);

    if (logsJson != null) {
      final List<dynamic> decoded = jsonDecode(logsJson);
      setState(() {
        _dailyLogs = decoded
            .map((item) => DailyWeightLog.fromJson(item))
            .toList();
      });
    } else {
      setState(() {
        _dailyLogs = [];
      });
    }
  }

  Future<void> _saveTodayAverage() async {
    if (_allWeightsToday.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    String todayDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

    List<DailyWeightLog> updatedLogs = List.from(_dailyLogs);
    int index = updatedLogs.indexWhere((log) => log.date == todayDate);

    if (index != -1) {
      updatedLogs[index] = DailyWeightLog(
        date: todayDate,
        averageWeight: _todayAverage,
      );
    } else {
      updatedLogs.add(
        DailyWeightLog(date: todayDate, averageWeight: _todayAverage),
      );
    }

    if (updatedLogs.length > 30) {
      updatedLogs.removeAt(0);
    }

    await prefs.setString(
      _storageKey,
      jsonEncode(updatedLogs.map((e) => e.toJson()).toList()),
    );

    if (mounted) {
      setState(() {
        _dailyLogs = updatedLogs;
      });
    }
  }

  // --- UI BUILDERS ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text("Dynamic Test - Weight Monitoring"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.blueAccent,
        elevation: 1,
        actions: [
          IconButton(
            icon: Icon(_isLogging ? Icons.stop_circle : Icons.fiber_manual_record, 
                      color: _isLogging ? Colors.red : Colors.grey),
            onPressed: _toggleLogging,
            tooltip: _isLogging ? "Stop Logging" : "Start Logging",
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildQuickStats(),
            const SizedBox(height: 24),
            _buildLegChartCard("Left Leg", _currentLeftWeight, _leftLiveWeightSpots, Colors.blueAccent),
            const SizedBox(height: 24),
            _buildLegChartCard("Right Leg", _currentRightWeight, _rightLiveWeightSpots, Colors.orangeAccent),
            const SizedBox(height: 24),
            _buildProgressChartCard(),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickStats() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            "Total Weight",
            "${(_currentLeftWeight + _currentRightWeight).toStringAsFixed(1)} kg",
            Icons.speed,
            Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            "Today's Avg",
            "${_todayAverage.toStringAsFixed(1)} kg",
            Icons.analytics,
            Colors.green,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            "Peak Weight",
            "${_peakWeight.toStringAsFixed(1)} kg",
            Icons.trending_up,
            Colors.orange,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildLegChartCard(String title, double currentWeight, List<FlSpot> spots, Color color) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "$title Weight vs Time",
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                if (_isLogging)
                   const Icon(Icons.fiber_manual_record, color: Colors.red, size: 12),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              "Total Weight from $title: ${currentWeight.toStringAsFixed(2)} kg",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: true,
                    getDrawingHorizontalLine: (value) => FlLine(color: Colors.grey.withOpacity(0.2), strokeWidth: 1),
                    getDrawingVerticalLine: (value) => FlLine(color: Colors.grey.withOpacity(0.2), strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (value, meta) => Text(value.toInt().toString(), style: const TextStyle(fontSize: 10)),
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) => Text(value.toInt().toString(), style: const TextStyle(fontSize: 10)),
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: true, border: Border.all(color: Colors.grey.withOpacity(0.2))),
                  minX: spots.isEmpty ? 0 : spots.first.x,
                  maxX: spots.isEmpty ? 10 : spots.last.x,
                  minY: 0,
                  maxY: 100,
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: color,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: true, color: color.withOpacity(0.1)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressChartCard() {
    List<FlSpot> progressSpots = [];
    for (int i = 0; i < _dailyLogs.length; i++) {
      progressSpots.add(FlSpot(i.toDouble(), _dailyLogs[i].averageWeight));
    }

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Daily Average Weight (Log)",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(show: true, drawVerticalLine: false),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) {
                          int index = value.toInt();
                          if (index >= 0 && index < _dailyLogs.length) {
                            String dateStr = _dailyLogs[index].date;
                            return Text(dateStr.substring(5), style: const TextStyle(fontSize: 10));
                          }
                          return const Text("");
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) => Text(value.toInt().toString(), style: const TextStyle(fontSize: 10)),
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: progressSpots,
                      isCurved: true,
                      color: Colors.green,
                      barWidth: 4,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(show: false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
