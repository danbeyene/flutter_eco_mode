import 'package:flutter/services.dart';
import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:flutter_eco_mode/messages.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class ValidExtendsPlatform extends FlutterEcoModePlatform {
  @override
  Future<DeviceRange?> getDeviceRange() async => const DeviceRange(
        score: 0.9,
        range: DeviceEcoRange.highEnd,
      );

  @override
  Future<int?> getTotalMemory() async => 16384;
}

class ValidMockPlatform extends Mock
    with MockPlatformInterfaceMixin
    implements FlutterEcoModePlatform {}

class UnimplementedExtendsPlatform extends FlutterEcoModePlatform {}

class InvalidImplementsPlatform implements FlutterEcoModePlatform {
  @override
  Future<DeviceRange?> getDeviceRange() async => null;

  @override
  Future<int?> getTotalMemory() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const totalMemoryChannel =
      'dev.flutter.pigeon.flutter_eco_mode.EcoModeApi.getTotalMemory';
  const ecoScoreChannel =
      'dev.flutter.pigeon.flutter_eco_mode.EcoModeApi.getEcoScore';

  late FlutterEcoModePlatform initialPlatform;

  setUp(() {
    initialPlatform = FlutterEcoModePlatform.instance;
  });

  tearDown(() {
    FlutterEcoModePlatform.instance = initialPlatform;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        totalMemoryChannel,
        EcoModeApi.pigeonChannelCodec,
      ),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        ecoScoreChannel,
        EcoModeApi.pigeonChannelCodec,
      ),
      null,
    );
  });

  group('FlutterEcoModePlatform Federated Contract & Token Verification', () {
    test('default instance is FlutterEcoMode', () {
      expect(FlutterEcoModePlatform.instance, isA<FlutterEcoMode>());
    });

    test('allows overriding instance with a class that extends platform', () {
      final custom = ValidExtendsPlatform();
      FlutterEcoModePlatform.instance = custom;
      expect(FlutterEcoModePlatform.instance, same(custom));
    });

    test(
        'allows overriding instance with a Mock using MockPlatformInterfaceMixin',
        () {
      final mock = ValidMockPlatform();
      FlutterEcoModePlatform.instance = mock;
      expect(FlutterEcoModePlatform.instance, same(mock));
    });

    test(
        'throws AssertionError when overriding instance with class that only implements FlutterEcoModePlatform',
        () {
      expect(
        () => FlutterEcoModePlatform.instance = InvalidImplementsPlatform(),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
        'base FlutterEcoModePlatform methods throw UnimplementedError when not overridden',
        () {
      final basePlatform = UnimplementedExtendsPlatform();
      expect(
        () => basePlatform.getTotalMemory(),
        throwsA(isA<UnimplementedError>()),
      );
      expect(
        () => basePlatform.getDeviceRange(),
        throwsA(isA<UnimplementedError>()),
      );
    });
  });

  group('EcoModeApi Pigeon BasicMessageChannel & Codec Tests', () {
    test('uses StandardMessageCodec as pigeonChannelCodec', () {
      expect(EcoModeApi.pigeonChannelCodec, isA<StandardMessageCodec>());
    });

    test('getTotalMemory transmits null and decodes valid int response',
        () async {
      Object? receivedMessage;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          totalMemoryChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async {
          receivedMessage = message;
          return <Object?>[4294967296];
        },
      );

      final api = EcoModeApi();
      final memory = await api.getTotalMemory();
      expect(receivedMessage, isNull);
      expect(memory, 4294967296);
    });

    test('getEcoScore transmits null and decodes valid double or null response',
        () async {
      Object? receivedMessage;
      var returnNullScore = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          ecoScoreChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async {
          receivedMessage = message;
          return <Object?>[returnNullScore ? null : 0.65];
        },
      );

      final api = EcoModeApi();
      final score = await api.getEcoScore();
      expect(receivedMessage, isNull);
      expect(score, 0.65);

      returnNullScore = true;
      final nullScore = await api.getEcoScore();
      expect(nullScore, isNull);
    });

    test('supports messageChannelSuffix for multi-instance channel isolation',
        () async {
      const suffixedMemoryChannel = '$totalMemoryChannel.instance_1';
      const suffixedScoreChannel = '$ecoScoreChannel.instance_1';

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          suffixedMemoryChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async => <Object?>[2048],
      );
      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          suffixedScoreChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async => <Object?>[0.25],
      );

      addTearDown(() {
        messenger.setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            suffixedMemoryChannel,
            EcoModeApi.pigeonChannelCodec,
          ),
          null,
        );
        messenger.setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            suffixedScoreChannel,
            EcoModeApi.pigeonChannelCodec,
          ),
          null,
        );
      });

      final api = EcoModeApi(messageChannelSuffix: 'instance_1');
      expect(await api.getTotalMemory(), 2048);
      expect(await api.getEcoScore(), 0.25);
    });
  });

  group('EcoModeApi & FlutterEcoMode Native Error & Crash Resilience', () {
    test(
        'throws PlatformException(channel-error) when host handler is not registered (returns null)',
        () async {
      final api = EcoModeApi();

      await expectLater(
        () => api.getTotalMemory(),
        throwsA(
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'channel-error')
              .having(
                (e) => e.message,
                'message',
                contains(totalMemoryChannel),
              ),
        ),
      );

      await expectLater(
        () => api.getEcoScore(),
        throwsA(
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'channel-error')
              .having(
                (e) => e.message,
                'message',
                contains(ecoScoreChannel),
              ),
        ),
      );
    });

    test(
        'throws PlatformException(null-error) when getTotalMemory receives [null] from host',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          totalMemoryChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async => <Object?>[null],
      );

      final api = EcoModeApi();
      await expectLater(
        () => api.getTotalMemory(),
        throwsA(
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'null-error')
              .having(
                (e) => e.message,
                'message',
                contains('Host platform returned null value'),
              ),
        ),
      );
    });

    test(
        'reconstructs and throws PlatformException across diverse native error codes',
        () async {
      final errorCodes = <String>[
        'PERMISSION_DENIED',
        'SERVICE_UNAVAILABLE',
        'INVALID_ARGUMENT',
        'SENSOR_ERROR',
        'UNKNOWN_ERROR',
      ];

      final api = EcoModeApi();

      for (final code in errorCodes) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            totalMemoryChannel,
            EcoModeApi.pigeonChannelCodec,
          ),
          (Object? message) async =>
              <Object?>[code, 'Error message for $code', <String, int>{'err': 1}],
        );

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
          const BasicMessageChannel<Object?>(
            ecoScoreChannel,
            EcoModeApi.pigeonChannelCodec,
          ),
          (Object? message) async =>
              <Object?>[code, 'Score error for $code', 'details_payload'],
        );

        await expectLater(
          () => api.getTotalMemory(),
          throwsA(
            isA<PlatformException>()
                .having((e) => e.code, 'code', code)
                .having((e) => e.message, 'message', 'Error message for $code')
                .having((e) => e.details, 'details', <String, int>{'err': 1}),
          ),
        );

        await expectLater(
          () => api.getEcoScore(),
          throwsA(
            isA<PlatformException>()
                .having((e) => e.code, 'code', code)
                .having((e) => e.message, 'message', 'Score error for $code')
                .having((e) => e.details, 'details', 'details_payload'),
          ),
        );
      }
    });

    test('handles mismatched dynamic payload types from host', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          totalMemoryChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async => <Object?>['wrong_type_string'],
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          ecoScoreChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async => <Object?>['not_a_double'],
      );

      final api = EcoModeApi();
      await expectLater(() => api.getTotalMemory(), throwsA(isA<TypeError>()));
      await expectLater(() => api.getEcoScore(), throwsA(isA<TypeError>()));

      // Verify FlutterEcoMode.getDeviceRange safely catches TypeError and returns null
      final ecoMode = FlutterEcoMode(api: api);
      expect(await ecoMode.getDeviceRange(), isNull);
    });

    test('handles malformed empty or truncated error reply lists from host',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          ecoScoreChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? message) async => <Object?>[],
      );

      final api = EcoModeApi();
      await expectLater(() => api.getEcoScore(), throwsA(isA<RangeError>()));

      // FlutterEcoMode.getDeviceRange catches RangeError and returns null
      final ecoMode = FlutterEcoMode(api: api);
      expect(await ecoMode.getDeviceRange(), isNull);
    });
  });
}

