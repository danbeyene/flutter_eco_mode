import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_eco_mode/flutter_eco_mode.dart';
import 'package:flutter_eco_mode/messages.g.dart';
import 'package:flutter_eco_mode/streams/combine_latest.dart';
import 'package:flutter_test/flutter_test.dart';

/// A representative consumer widget that adapts its rendering and stream
/// subscriptions based on [FlutterEcoModePlatform] and [CombineLatestStream],
/// pausing active subscriptions when the app is backgrounded.
class EcoAwareConsumerWidget extends StatefulWidget {
  const EcoAwareConsumerWidget({
    super.key,
    required this.ecoMode,
    required this.batteryStream,
    required this.powerSavingStream,
  });

  final FlutterEcoModePlatform ecoMode;
  final Stream<double> batteryStream;
  final Stream<bool> powerSavingStream;

  @override
  State<EcoAwareConsumerWidget> createState() => _EcoAwareConsumerWidgetState();
}

class _EcoAwareConsumerWidgetState extends State<EcoAwareConsumerWidget>
    with WidgetsBindingObserver {
  DeviceRange? _deviceRange;
  int? _totalMemory;
  bool _loading = true;
  String? _error;
  bool _dynamicEcoActive = false;
  StreamSubscription<bool>? _combinedSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initEcoState();
    _subscribeStreams();
  }

  void _subscribeStreams() {
    _combinedSub?.cancel();
    _combinedSub = CombineLatestStream.combine2<double, bool, bool>(
      widget.batteryStream,
      widget.powerSavingStream,
      (batteryLevel, isPowerSave) => batteryLevel < 20.0 || isPowerSave,
    ).listen((isEco) {
      if (mounted) {
        setState(() {
          _dynamicEcoActive = isEco;
        });
      }
    });
  }

  Future<void> _initEcoState() async {
    try {
      final range = await widget.ecoMode.getDeviceRange();
      final memory = await widget.ecoMode.getTotalMemory();
      if (!mounted) return;
      setState(() {
        _deviceRange = range;
        _totalMemory = memory;
        _loading = false;
        _error = range == null ? 'Eco score unavailable' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  void didUpdateWidget(covariant EcoAwareConsumerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ecoMode != widget.ecoMode) {
      _loading = true;
      _initEcoState();
    }
    if (oldWidget.batteryStream != widget.batteryStream ||
        oldWidget.powerSavingStream != widget.powerSavingStream) {
      _subscribeStreams();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _combinedSub?.pause();
    } else if (state == AppLifecycleState.resumed) {
      _combinedSub?.resume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _combinedSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: Text('Loading eco profile...'));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Error: $_error'),
            ElevatedButton(
              onPressed: () {
                setState(() => _loading = true);
                _initEcoState();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final isEcoMode =
        (_deviceRange?.isLowEndDevice ?? false) || _dynamicEcoActive;
    return Semantics(
      label: isEcoMode ? 'Eco Mode Active' : 'Standard Mode Active',
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Range: ${_deviceRange?.range.name}'),
            Text('Memory: $_totalMemory'),
            Text('EcoActive: $isEcoMode'),
          ],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const totalMemoryChannel =
      'dev.flutter.pigeon.flutter_eco_mode.EcoModeApi.getTotalMemory';
  const ecoScoreChannel =
      'dev.flutter.pigeon.flutter_eco_mode.EcoModeApi.getEcoScore';

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        totalMemoryChannel,
        EcoModeApi.pigeonChannelCodec,
      ),
      null,
    );
    messenger.setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        ecoScoreChannel,
        EcoModeApi.pigeonChannelCodec,
      ),
      null,
    );
  });

  group('End-to-End Consumer Journey & Lifecycle Resilience', () {
    testWidgets(
        'completes full flow: channel fetch -> stream updates -> lifecycle pause/resume -> unmount cleanup',
        (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          totalMemoryChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? _) async => <Object?>[6442450944],
      );
      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          ecoScoreChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? _) async => <Object?>[0.75],
      );

      final batteryController = StreamController<double>.broadcast();
      final powerSaveController = StreamController<bool>.broadcast();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EcoAwareConsumerWidget(
              ecoMode: FlutterEcoMode(),
              batteryStream: batteryController.stream,
              powerSavingStream: powerSaveController.stream,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Range: highEnd'), findsOneWidget);
      expect(find.text('Memory: 6442450944'), findsOneWidget);
      expect(find.text('EcoActive: false'), findsOneWidget);

      // Emit normal battery and power saving off
      batteryController.add(80.0);
      powerSaveController.add(false);
      await tester.pump();
      expect(find.text('EcoActive: false'), findsOneWidget);

      // Simulate app backgrounding (paused) -> stream subscription pauses
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      batteryController.add(10.0);
      await tester.pump();
      // While paused, event is buffered and UI hasn't updated yet
      expect(find.text('EcoActive: false'), findsOneWidget);

      // Simulate app foregrounding (resumed) -> buffered event processes
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('EcoActive: true'), findsOneWidget);

      // Unmount widget while async channels/streams are active
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();

      await batteryController.close();
      await powerSaveController.close();
    });

    testWidgets(
        'recovers from initial native failure via Retry and supports RTL + 2.0x text scaling',
        (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var shouldFail = true;

      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          totalMemoryChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? _) async => <Object?>[2147483648],
      );
      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
          ecoScoreChannel,
          EcoModeApi.pigeonChannelCodec,
        ),
        (Object? _) async {
          if (shouldFail) {
            return <Object?>['UNAVAILABLE', 'Sensor busy', null];
          }
          return <Object?>[0.25];
        },
      );

      final batteryController = StreamController<double>.broadcast();
      final powerSaveController = StreamController<bool>.broadcast();

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: EcoAwareConsumerWidget(
                  ecoMode: FlutterEcoMode(),
                  batteryStream: batteryController.stream,
                  powerSavingStream: powerSaveController.stream,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Error: Eco score unavailable'), findsOneWidget);

      // Fix native handler and tap Retry
      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Range: lowEnd'), findsOneWidget);
      expect(find.text('Memory: 2147483648'), findsOneWidget);
      expect(find.text('EcoActive: true'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await batteryController.close();
      await powerSaveController.close();
    });

    testWidgets(
        'deterministic timer-driven streams in FakeAsync leave zero pending timers',
        (tester) async {
      final c1 = StreamController<int>();
      final c2 = StreamController<int>();

      Timer(const Duration(seconds: 1), () => c1.add(1));
      Timer(const Duration(seconds: 2), () {
        c1.add(2);
        c2.add(10);
      });
      Timer(const Duration(seconds: 3), () => c1.add(3));
      Timer(const Duration(seconds: 4), () => c2.add(20));

      final combined = CombineLatestStream.combine2<int, int, String>(
        c1.stream,
        c2.stream,
        (a, b) => '$a-$b',
      );

      final events = <String>[];
      final sub = combined.listen(events.add);

      // t=1s: c1 emits 1, c2 hasn't emitted yet
      await tester.pump(const Duration(seconds: 1));
      expect(events, isEmpty);

      // t=2s: c1 emits 2, c2 emits 10 -> '2-10'
      await tester.pump(const Duration(seconds: 1));
      expect(events, <String>['2-10']);

      // t=3s: c1 emits 3 -> '3-10'
      await tester.pump(const Duration(seconds: 1));
      expect(events, <String>['2-10', '3-10']);

      // t=4s: c2 emits 20 -> '3-20'
      await tester.pump(const Duration(seconds: 1));
      expect(events, <String>['2-10', '3-10', '3-20']);

      sub.cancel();
      c1.close();
      c2.close();
    });
  });

  group('Multi-Instance Isolation & Rapid Thrashing', () {
    test(
        'multiple FlutterEcoMode instances with distinct suffixes operate without cross-talk',
        () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      const memA = '$totalMemoryChannel.a';
      const scoreA = '$ecoScoreChannel.a';
      const memB = '$totalMemoryChannel.b';
      const scoreB = '$ecoScoreChannel.b';

      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(memA, EcoModeApi.pigeonChannelCodec),
        (Object? _) async => <Object?>[2000],
      );
      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
            scoreA, EcoModeApi.pigeonChannelCodec),
        (Object? _) async => <Object?>[0.2],
      );
      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(memB, EcoModeApi.pigeonChannelCodec),
        (Object? _) async => <Object?>[8000],
      );
      messenger.setMockDecodedMessageHandler<Object?>(
        const BasicMessageChannel<Object?>(
            scoreB, EcoModeApi.pigeonChannelCodec),
        (Object? _) async => <Object?>[0.9],
      );

      addTearDown(() {
        for (final ch in <String>[memA, scoreA, memB, scoreB]) {
          messenger.setMockDecodedMessageHandler<Object?>(
            BasicMessageChannel<Object?>(ch, EcoModeApi.pigeonChannelCodec),
            null,
          );
        }
      });

      final instanceA =
          FlutterEcoMode(api: EcoModeApi(messageChannelSuffix: 'a'));
      final instanceB =
          FlutterEcoMode(api: EcoModeApi(messageChannelSuffix: 'b'));

      final results = await Future.wait(<Future<Object?>>[
        instanceA.getTotalMemory(),
        instanceA.getDeviceRange(),
        instanceB.getTotalMemory(),
        instanceB.getDeviceRange(),
      ]);

      expect(results[0], 2000);
      final rangeA = results[1] as DeviceRange;
      expect(rangeA.range, DeviceEcoRange.lowEnd);
      expect(rangeA.isLowEndDevice, isTrue);

      expect(results[2], 8000);
      final rangeB = results[3] as DeviceRange;
      expect(rangeB.range, DeviceEcoRange.highEnd);
      expect(rangeB.isLowEndDevice, isFalse);
    });

    test('rapid subscribe and cancel thrashing on CombineLatestStream',
        () async {
      for (var i = 0; i < 50; i++) {
        final c1 = StreamController<int>();
        final c2 = StreamController<int>();
        final stream = CombineLatestStream.combine2<int, int, int>(
          c1.stream,
          c2.stream,
          (a, b) => a + b,
        );

        final sub = stream.listen((_) {});
        c1.add(i);
        await sub.cancel();
        // Adding to c2 after cancel must not throw or invoke combiner
        c2.add(i);

        await c1.close();
        await c2.close();
      }
    });
  });
}

