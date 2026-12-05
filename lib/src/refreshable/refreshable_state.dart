import 'dart:async';

import 'package:an_pager/an_pager.dart';
import 'package:an_reactive_state/an_reactive_state.dart';
import 'package:an_state/src/ext/async_data_state_ext.dart';
import 'package:an_state/src/tools.dart';
import 'package:an_viewmodel/an_viewmodel.dart';
import 'package:cancellable/cancellable.dart';

/// 可刷新的响应式状态类，封装了异步数据 [AsyncData] 的刷新和重新加载操作。
///
/// 继承自 [RState<AsyncData<T>>]，适用于需要支持下拉刷新、带旧数据加载指示、重新加载等功能的界面数据状态管理。
class RefreshableState<T> extends RState<AsyncData<T>> {
  /// 数据加载器函数，用于获取数据。
  final FutureOr<T> Function(Cancellable)? _reloader;

  /// 用于取消当前重新加载任务的可取消句柄。
  Cancellable? _reloading;

  /// 用于取消当前刷新任务的可取消句柄。
  Cancellable? _refreshing;

  /// 标记是否已由外部调用或副作用触发过加载，避免初始化微任务重复触发。
  bool _hasTriggeredLoad = false;

  /// 创建一个 [RefreshableState] 实例。
  ///
  /// [initialValue] 为初始数据值；若未提供（或可空类型未开启 [initialAllowNull] 时为 `null`），
  /// 则初始状态默认为 [AsyncData.loading]。
  /// [initialAllowNull] 当 [T] 为可空类型且 [initialValue] 为 `null` 时，是否将其视为有效初始数据
  /// （[AsyncData.data]）而非加载中（[AsyncData.loading]），默认为 `false`。
  /// [reloader] 为异步数据加载逻辑，在非追踪上下文中执行，不会自动追踪其中读取的 `state`；
  /// 如需根据依赖的 `state` 自动触发刷新或重载，请使用 [stateOfRefreshable] 的 `autoRefreshEffect` / `autoReloadEffect`。
  /// [cancellable] 可选的取消句柄，用于绑定当前状态的生命周期。
  /// [equals] 可选的状态值相等性比较器。
  /// [autoLoad] 是否在初始化时自动加载数据，默认为 `true`：
  /// - `true`: 在微任务中自动调用 [reloadData]（保留旧数据加载模式）；
  /// - `false`: 在微任务中自动调用 [refreshData]（清空旧数据刷新模式）；
  /// - `null`: 不自动加载，需后续手动触发。
  RefreshableState({
    T? initialValue,
    bool initialAllowNull = false,
    required FutureOr<T> Function(Cancellable) reloader,
    Cancellable? cancellable,
    RStateEquality<AsyncData<T>>? equals,
    bool? autoLoad = true,
  }) : this._(
          initialValue: initialValue,
          initialAllowNull: initialAllowNull,
          reloader: reloader,
          cancellable: cancellable,
          equals: equals,
          autoLoad: autoLoad,
        );

  RefreshableState._({
    T? initialValue,
    bool initialAllowNull = false,
    FutureOr<T> Function(Cancellable)? reloader,
    super.cancellable,
    super.equals,
    bool? autoLoad = true,
  })  : _reloader = reloader,
        super(
          initialValue:
              initialValue is T && (initialValue != null || initialAllowNull)
                  ? AsyncData<T>.data(initialValue)
                  : AsyncData<T>.loading(),
        ) {
    if (autoLoad == true) {
      Future.microtask(() {
        if (!_hasTriggeredLoad) reloadData();
      });
    } else if (autoLoad == false) {
      Future.microtask(() {
        if (!_hasTriggeredLoad) refreshData();
      });
    }
  }

  void _cancelPendingTasks() {
    _reloading?.cancel();
    _refreshing?.cancel();
  }

  Future<void> _executeLoad<R>({
    required Cancellable? cancellable,
    required bool preserveData,
    void Function()? beforeLoad,
    required FutureOr<R> Function(Cancellable loading) loader,
    required T Function(R result) onSuccess,
  }) async {
    _cancelPendingTasks();
    final loading = makeLiveCancellable(other: cancellable);
    if (loading.isUnavailable) return;
    _hasTriggeredLoad = true;
    beforeLoad?.call();
    if (preserveData) {
      untracked(toDataLoading);
      _reloading = loading;
    } else {
      toLoading();
      _refreshing = loading;
    }
    try {
      final result = await untracked(() => loader(loading));
      if (loading.isAvailable) {
        toData(onSuccess(result));
      }
    } catch (e, st) {
      if (loading.isAvailable) {
        if (preserveData) {
          untracked(() => toDataError(e, st));
        } else {
          toError(e, st);
        }
      }
    } finally {
      if (identical(_refreshing, loading)) _refreshing = null;
      if (identical(_reloading, loading)) _reloading = null;
      loading.cancel();
    }
  }

  /// 重新刷新整个内容，清理旧数据。
  ///
  /// 先将状态切换为纯加载中状态 [AsyncData.loading]，并重新执行 [_reloader]。
  /// [cancellable] 可选的取消句柄，用于取消本次刷新操作。
  Future<void> refreshData({Cancellable? cancellable}) {
    final reloader = _reloader;
    if (reloader == null) return Future.value();
    return _executeLoad<T>(
      cancellable: cancellable,
      preserveData: false,
      loader: reloader,
      onSuccess: (result) => result,
    );
  }

  /// 重新加载内容，如果有旧数据则保留旧数据。
  ///
  /// 先将状态切换为带有旧数据的加载状态（[AsyncData.dataLoading]），并重新执行 [_reloader]。
  /// 加载成功后更新数据为 [AsyncData.data]，如果失败则转换为带有旧数据的错误状态 [AsyncData.dataError]。
  /// [cancellable] 可选的取消句柄，用于取消本次重新加载操作。
  Future<void> reloadData({Cancellable? cancellable}) {
    final reloader = _reloader;
    if (reloader == null) return Future.value();
    return _executeLoad<T>(
      cancellable: cancellable,
      preserveData: true,
      loader: reloader,
      onSuccess: (result) => result,
    );
  }
}

/// 支持分页加载的可刷新响应式状态类。
///
/// 继承自 [RefreshableState]，专门用于管理基于 [BasePager] 的分页列表数据。
/// - [T]: 列表中单个元素的数据类型。
/// - [K]: 分页 Key 的类型（如页码 `int` 或游标 `String`）。
/// - [P]: 继承自 [BasePager<T, K, P>] 的具体分页响应对象类型。
class RefreshablePagerState<T, K, P extends BasePager<T, K, P>>
    extends RefreshableState<List<T>> {
  /// 已加载的所有页面数据列表。
  final List<P> _pages = [];

  /// 分页数据加载器函数，接收可取消句柄和下一页的 Key。
  final FutureOr<P> Function(Cancellable, K? nextPageKey) _pageLoader;

  /// 用于取消当前加载下一页任务的可取消句柄。
  Cancellable? _loading;

  /// 获取当前已加载的所有页面对象 [BasePager] 列表（允许外部便捷调整条目）。
  List<P> get pages => _pages;

  /// 创建一个 [RefreshablePagerState] 实例。
  ///
  /// [pageLoader] 为分页数据加载逻辑，在非追踪上下文中执行，不会自动追踪其中读取的 `state`；
  /// 如需根据依赖的 `state` 自动触发刷新或重载，请使用 [stateOfRefreshablePager] 的 `autoRefreshEffect` / `autoReloadEffect`。
  /// [first] 可选的首页数据。
  /// [cancellable] 可选的生命周期取消句柄。
  /// [equals] 可选的状态值相等性比较器。
  /// [autoLoad] 是否在初始化时自动加载首页数据，默认为 `true`：
  /// - `true`: 重新加载首页数据；
  /// - `false`: 刷新首页数据；
  /// - `null`: 不自动加载。
  RefreshablePagerState({
    required FutureOr<P> Function(Cancellable, K?) pageLoader,
    P? first,
    super.cancellable,
    super.equals,
    super.autoLoad = true,
  })  : _pageLoader = pageLoader,
        super._(initialValue: first == null ? null : List.of(first.data)) {
    if (first != null) {
      _pages.add(first);
    }
  }

  @override
  void _cancelPendingTasks() {
    super._cancelPendingTasks();
    _loading?.cancel();
  }

  /// 加载下一页数据。
  ///
  /// 根据最后一页的 [BasePager.nextPageKey] 获取下一页数据，并将其追加到当前列表末尾；
  /// 若 [pages] 为空（尚未加载首页），则会以 `nextPageKey == null` 加载第一页数据。
  /// 发生错误时不会向外抛出异常，而是统一通过 [toDataError] 转为 [AsyncData] 错误状态（保留已有数据）。
  /// 并发调用时的互斥行为由外部调用方控制。
  /// [cancellable] 可选的取消句柄，用于取消本次加载下一页操作。
  Future<void> loadNextPage({Cancellable? cancellable}) async {
    _cancelPendingTasks();
    final loading = makeLiveCancellable(other: cancellable);
    if (loading.isUnavailable) return;
    _hasTriggeredLoad = true;
    _loading = loading;
    try {
      final page = await untracked(
          () => _pageLoader(loading, _pages.lastOrNull?.nextPageKey));
      if (loading.isUnavailable) return;
      _pages.add(page);
      untracked(() {
        if (hasData) {
          toData([...data, ...page.data]);
        } else {
          toData(List.of(page.data));
        }
      });
    } catch (e, st) {
      if (loading.isAvailable) {
        untracked(() => toDataError(e, st));
      }
    } finally {
      if (identical(_loading, loading)) _loading = null;
      loading.cancel();
    }
  }

  /// 重新刷新整个分页内容，清理所有旧页面和旧数据。
  ///
  /// 清空已有页面 [_pages]，将状态切换为 [AsyncData.loading]，并重新加载第一页数据。
  /// [cancellable] 可选的取消句柄，用于取消本次刷新操作。
  @override
  Future<void> refreshData({Cancellable? cancellable}) => _executeLoad<P>(
        cancellable: cancellable,
        preserveData: false,
        beforeLoad: _pages.clear,
        loader: (loading) => _pageLoader(loading, null),
        onSuccess: (result) {
          _pages.add(result);
          return List.of(result.data);
        },
      );

  /// 重新加载第一页内容，保留现有数据直到新数据请求完成。
  ///
  /// 将状态切换为 [AsyncData.dataLoading]，重新加载第一页数据，并在成功后替换现有页面列表与数据。
  /// [cancellable] 可选的取消句柄，用于取消本次重新加载操作。
  @override
  Future<void> reloadData({Cancellable? cancellable}) => _executeLoad<P>(
        cancellable: cancellable,
        preserveData: true,
        loader: (loading) => _pageLoader(loading, null),
        onSuccess: (result) {
          _pages
            ..clear()
            ..add(result);
          return List.of(result.data);
        },
      );
}

void _bindAutoEffects(
  RefreshableState<dynamic> state, {
  bool Function()? autoRefreshEffect,
  bool Function()? autoReloadEffect,
}) {
  if (autoRefreshEffect != null) {
    effect(() {
      if (autoRefreshEffect()) {
        untracked(state.refreshData);
      }
    }, cancellable: state.makeLiveCancellable());
  }
  if (autoReloadEffect != null) {
    effect(() {
      if (autoReloadEffect()) {
        untracked(state.reloadData);
      }
    }, cancellable: state.makeLiveCancellable());
  }
}

/// 创建一个可刷新响应式状态 [RefreshableState] 的工厂函数。
///
/// 返回一个 [RStateOf<RefreshableState<T>>] 状态定义工厂，可配合 `stateOf(...)` 或 `context.rememberState(...)` 使用。
///
/// [reloader] 异步数据加载逻辑函数，接收可取消句柄 [Cancellable]。注意：该加载函数不会自动追踪其中读取的 `state`，
/// 如需追踪依赖的 `state` 变化，请使用 [autoRefreshEffect] 或 [autoReloadEffect]。
/// [initialValue] 可选的初始数据值；若不提供则默认为加载中状态。
/// [initialAllowNull] 当 [T] 为可空类型且 [initialValue] 为 `null` 时，是否将其视为有效初始数据。
/// [equals] 可选的状态值相等性比较器。
/// [autoLoad] 是否在初始化时自动触发加载。
/// [autoRefreshEffect] 可选的自动刷新副作用闭包，会自动追踪其中读取的依赖 `state`，变化且返回 `true` 时自动触发 [RefreshableState.refreshData]。
/// [autoReloadEffect] 可选的自动重载副作用闭包，会自动追踪其中读取的依赖 `state`，变化且返回 `true` 时自动触发 [RefreshableState.reloadData]。
/// [debugLabel] 可选的调试标签。
RStateOf<RefreshableState<T>> stateOfRefreshable<T>(
  FutureOr<T> Function(Cancellable) reloader, {
  T? initialValue,
  bool initialAllowNull = false,
  RStateEquality<AsyncData<T>>? equals,
  bool? autoLoad = true,
  bool Function()? autoRefreshEffect,
  bool Function()? autoReloadEffect,
  String? debugLabel,
}) =>
    (cancellable) {
      final state = RefreshableState<T>(
          reloader: reloader,
          initialValue: initialValue,
          initialAllowNull: initialAllowNull,
          cancellable: cancellable,
          equals: equals,
          autoLoad: autoLoad);
      _bindAutoEffects(
        state,
        autoRefreshEffect: autoRefreshEffect,
        autoReloadEffect: autoReloadEffect,
      );
      return state;
    };

/// 创建一个支持分页加载的可刷新响应式状态 [RefreshablePagerState] 的工厂函数。
///
/// 返回一个 [RStateOf<RefreshablePagerState<T, K, P>>] 状态定义工厂，可配合 `stateOf(...)` 或 `context.rememberState(...)` 使用。
///
/// [pageLoader] 分页数据加载逻辑函数，接收可取消句柄 [Cancellable] 与下一页的 Key。注意：该加载函数不会自动追踪其中读取的 `state`，
/// 如需追踪依赖的 `state` 变化，请使用 [autoRefreshEffect] 或 [autoReloadEffect]。
/// [first] 可选的首页预加载分页数据。
/// [equals] 可选的状态值相等性比较器。
/// [autoLoad] 是否在初始化时自动触发首页加载。
/// [autoRefreshEffect] 可选的自动刷新副作用闭包，会自动追踪其中读取的依赖 `state`，变化且返回 `true` 时自动触发 [RefreshablePagerState.refreshData]。
/// [autoReloadEffect] 可选的自动重载副作用闭包，会自动追踪其中读取的依赖 `state`，变化且返回 `true` 时自动触发 [RefreshablePagerState.reloadData]。
/// [debugLabel] 可选的调试标签。
RStateOf<RefreshablePagerState<T, K, P>>
    stateOfRefreshablePager<T, K, P extends BasePager<T, K, P>>(
  FutureOr<P> Function(Cancellable, K?) pageLoader, {
  P? first,
  RStateEquality<AsyncData<List<T>>>? equals,
  bool? autoLoad = true,
  bool Function()? autoRefreshEffect,
  bool Function()? autoReloadEffect,
  String? debugLabel,
}) =>
        (cancellable) {
          final state = RefreshablePagerState<T, K, P>(
              pageLoader: pageLoader,
              first: first,
              cancellable: cancellable,
              equals: equals,
              autoLoad: autoLoad);
          _bindAutoEffects(
            state,
            autoRefreshEffect: autoRefreshEffect,
            autoReloadEffect: autoReloadEffect,
          );
          return state;
        };
