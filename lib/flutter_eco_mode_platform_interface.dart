import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// The interface that implementations of flutter_eco_mode must implement.
abstract class FlutterEcoModePlatform extends PlatformInterface {
  /// Constructs a FlutterEcoModePlatform.
  FlutterEcoModePlatform() : super(token: _token);

  static final Object _token = Object();

  static FlutterEcoModePlatform _instance = FlutterEcoMode();

  /// The default instance of [FlutterEcoModePlatform] to use.
  ///
  /// Defaults to [FlutterEcoMode].
  static FlutterEcoModePlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [FlutterEcoModePlatform] when
  /// they register themselves.
  static set instance(FlutterEcoModePlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  // USED: Total memory is used by DevicePerformance
  /// Return the total RAM.
  Future<int?> getTotalMemory() {
    throw UnimplementedError('getTotalMemory() has not been implemented.');
  }

  // USED: Device range is used by DevicePerformance
  /// Return the eco range.
  Future<DeviceRange?> getDeviceRange() {
    throw UnimplementedError('getDeviceRange() has not been implemented.');
  }
}

class DeviceRange {
  final double score;
  final DeviceEcoRange range;
  final bool isLowEndDevice;

  const DeviceRange({
    required this.score,
    required this.range,
    bool? isLowEndDevice,
  }) : isLowEndDevice = isLowEndDevice ?? (range == DeviceEcoRange.lowEnd);

  DeviceRange copyWith({
    double? score,
    DeviceEcoRange? range,
    bool? isLowEndDevice,
  }) {
    final nextRange = range ?? this.range;
    return DeviceRange(
      score: score ?? this.score,
      range: nextRange,
      isLowEndDevice: isLowEndDevice ??
          (range != null ? nextRange == DeviceEcoRange.lowEnd : this.isLowEndDevice),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DeviceRange &&
        other.score == score &&
        other.range == range &&
        other.isLowEndDevice == isLowEndDevice;
  }

  @override
  int get hashCode => Object.hash(score, range, isLowEndDevice);

  @override
  String toString() =>
      'DeviceRange(score: $score, range: $range, isLowEndDevice: $isLowEndDevice)';
}

enum DeviceEcoRange { lowEnd, midRange, highEnd }
