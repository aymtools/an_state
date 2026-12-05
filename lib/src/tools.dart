import 'package:an_reactive_state/an_reactive_state.dart';
import 'package:cancellable/cancellable.dart';

/// 状态比较函数定义
typedef RStateEquality<T> = bool Function(T, T);

/// 状态计算函数定义
typedef RStateComputer<T> = T Function();

/// 响应式状态工厂定义
typedef RStateOf<S extends BaseState> = S Function(Cancellable);
