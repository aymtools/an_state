import 'dart:async';

import 'package:an_async_data/an_async_data.dart';
import 'package:an_state/an_state.dart';
import 'package:cancellable/cancellable.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stateOfAsync', () {
    test('Future should observe changes', () async {
      final completer = Completer<int>();
      int computeCount = 0;
      final source = stateOfAsync(
        future: completer.future,
        initialValue: 0,
      )(Cancellable());
      final reactive = ComputedState(
        computer: () {
          computeCount++;
          return source.value;
        },
        cancellable: Cancellable(),
      );

      expect(reactive.value, 0);
      expect(computeCount, 1);

      completer.complete(42);
      await Future.delayed(Duration.zero);

      expect(reactive.value, 42);
      expect(computeCount, 2);
    });

    test('Future Error should handle error', () async {
      final completer = Completer<int>();
      Object? capturedError;
      final reactive = stateOfAsync<int>(
        future: completer.future,
        initialValue: 0,
        onError: (e, s) {
          capturedError = e;
          return -1;
        },
      )(Cancellable());

      expect(reactive.value, 0);

      completer.completeError('test error');
      await Future.delayed(Duration.zero);

      expect(capturedError, 'test error');
      expect(reactive.value, -1);
    });

    test('Stream should observe changes', () async {
      final controller = StreamController<int>();
      int computeCount = 0;
      final source = stateOfAsync(
        stream: controller.stream,
        initialValue: 0,
      )(Cancellable());
      final reactive = ComputedState(
        computer: () {
          computeCount++;
          return source.value;
        },
        cancellable: Cancellable(),
      );

      expect(reactive.value, 0);
      expect(computeCount, 1);

      controller.add(42);
      await Future.delayed(Duration.zero);

      expect(reactive.value, 42);
      expect(computeCount, 2);

      controller.add(100);
      await Future.delayed(Duration.zero);
      expect(reactive.value, 100);
      expect(computeCount, 3);

      controller.close();
    });

    test('Stream Error should handle error', () async {
      final controller = StreamController<int>();
      Object? capturedError;
      final reactive = stateOfAsync<int>(
        stream: controller.stream,
        initialValue: 0,
        onError: (e, s) {
          capturedError = e;
          return -2;
        },
      )(Cancellable());

      expect(reactive.value, 0);

      controller.addError('stream error');
      await Future.delayed(Duration.zero);

      expect(capturedError, 'stream error');
      expect(reactive.value, -2);
      controller.close();
    });

    test('Stream cancelOnError: true', () async {
      final controller = StreamController<int>();
      int errorCount = 0;
      final reactive = stateOfAsync<int>(
        stream: controller.stream,
        initialValue: 0,
        cancelOnError: true,
        onError: (e) {
          errorCount++;
          return -1;
        },
      )(Cancellable());
      expect(reactive.value, 0);

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(reactive.value, 1);

      controller.addError('error');
      await Future.delayed(Duration.zero);
      expect(reactive.value, -1);
      expect(errorCount, 1);

      controller.add(2);
      await Future.delayed(Duration.zero);
      expect(reactive.value, -1);

      controller.close();
    });

    test('onError signatures', () async {
      final c1 = Completer<int>();
      final r1 = stateOfAsync<int>(
        future: c1.future,
        initialValue: 0,
        onError: () => 1,
      )(Cancellable());
      expect(r1.value, 0);

      final c2 = Completer<int>();
      final r2 = stateOfAsync<int>(
        future: c2.future,
        initialValue: 0,
        onError: (e) => 2,
      )(Cancellable());
      expect(r2.value, 0);

      final c3 = Completer<int>();
      final r3 = stateOfAsync<int>(
        future: c3.future,
        initialValue: 0,
        onError: (e, s) => 3,
      )(Cancellable());
      expect(r3.value, 0);

      c1.completeError('e');
      c2.completeError('e');
      c3.completeError('e');

      await Future.delayed(Duration.zero);

      expect(r1.value, 1);
      expect(r2.value, 2);
      expect(r3.value, 3);
    });

    test('with already completed future', () async {
      final completer = Completer<int>()..complete(42);
      final reactive = stateOfAsync<int>(
        future: completer.future,
        initialValue: 0,
      )(Cancellable());

      expect(reactive.value, 0);

      await Future.delayed(Duration.zero);
      expect(reactive.value, 42);
    });

    test('with cancelled host cancellable should not subscribe', () async {
      final controller = StreamController<int>();
      final hostCancellable = Cancellable()..cancel();
      final reactive = stateOfAsync<int>(
        stream: controller.stream,
        initialValue: 0,
      )(hostCancellable);

      expect(controller.hasListener, isFalse);

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(reactive, isA<ComputedState<int>>());

      controller.close();
    });

    test('should cancel subscription when host cancellable is disposed',
        () async {
      final controller = StreamController<int>();
      int computeCount = 0;
      final cancellable = Cancellable();

      final source = stateOfAsync(
        stream: controller.stream,
        initialValue: 0,
      )(cancellable);

      final reactive = ComputedState(
        computer: () {
          computeCount++;
          return source.value;
        },
        cancellable: cancellable,
      );

      expect(reactive.value, 0);
      expect(computeCount, 1);

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(reactive.value, 1);
      expect(computeCount, 2);

      cancellable.cancel();

      controller.add(2);
      await Future.delayed(Duration.zero);

      expect(reactive.value, 1);
      expect(computeCount, 2);

      controller.close();
    });

    test('with explicit cancellable', () async {
      final controller = StreamController<int>();
      final manualCancellable = Cancellable();

      final reactive = stateOfAsync(
        stream: controller.stream,
        initialValue: 0,
        cancellable: manualCancellable,
      )(Cancellable());

      expect(reactive.value, 0);

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(reactive.value, 1);

      manualCancellable.cancel();

      controller.add(2);
      await Future.delayed(Duration.zero);
      expect(reactive.value, 1);

      controller.close();
    });

    test('validates onError eagerly and reports unhandled errors to Zone',
        () async {
      expect(
        () => stateOfAsync<int>(
          initialValue: 0,
          onError: (int a, int b, int c) => 0,
        ),
        throwsArgumentError,
      );

      Object? zoneError;
      await runZonedGuarded(() async {
        final completer = Completer<int>();
        stateOfAsync<int>(
          future: completer.future,
          initialValue: 0,
        )(Cancellable());
        completer.completeError('unhandled boom');
        await Future.delayed(Duration.zero);
      }, (error, stack) {
        zoneError = error;
      });

      expect(zoneError, 'unhandled boom');
    });
  });

  group('stateOfAsyncData', () {
    test('initialValue default vs custom and initialAllowNull', () {
      final r1 = stateOfAsyncData<int>()(Cancellable());
      expect(r1.value, AsyncData<int>.loading());

      final r2 = stateOfAsyncData<int>(initialValue: 10)(Cancellable());
      expect(r2.value, AsyncData<int>.data(10));

      final r3 = stateOfAsyncData<String?>()(Cancellable());
      expect(r3.value, AsyncData<String?>.loading());

      final r4 = stateOfAsyncData<String?>(
        initialValue: null,
        initialAllowNull: true,
      )(Cancellable());
      expect(r4.value, AsyncData<String?>.data(null));
    });

    test('Future, fFactory, fFactory2', () async {
      final completer = Completer<int>();
      final rFuture =
          stateOfAsyncData<int>(future: completer.future)(Cancellable());

      expect(rFuture.value, AsyncData<int>.loading());
      completer.complete(42);
      await Future.delayed(Duration.zero);
      expect(rFuture.value, AsyncData<int>.data(42));

      final rFactory = stateOfAsyncData<int>(
        fFactory: () => Future.value(100),
      )(Cancellable());
      expect(rFactory.value, AsyncData<int>.loading());
      await Future.delayed(Duration.zero);
      expect(rFactory.value, AsyncData<int>.data(100));

      Cancellable? capturedCancellable;
      final rFactory2 = stateOfAsyncData<int>(
        fFactory2: (can) {
          capturedCancellable = can;
          return Future.value(200);
        },
      )(Cancellable());
      expect(rFactory2.value, AsyncData<int>.loading());
      await Future.delayed(Duration.zero);
      expect(rFactory2.value, AsyncData<int>.data(200));
      expect(capturedCancellable, isNotNull);
    });

    test('Future Error, synchronous factory error, and onError', () async {
      final completer1 = Completer<int>();
      final r1 =
          stateOfAsyncData<int>(future: completer1.future)(Cancellable());
      expect(r1.value, AsyncData<int>.loading());

      completer1.completeError('test error');
      await Future.delayed(Duration.zero);
      expect(r1.value, isA<AsyncDataError<int>>());
      expect((r1.value as AsyncDataError<int>).error, 'test error');

      final completer2 = Completer<int>();
      final r2 = stateOfAsyncData<int>(
        future: completer2.future,
        onError: (e) => -1,
      )(Cancellable());
      expect(r2.value, AsyncData<int>.loading());

      completer2.completeError('error');
      await Future.delayed(Duration.zero);
      expect(r2.value, AsyncData<int>.data(-1));

      final completer3 = Completer<int>();
      final r3 = stateOfAsyncData<int>(
        future: completer3.future,
        onError: (e) => throw 'error in onError',
      )(Cancellable());
      expect(r3.value, AsyncData<int>.loading());

      completer3.completeError('original error');
      await Future.delayed(Duration.zero);
      expect(r3.value, isA<AsyncDataError<int>>());
      expect((r3.value as AsyncDataError<int>).error, 'error in onError');

      // onError 不返回恢复值时，应回落到 AsyncData.error 而非卡在 loading
      final completer4 = Completer<int>();
      Object? loggedError;
      final r4 = stateOfAsyncData<int>(
        future: completer4.future,
        onError: (e) {
          loggedError = e;
        },
      )(Cancellable());
      expect(r4.value, AsyncData<int>.loading());

      completer4.completeError('void onError');
      await Future.delayed(Duration.zero);
      expect(loggedError, 'void onError');
      expect(r4.value, isA<AsyncDataError<int>>());
      expect((r4.value as AsyncDataError<int>).error, 'void onError');

      // fFactory 同步抛出异常时应转为 AsyncData.error
      final r5 = stateOfAsyncData<int>(
        fFactory: () => throw StateError('sync factory fail'),
      )(Cancellable());
      expect(r5.value, isA<AsyncDataError<int>>());
      expect((r5.value as AsyncDataError<int>).error, isStateError);
    });

    test('Stream, sFactory, sFactory2', () async {
      final controller = StreamController<int>();
      final rStream =
          stateOfAsyncData<int>(stream: controller.stream)(Cancellable());
      expect(rStream.value, AsyncData<int>.loading());

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(rStream.value, AsyncData<int>.data(1));

      controller.add(2);
      await Future.delayed(Duration.zero);
      expect(rStream.value, AsyncData<int>.data(2));

      controller.close();

      final sController = StreamController<int>();
      final rSFactory = stateOfAsyncData<int>(
        sFactory: () => sController.stream,
      )(Cancellable());
      expect(rSFactory.value, AsyncData<int>.loading());

      sController.add(10);
      await Future.delayed(Duration.zero);
      expect(rSFactory.value, AsyncData<int>.data(10));
      sController.close();

      final s2Controller = StreamController<int>();
      Cancellable? capturedCancellable;
      final rSFactory2 = stateOfAsyncData<int>(
        sFactory2: (can) {
          capturedCancellable = can;
          return s2Controller.stream;
        },
      )(Cancellable());
      expect(rSFactory2.value, AsyncData<int>.loading());

      s2Controller.add(20);
      await Future.delayed(Duration.zero);
      expect(rSFactory2.value, AsyncData<int>.data(20));
      expect(capturedCancellable, isNotNull);
      s2Controller.close();
    });

    test('Stream Error and cancelOnError', () async {
      final controller = StreamController<int>();
      final r = stateOfAsyncData<int>(
        stream: controller.stream,
        cancelOnError: true,
      )(Cancellable());
      expect(r.value, AsyncData<int>.loading());

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(r.value, AsyncData<int>.data(1));

      controller.addError('stream error');
      await Future.delayed(Duration.zero);
      expect(r.value, isA<AsyncDataError<int>>());
      expect((r.value as AsyncDataError<int>).error, 'stream error');

      controller.add(2);
      await Future.delayed(Duration.zero);
      expect((r.value as AsyncDataError<int>).error, 'stream error');

      controller.close();
    });

    test('onError signatures', () async {
      final c1 = Completer<int>();
      final r1 = stateOfAsyncData<int>(
        future: c1.future,
        onError: () => 1,
      )(Cancellable());
      expect(r1.value, AsyncData<int>.loading());

      final c2 = Completer<int>();
      final r2 = stateOfAsyncData<int>(
        future: c2.future,
        onError: (e) => 2,
      )(Cancellable());
      expect(r2.value, AsyncData<int>.loading());

      final c3 = Completer<int>();
      final r3 = stateOfAsyncData<int>(
        future: c3.future,
        onError: (e, s) => 3,
      )(Cancellable());
      expect(r3.value, AsyncData<int>.loading());

      c1.completeError('e');
      c2.completeError('e');
      c3.completeError('e');

      await Future.delayed(Duration.zero);

      expect(r1.value, AsyncData<int>.data(1));
      expect(r2.value, AsyncData<int>.data(2));
      expect(r3.value, AsyncData<int>.data(3));
    });

    test('explicit cancellable and context disposal', () async {
      final controller = StreamController<int>();
      final manualCancellable = Cancellable();

      final r = stateOfAsyncData<int>(
        stream: controller.stream,
        cancellable: manualCancellable,
      )(Cancellable());

      expect(r.value, AsyncData<int>.loading());

      controller.add(1);
      await Future.delayed(Duration.zero);
      expect(r.value, AsyncData<int>.data(1));

      manualCancellable.cancel();

      controller.add(2);
      await Future.delayed(Duration.zero);
      expect(r.value, AsyncData<int>.data(1));

      controller.close();
    });

    test('validates onError eagerly', () {
      expect(
        () => stateOfAsyncData<int>(
          onError: (int a, int b, int c) => 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
