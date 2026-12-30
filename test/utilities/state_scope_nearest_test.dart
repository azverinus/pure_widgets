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

class _Probe extends StatefulWidget {
  const _Probe({required super.key});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  Set<WidgetState>? flags;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    flags = PureStateScope.maybeFlagsOfNearest(context)?.value;
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  group('PureStateScope.flagsOfNearest', () {
    testWidgets('rebinds when a reader moves from no scope into a scope', (tester) async {
      final key = GlobalKey<_ProbeState>();
      final probe = _Probe(key: key);
      await tester.pumpWidget(probe);
      final state = key.currentState!;
      expect(state.flags, isNull);
      await tester.pumpWidget(
        PureStateScope(
          value: _OuterState(states: const {WidgetState.selected}),
          child: probe,
        ),
      );
      expect(key.currentState, same(state));
      expect(state.flags, {WidgetState.selected});
    });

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

      final nearest = PureStateScope.flagsOfNearest(capturedContext);
      final inner = PureStateScope.flagsOf<_InnerState>(capturedContext);
      final outer = PureStateScope.flagsOf<_OuterState>(capturedContext);

      // Type-erased lookup resolves the innermost scope...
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

      expect(
        () => PureStateScope.flagsOfNearest(capturedContext),
        throwsA(
          isA<FlutterError>().having(
            (error) => error.toStringDeep(),
            'diagnostics',
            allOf(contains('No PureStateScope was found'), contains('The context used was')),
          ),
        ),
      );
      expect(PureStateScope.maybeFlagsOfNearest(capturedContext), isNull);
    });
  });
}
