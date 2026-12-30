import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../test_helpers.dart';
import 'helpers/builder_state_scope.dart';

const _key = Key('radioButton');

void main() {
  group('Structural Tests', () {
    testWidgets('renders child widget correctly', (tester) async {
      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (_) {},
          child: const PureRadio<String>(value: 'test', child: Text('Test Radio')),
        ),
      );

      expect(find.text('Test Radio'), findsOneWidget);
    });

    testWidgets('throws FlutterError when used outside RadioGroup', (tester) async {
      await tester.pumpMaterialWidget(const PureRadio<String>(value: 'test', child: SizedBox(width: 24, height: 24)));
      expect(tester.takeException(), isA<FlutterError>());
    });
  });

  group('Selection Behavior Tests', () {
    testWidgets('handles tap to select', (tester) async {
      String? selectedValue;

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (value) => selectedValue = value,
          child: const PureRadio<String>(value: 'test', child: SizedBox(width: 24, height: 24)),
        ),
      );

      await tester.tap(find.byType(PureRadio<String>));
      await tester.pumpAndSettle();
      expect(selectedValue, 'test');
    });

    testWidgets('an owner may decline a tap or an arrow selection without changing the snapshot', (tester) async {
      final nodeA = FocusNode();
      final nodeB = FocusNode();
      addTearDown(nodeA.dispose);
      addTearDown(nodeB.dispose);
      final requests = <String?>[];
      final states = <String, PureRadioState<String>>{};
      final focusAtRequest = <bool>[];
      await tester.pumpMaterialWidget(
        PureRadioGroup<String>(
          groupValue: 'a',
          onChanged: (value) {
            requests.add(value);
            focusAtRequest.add(nodeA.hasPrimaryFocus);
          },
          child: Column(
            children: [
              for (final (value, node) in [('a', nodeA), ('b', nodeB)])
                PureRadio<String>(
                  value: value,
                  focusNode: node,
                  builder: (context, state, child) {
                    states[value] = state;
                    return Text(value);
                  },
                ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('b'));
      await tester.pumpAndSettle();
      expect(requests, ['b']);
      expect(states['a']!.isSelected, isTrue);
      expect(states['b']!.isSelected, isFalse);

      nodeA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(requests, ['b', 'b']);
      expect(focusAtRequest.last, isTrue, reason: 'SDK requests selection before moving focus');
      expect(nodeB.hasPrimaryFocus, isTrue);
      expect(states['a']!.isSelected, isTrue);
      expect(states['b']!.isSelected, isFalse);
    });

    testWidgets('maintains selected state when matching group value', (tester) async {
      const String selectedValue = 'test';
      bool wasChanged = false;

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          groupValue: selectedValue,
          onChanged: (_) => wasChanged = true,
          child: const PureRadio<String>(value: 'test', child: SizedBox(width: 24, height: 24)),
        ),
      );

      await tester.tap(find.byType(PureRadio<String>));
      expect(wasChanged, isFalse); // Should not call onChanged when already selected
    });
  });

  group('State Callback Tests', () {
    testWidgets('reports hovered state changes', (tester) async {
      final hovers = <bool>[];
      await tester.pumpMaterialWidget(
        Padding(
          padding: const EdgeInsets.all(1.0),
          child: RadioGroup<String>(
            groupValue: 'test',
            onChanged: (_) {},
            child: PureRadio<String>(
              key: _key,
              value: 'test',
              onHoverChanged: hovers.add,
              child: const SizedBox.square(dimension: 24),
            ),
          ),
        ),
      );
      hovers.clear();
      await tester.simulateHover(_key);
      expect(hovers, [true, false]);
    });

    testWidgets('group disable clears hover and re-enabling picks up a resting pointer', (tester) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      final hovers = <bool>[];
      late PureRadioState<String> snapshot;
      Future<void> pump({required bool enabled}) => tester.pumpMaterialWidget(
        PureRadioGroup<String>(
          groupValue: null,
          enabled: enabled,
          onChanged: (_) {},
          child: PureRadio<String>(
            value: 'test',
            onHoverChanged: hovers.add,
            builder: (context, state, child) {
              snapshot = state;
              return const SizedBox.square(dimension: 24);
            },
          ),
        ),
      );
      await pump(enabled: false);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(-1, -1));
      await mouse.moveTo(tester.getCenter(find.byType(PureRadio<String>)));
      await tester.pumpAndSettle();
      expect(snapshot.isHovered, isFalse);
      expect(hovers, isEmpty);

      await pump(enabled: true);
      await tester.pumpAndSettle();
      expect(snapshot.isHovered, isTrue);
      // The SDK updates its hover highlight after the first enabled build.
      expect(hovers.where((value) => value), [true]);
      hovers.clear();

      await pump(enabled: false);
      expect(snapshot.isHovered, isFalse);
      expect(hovers, [false]);
      await tester.pumpAndSettle();
      expect(hovers, [false]);
      await mouse.removePointer();
    });

    testWidgets('reports pressed state changes', (tester) async {
      bool isPressed = false;

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (_) {},
          child: PureRadio<String>(
            value: 'test',
            onPressChanged: (pressed) => isPressed = pressed,
            child: const SizedBox(width: 24, height: 24),
          ),
        ),
      );

      final gesture = await tester.press(find.byType(PureRadio<String>));
      await tester.pump();
      expect(isPressed, true);

      await gesture.up();
      await tester.pump();
      expect(isPressed, false);

      final cancelled = await tester.press(find.byType(PureRadio<String>));
      await tester.pump();
      expect(isPressed, true);
      await cancelled.cancel();
      await tester.pump();
      expect(isPressed, false);
    });

    testWidgets('group disable releases a held press and re-enabling does not revive it', (tester) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var enabled = true;
      final presses = <bool>[];
      final changes = <String?>[];
      late StateSetter rebuild;
      late PureRadioState<String> snapshot;
      late ValueListenable<Set<WidgetState>> controller;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return MediaQuery(
              data: const MediaQueryData(navigationMode: NavigationMode.directional),
              child: PureRadioGroup<String>(
                groupValue: null,
                enabled: enabled,
                onChanged: changes.add,
                child: PureRadio<String>(
                  value: 'test',
                  focusNode: focus,
                  onPressChanged: (pressed) => setState(() => presses.add(pressed)),
                  builder: (context, state, child) {
                    snapshot = state;
                    controller = PureRadioState.flagsOf<String>(context);
                    return const SizedBox.square(dimension: 24);
                  },
                ),
              ),
            );
          },
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(snapshot.isFocused, isTrue);
      presses.clear();
      final radio = find.byType(PureRadio<String>);
      final gesture = await tester.press(radio);
      await tester.pump();
      expect(snapshot.isPressed, isTrue);
      expect(presses, [true]);
      final pressedController = controller;

      rebuild(() => enabled = false);
      await tester.pump();
      expect(snapshot.isDisabled, isTrue);
      expect(focus.hasPrimaryFocus, isTrue, reason: 'directional mode retains focus on disabled options');
      expect(snapshot.isFocused, isTrue);
      expect(controller, same(pressedController));
      expect(snapshot.isPressed, isFalse);
      expect(presses, [true, false]);
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
      await tester.pumpAndSettle();
      expect(snapshot.isFocused, isFalse);
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      await tester.pumpAndSettle();
      expect(snapshot.isFocused, isTrue);

      rebuild(() => enabled = true);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(snapshot.isPressed, isFalse);
      expect(presses, [true, false]);
      expect(changes, isEmpty);

      final nextGesture = await tester.press(radio);
      await tester.pump();
      expect(snapshot.isPressed, isTrue);
      expect(presses, [true, false, true]);
      await nextGesture.up();
      await tester.pumpAndSettle();
      expect(snapshot.isPressed, isFalse);
      expect(presses, [true, false, true, false]);
      expect(changes, ['test']);
    });

    testWidgets('unmounting a hovered and pressed radio reports both releases safely', (tester) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      final hovers = <bool>[];
      final presses = <bool>[];
      var showRadio = true;
      late StateSetter rebuild;
      const size = SizedBox.square(dimension: 24);
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureRadioGroup<String>(
              groupValue: null,
              onChanged: (_) => fail('An unmounted radio cannot select'),
              child: ListView(
                children: [
                  if (showRadio)
                    PureRadio<String>(
                      value: 'test',
                      onHoverChanged: (hovered) => setState(() => hovers.add(hovered)),
                      onPressChanged: (pressed) => setState(() => presses.add(pressed)),
                      child: size,
                    ),
                ],
              ),
            );
          },
        ),
      );
      presses.clear();
      hovers.clear();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(-1, -1));
      await mouse.moveTo(tester.getCenter(find.byType(PureRadio<String>)));
      await tester.pumpAndSettle();
      expect(hovers, [true]);
      await mouse.down(tester.getCenter(find.byType(PureRadio<String>)));
      await tester.pumpAndSettle();
      expect(presses, [true]);

      rebuild(() => showRadio = false);
      await tester.pump();
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(hovers, [true, false]);
      expect(presses, [true, false]);
    });

    testWidgets('removal reports releases after the callback owner is unmounted', (tester) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      final reports = <(String, bool, bool)>[];
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            void report(String interaction, bool active) {
              reports.add((interaction, active, context.mounted));
              if (context.mounted) {
                setState(() {});
              }
            }

            return PureRadioGroup<String>(
              groupValue: null,
              onChanged: (_) => fail('A removed radio cannot select'),
              child: PureRadio<String>(
                value: 'test',
                onHoverChanged: (hovered) => report('hover', hovered),
                onPressChanged: (pressed) => report('press', pressed),
                child: const SizedBox.square(dimension: 24),
              ),
            );
          },
        ),
      );
      reports.clear();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(-1, -1));
      final center = tester.getCenter(find.byType(PureRadio<String>));
      await mouse.moveTo(center);
      await tester.pumpAndSettle();
      await mouse.down(center);
      await tester.pumpAndSettle();
      expect(reports, [('hover', true, true), ('press', true, true)]);

      await tester.pumpWidget(const SizedBox());
      await mouse.up();
      await mouse.removePointer();
      expect(reports, [('hover', true, true), ('press', true, true), ('hover', false, false), ('press', false, false)]);
    });

    testWidgets('focus follows owned and borrowed nodes and disposes only owned nodes', (tester) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      final borrowed = FocusNode();
      addTearDown(borrowed.dispose);
      final changes = <bool>[];
      late FocusNode currentNode;
      late PureRadioState<String> snapshot;
      Future<void> pump([FocusNode? given]) async {
        await tester.pumpMaterialWidget(
          PureRadioGroup<String>(
            groupValue: null,
            onChanged: (_) {},
            child: PureRadio<String>(
              value: 'test',
              autofocus: true,
              focusNode: given,
              onFocusChanged: changes.add,
              builder: (context, state, child) {
                currentNode = Focus.of(context);
                snapshot = state;
                return const SizedBox.square(dimension: 24);
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump();
      final firstOwned = currentNode;
      expect(firstOwned.hasPrimaryFocus, isTrue);
      expect(snapshot.isFocused, isTrue);
      expect(changes, [true]);

      await pump(borrowed);
      expect(currentNode, same(borrowed));
      expect(borrowed.hasPrimaryFocus, isTrue);
      expect(snapshot.isFocused, isTrue);
      expect(() => firstOwned.addListener(() {}), throwsFlutterError);
      expect(changes, [true]);

      await pump();
      final secondOwned = currentNode;
      expect(secondOwned, isNot(same(borrowed)));
      expect(secondOwned.hasPrimaryFocus, isTrue);
      expect(snapshot.isFocused, isTrue);
      expect(changes, [true]);
      await tester.pumpWidget(const SizedBox());
      expect(() => secondOwned.addListener(() {}), throwsFlutterError);
      expect(() => borrowed.addListener(() {}), returnsNormally);
    });

    testWidgets('reports focused state changes', (tester) async {
      bool isFocused = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (_) {},
          child: PureRadio<String>(
            value: 'test',
            onFocusChanged: (focused) => isFocused = focused,
            focusNode: focusNode,
            child: const SizedBox(width: 24, height: 24),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      expect(isFocused, true);

      focusNode.unfocus();
      await tester.pump();
      expect(isFocused, false);
    });
  });

  group('Interactivity Tests', () {
    testWidgets('disables interaction when RadioButton is disabled', (tester) async {
      bool wasChanged = false;

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (_) => wasChanged = true,
          child: const PureRadio<String>(value: 'test', enabled: false, child: SizedBox(width: 24, height: 24)),
        ),
      );

      await tester.tap(find.byType(PureRadio<String>));
      expect(wasChanged, false);
    });

    testWidgets('a caller registry keeps disabled clients until they unmount', (tester) async {
      final registry = _TrackingRadioRegistry();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Future<void> pump({required bool enabled}) => tester.pumpMaterialWidget(
        MediaQuery(
          data: const MediaQueryData(navigationMode: NavigationMode.directional),
          child: PureRadio<String>(
            value: 'a',
            enabled: enabled,
            groupRegistry: registry,
            focusNode: focus,
            child: const SizedBox.square(dimension: 24),
          ),
        ),
      );

      await pump(enabled: false);
      expect(registry.clients, hasLength(1));
      final client = registry.clients.single;
      expect(client.enabled, isFalse);
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(registry.requests, isEmpty);

      await pump(enabled: true);
      expect(registry.clients.single, same(client));
      expect(client.enabled, isTrue);
      await tester.tap(find.byType(PureRadio<String>));
      expect(registry.requests, ['a']);

      await pump(enabled: false);
      expect(registry.clients.single, same(client));
      expect(client.enabled, isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(registry.clients, isEmpty);
    });

    testWidgets('enables selection when group value is null', (tester) async {
      bool wasChanged = false;

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (_) => wasChanged = true,

          child: const PureRadio<String>(value: 'test', child: SizedBox(width: 24, height: 24)),
        ),
      );

      await tester.tap(find.byType(PureRadio<String>));
      expect(wasChanged, true);
    });

    testWidgets('shows forbidden cursor when disabled', (tester) async {
      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (_) {},
          child: const PureRadio<String>(
            key: _key,
            value: 'test',
            enabled: false,
            child: SizedBox(width: 24, height: 24),
          ),
        ),
      );

      tester.expectCursor(SystemMouseCursors.basic, on: _key);
    });

    testWidgets('keyboard focus management works correctly', (tester) async {
      String? selected;

      final focusNodes = [FocusNode(), FocusNode(), FocusNode()];
      for (final node in focusNodes) {
        addTearDown(node.dispose);
      }

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          onChanged: (v) => selected = v,
          child: Row(
            children: [
              PureRadio<String>(value: 'a', focusNode: focusNodes[0], child: const SizedBox(width: 20, height: 20)),
              PureRadio<String>(value: 'b', focusNode: focusNodes[1], child: const SizedBox(width: 20, height: 20)),
              PureRadio<String>(value: 'c', focusNode: focusNodes[2], child: const SizedBox(width: 20, height: 20)),
            ],
          ),
        ),
      );

      // Focus first radio
      focusNodes[0].requestFocus();
      await tester.pump();
      // Initially no selection (focusing doesn't auto-select)
      expect(selected, null);
      expect(focusNodes[0].hasFocus, true);

      // Focus second radio
      focusNodes[1].requestFocus();
      await tester.pump();
      expect(selected, null); // Still no selection from focus alone
      expect(focusNodes[1].hasFocus, true);

      // Space key should select the focused radio
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(selected, 'b');
    }, timeout: const Timeout(Duration(seconds: 20)));

    testWidgets('keyboard selection with Space', (tester) async {
      await _expectKeySelection(tester, LogicalKeyboardKey.space, ['a']);
    });

    testWidgets('keyboard selection with Enter on native', (tester) async {
      await _expectKeySelection(tester, LogicalKeyboardKey.enter, ['a']);
    }, skip: kIsWeb);

    testWidgets('Enter does not select on web with the default shortcuts', (tester) async {
      await _expectKeySelection(tester, LogicalKeyboardKey.enter, []);
    }, skip: !kIsWeb);

    testWidgets('uses custom cursor when specified', (tester) async {
      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          key: _key,
          onChanged: (_) {},
          child: const PureRadio<String>(
            value: 'test',
            mouseCursor: SystemMouseCursors.help,
            child: SizedBox(width: 24, height: 24),
          ),
        ),
      );

      tester.expectCursor(SystemMouseCursors.help, on: _key);
    });
  });

  group('Builder Tests', () {
    testStateScopeBuilder<PureRadioState<String>>(
      'builder\'s context contains PureStateScope',
      (builder) => RadioGroup<String>(
        groupValue: 'test',
        onChanged: (_) {},
        child: PureRadio<String>(value: 'test', builder: builder, child: const SizedBox(width: 24, height: 24)),
      ),
    );

    testWidgets('child-only scopes resolve state and flags for the exact type', (tester) async {
      late BuildContext childContext;
      const childKey = Key('scope consumer');
      final child = Builder(
        key: childKey,
        builder: (context) {
          childContext = context;
          final stringState = PureRadioState.of<String>(context);
          final intState = PureRadioState.of<int>(context);
          expect(PureRadioState.maybeOf<double>(context), isNull);
          final stringController = PureRadioState.flagsOf<String>(context);
          final intController = PureRadioState.maybeFlagsOf<int>(context);
          expect(PureRadioState.maybeFlagsOf<double>(context), isNull);
          expect(stringController.value, contains(WidgetState.selected));
          expect(intController!.value, isNot(contains(WidgetState.selected)));
          return Text('${stringState.value}, ${intState.value}');
        },
      );
      Future<void> pump(String value) => tester.pumpMaterialWidget(
        PureRadioGroup<String>(
          groupValue: value,
          onChanged: (_) {},
          child: PureRadio<String>(
            value: value,
            child: PureStateScope<PureRadioState<int>>(
              value: PureRadioState<int>(value: 2, states: const {}),
              child: child,
            ),
          ),
        ),
      );

      await pump('a');
      expect(find.text('a, 2'), findsOneWidget);
      final controller = PureRadioState.flagsOf<String>(childContext);
      await pump('b');
      expect(find.text('b, 2'), findsOneWidget);
      expect(PureRadioState.flagsOf<String>(childContext), same(controller));
    });

    testWidgets('builder receives PureRadioState snapshot', (tester) async {
      PureRadioState<String>? capturedState;

      await tester.pumpMaterialWidget(
        RadioGroup<String>(
          groupValue: 'value1',
          onChanged: (_) {},
          child: Column(
            children: [
              PureRadio<String>(
                value: 'value1',
                builder: (context, radioState, child) {
                  capturedState = radioState;
                  return Container(
                    color: radioState.isSelected ? Colors.blue : Colors.grey,
                    child: const Text('Radio 1'),
                  );
                },
                child: const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );

      // Verify builder was called with states
      expect(capturedState, isNotNull);
      expect(capturedState, isA<PureRadioState<String>>());

      // Should be selected since groupValue matches value
      expect(capturedState!.isSelected, isTrue);
    });

    testWidgets('builder updates when selection changes', (tester) async {
      String? groupValue = 'value1';
      PureRadioState<String>? radio1State;
      PureRadioState<String>? radio2State;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => RadioGroup<String>(
                groupValue: groupValue,
                onChanged: (value) {
                  setState(() {
                    groupValue = value;
                  });
                },
                child: Column(
                  children: [
                    PureRadio<String>(
                      value: 'value1',
                      builder: (context, radioState, child) {
                        radio1State = radioState;
                        return GestureDetector(
                          key: const Key('radio1'),
                          child: Container(
                            color: radioState.isSelected ? Colors.blue : Colors.grey,
                            child: const Text('Radio 1'),
                          ),
                        );
                      },
                      child: const SizedBox.shrink(),
                    ),
                    PureRadio<String>(
                      value: 'value2',
                      builder: (context, radioState, child) {
                        radio2State = radioState;
                        return GestureDetector(
                          key: const Key('radio2'),
                          child: Container(
                            color: radioState.isSelected ? Colors.blue : Colors.grey,
                            child: const Text('Radio 2'),
                          ),
                        );
                      },
                      child: const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // Initially radio1 is selected
      expect(radio1State!.isSelected, isTrue);
      expect(radio2State!.isSelected, isFalse);

      // Tap radio2
      await tester.tap(find.byKey(const Key('radio2')));
      await tester.pump();

      // Now radio2 should be selected
      expect(radio1State!.isSelected, isFalse);
      expect(radio2State!.isSelected, isTrue);
    });
  });
}

class _TrackingRadioRegistry implements RadioGroupRegistry<String> {
  final clients = <RadioClient<String>>{};
  final requests = <String?>[];

  @override
  String? get groupValue => null;

  @override
  ValueChanged<String?> get onChanged => requests.add;

  @override
  void registerClient(RadioClient<String> radio) => clients.add(radio);

  @override
  void unregisterClient(RadioClient<String> radio) => clients.remove(radio);
}

Future<void> _expectKeySelection(WidgetTester tester, LogicalKeyboardKey key, List<String?> expected) async {
  final node = FocusNode();
  addTearDown(node.dispose);
  final requests = <String?>[];
  await tester.pumpMaterialWidget(
    RadioGroup<String>(
      onChanged: requests.add,
      child: PureRadio<String>(value: 'a', focusNode: node, child: const SizedBox.square(dimension: 20)),
    ),
  );
  node.requestFocus();
  await tester.pumpAndSettle();
  expect(node.hasFocus, isTrue);
  expect(requests, isEmpty);
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
  expect(requests, expected);
}
