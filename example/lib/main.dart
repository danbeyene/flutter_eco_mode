import 'package:flutter/material.dart';
import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:flutter_eco_mode_example/low_end_device/low_end_device_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: ThemeData(
          appBarTheme: const AppBarTheme(
            elevation: 5,
            shadowColor: Colors.grey,
            backgroundColor: Colors.blueAccent,
            foregroundColor: Colors.white,
            titleTextStyle: TextStyle(fontSize: 25),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              backgroundColor: Colors.blueAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              elevation: 5,
              shadowColor: Colors.grey,
              minimumSize: const Size(250, 50),
              textStyle: const TextStyle(fontSize: 22),
            ),
          ),
        ),
        home: Scaffold(
          appBar: AppBar(
            title: const Text('Flutter Eco Mode Example'),
          ),
          body: const _MyApp(),
        ),
      );
}

class _MyApp extends StatefulWidget {
  const _MyApp();

  @override
  State<_MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<_MyApp> {
  late final FlutterEcoMode plugin;
  int _refreshGeneration = 0;

  @override
  void initState() {
    super.initState();
    plugin = FlutterEcoMode();
    _logEcoModeInfo();
  }

  Future<void> _logEcoModeInfo() async {
    debugPrint('--- FlutterEcoMode API Inspection ---');
    debugPrint(
      'Thresholds -> minScoreLowEndDevice: $minScoreLowEndDevice, '
      'minScoreMidRangeDevice: $minScoreMidRangeDevice',
    );

    final totalMemory = await plugin.getTotalMemory();
    debugPrint('getTotalMemory(): $totalMemory bytes');

    final deviceRange = await plugin.getDeviceRange();
    debugPrint('getDeviceRange(): $deviceRange');
    if (deviceRange != null) {
      debugPrint(
        '  score: ${deviceRange.score}, '
        'range: ${deviceRange.range.name}, '
        'isLowEndDevice: ${deviceRange.isLowEndDevice}',
      );
    }
    debugPrint('-------------------------------------');
  }

  void _refresh() {
    setState(() {
      _refreshGeneration++;
    });
    _logEcoModeInfo();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        children: [
          Expanded(
            child: LowEndDevicePage(
              plugin,
              key: ValueKey<int>(_refreshGeneration),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _refresh,
            child: const Text('Refresh Device Info'),
          ),
        ],
      ),
    );
  }
}
