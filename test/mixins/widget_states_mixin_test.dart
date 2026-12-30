// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: cascade_invocations

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/state_mixins.dart';

class TestWidgetWithStatesMixin extends StatefulWidget {
  const TestWidgetWithStatesMixin({
    super.key,
    this.initialStates = const {},
    this.onHoverChanged,
    this.onFocusChanged,
    this.onPressChanged,
    this.onSelectedChanged,
    this.isDisabled = false,
  });

  final Set<WidgetState> initialStates;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onFocusChanged;
  final ValueChanged<bool>? onPressChanged;
  final ValueChanged<bool>? onSelectedChanged;
  final bool isDisabled;

  @override
  State<TestWidgetWithStatesMixin> createState() => _TestWidgetWithStatesMixinState();
}

class _TestWidgetWithStatesMixinState extends State<TestWidgetWithStatesMixin>
    with WidgetStatesMixin<TestWidgetWithStatesMixin> {
  @override
  void initializeWidgetStates() {
    // Set initial states from widget (except disabled which is handled separately)
    for (final state in widget.initialStates) {
      if (state != WidgetState.disabled) {
        updateState(state, true);
      }
    }
    updateDisabledState(widget.isDisabled);
  }

  void simulateHover(bool hovered) {
    updateHoverState(hovered, widget.onHoverChanged);
  }

  void simulateFocus(bool focused) {
    updateFocusState(focused, widget.onFocusChanged);
  }

  void simulatePress(bool pressed) {
    updatePressState(pressed, widget.onPressChanged);
  }

  void simulateSelected(bool selected) {
    updateSelectedState(selected, widget.onSelectedChanged);
  }

  // Public wrapper methods for protected state-modifying methods
  bool testUpdateState(WidgetState state, bool value) => updateState(state, value);
  bool testUpdateDisabledState(bool value) => updateDisabledState(value);

  @override
  Widget build(BuildContext context) => Container(
    width: 100,
    height: 100,
    color: isPressed
        ? Colors.red
        : isHovered
        ? Colors.blue
        : isFocused
        ? Colors.green
        : isSelected
        ? Colors.purple
        : isDisabled
        ? Colors.grey
        : Colors.white,
  );
}

void main() {
  group('WidgetStatesMixin', () {
    group('State initialization', () {
      testWidgets('initializes with empty states by default', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithStatesMixin()));

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.widgetStates, isEmpty);
        expect(state.isFocused, isFalse);
        expect(state.isHovered, isFalse);
        expect(state.isPressed, isFalse);
        expect(state.isDisabled, isFalse);
        expect(state.isSelected, isFalse);
        expect(state.isEnabled, isTrue);
      });

      testWidgets('initializes with provided states', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: TestWidgetWithStatesMixin(
              initialStates: {WidgetState.hovered, WidgetState.focused, WidgetState.selected},
              isDisabled: true,
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.widgetStates, contains(WidgetState.hovered));
        expect(state.widgetStates, contains(WidgetState.focused));
        expect(state.widgetStates, contains(WidgetState.selected));
        expect(state.widgetStates, contains(WidgetState.disabled));
        expect(state.isFocused, isTrue);
        expect(state.isHovered, isTrue);
        expect(state.isPressed, isFalse);
        expect(state.isDisabled, isTrue);
        expect(state.isSelected, isTrue);
        expect(state.isEnabled, isFalse);
      });

      testWidgets('an update re-derives states from the widget', (tester) async {
        Widget buildWidget(bool isDisabled) => MaterialApp(
          home: TestWidgetWithStatesMixin(isDisabled: isDisabled, initialStates: const {WidgetState.hovered}),
        );

        // Start not disabled
        await tester.pumpWidget(buildWidget(false));
        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isDisabled, isFalse);
        expect(state.isHovered, isTrue);

        // Change to disabled
        await tester.pumpWidget(buildWidget(true));
        expect(state.isDisabled, isTrue);
        expect(state.isHovered, isTrue); // Should preserve other states
      });
    });

    group('State getters', () {
      testWidgets('all state getters return correct values', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: TestWidgetWithStatesMixin(
              initialStates: {WidgetState.hovered, WidgetState.focused, WidgetState.pressed, WidgetState.selected},
              isDisabled: true,
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isFocused, isTrue);
        expect(state.isHovered, isTrue);
        expect(state.isPressed, isTrue);
        expect(state.isDisabled, isTrue);
        expect(state.isSelected, isTrue);
        expect(state.isEnabled, isFalse); // Opposite of disabled
      });

      testWidgets('isEnabled returns opposite of isDisabled', (tester) async {
        Widget buildWidget(bool disabled) => MaterialApp(home: TestWidgetWithStatesMixin(isDisabled: disabled));

        // Not disabled
        await tester.pumpWidget(buildWidget(false));
        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isDisabled, isFalse);
        expect(state.isEnabled, isTrue);

        // Disabled
        await tester.pumpWidget(buildWidget(true));
        expect(state.isDisabled, isTrue);
        expect(state.isEnabled, isFalse);
      });
    });

    group('State updates', () {
      testWidgets('updateState changes state and triggers rebuild', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithStatesMixin()));

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isFocused, isFalse);

        // Update state
        final changed = state.testUpdateState(WidgetState.focused, true);
        expect(changed, isTrue);
        expect(state.isFocused, isTrue);

        await tester.pump();

        // Widget should rebuild and show focused state
        final container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.green)); // focused color
      });

      testWidgets('updateState returns false when value does not change', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: TestWidgetWithStatesMixin(initialStates: {WidgetState.hovered})),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isHovered, isTrue);

        // Try to set the same value
        final changed = state.testUpdateState(WidgetState.hovered, true);
        expect(changed, isFalse);
        expect(state.isHovered, isTrue);
      });

      testWidgets('updateState removes state when value is false', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: TestWidgetWithStatesMixin(initialStates: {WidgetState.hovered})),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isHovered, isTrue);

        // Remove state
        final changed = state.testUpdateState(WidgetState.hovered, false);
        expect(changed, isTrue);
        expect(state.isHovered, isFalse);
      });
    });

    group('State update helpers', () {
      testWidgets('updateHoverState calls callback only when state changes', (tester) async {
        bool? lastHoverValue;
        int callbackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: TestWidgetWithStatesMixin(
              onHoverChanged: (hovered) {
                lastHoverValue = hovered;
                callbackCount++;
              },
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Start hover
        state.simulateHover(true);
        await tester.pump();
        expect(lastHoverValue, isTrue);
        expect(callbackCount, equals(1));
        expect(state.isHovered, isTrue);

        // Try to set same value - should not call callback
        state.simulateHover(true);
        await tester.pump();
        expect(callbackCount, equals(1)); // No additional callback

        // End hover
        state.simulateHover(false);
        await tester.pump();
        expect(lastHoverValue, isFalse);
        expect(callbackCount, equals(2));
        expect(state.isHovered, isFalse);
      });

      testWidgets('updateFocusState calls callback only when state changes', (tester) async {
        bool? lastFocusValue;
        int callbackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: TestWidgetWithStatesMixin(
              onFocusChanged: (focused) {
                lastFocusValue = focused;
                callbackCount++;
              },
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Start focus
        state.simulateFocus(true);
        await tester.pump();
        expect(lastFocusValue, isTrue);
        expect(callbackCount, equals(1));
        expect(state.isFocused, isTrue);

        // Try to set same value - should not call callback
        state.simulateFocus(true);
        await tester.pump();
        expect(callbackCount, equals(1)); // No additional callback

        // End focus
        state.simulateFocus(false);
        await tester.pump();
        expect(lastFocusValue, isFalse);
        expect(callbackCount, equals(2));
        expect(state.isFocused, isFalse);
      });

      testWidgets('updatePressState calls callback only when state changes', (tester) async {
        bool? lastPressValue;
        int callbackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: TestWidgetWithStatesMixin(
              onPressChanged: (pressed) {
                lastPressValue = pressed;
                callbackCount++;
              },
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Start press
        state.simulatePress(true);
        await tester.pump();
        expect(lastPressValue, isTrue);
        expect(callbackCount, equals(1));
        expect(state.isPressed, isTrue);

        // Try to set same value - should not call callback
        state.simulatePress(true);
        await tester.pump();
        expect(callbackCount, equals(1)); // No additional callback

        // End press
        state.simulatePress(false);
        await tester.pump();
        expect(lastPressValue, isFalse);
        expect(callbackCount, equals(2));
        expect(state.isPressed, isFalse);
      });

      testWidgets('updateSelectedState calls callback only when state changes', (tester) async {
        bool? lastSelectedValue;
        int callbackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: TestWidgetWithStatesMixin(
              onSelectedChanged: (selected) {
                lastSelectedValue = selected;
                callbackCount++;
              },
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Start selected
        state.simulateSelected(true);
        await tester.pump();
        expect(lastSelectedValue, isTrue);
        expect(callbackCount, equals(1));
        expect(state.isSelected, isTrue);

        // Try to set same value - should not call callback
        state.simulateSelected(true);
        await tester.pump();
        expect(callbackCount, equals(1)); // No additional callback

        // End selected
        state.simulateSelected(false);
        await tester.pump();
        expect(lastSelectedValue, isFalse);
        expect(callbackCount, equals(2));
        expect(state.isSelected, isFalse);
      });

      testWidgets('updateDisabledState works without callback', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithStatesMixin()));

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        expect(state.isDisabled, isFalse);

        // Enable disabled state
        final changed = state.testUpdateDisabledState(true);
        expect(changed, isTrue);
        expect(state.isDisabled, isTrue);
        expect(state.isEnabled, isFalse);

        await tester.pump();

        // Widget should rebuild and show disabled state
        final container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.grey)); // disabled color
      });
    });

    group('Widget rebuilds', () {
      testWidgets('state changes trigger widget rebuilds', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithStatesMixin()));

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Initial state - white background
        Container container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.white));

        // Hover state - blue background
        state.simulateHover(true);
        await tester.pump();
        container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.blue));

        // Press state (higher priority) - red background
        state.simulatePress(true);
        await tester.pump();
        container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.red));

        // Remove press, hover still active - blue background
        state.simulatePress(false);
        await tester.pump();
        container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.blue));
      });

      testWidgets('no rebuild when state does not change', (tester) async {
        int buildCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                buildCount++;
                return const TestWidgetWithStatesMixin(initialStates: {WidgetState.hovered});
              },
            ),
          ),
        );

        expect(buildCount, equals(1));

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Try to set the same state again - should not trigger rebuild
        state.simulateHover(true);
        await tester.pump();

        // Build count should remain the same as no actual state change occurred
        // Note: The mixin widget itself might rebuild, but not the parent Builder
        expect(buildCount, equals(1));
      });
    });

    group('State combinations', () {
      testWidgets('handles multiple simultaneous states', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithStatesMixin()));

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

        // Set multiple states
        state.simulateHover(true);
        state.simulateFocus(true);
        state.simulateSelected(true);
        await tester.pump();

        expect(state.isHovered, isTrue);
        expect(state.isFocused, isTrue);
        expect(state.isSelected, isTrue);
        expect(state.widgetStates.length, equals(3));

        // Press has highest visual priority
        state.simulatePress(true);
        await tester.pump();

        final container = tester.widget<Container>(find.byType(Container));
        expect(container.color, equals(Colors.red)); // press color
      });

      testWidgets('widgetStates returns defensive copy', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: TestWidgetWithStatesMixin(initialStates: {WidgetState.hovered})),
        );

        final state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));
        final stateCopy = state.widgetStates;

        // Modify the copy
        stateCopy.add(WidgetState.focused);

        // Original should not be affected
        expect(state.widgetStates.contains(WidgetState.focused), isFalse);
        expect(state.isFocused, isFalse);
      });
    });
  });

  group('Edge Cases', () {
    testWidgets('updateState when widget is unmounted', (tester) async {
      late _TestWidgetWithStatesMixinState state;

      await tester.pumpWidget(MaterialApp(home: TestWidgetWithStatesMixin(onHoverChanged: (hovered) {})));

      state = tester.state<_TestWidgetWithStatesMixinState>(find.byType(TestWidgetWithStatesMixin));

      // Remove the widget to unmount it
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      // Call updateState on unmounted widget - should not call setState
      expect(() => state.testUpdateState(WidgetState.hovered, true), returnsNormally);
    });
  });

  testWidgets('initializeWidgetStates runs again when the widget updates, as documented', (tester) async {
    await tester.pumpWidget(const _DocHost(enabled: true));
    expect(find.text('enabled'), findsOneWidget);
    await tester.pumpWidget(const _DocHost(enabled: false));
    expect(find.text('disabled'), findsOneWidget);
  });

  testWidgets('a state callback from a host out of the tree waits for the end of the frame', (tester) async {
    final presses = <bool>[];
    final host = GlobalKey<_TestWidgetWithStatesMixinState>();
    late _TestWidgetWithStatesMixinState removed;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _ReleaseOnDispose(
          onDispose: () => removed.simulatePress(false),
          child: TestWidgetWithStatesMixin(key: host, onPressChanged: presses.add),
        ),
      ),
    );
    removed = host.currentState!..simulatePress(true);
    expect(presses, [true]);

    // The release arrives while the tree unmounts, as a cancelled gesture
    // recognizer reports it; the callback runs once the tree is unlocked.
    await tester.pumpWidget(const SizedBox());
    expect(presses, [true, false]);
    expect(removed.isPressed, isFalse);
  });
}

class _DocHost extends StatefulWidget {
  const _DocHost({required this.enabled});

  final bool enabled;

  @override
  State<_DocHost> createState() => _DocHostState();
}

class _DocHostState extends State<_DocHost> with WidgetStatesMixin<_DocHost> {
  @override
  void initializeWidgetStates() {
    updateDisabledState(!widget.enabled);
  }

  @override
  Widget build(BuildContext context) => Text(isDisabled ? 'disabled' : 'enabled', textDirection: TextDirection.ltr);
}

/// Calls [onDispose] when it is disposed, after its child was.
class _ReleaseOnDispose extends StatefulWidget {
  const _ReleaseOnDispose({required this.onDispose, required this.child});

  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_ReleaseOnDispose> createState() => _ReleaseOnDisposeState();
}

class _ReleaseOnDisposeState extends State<_ReleaseOnDispose> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
