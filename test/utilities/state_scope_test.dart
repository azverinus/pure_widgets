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
    testWidgets('provides controller to descendants', (tester) async {
      WidgetStatesController? capturedController;
      final testState = TestPureState(states: const {WidgetState.focused, WidgetState.hovered}, label: 'test');

      await tester.pumpWidget(
        PureStateScope<TestPureState>(
          value: testState,
          child: Builder(
            builder: (context) {
              capturedController = PureState.controllerOf<TestPureState>(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(capturedController, isNotNull);
      expect(capturedController!.value, contains(WidgetState.focused));
      expect(capturedController!.value, contains(WidgetState.hovered));
    });

    testWidgets('updates controller when states change', (tester) async {
      WidgetStatesController? capturedController;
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
                    capturedController = PureState.controllerOf<TestPureState>(context);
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

    testWidgets('controllerOf does not create dependency', (tester) async {
      var buildCount = 0;
      WidgetStatesController? capturedController;
      final testState = TestPureState(states: const {WidgetState.focused}, label: 'test');

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: PureStateScope<TestPureState>(
            value: testState,
            child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Column(
                  children: [
                    Builder(
                      builder: (context) {
                        buildCount++;
                        capturedController = PureState.controllerOf<TestPureState>(context);
                        return Text('Build count: $buildCount');
                      },
                    ),
                    TextButton(
                      onPressed: () {
                        // Manually update the controller value
                        capturedController!.value = {WidgetState.pressed};
                      },
                      child: const Text('Update'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(buildCount, equals(1));

      // Update controller value directly
      await tester.tap(find.byType(TextButton));
      await tester.pump();

      // Build count should not increase since controllerOf doesn't create dependency
      expect(buildCount, equals(1));
      expect(capturedController!.value, equals({WidgetState.pressed}));
    });

    testWidgets('maybeControllerOf returns null when no scope', (tester) async {
      WidgetStatesController? capturedController;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            capturedController = PureState.maybeControllerOf<TestPureState>(context);
            return const SizedBox();
          },
        ),
      );

      expect(capturedController, isNull);
    });

    testWidgets('controllerOf throws when no scope', (tester) async {
      await tester.pumpWidget(Builder(builder: (context) => const SizedBox()));

      expect(
        () => PureState.controllerOf<TestPureState>(tester.element(find.byType(SizedBox))),
        throwsA(isA<FlutterError>()),
      );
    });

    testWidgets('typed lookup skips unrelated nested scopes', (tester) async {
      WidgetStatesController? outerController;
      WidgetStatesController? resolvedController;

      await tester.pumpWidget(
        PureStateScope<TestPureState>(
          value: TestPureState(states: const {WidgetState.focused}, label: 'outer'),
          child: Builder(
            builder: (outerContext) {
              outerController = PureState.controllerOf<TestPureState>(outerContext);
              return PureStateScope<OtherPureState>(
                value: OtherPureState(states: const {WidgetState.hovered}),
                child: Builder(
                  builder: (innerContext) {
                    resolvedController = PureState.controllerOf<TestPureState>(innerContext);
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

    testWidgets('the controller accepts in-place updates', (tester) async {
      late WidgetStatesController controller;
      await tester.pumpWidget(
        PureStateScope<OtherPureState>(
          value: OtherPureState(states: const {WidgetState.hovered}),
          child: Builder(
            builder: (context) {
              controller = PureState.controllerOf<OtherPureState>(context);

              return const SizedBox();
            },
          ),
        ),
      );

      expect(() => controller.update(WidgetState.pressed, true), returnsNormally);
      expect(controller.value, {WidgetState.hovered, WidgetState.pressed});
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
