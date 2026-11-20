import 'dart:async';
import 'dart:collection';

import 'package:flutter_eco_mode/streams/collection_extensions.dart';
import 'package:flutter_eco_mode/streams/combine_latest.dart';
import 'package:flutter_eco_mode/streams/future.dart';
import 'package:flutter_eco_mode/streams/subscription.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [Stream] that synchronously invokes [onData] and optionally [onDone]
/// directly inside [listen] before returning a [StreamSubscription].
class _ImmediateSyncStream<T> extends Stream<T> {
  _ImmediateSyncStream(this.initialValue, {this.completeImmediately = false});

  final T initialValue;
  final bool completeImmediately;
  void Function(T event)? _onData;

  void emit(T value) => _onData?.call(value);

  @override
  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    _onData = onData;
    onData?.call(initialValue);
    if (completeImmediately) {
      onDone?.call();
    }
    return Stream<T>.empty().listen(null);
  }
}

void main() {
  group('MapNotNullIterableExtension.mapIndexed', () {
    test('returns empty iterable when input is empty', () {
      var called = false;
      final result = <String>[].mapIndexed((index, element) {
        called = true;
        return '$index:$element';
      });

      expect(result, isEmpty);
      expect(called, isFalse);
    });

    test('maps elements with zero-based index lazily', () {
      final invocations = <int>[];
      final source = <String>['alpha', 'beta', 'gamma'];
      final mapped = source.mapIndexed((index, element) {
        invocations.add(index);
        return '$index-$element';
      });

      // Lazy generator should not execute before iteration
      expect(invocations, isEmpty);

      expect(mapped.take(2).toList(), <String>['0-alpha', '1-beta']);
      expect(invocations, <int>[0, 1]);

      expect(mapped.toList(), <String>['0-alpha', '1-beta', '2-gamma']);
    });

    test('supports nullable elements', () {
      final source = <String?>[null, 'val', null];
      final result = source.mapIndexed((i, e) => '$i:${e ?? "null"}').toList();
      expect(result, <String>['0:null', '1:val', '2:null']);
    });
  });

  group('RemoveFirstElementsQueueExtension.removeFirstElements', () {
    test('removes exact number of first elements in FIFO order', () {
      final queue = Queue<int>.from(<int>[10, 20, 30, 40, 50]);
      queue.removeFirstElements(3);
      expect(queue.toList(), <int>[40, 50]);
    });

    test('does nothing when count is 0 or negative', () {
      final queue = Queue<int>.from(<int>[1, 2, 3]);
      queue.removeFirstElements(0);
      expect(queue.toList(), <int>[1, 2, 3]);

      queue.removeFirstElements(-5);
      expect(queue.toList(), <int>[1, 2, 3]);

      final emptyQueue = Queue<int>();
      emptyQueue.removeFirstElements(0);
      emptyQueue.removeFirstElements(-1);
      expect(emptyQueue, isEmpty);
    });

    test('empties queue when count equals queue length', () {
      final queue = Queue<String>.from(<String>['a', 'b']);
      queue.removeFirstElements(2);
      expect(queue, isEmpty);
    });

    test('throws StateError when count exceeds queue length', () {
      final queue = Queue<int>.from(<int>[1, 2]);
      expect(() => queue.removeFirstElements(3), throwsStateError);
    });
  });

  group('waitFuturesList', () {
    test('returns null when list is empty', () {
      expect(waitFuturesList(<Future<void>>[]), isNull);
    });

    test('returns the single future directly when length is 1', () async {
      final completer = Completer<void>();
      final result = waitFuturesList(<Future<void>>[completer.future]);
      expect(result, same(completer.future));

      completer.complete();
      await result;
    });

    test('waits for all futures when length > 1', () async {
      final c1 = Completer<void>();
      final c2 = Completer<void>();
      final c3 = Completer<void>();

      var finished = false;
      final combined =
          waitFuturesList(<Future<void>>[c1.future, c2.future, c3.future])!
            ..then((_) => finished = true);

      c1.complete();
      c2.complete();
      await Future<void>.delayed(Duration.zero);
      expect(finished, isFalse);

      c3.complete();
      await combined;
      expect(finished, isTrue);
    });

    test('propagates errors when a future in the list fails', () async {
      final f1 = Future<void>.value();
      final f2 = Future<void>.error(StateError('boom'));

      await expectLater(
        () => waitFuturesList(<Future<void>>[f1, f2]),
        throwsStateError,
      );
    });
  });

  group('StreamSubscriptionsIterableExtensions (pauseAll, resumeAll, cancelAll)',
      () {
    test('pauses, resumes, and cancels all subscriptions', () async {
      final controller1 = StreamController<int>();
      final controller2 = StreamController<int>();

      final events1 = <int>[];
      final events2 = <int>[];

      final sub1 = controller1.stream.listen(events1.add);
      final sub2 = controller2.stream.listen(events2.add);
      final subs = <StreamSubscription<int>>[sub1, sub2];

      expect(sub1.isPaused, isFalse);
      expect(sub2.isPaused, isFalse);

      subs.pauseAll();
      expect(sub1.isPaused, isTrue);
      expect(sub2.isPaused, isTrue);

      controller1.add(1);
      controller2.add(2);
      await Future<void>.delayed(Duration.zero);
      expect(events1, isEmpty);
      expect(events2, isEmpty);

      subs.resumeAll();
      expect(sub1.isPaused, isFalse);
      expect(sub2.isPaused, isFalse);

      await Future<void>.delayed(Duration.zero);
      expect(events1, <int>[1]);
      expect(events2, <int>[2]);

      await subs.cancelAll();

      controller1.add(3);
      controller2.add(4);
      await Future<void>.delayed(Duration.zero);
      expect(events1, <int>[1]);
      expect(events2, <int>[2]);

      await controller1.close();
      await controller2.close();
    });

    test('pauseAll supports optional resumeSignal future', () async {
      final controller = StreamController<int>();
      final sub = controller.stream.listen((_) {});
      final resumeSignal = Completer<void>();

      <StreamSubscription<int>>[sub].pauseAll(resumeSignal.future);
      expect(sub.isPaused, isTrue);

      resumeSignal.complete();
      await Future<void>.delayed(Duration.zero);
      expect(sub.isPaused, isFalse);

      await sub.cancel();
      await controller.close();
    });

    test('cancelAll returns null on empty subscription list', () {
      expect(<StreamSubscription<void>>[].cancelAll(), isNull);
    });
  });

  group('CombineLatestStream', () {
    test('completes immediately without emitting when streams iterable is empty',
        () async {
      var combinerCalled = false;
      final stream = CombineLatestStream<int, int>(
        const <Stream<int>>[],
        (values) {
          combinerCalled = true;
          return values.length;
        },
      );

      final events = await stream.toList();
      expect(events, isEmpty);
      expect(combinerCalled, isFalse);
    });

    test('CombineLatestStream.list combines latest values from dynamic streams',
        () async {
      final c1 = StreamController<String>();
      final c2 = StreamController<String>();
      final c3 = StreamController<String>();

      final combined = CombineLatestStream.list<String>(
        <Stream<String>>[c1.stream, c2.stream, c3.stream],
      );

      final emissions = <List<String>>[];
      final doneCompleter = Completer<void>();
      final sub = combined.listen(
        emissions.add,
        onDone: doneCompleter.complete,
      );

      c1.add('a1');
      c2.add('b1');
      await Future<void>.delayed(Duration.zero);
      // Should not emit until c3 also emits
      expect(emissions, isEmpty);

      c3.add('c1');
      await Future<void>.delayed(Duration.zero);
      expect(emissions, <List<String>>[
        <String>['a1', 'b1', 'c1'],
      ]);

      c2.add('b2');
      c3.add('c2');
      await Future<void>.delayed(Duration.zero);
      expect(emissions, <List<String>>[
        <String>['a1', 'b1', 'c1'],
        <String>['a1', 'b2', 'c1'],
        <String>['a1', 'b2', 'c2'],
      ]);

      // Closing c1 and c2 should not close combined stream while c3 is still open
      await c1.close();
      await c2.close();
      expect(doneCompleter.isCompleted, isFalse);

      c3.add('c3');
      await Future<void>.delayed(Duration.zero);
      expect(emissions.last, <String>['a1', 'b2', 'c3']);

      await c3.close();
      await doneCompleter.future;
      await sub.cancel();
    });

    test('CombineLatestStream.combine2 combines 2 typed streams', () async {
      final s1 = StreamController<int>();
      final s2 = StreamController<String>();

      final stream = CombineLatestStream.combine2<int, String, String>(
        s1.stream,
        s2.stream,
        (a, b) => '$a:$b',
      );

      final events = <String>[];
      final sub = stream.listen(events.add);

      s1.add(1);
      s2.add('one');
      await Future<void>.delayed(Duration.zero);
      expect(events, <String>['1:one']);

      s1.add(2);
      await Future<void>.delayed(Duration.zero);
      expect(events, <String>['1:one', '2:one']);

      await sub.cancel();
      await s1.close();
      await s2.close();
    });

    test('CombineLatestStream.combine3 combines 3 typed streams', () async {
      final s1 = StreamController<int>();
      final s2 = StreamController<double>();
      final s3 = StreamController<bool>();

      final stream =
          CombineLatestStream.combine3<int, double, bool, Map<String, Object>>(
        s1.stream,
        s2.stream,
        s3.stream,
        (a, b, c) => <String, Object>{'int': a, 'double': b, 'bool': c},
      );

      final events = <Map<String, Object>>[];
      final sub = stream.listen(events.add);

      s1.add(10);
      s2.add(0.5);
      s3.add(true);
      await Future<void>.delayed(Duration.zero);

      expect(events, <Map<String, Object>>[
        <String, Object>{'int': 10, 'double': 0.5, 'bool': true},
      ]);

      s3.add(false);
      await Future<void>.delayed(Duration.zero);
      expect(events.last, <String, Object>{
        'int': 10,
        'double': 0.5,
        'bool': false,
      });

      await sub.cancel();
      await s1.close();
      await s2.close();
      await s3.close();
    });

    test('passes an unmodifiable list to combiner and forwards combiner errors',
        () async {
      final c1 = StreamController<int>();
      final c2 = StreamController<int>();

      final stream = CombineLatestStream<int, int>(
        <Stream<int>>[c1.stream, c2.stream],
        (values) {
          // Attempting to mutate values list must throw UnsupportedError
          if (values[0] == 99) {
            values[0] = 0;
          }
          if (values[1] < 0) {
            throw FormatException('Negative value not allowed: ${values[1]}');
          }
          return values[0] + values[1];
        },
      );

      final events = <int>[];
      final errors = <Object>[];

      final sub = stream.listen(events.add, onError: errors.add);

      c1.add(99);
      c2.add(1);
      await Future<void>.delayed(Duration.zero);
      expect(errors.single, isA<UnsupportedError>());
      expect(events, isEmpty);

      // Stream recovers after combiner error
      c1.add(10);
      await Future<void>.delayed(Duration.zero);
      expect(events, <int>[11]);

      // Throw FormatException from combiner
      c2.add(-5);
      await Future<void>.delayed(Duration.zero);
      expect(errors.length, 2);
      expect(errors.last, isA<FormatException>());

      // Continues emitting valid combinations after error
      c2.add(5);
      await Future<void>.delayed(Duration.zero);
      expect(events, <int>[11, 15]);

      await sub.cancel();
      await c1.close();
      await c2.close();
    });

    test('forwards errors from source streams without dropping subscription',
        () async {
      final c1 = StreamController<int>();
      final c2 = StreamController<int>();

      final stream = CombineLatestStream.combine2<int, int, int>(
        c1.stream,
        c2.stream,
        (a, b) => a * b,
      );

      final events = <int>[];
      final errors = <Object>[];
      final sub = stream.listen(events.add, onError: errors.add);

      c1.addError(StateError('source 1 error'));
      c1.add(3);
      c2.add(4);
      await Future<void>.delayed(Duration.zero);

      expect(errors.single, isA<StateError>());
      expect(events, <int>[12]);

      await sub.cancel();
      await c1.close();
      await c2.close();
    });

    test(
        'propagates pause, resume, and cancel to all underlying source subscriptions',
        () async {
      var c1Paused = false;
      var c2Paused = false;
      var c1Canceled = false;
      var c2Canceled = false;

      final c1 = StreamController<int>(
        onPause: () => c1Paused = true,
        onResume: () => c1Paused = false,
        onCancel: () => c1Canceled = true,
      );
      final c2 = StreamController<int>(
        onPause: () => c2Paused = true,
        onResume: () => c2Paused = false,
        onCancel: () => c2Canceled = true,
      );

      final stream = CombineLatestStream.combine2<int, int, int>(
        c1.stream,
        c2.stream,
        (a, b) => a + b,
      );

      final sub = stream.listen((_) {});

      sub.pause();
      expect(c1Paused, isTrue);
      expect(c2Paused, isTrue);

      sub.resume();
      expect(c1Paused, isFalse);
      expect(c2Paused, isFalse);

      await sub.cancel();
      expect(c1Canceled, isTrue);
      expect(c2Canceled, isTrue);

      await c1.close();
      await c2.close();
    });

    test(
        'retains synchronous emission inside Stream.listen() because values buffer is pre-allocated',
        () async {
      final syncStream = _ImmediateSyncStream<int>(100);
      final asyncController = StreamController<int>();

      final combined = CombineLatestStream.combine2<int, int, int>(
        syncStream,
        asyncController.stream,
        (a, b) => a + b,
      );

      final events = <int>[];
      final sub = combined.listen(events.add);

      asyncController.add(50);
      await Future<void>.delayed(Duration.zero);
      // Synchronous initial emission (100) from syncStream combines immediately with 50
      expect(events, <int>[150]);

      syncStream.emit(200);
      await Future<void>.delayed(Duration.zero);
      expect(events, <int>[150, 250]);

      await sub.cancel();
      await asyncController.close();
    });

    test(
        'handles synchronous onDone inside Stream.listen() cleanly without LateInitializationError',
        () async {
      final syncDoneStream1 =
          _ImmediateSyncStream<int>(100, completeImmediately: true);
      final syncDoneStream2 =
          _ImmediateSyncStream<int>(25, completeImmediately: true);

      final combined = CombineLatestStream.combine2<int, int, int>(
        syncDoneStream1,
        syncDoneStream2,
        (a, b) => a + b,
      );

      final events = await combined.toList();
      expect(events, <int>[125]);
    });
  });
}
