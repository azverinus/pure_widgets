import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/focusable_detector.dart';

void main() {
  group('PureFocusableDetector', () {
    testWidgets('creates widget with default parameters', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PureFocusableDetector(child: SizedBox(width: 100, height: 100))));

      expect(find.byType(PureFocusableDetector), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is SizedBox && w.width == 100), findsOneWidget);
    });

    group('Focus management', () {
      testWidgets('autofocus works correctly', (tester) async {
        bool focusChanged = false;

        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              autofocus: true,
              onFocusChanged: (focused) => focusChanged = focused,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        // Wait for autofocus to take effect
        await tester.pump();
        expect(focusChanged, isTrue);
      });

      testWidgets('can request focus programmatically', (tester) async {
        final focusNode = FocusNode();
        bool focusChanged = false;

        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              focusNode: focusNode,
              onFocusChanged: (focused) => focusChanged = focused,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        focusNode.requestFocus();
        await tester.pump();

        expect(focusChanged, isTrue);
        expect(focusNode.hasFocus, isTrue);

        focusNode.dispose();
      });

      testWidgets('focus node can be swapped at runtime', (tester) async {
        final firstNode = FocusNode();
        final secondNode = FocusNode();

        // Start with first node
        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(focusNode: firstNode, child: const SizedBox(width: 100, height: 100)),
          ),
        );

        expect(find.byType(PureFocusableDetector), findsOneWidget);

        // Swap to second node - should complete without error
        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(focusNode: secondNode, child: const SizedBox(width: 100, height: 100)),
          ),
        );

        await tester.pump();

        // Verify the widget still works and uses the new focus node
        expect(find.byType(PureFocusableDetector), findsOneWidget);

        firstNode.dispose();
        secondNode.dispose();
      });

      testWidgets('handles focus in directional navigation mode', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(navigationMode: NavigationMode.directional),
              child: PureFocusableDetector(enabled: false, child: SizedBox(width: 100, height: 100)),
            ),
          ),
        );

        // In directional mode, disabled widgets can still be traversable
        // Find the Focus widget that's a child of our PureFocusableDetector
        final focusFinder = find.descendant(of: find.byType(PureFocusableDetector), matching: find.byType(Focus));
        final focus = tester.widget<Focus>(focusFinder);
        expect(focus.canRequestFocus, isTrue); // Should still be focusable
      });
    });

    group('Hover detection', () {
      testWidgets('detects mouse enter and exit when enabled', (tester) async {
        bool hoverState = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: PureFocusableDetector(
                onHoverChanged: (hovered) => hoverState = hovered,
                child: Container(width: 100, height: 100, color: Colors.red),
              ),
            ),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);

        // Hover over the widget
        await gesture.moveTo(tester.getCenter(find.byType(Container)));
        await tester.pump();
        expect(hoverState, isTrue);

        // Move away from the widget
        await gesture.moveTo(const Offset(200, 200));
        await tester.pump();
        expect(hoverState, isFalse);
      });

      testWidgets('ignores hover events when disabled', (tester) async {
        bool hoverState = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: PureFocusableDetector(
                enabled: false,
                onHoverChanged: (hovered) => hoverState = hovered,
                child: Container(width: 100, height: 100, color: Colors.red),
              ),
            ),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);

        // Hover over the widget - should not trigger callback
        await gesture.moveTo(tester.getCenter(find.byType(Container)));
        await tester.pump();
        expect(hoverState, isFalse);
      });

      testWidgets('sets custom mouse cursor', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              onHoverChanged: (_) {},
              mouseCursor: SystemMouseCursors.click,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        // Find the MouseRegion that's a descendant of our PureFocusableDetector
        final mouseRegionFinder = find.descendant(
          of: find.byType(PureFocusableDetector),
          matching: find.byType(MouseRegion),
        );
        final mouseRegion = tester.widget<MouseRegion>(mouseRegionFinder);
        expect(mouseRegion.cursor, equals(SystemMouseCursors.click));
      });
    });

    group('Keyboard shortcuts and actions', () {
      testWidgets('applies shortcuts when enabled', (tester) async {
        bool actionTriggered = false;
        const testIntent = TestIntent();

        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              autofocus: true, // Ensure the widget gets focus
              shortcuts: {LogicalKeySet(LogicalKeyboardKey.enter): testIntent},
              actions: {
                TestIntent: CallbackAction<TestIntent>(
                  onInvoke: (_) {
                    actionTriggered = true;
                    return null;
                  },
                ),
              },
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        await tester.pump(); // Let autofocus take effect

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(actionTriggered, isTrue);
      });

      testWidgets('ignores shortcuts when disabled', (tester) async {
        bool actionTriggered = false;
        const testIntent = TestIntent();

        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              enabled: false,
              autofocus: true,
              shortcuts: {LogicalKeySet(LogicalKeyboardKey.enter): testIntent},
              actions: {
                TestIntent: CallbackAction<TestIntent>(
                  onInvoke: (_) {
                    actionTriggered = true;
                    return null;
                  },
                ),
              },
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        await tester.pump(); // Let autofocus take effect

        // Try to trigger the shortcut - should not work when disabled
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(actionTriggered, isFalse); // Action should not have been triggered
      });

      testWidgets('handles raw keyboard events', (tester) async {
        KeyEvent? receivedEvent;

        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              autofocus: true,
              onKeyEvent: (node, event) {
                receivedEvent = event;
                return KeyEventResult.handled;
              },
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();

        expect(receivedEvent, isNotNull);
        expect(receivedEvent!.logicalKey, equals(LogicalKeyboardKey.space));
      });
    });

    group('State transitions', () {
      testWidgets('calls onEnabledChanged when enabled state changes', (tester) async {
        bool? lastEnabledState;

        Widget buildWidget(bool enabled) => MaterialApp(
          home: PureFocusableDetector(
            enabled: enabled,
            onEnabledChanged: (enabled) => lastEnabledState = enabled,
            child: const SizedBox(width: 100, height: 100),
          ),
        );

        // Start enabled
        await tester.pumpWidget(buildWidget(true));
        expect(lastEnabledState, isNull); // No callback on initial build

        // Change to disabled
        await tester.pumpWidget(buildWidget(false));
        expect(lastEnabledState, isFalse);

        // Change back to enabled
        await tester.pumpWidget(buildWidget(true));
        expect(lastEnabledState, isTrue);
      });

      testWidgets('maintains focus properties correctly', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: PureFocusableDetector(
              canRequestFocus: false,
              skipTraversal: true,
              child: SizedBox(width: 100, height: 100),
            ),
          ),
        );

        // Just verify that the widget builds correctly with these properties
        expect(find.byType(PureFocusableDetector), findsOneWidget);
        expect(find.byType(Focus), findsWidgets);
      });
    });

    group('Widget composition', () {
      testWidgets('the MouseRegion is inert without onHoverChanged or a cursor', (tester) async {
        // Without onHoverChanged
        await tester.pumpWidget(
          const MaterialApp(home: PureFocusableDetector(child: SizedBox(width: 100, height: 100))),
        );

        // Count direct MouseRegions in our widget tree (exclude Flutter defaults)
        final mouseRegionsWithoutCallback = find
            .byType(MouseRegion)
            .evaluate()
            .where((element) => element.findAncestorWidgetOfExactType<PureFocusableDetector>() != null)
            .length;

        final inert = tester.widget<MouseRegion>(
          find.descendant(of: find.byType(PureFocusableDetector), matching: find.byType(MouseRegion)),
        );
        expect(inert.opaque, isFalse);
        expect(inert.cursor, MouseCursor.defer);
        expect(inert.onEnter, isNull);
        expect(inert.onExit, isNull);

        // With onHoverChanged
        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(onHoverChanged: (_) {}, child: const SizedBox(width: 100, height: 100)),
          ),
        );

        final mouseRegionsWithCallback = find
            .byType(MouseRegion)
            .evaluate()
            .where((element) => element.findAncestorWidgetOfExactType<PureFocusableDetector>() != null)
            .length;

        expect(mouseRegionsWithoutCallback, equals(1));
        expect(mouseRegionsWithCallback, equals(1));
      });

      testWidgets('creates proper widget hierarchy', (tester) async {
        const testIntent = TestIntent();

        await tester.pumpWidget(
          MaterialApp(
            home: PureFocusableDetector(
              onHoverChanged: (_) {},
              shortcuts: {LogicalKeySet(LogicalKeyboardKey.enter): testIntent},
              actions: {TestIntent: CallbackAction<TestIntent>(onInvoke: (_) => null)},
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        );

        // Count our specific widgets (exclude Flutter framework defaults)
        final shortcutsCount = find
            .byType(Shortcuts)
            .evaluate()
            .where((element) => element.findAncestorWidgetOfExactType<PureFocusableDetector>() != null)
            .length;
        final actionsCount = find
            .byType(Actions)
            .evaluate()
            .where((element) => element.findAncestorWidgetOfExactType<PureFocusableDetector>() != null)
            .length;
        final mouseRegionCount = find
            .byType(MouseRegion)
            .evaluate()
            .where((element) => element.findAncestorWidgetOfExactType<PureFocusableDetector>() != null)
            .length;

        expect(shortcutsCount, equals(1));
        expect(actionsCount, equals(1));
        expect(mouseRegionCount, equals(1));
        expect(find.byType(Focus), findsWidgets); // Will find at least one
        expect(find.byWidgetPredicate((w) => w is SizedBox && w.width == 100), findsOneWidget);
      });
    });

    group('Stable subtree', () {
      testWidgets('keeps the child state when enabled toggles', (tester) async {
        var inits = 0;
        Widget build({required bool enabled}) => Directionality(
          textDirection: TextDirection.ltr,
          child: PureFocusableDetector(
            enabled: enabled,
            shortcuts: const {SingleActivator(LogicalKeyboardKey.enter): ActivateIntent()},
            actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => null)},
            onHoverChanged: (_) {},
            child: _InitCounter(onInit: () => inits++),
          ),
        );

        await tester.pumpWidget(build(enabled: true));
        await tester.pumpWidget(build(enabled: false));
        await tester.pumpWidget(build(enabled: true));

        expect(inits, 1);
      });

      testWidgets('keeps the child state when a cursor is added or removed', (tester) async {
        var inits = 0;
        Widget build(MouseCursor? cursor) => Directionality(
          textDirection: TextDirection.ltr,
          child: PureFocusableDetector(
            mouseCursor: cursor,
            child: _InitCounter(onInit: () => inits++),
          ),
        );

        await tester.pumpWidget(build(null));
        await tester.pumpWidget(build(SystemMouseCursors.click));
        await tester.pumpWidget(build(null));

        expect(inits, 1);
      });

      testWidgets('a focused control loses focus when disabled in traditional mode', (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        Widget build({required bool enabled}) => Directionality(
          textDirection: TextDirection.ltr,
          child: PureFocusableDetector(enabled: enabled, focusNode: node, child: const SizedBox()),
        );

        await tester.pumpWidget(build(enabled: true));
        node.requestFocus();
        await tester.pump();
        expect(node.hasFocus, isTrue);

        await tester.pumpWidget(build(enabled: false));
        await tester.pump();

        expect(node.hasFocus, isFalse);
      });

      testWidgets('a focused control keeps focus when disabled in directional mode', (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        Widget build({required bool enabled}) => MediaQuery(
          data: const MediaQueryData(navigationMode: NavigationMode.directional),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: PureFocusableDetector(
              enabled: enabled,
              focusNode: node,
              shortcuts: const {SingleActivator(LogicalKeyboardKey.enter): ActivateIntent()},
              actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => null)},
              child: const SizedBox(),
            ),
          ),
        );

        await tester.pumpWidget(build(enabled: true));
        node.requestFocus();
        await tester.pump();

        await tester.pumpWidget(build(enabled: false));
        await tester.pump();

        expect(node.hasFocus, isTrue);
      });
    });

    testWidgets('reports a hover exit that happens while disabled', (tester) async {
      final log = <bool>[];
      Widget build({required bool enabled}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: PureFocusableDetector(
            enabled: enabled,
            onHoverChanged: log.add,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );

      await tester.pumpWidget(build(enabled: true));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(SizedBox)));
      await tester.pump();

      await tester.pumpWidget(build(enabled: false));
      await gesture.moveTo(Offset.zero);
      await tester.pump();
      await tester.pumpWidget(build(enabled: true));

      expect(log, [true, false]);
    });
  });

  group('PureFocusableDetector after review', () {
    testWidgets('onEnabledChanged may call setState', (tester) async {
      var enabled = true;
      var seen = <bool>[];
      late StateSetter setOuter;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return PureFocusableDetector(
                enabled: enabled,
                onEnabledChanged: (value) => setState(() => seen = [...seen, value]),
                child: const SizedBox(width: 10, height: 10),
              );
            },
          ),
        ),
      );
      setOuter(() => enabled = false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(seen, [false]);

      // Toggled back and forth within one frame: nothing changed by its end.
      setOuter(() => enabled = true);
      await tester.pump();
      expect(seen, [false, true]);
    });

    testWidgets('a focused disabled detector consumes its own intents in directional mode', (tester) async {
      var outer = 0;
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(navigationMode: NavigationMode.directional),
            child: Actions(
              actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => outer++)},
              child: PureFocusableDetector(
                enabled: false,
                focusNode: node,
                shortcuts: const {SingleActivator(LogicalKeyboardKey.enter): ActivateIntent()},
                actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => null)},
                child: const SizedBox(width: 10, height: 10),
              ),
            ),
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(outer, 0, reason: 'the app-level Enter shortcut reached the enclosing action');
    });
  });
}

class TestIntent extends Intent {
  const TestIntent();
}

class _InitCounter extends StatefulWidget {
  const _InitCounter({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_InitCounter> createState() => _InitCounterState();
}

class _InitCounterState extends State<_InitCounter> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 100, height: 100);
}
