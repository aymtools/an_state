import 'dart:async';

import 'package:an_async_data/an_async_data.dart';
import 'package:an_reactive_state/an_reactive_state.dart';
import 'package:an_state/src/tools.dart';
import 'package:cancellable/cancellable.dart';

/// 将 [Future] 或 [Stream] 转换为响应式计算状态工厂 [RStateOf<ComputedState<T>>]。
///
/// 当异步任务完成或产生新值时，会自动触发状态刷新。
/// 返回的状态初始值为 [initialValue]，在异步任务产生新值后更新为最新结果。
/// 通常建议仅传入一个异步数据源（[future]、[fFactory]、[fFactory2]、[stream]、[sFactory]、[sFactory2] 之一）；
/// 若同时传入多个，各数据源会并行监听并按完成或发射顺序互相覆盖最新状态值。
/// [cancellable] 可用于额外控制异步订阅何时取消。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<ComputedState<T>> stateOfAsync<T>({
  required T initialValue,
  Future<T>? future,
  Future<T> Function()? fFactory,
  Future<T> Function(Cancellable)? fFactory2,
  Stream<T>? stream,
  Stream<T> Function()? sFactory,
  Stream<T> Function(Cancellable)? sFactory2,
  bool? cancelOnError,
  Function? onError,
  Cancellable? cancellable,
  RStateEquality<T>? equals,
  String? debugLabel,
}) {
  if (onError != null) {
    _validateOnError(onError);
  }
  return (hostCancellable) {
    T currentValue = initialValue;
    final state = ComputedState<T>(
      computer: () => currentValue,
      equals: equals,
      cancellable: hostCancellable,
    );

    _bindAsyncSources<T>(
      state: state,
      cancellable: cancellable,
      future: future,
      fFactory: fFactory,
      fFactory2: fFactory2,
      stream: stream,
      sFactory: sFactory,
      sFactory2: sFactory2,
      cancelOnError: cancelOnError,
      onValue: (value) {
        currentValue = value;
        state.refresh();
      },
      onError: (error, stackTrace) {
        if (onError == null) {
          Zone.current.handleUncaughtError(error, stackTrace);
          return;
        }
        _safeRunOnError<T>(onError, error, stackTrace, (fallback) {
          currentValue = fallback;
          state.refresh();
        });
      },
    );

    return state;
  };
}

/// 将 [Future] 或 [Stream] 转换为 [AsyncData] 响应式计算状态工厂 [RStateOf<ComputedState<AsyncData<T>>>]。
///
/// 当异步任务完成、产生新值或发生错误时，会自动更新 [AsyncData] 并触发状态刷新。
/// 若提供 [initialValue]（可空类型且值为 `null` 时需同时指定 [initialAllowNull] 为 `true`），
/// 初始状态为 [AsyncData.data]，否则默认为 [AsyncData.loading]。
/// 通常建议仅传入一个异步数据源（[future]、[fFactory]、[fFactory2]、[stream]、[sFactory]、[sFactory2] 之一）；
/// 若同时传入多个，各数据源会并行监听并按完成或发射顺序互相覆盖最新状态。
/// [initialAllowNull] 当 [T] 为可空类型且 [initialValue] 为 `null` 时，是否将其视为有效初始数据，默认为 `false`。
/// [cancellable] 可用于额外控制异步订阅何时取消。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<ComputedState<AsyncData<T>>> stateOfAsyncData<T>({
  T? initialValue,
  bool initialAllowNull = false,
  Future<T>? future,
  Future<T> Function()? fFactory,
  Future<T> Function(Cancellable)? fFactory2,
  Stream<T>? stream,
  Stream<T> Function()? sFactory,
  Stream<T> Function(Cancellable)? sFactory2,
  bool? cancelOnError,
  Function? onError,
  Cancellable? cancellable,
  RStateEquality<AsyncData<T>>? equals,
  String? debugLabel,
}) {
  if (onError != null) {
    _validateOnError(onError);
  }
  return (hostCancellable) {
    AsyncData<T> currentValue =
        initialValue is T && (initialValue != null || initialAllowNull)
            ? AsyncData<T>.data(initialValue)
            : AsyncData<T>.loading();
    final state = ComputedState<AsyncData<T>>(
      computer: () => currentValue,
      equals: equals,
      cancellable: hostCancellable,
    );

    void setValue(T value) {
      currentValue = AsyncData<T>.data(value);
      state.refresh();
    }

    void setError(Object error, StackTrace stackTrace) {
      if (onError == null) {
        currentValue = AsyncData<T>.error(error, stackTrace);
        state.refresh();
        return;
      }
      try {
        final handled =
            _safeRunOnError<T>(onError, error, stackTrace, setValue);
        if (!handled) {
          currentValue = AsyncData<T>.error(error, stackTrace);
          state.refresh();
        }
      } catch (e, st) {
        currentValue = AsyncData<T>.error(e, st);
        state.refresh();
      }
    }

    _bindAsyncSources<T>(
      state: state,
      cancellable: cancellable,
      future: future,
      fFactory: fFactory,
      fFactory2: fFactory2,
      stream: stream,
      sFactory: sFactory,
      sFactory2: sFactory2,
      cancelOnError: cancelOnError,
      onValue: setValue,
      onError: setError,
    );

    return state;
  };
}

void _bindAsyncSources<T>({
  required BaseState<dynamic> state,
  required Cancellable? cancellable,
  required Future<T>? future,
  required Future<T> Function()? fFactory,
  required Future<T> Function(Cancellable)? fFactory2,
  required Stream<T>? stream,
  required Stream<T> Function()? sFactory,
  required Stream<T> Function(Cancellable)? sFactory2,
  required bool? cancelOnError,
  required void Function(T) onValue,
  required void Function(Object, StackTrace) onError,
}) {
  final can = state.disposable.makeCancellable(father: cancellable);
  if (!can.isAvailable) return;

  void safeOnValue(T value) {
    if (can.isUnavailable) return;
    onValue(value);
  }

  void safeOnError(Object error, StackTrace stackTrace) {
    if (can.isUnavailable) return;
    onError(error, stackTrace);
  }

  void listenFuture(Future<T> future) {
    _runFuture(future.bindCancellable(can), safeOnValue, safeOnError);
  }

  void subStream(Stream<T> stream) {
    stream.bindCancellable(can).listen(
          safeOnValue,
          onError: safeOnError,
          cancelOnError: cancelOnError,
        );
  }

  if (future != null) {
    listenFuture(future);
  }
  if (fFactory != null) {
    try {
      listenFuture(fFactory());
    } catch (error, stackTrace) {
      safeOnError(error, stackTrace);
    }
  }
  if (fFactory2 != null) {
    try {
      listenFuture(fFactory2(can.makeCancellable()));
    } catch (error, stackTrace) {
      safeOnError(error, stackTrace);
    }
  }

  if (stream != null) {
    subStream(stream);
  }
  if (sFactory != null) {
    try {
      subStream(sFactory());
    } catch (error, stackTrace) {
      safeOnError(error, stackTrace);
    }
  }
  if (sFactory2 != null) {
    try {
      subStream(sFactory2(can.makeCancellable()));
    } catch (error, stackTrace) {
      safeOnError(error, stackTrace);
    }
  }
}

void _runFuture<T>(
  Future<T> future,
  void Function(T) onValue,
  void Function(Object, StackTrace) onError,
) async {
  try {
    final result = await future;
    onValue(result);
  } catch (error, stackTrace) {
    onError(error, stackTrace);
  }
}

void _validateOnError(Function onError) {
  if (onError is! dynamic Function(Object, StackTrace) &&
      onError is! dynamic Function(Object) &&
      onError is! dynamic Function()) {
    throw ArgumentError.value(
      onError,
      'onError',
      'Error handler must accept one Object or one Object and a StackTrace as arguments',
    );
  }
}

bool _safeRunOnError<T>(
  Function? onError,
  Object error,
  StackTrace stackTrace,
  void Function(T) setValue,
) {
  if (onError == null) return false;
  _validateOnError(onError);
  final dynamic errResult;
  if (onError is dynamic Function(Object, StackTrace)) {
    errResult = onError(error, stackTrace);
  } else if (onError is dynamic Function(Object)) {
    errResult = onError(error);
  } else if (onError is dynamic Function()) {
    errResult = onError();
  } else {
    return false;
  }
  if (errResult is T) {
    setValue(errResult);
    return true;
  }
  return false;
}
