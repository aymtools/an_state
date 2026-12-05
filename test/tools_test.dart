import 'package:an_state/an_state.dart';
import 'package:cancellable/cancellable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stateOfChangeNotifier', () {
    test('should observe ChangeNotifier changes', () {
      final notifier = ValueNotifier(0); // ValueNotifier is a ChangeNotifier
      int computeCount = 0;
      final state = stateOfChangeNotifier(
        notifier,
        (cn) => cn.value * 2,
      )(Cancellable());
      final reactive = ComputedState(
        computer: () {
          computeCount++;
          return state.value;
        },
        cancellable: Cancellable(),
      );

      expect(reactive.value, 0);
      expect(computeCount, 1);

      notifier.value = 1;
      expect(reactive.value, 2);
      expect(computeCount, 2);
    });

    test('should stop observing when cancellable or host is cancelled', () {
      final notifier = ValueNotifier(0);
      final host = Cancellable();
      final manual = Cancellable();
      final state = stateOfChangeNotifier(
        notifier,
        (cn) => cn.value,
        cancellable: manual,
      )(host);

      expect(state.value, 0);
      notifier.value = 1;
      expect(state.value, 1);

      manual.cancel();
      notifier.value = 2;
      expect(state.value, 1);

      final cancelledHost = Cancellable()..cancel();
      final state2 = stateOfChangeNotifier(
        notifier,
        (cn) => cn.value,
      )(cancelledHost);
      notifier.value = 3;
      expect(state2, isA<ComputedState<int>>());
    });
  });
}
