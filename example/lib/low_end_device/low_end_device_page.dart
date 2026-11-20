import 'package:flutter/material.dart';
import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:flutter_eco_mode_example/extensions.dart';
import 'package:flutter_eco_mode_example/results.dart';

class LowEndDevicePage extends StatefulWidget {
  final FlutterEcoMode ecoMode;

  const LowEndDevicePage(this.ecoMode, {super.key});

  @override
  State<LowEndDevicePage> createState() => _LowEndDevicePageState();
}

class _LowEndDevicePageState extends State<LowEndDevicePage> {
  late Future<DeviceRange?> deviceRange;
  late Future<int?> totalMemory;

  @override
  void initState() {
    super.initState();
    totalMemory = widget.ecoMode.getTotalMemory()
      ..then((memory) {
        debugPrint('[LowEndDevicePage] Total memory: $memory');
      });
    deviceRange = widget.ecoMode.getDeviceRange()
      ..then((range) {
        debugPrint('[LowEndDevicePage] DeviceRange: $range');
      });
  }

  @override
  Widget build(BuildContext context) {
    return ResultsView(
      [
        ResultLine(
          label: 'Total memory',
          future: () => totalMemory,
        ),
        ResultLine(
          label: 'Device range score',
          labelColor: Colors.blue,
          valueColor: Colors.blue,
          future: deviceRange.getScore,
        ),
        ResultLine(
          label: 'Device range',
          labelColor: Colors.blue,
          valueColor: Colors.blue,
          future: deviceRange.getRange,
        ),
        ResultLine(
          label: 'Is low end device',
          labelColor: Colors.purple,
          valueColor: Colors.purple,
          future: deviceRange.isLowEndDevice,
        ),
      ],
    );
  }
}
