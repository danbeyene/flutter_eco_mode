import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:flutter_eco_mode/messages.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockEcoModeApi extends Mock implements EcoModeApi {}

void main() {
  late MockEcoModeApi ecoModeApi;

  FlutterEcoMode buildEcoMode() => FlutterEcoMode(api: ecoModeApi);

  setUp(() {
    ecoModeApi = MockEcoModeApi();
  });

  group('Public Barrel & Constants Contract', () {
    test('exposes expected threshold constants', () {
      expect(minScoreMidRangeDevice, 0.5);
      expect(minScoreLowEndDevice, 0.3);
      expect(minScoreLowEndDevice, lessThan(minScoreMidRangeDevice));
    });

    test('FlutterEcoMode can be instantiated with default EcoModeApi', () {
      final instance = FlutterEcoMode();
      expect(instance, isA<FlutterEcoMode>());
      expect(instance, isA<FlutterEcoModePlatform>());
    });

    test('FlutterEcoMode can be instantiated with injected EcoModeApi', () {
      final instance = buildEcoMode();
      expect(instance, isA<FlutterEcoMode>());
      expect(instance, isA<FlutterEcoModePlatform>());
    });
  });

  group('FlutterEcoMode.getTotalMemory', () {
    test('returns total memory from EcoModeApi', () async {
      when(() => ecoModeApi.getTotalMemory())
          .thenAnswer((_) async => 8589934592);

      final result = await buildEcoMode().getTotalMemory();
      expect(result, 8589934592);
      verify(() => ecoModeApi.getTotalMemory()).called(1);
    });

    test('handles boundary memory values (0, negative, max 64-bit int)',
        () async {
      for (final value in <int>[
        0,
        1,
        -1,
        4096,
        9223372036854775807,
        -9223372036854775808,
      ]) {
        when(() => ecoModeApi.getTotalMemory()).thenAnswer((_) async => value);
        expect(await buildEcoMode().getTotalMemory(), value);
      }
    });

    test('returns null when EcoModeApi.getTotalMemory throws', () async {
      when(() => ecoModeApi.getTotalMemory())
          .thenThrow(Exception('memory error'));

      expect(await buildEcoMode().getTotalMemory(), isNull);
    });
  });

  group('FlutterEcoMode.getDeviceRange', () {
    test('should return null when getEcoScore throws error', () async {
      when(() => ecoModeApi.getEcoScore())
          .thenAnswer((_) => Future<double?>.error('error eco score'));
      expect(await buildEcoMode().getDeviceRange(), isNull);
    });

    test('should return null when getEcoScore returns null', () async {
      when(() => ecoModeApi.getEcoScore())
          .thenAnswer((_) => Future<double?>.value(null));
      expect(await buildEcoMode().getDeviceRange(), isNull);
    });

    test('should return lowEnd device when score equals minScoreLowEndDevice',
        () async {
      when(() => ecoModeApi.getEcoScore())
          .thenAnswer((_) => Future<double?>.value(minScoreLowEndDevice));
      final deviceRange = await buildEcoMode().getDeviceRange();
      expect(deviceRange, isNotNull);
      expect(deviceRange!.score, minScoreLowEndDevice);
      expect(deviceRange.range, DeviceEcoRange.lowEnd);
      expect(deviceRange.isLowEndDevice, isTrue);
    });

    test('should return lowEnd device when score is below minScoreLowEndDevice',
        () async {
      for (final score in <double>[
        0.0,
        -0.0,
        0.1,
        0.299999999,
        -1.0,
        -1000.0,
        -double.maxFinite,
        double.negativeInfinity,
        double.minPositive,
      ]) {
        when(() => ecoModeApi.getEcoScore())
            .thenAnswer((_) => Future<double?>.value(score));
        final deviceRange = await buildEcoMode().getDeviceRange();
        expect(deviceRange, isNotNull, reason: 'Failed for score: $score');
        expect(deviceRange!.score, score);
        expect(deviceRange.range, DeviceEcoRange.lowEnd);
        expect(deviceRange.isLowEndDevice, isTrue);
      }
    });

    test(
        'should return midRange device when score is in (minScoreLowEndDevice, minScoreMidRangeDevice]',
        () async {
      for (final score in <double>[
        minScoreLowEndDevice + 0.000001,
        0.4,
        minScoreMidRangeDevice - 0.000001,
        minScoreMidRangeDevice,
      ]) {
        when(() => ecoModeApi.getEcoScore())
            .thenAnswer((_) => Future<double?>.value(score));
        final deviceRange = await buildEcoMode().getDeviceRange();
        expect(deviceRange, isNotNull, reason: 'Failed for score: $score');
        expect(deviceRange!.score, score);
        expect(deviceRange.range, DeviceEcoRange.midRange);
        expect(deviceRange.isLowEndDevice, isFalse);
      }
    });

    test(
        'should return highEnd device when score is strictly greater than minScoreMidRangeDevice',
        () async {
      for (final score in <double>[
        minScoreMidRangeDevice + 0.000001,
        minScoreMidRangeDevice + 0.1,
        0.75,
        1.0,
        100.0,
        double.maxFinite,
        double.infinity,
      ]) {
        when(() => ecoModeApi.getEcoScore())
            .thenAnswer((_) => Future<double?>.value(score));
        final deviceRange = await buildEcoMode().getDeviceRange();
        expect(deviceRange, isNotNull, reason: 'Failed for score: $score');
        expect(deviceRange!.score, score);
        expect(deviceRange.range, DeviceEcoRange.highEnd);
        expect(deviceRange.isLowEndDevice, isFalse);
      }
    });

    test('should return null when getEcoScore returns double.nan', () async {
      when(() => ecoModeApi.getEcoScore())
          .thenAnswer((_) => Future<double?>.value(double.nan));
      final deviceRange = await buildEcoMode().getDeviceRange();
      expect(deviceRange, isNull);
    });
  });

  group('Concurrency, Retries & Error Recovery', () {
    test(
        'recovers cleanly on immediate retry after getDeviceRange error or null response',
        () async {
      final ecoMode = buildEcoMode();
      var callCount = 0;

      when(() => ecoModeApi.getEcoScore()).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          throw Exception('Transient native failure');
        }
        if (callCount == 2) {
          return null;
        }
        return 0.85;
      });

      expect(await ecoMode.getDeviceRange(), isNull);
      expect(await ecoMode.getDeviceRange(), isNull);

      final recovered = await ecoMode.getDeviceRange();
      expect(recovered, isNotNull);
      expect(recovered!.score, 0.85);
      expect(recovered.range, DeviceEcoRange.highEnd);
      expect(recovered.isLowEndDevice, isFalse);
    });

    test('handles concurrent overlapping calls without state corruption',
        () async {
      final ecoMode = buildEcoMode();
      final scores = <double?>[0.1, 0.3, 0.4, 0.5, 0.8, null];
      var index = 0;

      when(() => ecoModeApi.getEcoScore()).thenAnswer((_) async {
        final current = scores[index % scores.length];
        index++;
        await Future<void>.delayed(Duration.zero);
        return current;
      });

      final results = await Future.wait(
        List.generate(12, (_) => ecoMode.getDeviceRange()),
      );

      expect(results.length, 12);
      // Indices 0 and 6 -> 0.1 (lowEnd)
      expect(results[0]!.range, DeviceEcoRange.lowEnd);
      expect(results[0]!.isLowEndDevice, isTrue);
      // Indices 1 and 7 -> 0.3 (lowEnd)
      expect(results[1]!.range, DeviceEcoRange.lowEnd);
      expect(results[1]!.isLowEndDevice, isTrue);
      // Indices 2 and 8 -> 0.4 (midRange)
      expect(results[2]!.range, DeviceEcoRange.midRange);
      expect(results[2]!.isLowEndDevice, isFalse);
      // Indices 3 and 9 -> 0.5 (midRange)
      expect(results[3]!.range, DeviceEcoRange.midRange);
      expect(results[3]!.isLowEndDevice, isFalse);
      // Indices 4 and 10 -> 0.8 (highEnd)
      expect(results[4]!.range, DeviceEcoRange.highEnd);
      expect(results[4]!.isLowEndDevice, isFalse);
      // Indices 5 and 11 -> null
      expect(results[5], isNull);
      expect(results[11], isNull);
    });
  });
}
