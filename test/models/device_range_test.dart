import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DeviceEcoRange Enum', () {
    test('contains expected enum values in order', () {
      expect(DeviceEcoRange.values, const <DeviceEcoRange>[
        DeviceEcoRange.lowEnd,
        DeviceEcoRange.midRange,
        DeviceEcoRange.highEnd,
      ]);
      expect(DeviceEcoRange.lowEnd.index, 0);
      expect(DeviceEcoRange.midRange.index, 1);
      expect(DeviceEcoRange.highEnd.index, 2);
      expect(DeviceEcoRange.lowEnd.name, 'lowEnd');
      expect(DeviceEcoRange.midRange.name, 'midRange');
      expect(DeviceEcoRange.highEnd.name, 'highEnd');
    });
  });

  group('DeviceRange Model', () {
    test(
        'automatically derives isLowEndDevice from range when omitted in constructor',
        () {
      const lowEnd = DeviceRange(
        score: 0.2,
        range: DeviceEcoRange.lowEnd,
      );
      expect(lowEnd.score, 0.2);
      expect(lowEnd.range, DeviceEcoRange.lowEnd);
      expect(lowEnd.isLowEndDevice, isTrue);

      const midRange = DeviceRange(
        score: 0.45,
        range: DeviceEcoRange.midRange,
      );
      expect(midRange.score, 0.45);
      expect(midRange.range, DeviceEcoRange.midRange);
      expect(midRange.isLowEndDevice, isFalse);

      const highEnd = DeviceRange(
        score: 0.85,
        range: DeviceEcoRange.highEnd,
      );
      expect(highEnd.score, 0.85);
      expect(highEnd.range, DeviceEcoRange.highEnd);
      expect(highEnd.isLowEndDevice, isFalse);
    });

    test('respects explicit isLowEndDevice override when provided', () {
      const custom = DeviceRange(
        score: 0.2,
        range: DeviceEcoRange.lowEnd,
        isLowEndDevice: false,
      );

      expect(custom.score, 0.2);
      expect(custom.range, DeviceEcoRange.lowEnd);
      expect(custom.isLowEndDevice, isFalse);
    });

    test('supports copyWith, value equality (==, hashCode), and toString()', () {
      const original = DeviceRange(
        score: 0.25,
        range: DeviceEcoRange.lowEnd,
      );
      const identicalCopy = DeviceRange(
        score: 0.25,
        range: DeviceEcoRange.lowEnd,
        isLowEndDevice: true,
      );

      expect(original, equals(identicalCopy));
      expect(original.hashCode, equals(identicalCopy.hashCode));
      expect(
        original.toString(),
        'DeviceRange(score: 0.25, range: DeviceEcoRange.lowEnd, isLowEndDevice: true)',
      );

      final updated = original.copyWith(
        score: 0.85,
        range: DeviceEcoRange.highEnd,
      );
      expect(updated.score, 0.85);
      expect(updated.range, DeviceEcoRange.highEnd);
      expect(updated.isLowEndDevice, isFalse);
      expect(updated, isNot(equals(original)));
    });

    test('handles extreme double values in score field', () {
      const nanRange = DeviceRange(
        score: double.nan,
        range: DeviceEcoRange.lowEnd,
        isLowEndDevice: true,
      );
      expect(nanRange.score.isNaN, isTrue);

      const infRange = DeviceRange(
        score: double.infinity,
        range: DeviceEcoRange.highEnd,
      );
      expect(infRange.score, double.infinity);

      const negInfRange = DeviceRange(
        score: double.negativeInfinity,
        range: DeviceEcoRange.lowEnd,
        isLowEndDevice: true,
      );
      expect(negInfRange.score, double.negativeInfinity);
    });
  });
}
