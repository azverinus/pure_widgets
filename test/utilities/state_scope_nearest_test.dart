import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/pure_state.dart';
import 'package:pure_widgets/src/state/state_scope.dart';

class _OuterState extends PureState {
  _OuterState({required super.states});
}

class _InnerState extends PureState {
  _InnerState({required super.states});
}

void main() {
  group('PureStateScope.controllerOfNearest', () {
    testWidgets('returns the innermost scope of any type', (tester) async {
      late BuildContext capturedContext;

      await tester.pumpWidget(
        PureStateScope<_OuterState>(
          value: _OuterState(states: const {WidgetState.selected}),
          child: PureStateScope<_InnerState>(
            value: _InnerState(states: const {WidgetState.hovered}),
            child: Builder(
              builder: (context) {
                capturedContext = context;

                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final nearest = PureStateScope.controllerOfNearest(capturedContext);
      final inner = PureStateScope.controllerOf<_InnerState>(capturedContext);
      final outer = PureStateScope.controllerOf<_OuterState>(capturedContext);

      // Type-erased walk resolves the innermost scope...
      expect(identical(nearest, inner), isTrue);
      expect(identical(nearest, outer), isFalse);
      // ...while the typed lookup still reaches the outer scope by type.
      expect(outer.value, contains(WidgetState.selected));
      expect(nearest.value, contains(WidgetState.hovered));
    });

    testWidgets('throws a FlutterError without any scope', (tester) async {
      late BuildContext capturedContext;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            capturedContext = context;

            return const SizedBox.shrink();
          },
        ),
      );

      expect(() => PureStateScope.controllerOfNearest(capturedContext), throwsFlutterError);
      expect(PureStateScope.maybeControllerOfNearest(capturedContext), isNull);
    });
  });
}
