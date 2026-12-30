import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/pure_state.dart';
import 'package:pure_widgets/src/state/state_scope.dart';

// Test state class
class TestPureState extends PureState {
  TestPureState({required super.states, required this.label});
  final String label;

  @override
  List<Object?> get props => [...super.props, label];
}

class OtherPureState extends PureState {
  OtherPureState({required super.states});
}

void main() {
  group('PureStateScope', () {
    testWidgets('provides flags to descendants', (tester) async {
      ValueListenable<Set<WidgetState>>? capturedController;
      final testState = TestPureState(states: const {WidgetState.focused, WidgetState.hovered}, label: 'test');

      await tester.pumpWidget(
        PureStateScope<TestPureState>(
          value: testState,
          child: Builder(
            builder: (context) {
              capturedController = PureState.flagsOf<TestPureState>(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(capturedController, isNotNull);
      expect(capturedController!.value, contains(WidgetState.focused));
      expect(capturedController!.value, contains(WidgetState.hovered));
    });

    testWidgets('updates flags when states change', (tester) async {
      ValueListenable<Set<WidgetState>>? capturedController;
      var testState = TestPureState(states: const {WidgetState.focused}, label: 'test');

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: PureStateScope<TestPureState>(
                value: testState,
                child: Builder(
                  builder: (context) {
                    // Get fresh controller reference each build
                    capturedController = PureState.flagsOf<TestPureState>(context);
                    return Center(
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            testState = TestPureState(
                              states: const {WidgetState.focused, WidgetState.pressed},
                              label: 'test',
                            );
                          });
                        },
                        child: const Text('Update'),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );

      // Initial state
      expect(capturedController!.value, equals({WidgetState.focused}));

      // Tap to update states
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      // Controller should be updated (the same controller instance is updated)
      expect(capturedController!.value, equals({WidgetState.focused, WidgetState.pressed}));
    });

    testWidgets('flagsOf subscribes only to flag changes without rebuilding the reader', (tester) async {
      var builds = 0;
      var notifications = 0;
      void listener() => notifications++;
      late ValueListenable<Set<WidgetState>> flags;
      final reader = Builder(
        builder: (context) {
          builds++;
          flags = PureState.flagsOf<TestPureState>(context);
          return const SizedBox();
        },
      );
      Widget scope(String label, Set<WidgetState> states) => PureStateScope(
        value: TestPureState(states: states, label: label),
        child: reader,
      );
      await tester.pumpWidget(scope('a', {WidgetState.focused}));
      final retained = flags.value;
      flags.addListener(listener);
      await tester.pumpWidget(scope('b', {WidgetState.focused}));
      expect(notifications, 0);
      await tester.pumpWidget(scope('b', {WidgetState.pressed}));
      expect(notifications, 1);
      expect(builds, 1);
      expect(retained, {WidgetState.focused});
      expect(flags.value, {WidgetState.pressed});
      flags.removeListener(listener);
      await tester.pumpWidget(scope('b', {}));
      expect(notifications, 1);
    });

    testWidgets('maybeFlagsOf returns null when no scope', (tester) async {
      ValueListenable<Set<WidgetState>>? capturedController;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            capturedController = PureState.maybeFlagsOf<TestPureState>(context);
            return const SizedBox();
          },
        ),
      );

      expect(capturedController, isNull);
    });

    testWidgets('flagsOf throws when no scope', (tester) async {
      await tester.pumpWidget(Builder(builder: (context) => const SizedBox()));

      expect(
        () => PureState.flagsOf<TestPureState>(tester.element(find.byType(SizedBox))),
        throwsA(
          isA<FlutterError>().having(
            (error) => error.toStringDeep(),
            'diagnostics',
            allOf(
              contains('PureStateScope<TestPureState>'),
              contains('must match the scope exactly'),
              contains('The context used was'),
            ),
          ),
        ),
      );
    });

    testWidgets('typed lookup skips unrelated nested scopes', (tester) async {
      ValueListenable<Set<WidgetState>>? outerController;
      ValueListenable<Set<WidgetState>>? resolvedController;

      await tester.pumpWidget(
        PureStateScope<TestPureState>(
          value: TestPureState(states: const {WidgetState.focused}, label: 'outer'),
          child: Builder(
            builder: (outerContext) {
              outerController = PureState.flagsOf<TestPureState>(outerContext);
              return PureStateScope<OtherPureState>(
                value: OtherPureState(states: const {WidgetState.hovered}),
                child: Builder(
                  builder: (innerContext) {
                    resolvedController = PureState.flagsOf<TestPureState>(innerContext);
                    return const SizedBox();
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(resolvedController, same(outerController));
      expect(resolvedController!.value, {WidgetState.focused});
    });

    testWidgets('dependents rebuild when only subclass props change, not for an equal snapshot', (tester) async {
      _LabelProbe.builds = 0;
      Widget build(String label, Set<WidgetState> states) => PureStateScope<TestPureState>(
        value: TestPureState(states: states, label: label),
        child: const _LabelProbe(),
      );

      await tester.pumpWidget(build('a', {WidgetState.hovered, WidgetState.focused}));
      await tester.pumpWidget(build('a', {WidgetState.focused, WidgetState.hovered}));
      expect(_LabelProbe.builds, 1);

      await tester.pumpWidget(build('b', {WidgetState.focused, WidgetState.hovered}));
      expect(_LabelProbe.builds, 2);
      expect(_LabelProbe.last, 'b');
    });
  });
}

class _LabelProbe extends StatelessWidget {
  const _LabelProbe();

  static int builds = 0;
  static String? last;

  @override
  Widget build(BuildContext context) {
    builds++;
    last = PureState.of<TestPureState>(context).label;

    return const SizedBox();
  }
}
