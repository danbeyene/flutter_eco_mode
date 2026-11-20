[![pub package](https://img.shields.io/pub/v/flutter_eco_mode.svg)](https://pub.dev/packages/flutter_eco_mode)
[![Test](https://github.com/sncf-connect-tech/flutter_eco_mode/actions/workflows/test.yaml/badge.svg)](https://github.com/sncf-connect-tech/flutter_eco_mode/actions/workflows/test.yaml)
[![codecov](https://codecov.io/gh/sncf-connect-tech/flutter_eco_mode/graph/badge.svg?token=6O1cg0mQ2P)](https://codecov.io/gh/sncf-connect-tech/flutter_eco_mode)

# flutter_eco_mode

A Flutter plugin to help implement custom eco-friendly and performance-adaptive modes in your mobile application on **Android** and **iOS**.

The plugin evaluates device hardware capabilities (physical RAM, processor cores, total storage, and OS level) to classify a device's performance tier and determine whether it is a low-end device, enabling apps to scale back expensive visual effects, animations, or background workloads.

## Features

| Feature | Android | iOS | Description |
| :--- | :---: | :---: | :--- |
| `getTotalMemory()` | Yes | Yes | Returns total physical RAM in bytes (`Future<int?>`). |
| `getDeviceRange()` | Yes | Yes | Computes the device capability score (`0.0`–`1.0`) and returns a `DeviceRange` (`Future<DeviceRange?>`). |

## Usage

Import `package:flutter_eco_mode/flutter_eco_mode.dart` to access `FlutterEcoMode`, `DeviceRange`, `DeviceEcoRange`, and threshold constants:

```dart
import 'package:flutter_eco_mode/flutter_eco_mode.dart';

Future<void> checkDeviceEcoProfile() async {
  final ecoMode = FlutterEcoMode();

  // Retrieve total physical RAM in bytes
  final int? totalMemory = await ecoMode.getTotalMemory();

  // Retrieve device range classification
  final DeviceRange? deviceRange = await ecoMode.getDeviceRange();

  if (deviceRange != null) {
    print('Score: ${deviceRange.score}'); // 0.0 to 1.0
    print('Range: ${deviceRange.range.name}'); // lowEnd, midRange, or highEnd
    print('Is low-end device: ${deviceRange.isLowEndDevice}');
  }
}
```

### Device Range Thresholds

`getDeviceRange()` maps the native eco score (`0.0`–`1.0`) to `DeviceEcoRange` using:

- **`DeviceEcoRange.lowEnd`** (`isLowEndDevice: true`): `score <= minScoreLowEndDevice` (`0.3`)
- **`DeviceEcoRange.midRange`** (`isLowEndDevice: false`): `minScoreLowEndDevice < score <= minScoreMidRangeDevice` (`(0.3, 0.5]`)
- **`DeviceEcoRange.highEnd`** (`isLowEndDevice: false`): `score > minScoreMidRangeDevice` (`> 0.5`)

## Example

See the [example](example/) directory for a complete sample application demonstrating `getTotalMemory()` and `getDeviceRange()`.

## Contribution

Contributions and suggestions are welcome. Feel free to open an issue or pull request.

## License

Copyright © 2024 SNCF Connect & Tech.
This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
