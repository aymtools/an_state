import 'dart:async';

import 'package:an_async_data/an_async_data.dart';
import 'package:an_pager/an_pager.dart';
import 'package:an_state/an_state.dart';
import 'package:cancellable/cancellable.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RefreshableState autoLoad', () {
    // 验证 autoLoad 为 true 时在 microtask 中自动调用 reloadData
    test('autoLoad true triggers reloadData automatically', () async {
      final completer = Completer<int>();
      final state = RefreshableState<int>(
        autoLoad: true,
        reloader: (_) => completer.future,
      );

      expect(state.isLoading, isTrue);
      completer.complete(42);

      await Future.microtask(() {});
      await Future.delayed(Duration.zero);

      expect(state.hasData, isTrue);
      expect(state.data, 42);
    });

    // 验证 autoLoad 为 false 时在 microtask 中自动调用 refreshData
    test('autoLoad false triggers refreshData automatically', () async {
      final completer = Completer<int>();
      final state = RefreshableState<int>(
        initialValue: 100,
        autoLoad: false,
        reloader: (_) => completer.future,
      );

      // 初始数据 100，当 refreshData 被 microtask 触发时，状态会被清理重置为 loading
      await Future.microtask(() {});
      expect(state.isLoading, isTrue);
      expect(state.hasData, isFalse);

      completer.complete(200);
      await Future.delayed(Duration.zero);

      expect(state.data, 200);
    });

    // 验证 autoLoad 为 null 时不自动触发加载
    test('autoLoad null does not trigger automatic loading', () async {
      int callCount = 0;
      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (_) async {
          callCount++;
          return 99;
        },
      );

      await Future.microtask(() {});
      await Future.delayed(Duration.zero);

      expect(callCount, 0);
      expect(state.isLoading, isTrue);
    });
  });

  group('RefreshableState', () {
    // 验证 FutureOr 数据加载器支持同步返回值
    test('FutureOr reloader supports synchronous return values', () async {
      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (_) => 123,
      );

      await state.refreshData();

      expect(state.hasData, isTrue);
      expect(state.data, 123);
    });

    // 验证初始状态：未指定 initialValue 时默认为 loading，指定时为 data
    test('initialValue default vs specified', () {
      final state1 = RefreshableState<int>(
        autoLoad: null,
        reloader: (_) async => 42,
      );
      expect(state1.value, AsyncData<int>.loading());
      expect(state1.isLoading, isTrue);

      final state2 = RefreshableState<int>(
        initialValue: 100,
        autoLoad: null,
        reloader: (_) async => 42,
      );
      expect(state2.value, AsyncData<int>.data(100));
      expect(state2.hasData, isTrue);
      expect(state2.data, 100);
    });

    // 验证 refreshData 成功执行时的状态流转
    test('refreshData success path', () async {
      final completer = Completer<int>();
      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (c) => completer.future,
      );

      final future = state.refreshData();
      expect(state.isLoading, isTrue);
      expect(state.value, AsyncData<int>.loading());

      completer.complete(42);
      await future;

      expect(state.hasData, isTrue);
      expect(state.data, 42);
    });

    // 验证 refreshData 执行发生错误时的状态流转
    test('refreshData error path', () async {
      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (_) async => throw Exception('Fetch failed'),
      );

      await state.refreshData();

      expect(state.isError, isTrue);
      expect(state.error, isA<Exception>());
    });

    // 验证并发调用 refreshData 时，会自动取消先前正在执行的任务
    test('refreshData cancels previous running tasks', () async {
      int callCount = 0;
      final completers = <Completer<int>>[Completer<int>(), Completer<int>()];

      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (c) {
          final index = callCount++;
          return completers[index].future;
        },
      );

      final f1 = state.refreshData();
      final f2 = state.refreshData();

      completers[0].complete(111);
      completers[1].complete(222);

      await Future.wait([f1, f2]);

      expect(state.data, 222);
    });

    // 验证 reloadData 在无旧数据与有旧数据时的状态表现
    test('reloadData when initial state is empty vs when state has data',
        () async {
      final completer1 = Completer<int>();
      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (_) => completer1.future,
      );

      final f1 = state.reloadData();
      expect(state.isLoading, isTrue);

      completer1.complete(10);
      await f1;
      expect(state.data, 10);

      final completer2 = Completer<int>();
      final state2 = RefreshableState<int>(
        initialValue: 10,
        autoLoad: null,
        reloader: (_) => completer2.future,
      );

      final f2 = state2.reloadData();
      expect(state2.value, AsyncData<int>.dataLoading(10));
      expect(state2.hasData, isTrue);
      expect(state2.isLoading, isTrue);

      completer2.complete(20);
      await f2;
      expect(state2.data, 20);
    });

    // 验证 reloadData 出错时保留旧数据并设置为 dataError 状态
    test('reloadData error path preserves old data in dataError', () async {
      final state = RefreshableState<int>(
        initialValue: 100,
        autoLoad: null,
        reloader: (_) async => throw Exception('Reload error'),
      );

      await state.reloadData();

      expect(state.hasData, isTrue);
      expect(state.isError, isTrue);
      expect(state.data, 100);
      expect(state.error, isA<Exception>());
      expect(state.value, isA<AsyncDataError<int>>());
    });

    // 验证使用外部 Cancellable 控制刷新的取消逻辑
    test('refreshData and reloadData with external cancellable', () async {
      final externalCancellable = Cancellable();
      final completer = Completer<int>();

      final state = RefreshableState<int>(
        autoLoad: null,
        reloader: (_) => completer.future,
      );

      final f = state.refreshData(cancellable: externalCancellable);
      externalCancellable.cancel();

      completer.complete(999);
      await f;

      // 由于 Cancellable 已取消，结果不会写入状态
      expect(state.isLoading, isTrue);
    });
  });

  group('RefreshablePagerState autoLoad', () {
    // 验证 RefreshablePagerState 支持 autoLoad 自动初始化分页数据
    test('RefreshablePagerState autoLoad true triggers reloadData', () async {
      final completer = Completer<KPage<String, int>>();
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: true,
        pageLoader: (can, key) => completer.future,
      );

      expect(pagerState.isLoading, isTrue);
      completer.complete(
        KPage(
            data: ['auto_item'],
            hasPrevious: false,
            hasNext: true,
            nextPageKey: 1),
      );

      await Future.microtask(() {});
      await Future.delayed(Duration.zero);

      expect(pagerState.data, ['auto_item']);
      expect(pagerState.pages.length, 1);
    });
  });

  group('RefreshablePagerState', () {
    // 验证分页状态的初始值以及是否指定首页数据
    test('initialValue default vs with first page', () {
      final pagerState1 =
          RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (_, key) async => KPage(
            data: ['a'], hasPrevious: false, hasNext: true, nextPageKey: 1),
      );
      expect(pagerState1.pages, isEmpty);
      expect(pagerState1.value, AsyncData<List<String>>.loading());

      final firstPage = KPage(
          data: const ['item1', 'item2'],
          hasPrevious: false,
          hasNext: true,
          nextPageKey: 1);
      final pagerState2 =
          RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (_, key) async => KPage(
            data: ['a'], hasPrevious: false, hasNext: true, nextPageKey: 2),
        first: firstPage,
      );
      expect(pagerState2.pages, [firstPage]);
      expect(pagerState2.data, ['item1', 'item2']);
    });

    // 验证指定 first 后直接调用 loadNextPage 时使用首页的 nextPageKey，且不污染或受限于不可变列表
    test(
        'loadNextPage after first page uses nextPageKey and keeps pages immutable',
        () async {
      final firstPage = KPage(
          data: List<String>.unmodifiable(['item1', 'item2']),
          hasPrevious: false,
          hasNext: true,
          nextPageKey: 1);
      int? requestedKey;
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        first: firstPage,
        pageLoader: (_, key) async {
          requestedKey = key;
          return KPage(
              data: List<String>.unmodifiable(['item3']),
              hasPrevious: true,
              hasNext: false,
              nextPageKey: 2);
        },
      );

      await pagerState.loadNextPage();

      expect(requestedKey, 1);
      expect(pagerState.pages.length, 2);
      expect(firstPage.data, ['item1', 'item2']);
      expect(pagerState.data, ['item1', 'item2', 'item3']);
    });

    // 验证状态已取消时，autoLoad 微任务和手动刷新不会再触发 loader
    test('cancelled RefreshableState skips microtask autoLoad and refresh',
        () async {
      int callCount = 0;
      final cancellable = Cancellable();
      final state = RefreshableState<int>(
        cancellable: cancellable,
        autoLoad: true,
        reloader: (_) async {
          callCount++;
          return 1;
        },
      );
      cancellable.cancel();

      await Future.microtask(() {});
      await state.refreshData();
      await state.reloadData();

      expect(callCount, 0);
    });

    // 验证分页刷新成功加载第一页并填充 pages 列表
    test('refreshData loads first page and populates pages', () async {
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (can, key) async {
          expect(key, isNull);
          return KPage(
              data: ['p1_item1', 'p1_item2'],
              hasPrevious: false,
              hasNext: true,
              nextPageKey: 1);
        },
      );

      await pagerState.refreshData();

      expect(pagerState.pages.length, 1);
      expect(pagerState.pages.first.nextPageKey, 1);
      expect(pagerState.data, ['p1_item1', 'p1_item2']);
    });

    // 验证 loadNextPage 成功加载下一页并追加到数据列表
    test('loadNextPage appends new page data', () async {
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (can, key) async {
          if (key == null) {
            return KPage(
                data: ['p1_1', 'p1_2'],
                hasPrevious: false,
                hasNext: true,
                nextPageKey: 1);
          } else if (key == 1) {
            return KPage(
                data: ['p2_1', 'p2_2'],
                hasPrevious: true,
                hasNext: false,
                nextPageKey: 2);
          }
          throw Exception('Unexpected key $key');
        },
      );

      await pagerState.refreshData();
      expect(pagerState.data, ['p1_1', 'p1_2']);

      await pagerState.loadNextPage();
      expect(pagerState.pages.length, 2);
      expect(pagerState.data, ['p1_1', 'p1_2', 'p2_1', 'p2_2']);
    });

    // 验证 loadNextPage 发生异常时统一转为 AsyncData 错误状态，不向外抛异常
    test('loadNextPage error handling transitions to AsyncData error',
        () async {
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (can, key) async {
          if (key == null) {
            return KPage(
                data: ['p1'],
                hasPrevious: false,
                hasNext: true,
                nextPageKey: 1);
          }
          throw Exception('Next page failed');
        },
      );

      await pagerState.refreshData();
      expect(pagerState.data, ['p1']);

      await pagerState.loadNextPage();

      expect(pagerState.hasData, isTrue);
      expect(pagerState.isError, isTrue);
      expect(pagerState.data, ['p1']);
      expect(pagerState.error, isA<Exception>());
      expect(pagerState.pages.length, 1);

      // 空状态直接调用 loadNextPage 失败时转为纯错误状态
      final emptyPager = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (_, __) async => throw Exception('First page failed'),
      );
      await emptyPager.loadNextPage();
      expect(emptyPager.hasData, isFalse);
      expect(emptyPager.isError, isTrue);
      expect(emptyPager.error, isA<Exception>());
    });

    // 验证 reloadData 重新加载首页并清空历史 pages
    test('reloadData reloads first page and clears previous pages', () async {
      int fetchCount = 0;
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (can, key) async {
          fetchCount++;
          if (fetchCount == 1) {
            return KPage(
                data: ['v1_1'],
                hasPrevious: false,
                hasNext: true,
                nextPageKey: 1);
          } else {
            return KPage(
                data: ['v2_1', 'v2_2'],
                hasPrevious: false,
                hasNext: true,
                nextPageKey: 10);
          }
        },
      );

      await pagerState.refreshData();
      expect(pagerState.data, ['v1_1']);
      expect(pagerState.pages.length, 1);

      await pagerState.reloadData();
      expect(pagerState.data, ['v2_1', 'v2_2']);
      expect(pagerState.pages.length, 1);
      expect(pagerState.pages.first.nextPageKey, 10);
    });

    // 验证分页 refreshData 异常时的错误处理
    test('refreshData error state in pager', () async {
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (_, __) async => throw Exception('Pager refresh error'),
      );

      await pagerState.refreshData();

      expect(pagerState.isError, isTrue);
      expect(pagerState.error, isA<Exception>());
      expect(pagerState.pages, isEmpty);
    });

    // 验证分页 reloadData 异常时保留旧数据并设为 dataError
    test('reloadData error state in pager preserves data in dataError',
        () async {
      int count = 0;
      final pagerState = RefreshablePagerState<String, int, KPage<String, int>>(
        autoLoad: null,
        pageLoader: (_, __) async {
          count++;
          if (count == 1) {
            return KPage(
                data: ['item'],
                hasPrevious: false,
                hasNext: true,
                nextPageKey: 1);
          }
          throw Exception('Reload failed');
        },
      );

      await pagerState.refreshData();
      expect(pagerState.data, ['item']);

      await pagerState.reloadData();
      expect(pagerState.hasData, isTrue);
      expect(pagerState.isError, isTrue);
      expect(pagerState.data, ['item']);
      expect(pagerState.error, isA<Exception>());
    });
  });

  group('stateOfRefreshable and stateOfRefreshablePager factories', () {
    // 验证 stateOfRefreshable 工厂函数能够正确创建 RefreshableState 实例并工作
    test(
        'stateOfRefreshable creates and initializes RefreshableState correctly',
        () async {
      final stateFactory = stateOfRefreshable<int>(
        (c) async => 999,
        initialValue: 100,
        autoLoad: null,
      );

      final cancellable = Cancellable();
      final refreshableState = stateFactory(cancellable);

      expect(refreshableState.hasData, isTrue);
      expect(refreshableState.data, 100);

      await refreshableState.refreshData();
      expect(refreshableState.data, 999);

      cancellable.cancel();
    });

    // 验证 initialAllowNull 控制可空泛型下 initialValue 为 null 时的初始状态
    test('RefreshableState initialAllowNull handles nullable initialValue', () {
      final loadingByDefault = RefreshableState<String?>(
        autoLoad: null,
        reloader: (_) async => 'loaded',
      );
      expect(loadingByDefault.isLoading, isTrue);
      expect(loadingByDefault.hasData, isFalse);

      final dataNullAllowed = stateOfRefreshable<String?>(
        (_) async => 'loaded',
        initialValue: null,
        initialAllowNull: true,
        autoLoad: null,
      )(Cancellable());
      expect(dataNullAllowed.isLoading, isFalse);
      expect(dataNullAllowed.hasData, isTrue);
      expect(dataNullAllowed.data, isNull);
    });

    // 验证 stateOfRefreshablePager 工厂函数能够正确创建 RefreshablePagerState 实例并工作
    test(
        'stateOfRefreshablePager creates and initializes RefreshablePagerState correctly',
        () async {
      final pagerFactory =
          stateOfRefreshablePager<String, int, KPage<String, int>>(
        (c, key) async {
          return KPage(
              data: ['test_1', 'test_2'],
              hasPrevious: false,
              hasNext: false,
              nextPageKey: 1);
        },
        autoLoad: null,
      );

      final cancellable = Cancellable();
      final pagerState = pagerFactory(cancellable);

      await pagerState.refreshData();
      expect(pagerState.data, ['test_1', 'test_2']);
      expect(pagerState.pages.length, 1);

      cancellable.cancel();
    });

    // 验证 autoRefreshEffect 首次返回 true 时不会与 autoLoad 默认微任务产生重复加载
    test(
        'stateOfRefreshable autoRefreshEffect avoids duplicate load with autoLoad',
        () async {
      final cancellable = Cancellable();
      final query =
          RState<String>(initialValue: 'init', cancellable: cancellable);
      int loadCount = 0;

      final state = stateOfRefreshable<String>(
        (c) async {
          loadCount++;
          return 'res:${query.value}';
        },
        autoRefreshEffect: () => query.value.isNotEmpty,
      )(cancellable);

      await Future.microtask(() {});
      await Future.delayed(Duration.zero);

      expect(loadCount, 1);
      expect(state.data, 'res:init');

      query.value = 'next';
      await Future.delayed(Duration.zero);

      expect(loadCount, 2);
      expect(state.data, 'res:next');

      cancellable.cancel();
    });

    // 验证 autoReloadEffect 首次返回 false 时仍正常执行 autoLoad，并在条件满足时重触发
    test(
        'stateOfRefreshablePager autoReloadEffect triggers on dependency change',
        () async {
      final cancellable = Cancellable();
      final filter = RState<String>(initialValue: '', cancellable: cancellable);
      int loadCount = 0;

      final pager = stateOfRefreshablePager<String, int, KPage<String, int>>(
        (c, key) async {
          loadCount++;
          return KPage(
            data: ['item:${filter.value}'],
            hasPrevious: false,
            hasNext: false,
            nextPageKey: 1,
          );
        },
        autoReloadEffect: () => filter.value.isNotEmpty,
      )(cancellable);

      await Future.microtask(() {});
      await Future.delayed(Duration.zero);

      expect(loadCount, 1);
      expect(pager.data, ['item:']);

      filter.value = 'abc';
      await Future.delayed(Duration.zero);

      expect(loadCount, 2);
      expect(pager.data, ['item:abc']);

      cancellable.cancel();
    });
  });
}
