import 'package:an_lifecycle_cancellable/an_lifecycle_cancellable.dart';
import 'package:an_reactive_state/an_reactive_state.dart';
import 'package:an_state/src/tools.dart';
import 'package:cancellable/cancellable.dart';
import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';

/// 创建一个可变响应式状态 [RState] 的工厂函数。
///
/// [value] 状态的初始值。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<RState<T>> stateOfValue<T>(T value,
        {RStateEquality<T>? equals, String? debugLabel}) =>
    (cancellable) =>
        RState(initialValue: value, equals: equals, cancellable: cancellable);

/// 通过计算器闭包创建一个可变响应式状态 [RState] 的工厂函数。
///
/// [computer] 提供初始值的计算逻辑闭包。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<RState<T>> stateOfMutableComputation<T>(RStateComputer<T> computer,
        {RStateEquality<T>? equals, String? debugLabel}) =>
    (cancellable) =>
        RState(computer: computer, equals: equals, cancellable: cancellable);

/// 通过计算器闭包创建一个可变响应式状态 [RState] 的工厂函数。
///
/// [computer] 提供初始值的计算逻辑闭包。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<RState<T>> stateOfMutableComputed<T>(RStateComputer<T> computer,
        {RStateEquality<T>? equals, String? debugLabel}) =>
    stateOfMutableComputation(computer, equals: equals, debugLabel: debugLabel);

/// 创建一个计算状态 [ComputedState] 的工厂函数。
///
/// [computer] 定义计算逻辑，会自动追踪并收集依赖。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<ComputedState<T>> stateOfComputation<T>(RStateComputer<T> computer,
        {RStateEquality<T>? equals, String? debugLabel}) =>
    (cancellable) => ComputedState(
        computer: computer, equals: equals, cancellable: cancellable);

/// 创建一个计算状态 [ComputedState] 的工厂函数。
///
/// [computer] 定义计算逻辑，会自动追踪并收集依赖。
/// [equals] 可选的状态值相等性比较器。
/// [debugLabel] 可选的调试标签。
RStateOf<ComputedState<T>> stateOfComputed<T>(RStateComputer<T> computer,
        {RStateEquality<T>? equals, String? debugLabel}) =>
    stateOfComputation(computer, equals: equals, debugLabel: debugLabel);

/// 为任意类型 [T] 提供转换为响应式状态工厂的便捷扩展。
extension AnyAsStateExt<T> on T {
  /// 将当前值转换为可变状态工厂 [RStateOf<RState<T>>]。
  RStateOf<RState<T>> get asStateOf => stateOfValue<T>(this);

  /// 将当前值转换为可变可空状态工厂 [RStateOf<RState<T?>>]。
  RStateOf<RState<T?>> get asStateOfNullable => stateOfValue<T?>(this);
}

/// 为 [List] 提供转换为响应式列表状态工厂的便捷扩展。
extension ListAsStateExt<T> on List<T> {
  /// 将当前列表拷贝转换为可变列表状态工厂 [RStateOf<RState<List<T>>>]。
  ///
  /// 默认使用 [ListEquality] 作为相等性比较器。
  RStateOf<RState<List<T>>> get asStateOf =>
      stateOfValue<List<T>>(List.of(this), equals: ListEquality<T>().equals);

  /// 将当前列表拷贝转换为可变可空列表状态工厂 [RStateOf<RState<List<T>?>>]。
  ///
  /// 默认使用 [ListEquality] 作为相等性比较器。
  RStateOf<RState<List<T>?>> get asStateOfNullable =>
      stateOfValue<List<T>?>(List.of(this), equals: ListEquality<T>().equals);
}

/// 创建一个响应式列表状态工厂 [RStateOf<RState<List<T>>>]。
///
/// [source] 可选的初始列表数据源。
RStateOf<RState<List<T>>> stateOfList<T>({List<T>? source}) =>
    stateOfValue<List<T>>(source == null ? <T>[] : List.of(source),
        equals: ListEquality<T>().equals);

/// 为 [Map] 提供转换为响应式映射状态工厂的便捷扩展。
extension MapAsStateExt<K, V> on Map<K, V> {
  /// 将当前映射拷贝转换为可变映射状态工厂 [RStateOf<RState<Map<K, V>>>]。
  ///
  /// 默认使用 [MapEquality] 作为相等性比较器。
  RStateOf<RState<Map<K, V>>> get asStateOf =>
      stateOfValue<Map<K, V>>(Map.of(this), equals: MapEquality<K, V>().equals);

  /// 将当前映射拷贝转换为可变可空映射状态工厂 [RStateOf<RState<Map<K, V>?>>]。
  ///
  /// 默认使用 [MapEquality] 作为相等性比较器。
  RStateOf<RState<Map<K, V>?>> get asStateOfNullable =>
      stateOfValue<Map<K, V>?>(Map.of(this),
          equals: MapEquality<K, V>().equals);
}

/// 创建一个响应式映射状态工厂 [RStateOf<RState<Map<K, V>>>]。
///
/// [source] 可选的初始映射数据源。
RStateOf<RState<Map<K, V>>> stateOfMap<K, V>({Map<K, V>? source}) =>
    stateOfValue<Map<K, V>>(source == null ? <K, V>{} : Map<K, V>.of(source),
        equals: MapEquality<K, V>().equals);

/// 为 [Set] 提供转换为响应式集合状态工厂的便捷扩展。
extension SetAsStateExt<E> on Set<E> {
  /// 将当前集合拷贝转换为可变可空集合状态工厂 [RStateOf<RState<Set<E>?>>]。
  ///
  /// 默认使用 [SetEquality] 作为相等性比较器。
  RStateOf<RState<Set<E>?>> get asStateOfNullable =>
      stateOfValue<Set<E>?>(Set.of(this), equals: SetEquality<E>().equals);

  /// 将当前集合拷贝转换为可变集合状态工厂 [RStateOf<RState<Set<E>>>]。
  ///
  /// 默认使用 [SetEquality] 作为相等性比较器。
  RStateOf<RState<Set<E>>> get asStateOf =>
      stateOfValue<Set<E>>(Set.of(this), equals: SetEquality<E>().equals);
}

/// 创建一个响应式集合状态工厂 [RStateOf<RState<Set<E>>>]。
///
/// [source] 可选的初始集合数据源。
RStateOf<RState<Set<E>>> stateOfSet<E>({Set<E>? source}) =>
    stateOfValue<Set<E>>(source == null ? <E>{} : Set.of(source),
        equals: SetEquality<E>().equals);

/// 创建一个初始值为 `null` 的可空状态工厂 [RStateOf<RState<T?>>]。
RStateOf<RState<T?>> nullAsStateOf<T>() => stateOfValue<T?>(null);

/// 创建一个初始值为 `null` 的可空状态工厂 [RStateOf<RState<T?>>]。
RStateOf<RState<T?>> stateOfNull<T>() => stateOfValue<T?>(null);

/// 为 [ValueNotifier] 提供转换为响应式状态工厂的便捷扩展。
extension ValueNotifierAsStateExt<T> on ValueNotifier<T> {
  /// 将 [ValueNotifier] 转换为只读的计算状态工厂，并在其值改变时自动刷新状态。
  RStateOf<ComputedState<T>> get asStateOf => (cancellable) {
        final state =
            ComputedState<T>(computer: () => value, cancellable: cancellable);
        addCListener(cancellable, () {
          state.refresh();
        });
        return state;
      };

  /// 将 [ValueNotifier] 转换为可变状态工厂，并在其值改变时自动刷新状态。
  RStateOf<RState<T>> get asStateOfMutable => (cancellable) {
        final state = RState<T>(initialValue: value, cancellable: cancellable);
        addCListener(cancellable, () {
          state.value = value;
        });
        // effect(() {
        //   final v = state.value;
        //   this.value = v;
        // }, cancellable: cancellable);
        return state;
      };
}

/// 将 [ChangeNotifier] 转换为只读的计算状态工厂 [RStateOf<ComputedState<T>>]。
///
/// 当 [changeNotifier] 发出通知时，会自动触发计算状态刷新，并在宿主生命周期结束时自动取消监听。
/// [changeNotifier] 要监听的 [ChangeNotifier] 实例。
/// [computer] 从 [changeNotifier] 中提取或计算目标状态值的函数。
/// [equals] 可选的状态值相等性比较器。
/// [cancellable] 可选的额外取消句柄，用于控制监听何时提前取消。
/// [debugLabel] 可选的调试标签。
RStateOf<ComputedState<T>> stateOfChangeNotifier<T, CN extends ChangeNotifier>(
  CN changeNotifier,
  T Function(CN) computer, {
  RStateEquality<T>? equals,
  Cancellable? cancellable,
  String? debugLabel,
}) {
  return (hostCancellable) {
    final state = ComputedState<T>(
      computer: () => computer(changeNotifier),
      equals: equals,
      cancellable: hostCancellable,
    );
    final can = state.disposable.makeCancellable(father: cancellable);
    if (can.isAvailable) {
      changeNotifier.addCListener(can, () {
        state.refresh();
      });
    }
    return state;
  };
}
