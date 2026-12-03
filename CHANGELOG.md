## 0.1.6

> Remove unused Android permissions from plugin manifest

- **FIX**: Remove unused `ACCESS_FINE_LOCATION`, `ACCESS_NETWORK_STATE`, and `READ_BASIC_PHONE_STATE` permissions from `android/src/main/AndroidManifest.xml` so host apps do not inherit unnecessary Play Store location/phone-state declarations.

## 0.1.5

> Fix iOS eco score calculation, harden public API & stream utilities, and expand test coverage

- **FIX**: Use floating-point division in iOS `getEcoScore()` (`3.0`) so fractional scores are not truncated to `0.0`.
- **FIX**: Handle and log exceptions in `FlutterEcoMode.getTotalMemory()`, returning `null` gracefully instead of propagating unhandled exceptions.
- **FIX**: Reject `double.nan` in `FlutterEcoMode.getDeviceRange()` instead of classifying `NaN` as `DeviceEcoRange.lowEnd`.
- **FIX**: Pre-allocate state buffers in `CombineLatestStream` before subscribing to source streams to prevent dropped synchronous emissions and `LateInitializationError` on synchronous `onDone`.
- **FEAT**: Re-export `FlutterEcoModePlatform`, `DeviceRange`, and `DeviceEcoRange` from `package:flutter_eco_mode/flutter_eco_mode.dart`.
- **FEAT**: Make `DeviceRange` immutable (`const` constructor) with derived `isLowEndDevice`, `copyWith`, `operator ==`, `hashCode`, and `toString()`.
- **CHORE**: Move `mocktail` to `dev_dependencies`, remove unused `async` dependency, update example app and `README.md`, and add comprehensive unit, platform, stream, and integration tests.

## 0.1.4

> Fix Android total physical memory reporting

- **FIX**: Use `ActivityManager.MemoryInfo.totalMem` on Android to report actual device physical RAM instead of JVM heap size.

## 0.1.3

> Migrate iOS to Swift Package Manager and streamline API surface

- **CHORE**: Add Swift Package Manager support (`Package.swift`) for iOS and streamline active plugin API surface to `getTotalMemory()` and `getDeviceRange()`.

## 0.1.0

> Add feature connectivity for Android devices

- **FEAT**: Add feature connectivity for Android devices.

## 0.0.4

> Fix unsupported event type on streaming battery state between Flutter and iOS

- **FIX**: Fix unsupported event type on streaming battery state between Flutter and iOS.

## 0.0.3

> Rename ecoRange deviceRange

- **FEAT**: Rename ecoRange deviceRange.

## 0.0.2

> Add Eco Mode Stream   

- **FEAT**: Add eco mode stream `isBatteryEcoModeStream`.

## 0.0.1

> Initial release   

- **FEAT**: Add method to get the level of the battery `getBatteryLevel()`.
- **FEAT**: Add method that return the state of the battery `getBatterySatte()`.
- **FEAT**: Add method to check if the device is in low power mode `isBatteryInLowPowerMode()`.
- **FEAT**: Add method to get a stream of low power mode events `lowPowerModeEventStream()`.
- **FEAT**: Add method to get the current thermal state of the device `getThermalState()`.
- **FEAT**: Add method to get the number of processors `getProcessorCount()`.
- **FEAT**: Add method to get the total memory of the device `getTotalMemory()`.
- **FEAT**: Add method to get the available memory `getFreeMemory()`.
- **FEAT**: Add method to get the total storage capacity of the device `getTotalStorage()`.
- **FEAT**: Add method to get the available storage `getFreeStorage()`.
- **FEAT**: Add method to check if the device is a low-end device `isLowEndDevice()`.
- **FEAT**: Add method to get info of the device `getPlatformInfo()`.
