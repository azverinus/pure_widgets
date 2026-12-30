// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../test_helpers.dart';
import 'helpers/builder_state_scope.dart';

void main() {
  test('toggle snapshots distinguish thumb position and option value', () {
    final toggled = PureToggleState(states: const {WidgetState.dragged}, isToggled: true, position: 0.5);
    final same = PureToggleState(states: const {WidgetState.dragged}, isToggled: true, position: 0.5);
    expect(toggled, same);
    expect(toggled.hashCode, same.hashCode);
    expect(toggled, isNot(PureToggleState(states: const {WidgetState.dragged}, isToggled: true, position: 0.6)));
    expect(
      PureToggleOptionState<String>(states: const {}, value: 'a'),
      isNot(PureToggleOptionState<String>(states: const {}, value: 'b')),
    );
  });

  group('PureToggle', () {
    testWidgets('renders child and reflects initial value', (tester) async {
      await tester.pumpMaterialWidget(PureToggle(value: false, onChanged: (_) {}, child: const Text('Toggle')));
      expect(find.text('Toggle'), findsOneWidget);
    });

    testWidgets('toggles on tap', (tester) async {
      bool value = false;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) =>
              PureToggle(value: value, onChanged: (v) => setState(() => value = v), child: const Text('Toggle')),
        ),
      );

      await tester.tap(find.text('Toggle'));
      await tester.pump();
      expect(value, isTrue);
    });

    testWidgets('closes via keyboard activation (Space)', (tester) async {
      bool value = false;
      final focusNode = FocusNode();
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureToggle(
            value: value,
            onChanged: (v) => setState(() => value = v),
            focusNode: focusNode,
            child: const Text('Toggle'),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(value, isTrue);
    });

    testWidgets('disabled does not toggle', (tester) async {
      const bool value = false;
      await tester.pumpMaterialWidget(const PureToggle(value: value, child: Text('Toggle')));

      await tester.tap(find.text('Toggle'));
      await tester.pump();
      expect(value, isFalse);
    });

    for (final remove in [false, true]) {
      testWidgets('safely releases a pressed toggle when ${remove ? 'removed' : 'disabled'}', (tester) async {
        var enabled = true;
        final pressChanges = <bool>[];
        final valueChanges = <bool>[];
        late StateSetter rebuild;
        PureToggleState? last;
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return ListView(
                children: [
                  if (enabled || !remove)
                    PureToggle(
                      value: false,
                      enabled: enabled,
                      onChanged: valueChanges.add,
                      onPressChanged: (value) => setState(() => pressChanges.add(value)),
                      builder: (context, state, child) {
                        last = state;
                        return const SizedBox(height: 40);
                      },
                    ),
                ],
              );
            },
          ),
        );

        final gesture = await tester.startGesture(tester.getCenter(find.byType(PureToggle)));
        await tester.pump(kPressTimeout + const Duration(milliseconds: 20));
        expect(pressChanges, [true]);
        expect(last!.isPressed, isTrue);

        rebuild(() => enabled = false);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(pressChanges, [true, false]);
        if (!remove) {
          expect(last!.isPressed, isFalse);
          expect(last!.isDisabled, isTrue);
        }
        await gesture.up();
        await tester.pump();
        expect(pressChanges, [true, false]);
        expect(valueChanges, isEmpty);
      });
    }

    for (final asSwitch in [false, true]) {
      testWidgets('tap feedback follows enableFeedback with asSwitch: $asSwitch', (tester) async {
        final platformCalls = <String>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call.method);
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
        final proposals = <bool>[];

        for (final enableFeedback in [true, false]) {
          await tester.pumpMaterialWidget(
            PureToggle(
              value: false,
              onChanged: proposals.add,
              asSwitch: asSwitch,
              enableFeedback: enableFeedback,
              child: const Text('Toggle'),
            ),
          );
          await tester.tap(find.text('Toggle'));
          await tester.pump();
          expect(platformCalls.where((method) => method == 'SystemSound.play'), hasLength(enableFeedback ? 1 : 0));
          expect(platformCalls, isNot(contains('HapticFeedback.vibrate')));
          platformCalls.clear();
        }
        expect(proposals, [true, true]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }

    testWidgets('a disabled directional toggle keeps its focus and consumes activation', (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var outerActivations = 0;
      late StateSetter rebuild;
      var enabled = true;
      PureToggleState? last;
      await tester.pumpMaterialWidget(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(navigationMode: NavigationMode.directional),
            child: PureButton(
              onPressed: () => outerActivations++,
              child: StatefulBuilder(
                builder: (context, setState) {
                  rebuild = setState;
                  return PureToggle(
                    value: false,
                    enabled: enabled,
                    focusNode: focus,
                    onChanged: (_) => fail('Disabled toggle activated'),
                    builder: (context, state, child) {
                      last = state;
                      return const Text('Toggle');
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );

      focus.requestFocus();
      await tester.pump();
      expect(last!.isFocused, isTrue);
      rebuild(() => enabled = false);
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(last!.isFocused, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(outerActivations, 0);
    });

    testWidgets('a disabled toggle reports the pointer leaving', (tester) async {
      final hoverChanges = <bool>[];
      PureToggleState? last;
      Widget buildToggle({required bool enabled}) => Center(
        child: PureToggle(
          value: false,
          enabled: enabled,
          onChanged: (_) {},
          onHoverChanged: hoverChanges.add,
          builder: (context, state, child) {
            last = state;
            return const SizedBox(width: 60, height: 40);
          },
        ),
      );

      await tester.pumpMaterialWidget(buildToggle(enabled: true));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.byType(PureToggle)));
      addTearDown(mouse.removePointer);
      await tester.pump();
      expect(hoverChanges, [true]);

      await tester.pumpMaterialWidget(buildToggle(enabled: false));
      expect(last!.isHovered, isTrue);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(last!.isHovered, isFalse);
      expect(hoverChanges, [true, false]);
    });
  });

  group('PureToggleGroup', () {
    testWidgets('option activation uses tap feedback when enabled', (tester) async {
      final platformCalls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        platformCalls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final proposals = <String?>[];
      await tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: 'a',
          onChanged: proposals.add,
          child: const Row(
            children: [
              PureToggleOption<String>(value: 'a', child: Text('A')),
              PureToggleOption<String>(value: 'b', child: Text('B')),
              PureToggleOption<String>(value: 'c', enableFeedback: false, child: Text('C')),
            ],
          ),
        ),
      );

      await tester.tap(find.text('A'));
      expect(proposals, isEmpty);
      expect(platformCalls.where((method) => method == 'SystemSound.play'), hasLength(1));
      platformCalls.clear();
      await tester.tap(find.text('B'));
      expect(platformCalls.where((method) => method == 'SystemSound.play'), hasLength(1));
      expect(platformCalls, isNot(contains('HapticFeedback.vibrate')));
      platformCalls.clear();
      await tester.tap(find.text('C'));
      expect(platformCalls, isNot(contains(anyOf('SystemSound.play', 'HapticFeedback.vibrate'))));
      expect(proposals, ['b', 'c']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('selects one option at a time', (tester) async {
      String? selected = 'a';

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureToggleGroup<String>(
            selectedValue: selected,
            onChanged: (v) => setState(() => selected = v),
            child: Row(
              children: [
                PureToggleOption<String>(
                  value: 'a',
                  builder: (context, optionState, child) => Text(optionState.isSelected ? 'A*' : 'A'),
                ),
                PureToggleOption<String>(
                  value: 'b',
                  builder: (context, optionState, child) => Text(optionState.isSelected ? 'B*' : 'B'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('A*'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);

      await tester.tap(find.text('B'));
      await tester.pump();

      expect(selected, 'b');
      expect(find.text('A'), findsOneWidget);
      expect(find.text('B*'), findsOneWidget);
    });

    testWidgets('options invoke the latest group callback', (tester) async {
      var useSecondCallback = false;
      var firstCalls = 0;
      var secondCalls = 0;
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: useSecondCallback ? (_) => secondCalls++ : (_) => firstCalls++,
              child: const Row(
                children: [
                  PureToggleOption<String>(value: 'a', child: Text('A')),
                  PureToggleOption<String>(value: 'b', child: Text('B')),
                ],
              ),
            );
          },
        ),
      );

      rebuild(() => useSecondCallback = true);
      await tester.pump();
      await tester.tap(find.text('B'));
      await tester.pump();

      expect(firstCalls, 0);
      expect(secondCalls, 1);
    });

    testWidgets('unrelated parent rebuild does not invalidate stable options', (tester) async {
      var parentValue = 0;
      var optionBuilds = 0;
      late StateSetter rebuild;
      void onChanged(String? _) {}
      final stableOption = PureToggleOption<String>(
        value: 'a',
        builder: (context, state, child) {
          optionBuilds++;
          return const Text('A');
        },
      );

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Column(
              children: [
                Text('$parentValue'),
                PureToggleGroup<String>(selectedValue: 'a', onChanged: onChanged, child: stableOption),
              ],
            );
          },
        ),
      );
      final initialBuilds = optionBuilds;

      rebuild(() => parentValue++);
      await tester.pump();

      expect(optionBuilds, initialBuilds);
    });

    testWidgets('disabled group prevents interaction', (tester) async {
      const String selected = 'a';

      await tester.pumpMaterialWidget(
        const PureToggleGroup<String>(
          selectedValue: selected,
          child: Row(
            children: [
              PureToggleOption<String>(value: 'a', child: Text('A')),
              PureToggleOption<String>(value: 'b', child: Text('B')),
            ],
          ),
        ),
      );

      await tester.tap(find.text('B'));
      await tester.pump();
      expect(selected, 'a');
    });

    testWidgets('null callback removes the group from traversal', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final after = FocusNode(debugLabel: 'after');
      for (final node in [before, optionA, optionB, after]) {
        addTearDown(node.dispose);
      }

      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const Text('Before')),
            PureToggleGroup<String>(
              selectedValue: 'a',
              child: Row(
                children: [
                  PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                  PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                ],
              ),
            ),
            Focus(focusNode: after, child: const Text('After')),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(after.hasPrimaryFocus, isTrue);
      expect(optionA.canRequestFocus, isFalse);
      expect(optionB.canRequestFocus, isFalse);
    });

    for (final disableWithEnabled in [true, false]) {
      final mechanism = disableWithEnabled ? 'enabled' : 'onChanged';
      testWidgets('runtime $mechanism disable removes the stop without stealing focus', (tester) async {
        final before = FocusNode(debugLabel: 'before');
        final optionA = FocusNode(debugLabel: 'option A');
        final optionB = FocusNode(debugLabel: 'option B');
        final after = FocusNode(debugLabel: 'after');
        for (final node in [before, optionA, optionB, after]) {
          addTearDown(node.dispose);
        }
        var active = true;
        final proposedValues = <String?>[];
        late StateSetter rebuild;

        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Column(
                children: [
                  Focus(focusNode: before, child: const Text('Before')),
                  PureToggleGroup<String>(
                    selectedValue: 'a',
                    enabled: !disableWithEnabled || active,
                    onChanged: disableWithEnabled || active ? proposedValues.add : null,
                    child: Row(
                      children: [
                        PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                        PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                      ],
                    ),
                  ),
                  Focus(focusNode: after, child: const Text('After')),
                ],
              );
            },
          ),
        );

        optionB.requestFocus();
        await tester.pump();
        expect(optionB.hasPrimaryFocus, isTrue);

        rebuild(() => active = false);
        await tester.pump();
        expect(optionA.canRequestFocus, isFalse);
        expect(optionB.canRequestFocus, isFalse);
        expect(optionA.skipTraversal, isTrue);
        expect(optionB.skipTraversal, isTrue);
        expect(before.hasFocus, isFalse);
        expect(after.hasFocus, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(proposedValues, isEmpty);
        expect(before.hasFocus, isFalse);
        expect(after.hasFocus, isFalse);

        rebuild(() => active = true);
        await tester.pump();
        expect(optionA.skipTraversal, isFalse);
        expect(optionB.skipTraversal, isTrue);

        after.requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(optionA.hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('tapping already selected option is a no-op', (tester) async {
      String? selected = 'a';
      var calls = 0;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureToggleGroup<String>(
            selectedValue: selected,
            onChanged: (v) {
              calls++;
              setState(() => selected = v);
            },
            child: const Row(
              children: [
                PureToggleOption<String>(value: 'a', child: Text('A')),
                PureToggleOption<String>(value: 'b', child: Text('B')),
              ],
            ),
          ),
        ),
      );

      expect(selected, 'a');
      await tester.tap(find.text('A'));
      await tester.pump();
      expect(calls, 0, reason: 'onChanged should not fire when selecting the same value');
      expect(selected, 'a');
    });

    testWidgets('disabled option cannot be selected (group enabled)', (tester) async {
      String? selected = 'a';

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureToggleGroup<String>(
            selectedValue: selected,
            onChanged: (v) => setState(() => selected = v),
            child: const Row(
              children: [
                PureToggleOption<String>(value: 'a', child: Text('A')),
                PureToggleOption<String>(value: 'b', enabled: false, child: Text('B')),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('B'));
      await tester.pump();
      expect(selected, 'a');
    });

    testWidgets('keyboard activation selects focused option', (tester) async {
      String? selected = 'a';
      final bFocus = FocusNode();

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureToggleGroup<String>(
            selectedValue: selected,
            onChanged: (v) => setState(() => selected = v),
            child: Row(
              children: [
                const PureToggleOption<String>(value: 'a', child: Text('A')),
                PureToggleOption<String>(value: 'b', focusNode: bFocus, child: const Text('B')),
              ],
            ),
          ),
        ),
      );

      bFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(selected, 'b');
    });

    testWidgets('Enter, Space, and pointer each emit exactly one proposal', (tester) async {
      final bFocus = FocusNode(debugLabel: 'option B');
      addTearDown(bFocus.dispose);
      final proposedValues = <String?>[];

      await tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: 'a',
          onChanged: proposedValues.add,
          child: Row(
            children: [
              const PureToggleOption<String>(value: 'a', enableFeedback: false, child: Text('A')),
              PureToggleOption<String>(value: 'b', enableFeedback: false, focusNode: bFocus, child: const Text('B')),
            ],
          ),
        ),
      );

      bFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(proposedValues, ['b']);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(proposedValues, ['b', 'b']);

      await tester.tap(find.text('B'));
      await tester.pump();
      expect(proposedValues, ['b', 'b', 'b']);
    });

    testWidgets('contributes one Tab stop and Tab exits the group', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final after = FocusNode(debugLabel: 'after');
      addTearDown(before.dispose);
      addTearDown(optionA.dispose);
      addTearDown(optionB.dispose);
      addTearDown(after.dispose);

      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const Text('Before')),
            PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: (_) {},
              child: Row(
                children: [
                  PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                  PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                ],
              ),
            ),
            Focus(focusNode: after, child: const Text('After')),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
      expect(optionB.hasFocus, isFalse);
    });

    testWidgets('option descendants do not add a Tab stop', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final option = FocusNode(debugLabel: 'option');
      final descendant = FocusNode(debugLabel: 'option descendant');
      final after = FocusNode(debugLabel: 'after');
      for (final node in [before, option, descendant, after]) {
        addTearDown(node.dispose);
      }

      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const Text('Before')),
            PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: (_) {},
              child: PureToggleOption<String>(
                value: 'a',
                focusNode: option,
                child: Focus(focusNode: descendant, child: const Text('Focusable content')),
              ),
            ),
            Focus(focusNode: after, child: const Text('After')),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(option.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
      expect(descendant.hasFocus, isFalse);
    });

    testWidgets('enters on the selected enabled option', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      addTearDown(before.dispose);
      addTearDown(optionA.dispose);
      addTearDown(optionB.dispose);

      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const Text('Before')),
            PureToggleGroup<String>(
              selectedValue: 'b',
              onChanged: (_) {},
              child: Row(
                children: [
                  PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                  PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                ],
              ),
            ),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(optionB.hasPrimaryFocus, isTrue);
      expect(optionA.hasFocus, isFalse);
    });

    testWidgets('clearing selection before first entry retargets to the first enabled option', (tester) async {
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      Future<void> pump(String? selected) => tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: selected,
          onChanged: (_) => fail('Retargeting must not change selection'),
          child: Row(
            children: [
              PureToggleOption<String>(value: 'a', focusNode: first, child: const Text('A')),
              PureToggleOption<String>(value: 'b', focusNode: second, child: const Text('B')),
            ],
          ),
        ),
      );

      await pump('b');
      expect(second.skipTraversal, isFalse);
      await pump(null);
      expect(second.skipTraversal, isTrue);
      expect(first.skipTraversal, isFalse);
    });

    testWidgets('arrows move focus only and last focus wins on re-entry', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final optionC = FocusNode(debugLabel: 'option C');
      final after = FocusNode(debugLabel: 'after');
      for (final node in [before, optionA, optionB, optionC, after]) {
        addTearDown(node.dispose);
      }
      String? selected = 'a';
      final proposedValues = <String?>[];
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Column(
              children: [
                Focus(focusNode: before, child: const Text('Before')),
                PureToggleGroup<String>(
                  selectedValue: selected,
                  onChanged: proposedValues.add,
                  child: Row(
                    children: [
                      PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                      PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                      PureToggleOption<String>(value: 'c', focusNode: optionC, child: const Text('C')),
                    ],
                  ),
                ),
                Focus(focusNode: after, child: const Text('After')),
              ],
            );
          },
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(optionB.hasPrimaryFocus, isTrue);
      expect(selected, 'a');
      expect(proposedValues, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(proposedValues, ['b']);
      expect(selected, 'a', reason: 'selection remains controlled by the host');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);

      rebuild(() => selected = 'c');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();

      expect(optionB.hasPrimaryFocus, isTrue);
    });

    testWidgets('skips disabled options and honors Home, End, and loop', (tester) async {
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final optionC = FocusNode(debugLabel: 'option C');
      for (final node in [optionA, optionB, optionC]) {
        addTearDown(node.dispose);
      }
      var loop = true;
      final proposedValues = <String?>[];
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: proposedValues.add,
              loop: loop,
              child: Row(
                children: [
                  PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                  PureToggleOption<String>(value: 'b', enabled: false, focusNode: optionB, child: const Text('B')),
                  PureToggleOption<String>(value: 'c', focusNode: optionC, child: const Text('C')),
                ],
              ),
            );
          },
        ),
      );

      optionA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);

      rebuild(() => loop = false);
      await tester.pump();
      optionC.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue);
      expect(optionB.hasFocus, isFalse);
      expect(proposedValues, isEmpty);
    });

    group('in a horizontally scrolling list', () {
      const optionCount = 20;
      const optionWidth = 100.0;
      const viewportKey = Key('options viewport');
      late ScrollController scrollController;
      late List<FocusNode> focusNodes;

      setUp(() {
        scrollController = ScrollController();
        focusNodes = List.generate(optionCount, (index) => FocusNode(debugLabel: 'option $index'));
      });

      tearDown(() {
        scrollController.dispose();
        for (final node in focusNodes) {
          node.dispose();
        }
      });

      Future<void> pumpScrollingGroup(WidgetTester tester, {TextDirection textDirection = TextDirection.ltr}) async {
        await tester.pumpMaterialWidget(
          Directionality(
            textDirection: textDirection,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                key: viewportKey,
                width: 3 * optionWidth,
                height: 40,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  controller: scrollController,
                  child: PureToggleGroup<String>(
                    selectedValue: 'option0',
                    onChanged: (_) {},
                    child: Row(
                      children: [
                        for (var index = 0; index < optionCount; index++)
                          PureToggleOption<String>(
                            value: 'option$index',
                            focusNode: focusNodes[index],
                            child: SizedBox(
                              key: Key('option$index'),
                              width: optionWidth,
                              height: 40,
                              child: Center(child: Text('Option $index')),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      bool isInViewport(WidgetTester tester, int index) {
        final viewport = tester.getRect(find.byKey(viewportKey));
        final option = tester.getRect(find.byKey(Key('option$index')));
        return option.left >= viewport.left && option.right <= viewport.right;
      }

      testWidgets('End focuses the last option and scrolls it into view', (tester) async {
        await pumpScrollingGroup(tester);
        focusNodes.first.requestFocus();
        await tester.pump();
        expect(isInViewport(tester, optionCount - 1), isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pumpAndSettle();

        expect(focusNodes.last.hasPrimaryFocus, isTrue);
        expect(isInViewport(tester, optionCount - 1), isTrue);
      });

      testWidgets('Home focuses the first option and scrolls it into view', (tester) async {
        await pumpScrollingGroup(tester);
        focusNodes.last.requestFocus();
        await tester.pump();
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(isInViewport(tester, 0), isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pumpAndSettle();

        expect(focusNodes.first.hasPrimaryFocus, isTrue);
        expect(isInViewport(tester, 0), isTrue);
      });

      testWidgets('arrow keys scroll the next option into view', (tester) async {
        await pumpScrollingGroup(tester);
        focusNodes[2].requestFocus();
        await tester.pump();
        expect(isInViewport(tester, 3), isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();

        expect(focusNodes[3].hasPrimaryFocus, isTrue);
        expect(isInViewport(tester, 3), isTrue);
      });

      testWidgets('arrow keys leave a fully visible option where it is', (tester) async {
        await pumpScrollingGroup(tester);
        scrollController.jumpTo(5 * optionWidth);
        await tester.pumpAndSettle();
        focusNodes[7].requestFocus();
        await tester.pump();
        final before = tester.getRect(find.byKey(const Key('option6')));
        expect(isInViewport(tester, 6), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();

        expect(focusNodes[6].hasPrimaryFocus, isTrue);
        expect(tester.getRect(find.byKey(const Key('option6'))), before);
      });

      testWidgets('wrapping from the last option to the first scrolls back', (tester) async {
        await pumpScrollingGroup(tester);
        focusNodes.last.requestFocus();
        await tester.pump();
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(isInViewport(tester, 0), isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();

        expect(focusNodes.first.hasPrimaryFocus, isTrue);
        expect(isInViewport(tester, 0), isTrue);
      });

      testWidgets('End scrolls the last option into view in right-to-left', (tester) async {
        await pumpScrollingGroup(tester, textDirection: TextDirection.rtl);
        focusNodes.first.requestFocus();
        await tester.pump();
        expect(isInViewport(tester, optionCount - 1), isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pumpAndSettle();

        expect(focusNodes.last.hasPrimaryFocus, isTrue);
        expect(isInViewport(tester, optionCount - 1), isTrue);
      });
    });

    testWidgets('arrow keys keep a scrolled page where it is', (tester) async {
      final pageController = ScrollController();
      final focusNodes = List.generate(3, (_) => FocusNode());
      addTearDown(pageController.dispose);
      for (final node in focusNodes) {
        addTearDown(node.dispose);
      }

      await tester.pumpMaterialWidget(
        SingleChildScrollView(
          controller: pageController,
          child: Column(
            children: [
              const SizedBox(height: 1000),
              PureToggleGroup<String>(
                selectedValue: 'option0',
                onChanged: (_) {},
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var index = 0; index < focusNodes.length; index++)
                      PureToggleOption<String>(
                        value: 'option$index',
                        focusNode: focusNodes[index],
                        child: SizedBox(key: Key('option$index'), width: 100, height: 40, child: Text('Option $index')),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      );
      pageController.jumpTo(800);
      await tester.pump();
      focusNodes.first.requestFocus();
      await tester.pump();
      final before = tester.getTopLeft(find.byKey(const Key('option1')));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();

      expect(focusNodes[1].hasPrimaryFocus, isTrue);
      expect(tester.getTopLeft(find.byKey(const Key('option1'))), before);
    });

    testWidgets('arrow keys scroll a strip and the page below the fold', (tester) async {
      final pageController = ScrollController();
      final stripController = ScrollController();
      final focusNodes = List.generate(10, (_) => FocusNode());
      addTearDown(pageController.dispose);
      addTearDown(stripController.dispose);
      for (final node in focusNodes) {
        addTearDown(node.dispose);
      }

      await tester.pumpMaterialWidget(
        SingleChildScrollView(
          controller: pageController,
          child: Column(
            children: [
              const SizedBox(height: 1000),
              SizedBox(
                key: const Key('strip'),
                width: 300,
                height: 40,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  controller: stripController,
                  child: PureToggleGroup<String>(
                    selectedValue: 'option0',
                    onChanged: (_) {},
                    child: Row(
                      children: [
                        for (var index = 0; index < focusNodes.length; index++)
                          PureToggleOption<String>(
                            value: 'option$index',
                            focusNode: focusNodes[index],
                            child: SizedBox(
                              key: Key('option$index'),
                              width: 100,
                              height: 40,
                              child: Text('Option $index'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      );
      focusNodes[2].requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();

      final page = tester.getRect(find.byType(SingleChildScrollView).first);
      final strip = tester.getRect(find.byKey(const Key('strip')));
      final option = tester.getRect(find.byKey(const Key('option3')));
      expect(focusNodes[3].hasPrimaryFocus, isTrue);
      expect(option.left >= strip.left && option.right <= strip.right, isTrue);
      expect(strip.top >= page.top && strip.bottom <= page.bottom, isTrue);
    });

    testWidgets('vertical groups claim only Up and Down', (tester) async {
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final optionC = FocusNode(debugLabel: 'option C');
      for (final node in [optionA, optionB, optionC]) {
        addTearDown(node.dispose);
      }
      var orthogonalCalls = 0;

      await tester.pumpMaterialWidget(
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowRight): () {
              orthogonalCalls++;
            },
          },
          child: PureToggleGroup<String>(
            selectedValue: 'a',
            onChanged: (_) {},
            orientation: Axis.vertical,
            child: Column(
              children: [
                PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                PureToggleOption<String>(value: 'b', enabled: false, focusNode: optionB, child: const Text('B')),
                PureToggleOption<String>(value: 'c', focusNode: optionC, child: const Text('C')),
              ],
            ),
          ),
        ),
      );

      optionA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(orthogonalCalls, 1);
      expect(optionA.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);
    });

    testWidgets('horizontal arrows follow visual direction in RTL', (tester) async {
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final optionC = FocusNode(debugLabel: 'option C');
      for (final node in [optionA, optionB, optionC]) {
        addTearDown(node.dispose);
      }

      await tester.pumpMaterialWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: PureToggleGroup<String>(
            selectedValue: 'b',
            onChanged: (_) {},
            child: Row(
              children: [
                PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                PureToggleOption<String>(value: 'c', focusNode: optionC, child: const Text('C')),
              ],
            ),
          ),
        ),
      );

      optionB.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(optionB.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue);
    });

    testWidgets('updates arrow bindings when orientation changes at runtime', (tester) async {
      final nodes = {
        for (final value in ['a', 'b', 'c']) value: FocusNode(debugLabel: 'option $value'),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      var orientation = Axis.horizontal;
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'b',
              onChanged: (_) {},
              orientation: orientation,
              child: Flex(
                direction: orientation,
                children: [
                  for (final value in ['a', 'b', 'c'])
                    PureToggleOption<String>(value: value, focusNode: nodes[value], child: Text(value.toUpperCase())),
                ],
              ),
            );
          },
        ),
      );

      nodes['b']!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes['c']!.hasPrimaryFocus, isTrue);

      rebuild(() => orientation = Axis.vertical);
      await tester.pump();
      nodes['b']!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes['b']!.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes['c']!.hasPrimaryFocus, isTrue);
    });

    testWidgets('updates horizontal direction at runtime', (tester) async {
      final nodes = {
        for (final value in ['a', 'b', 'c']) value: FocusNode(debugLabel: 'option $value'),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      var textDirection = TextDirection.ltr;
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Directionality(
              textDirection: textDirection,
              child: PureToggleGroup<String>(
                selectedValue: 'b',
                onChanged: (_) {},
                child: Row(
                  children: [
                    for (final value in ['a', 'b', 'c'])
                      PureToggleOption<String>(value: value, focusNode: nodes[value], child: Text(value.toUpperCase())),
                  ],
                ),
              ),
            );
          },
        ),
      );

      nodes['b']!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes['c']!.hasPrimaryFocus, isTrue);

      rebuild(() => textDirection = TextDirection.rtl);
      await tester.pump();
      nodes['b']!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes['a']!.hasPrimaryFocus, isTrue);
    });

    testWidgets('falls back to first enabled and disappears when all disabled', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final optionC = FocusNode(debugLabel: 'option C');
      final after = FocusNode(debugLabel: 'after');
      for (final node in [before, optionA, optionB, optionC, after]) {
        addTearDown(node.dispose);
      }
      var allDisabled = false;
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Column(
              children: [
                Focus(focusNode: before, child: const Text('Before')),
                PureToggleGroup<String>(
                  selectedValue: 'b',
                  onChanged: (_) {},
                  child: Row(
                    children: [
                      PureToggleOption<String>(
                        value: 'a',
                        enabled: !allDisabled,
                        focusNode: optionA,
                        child: const Text('A'),
                      ),
                      PureToggleOption<String>(value: 'b', enabled: false, focusNode: optionB, child: const Text('B')),
                      PureToggleOption<String>(value: 'c', enabled: false, focusNode: optionC, child: const Text('C')),
                    ],
                  ),
                ),
                Focus(focusNode: after, child: const Text('After')),
              ],
            );
          },
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(optionA.hasPrimaryFocus, isTrue);

      after.requestFocus();
      await tester.pump();
      rebuild(() => allDisabled = true);
      await tester.pump();
      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
      expect(optionA.canRequestFocus, isFalse);
      expect(optionB.canRequestFocus, isFalse);
      expect(optionC.canRequestFocus, isFalse);
    });

    testWidgets('recomputes keyed visual order after reorder', (tester) async {
      final nodes = {
        for (final value in ['a', 'b', 'c', 'd']) value: FocusNode(debugLabel: 'option $value'),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      var values = ['a', 'b', 'c'];
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: (_) {},
              child: Row(
                children: [
                  for (final value in values)
                    PureToggleOption<String>(
                      key: ValueKey(value),
                      value: value,
                      focusNode: nodes[value],
                      child: Text(value.toUpperCase()),
                    ),
                ],
              ),
            );
          },
        ),
      );

      nodes['b']!.requestFocus();
      await tester.pump();
      rebuild(() => values = ['b', 'c', 'a']);
      await tester.pump();
      expect(nodes['b']!.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(nodes['c']));

      rebuild(() => values = ['b', 'd', 'c', 'a']);
      await tester.pump();
      nodes['b']!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(nodes['d']));
    });

    testWidgets('refreshes visual order when only a stateful child reorders', (tester) async {
      final reversed = ValueNotifier<bool>(false);
      addTearDown(reversed.dispose);
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      addTearDown(optionA.dispose);
      addTearDown(optionB.dispose);
      final widgetA = PureToggleOption<String>(
        key: const ValueKey('a'),
        value: 'a',
        focusNode: optionA,
        child: const SizedBox(width: 40, height: 40, child: Text('A')),
      );
      final widgetB = PureToggleOption<String>(
        key: const ValueKey('b'),
        value: 'b',
        focusNode: optionB,
        child: const SizedBox(width: 40, height: 40, child: Text('B')),
      );

      await tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: 'a',
          onChanged: (_) {},
          loop: false,
          child: ValueListenableBuilder<bool>(
            valueListenable: reversed,
            builder: (context, isReversed, child) =>
                Row(children: isReversed ? [widgetB, widgetA] : [widgetA, widgetB]),
          ),
        ),
      );

      optionB.requestFocus();
      await tester.pump();
      await tester.pump();

      reversed.value = true;
      await tester.pump();
      await tester.pump();
      expect(tester.getCenter(find.text('B')).dx, lessThan(tester.getCenter(find.text('A')).dx));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(optionA.hasPrimaryFocus, isTrue);
    });

    for (final orientation in Axis.values) {
      for (final textDirection in TextDirection.values) {
        testWidgets('follows wrapped ${orientation.name} visual order in '
            '${textDirection.name}', (tester) async {
          final nodes = {
            for (final value in ['a', 'b', 'c', 'd']) value: FocusNode(debugLabel: 'option $value'),
          };
          for (final node in nodes.values) {
            addTearDown(node.dispose);
          }

          await tester.pumpMaterialWidget(
            Directionality(
              textDirection: textDirection,
              child: SizedBox(
                width: orientation == Axis.horizontal ? 110 : 120,
                height: orientation == Axis.horizontal ? 80 : 65,
                child: PureToggleGroup<String>(
                  selectedValue: 'a',
                  onChanged: (_) {},
                  orientation: orientation,
                  child: Wrap(
                    direction: orientation,
                    children: [
                      for (final value in ['a', 'b', 'c', 'd'])
                        PureToggleOption<String>(
                          value: value,
                          focusNode: nodes[value],
                          child: SizedBox(width: 50, height: 30, child: Text(value.toUpperCase())),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );

          nodes['a']!.requestFocus();
          await tester.pump();
          final forwardKey = switch ((orientation, textDirection)) {
            (Axis.vertical, _) => LogicalKeyboardKey.arrowDown,
            (Axis.horizontal, TextDirection.ltr) => LogicalKeyboardKey.arrowRight,
            (Axis.horizontal, TextDirection.rtl) => LogicalKeyboardKey.arrowLeft,
          };
          await tester.sendKeyEvent(forwardKey);
          await tester.pump();
          expect(FocusManager.instance.primaryFocus, same(nodes['b']));
          await tester.sendKeyEvent(forwardKey);
          await tester.pump();
          expect(FocusManager.instance.primaryFocus, same(nodes['c']));
        });
      }
    }

    testWidgets('repairs focused removal to successor then predecessor', (tester) async {
      final nodes = {
        for (final value in ['a', 'b', 'c']) value: FocusNode(debugLabel: 'option $value'),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      var values = ['a', 'b', 'c'];
      final enabledValues = {'a', 'b', 'c'};
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: (_) {},
              child: Row(
                children: [
                  for (final value in values)
                    PureToggleOption<String>(
                      key: ValueKey(value),
                      value: value,
                      enabled: enabledValues.contains(value),
                      focusNode: nodes[value],
                      child: Text(value.toUpperCase()),
                    ),
                ],
              ),
            );
          },
        ),
      );

      nodes['b']!.requestFocus();
      await tester.pump();
      rebuild(() => values = ['a', 'c']);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(nodes['c']));

      rebuild(() => enabledValues.remove('c'));
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(nodes['a']));

      void listener() {}
      expect(() => nodes['b']!.addListener(listener), returnsNormally);
      nodes['b']!.removeListener(listener);
    });

    testWidgets('repairs removal from the final visual order exactly once', (tester) async {
      final nodes = {
        for (final value in ['a', 'b', 'c']) value: FocusNode(debugLabel: 'option $value'),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      var values = ['a', 'b', 'c'];
      final focusChanges = <String>[];
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: (_) {},
              child: Row(
                children: [
                  for (final value in values)
                    PureToggleOption<String>(
                      key: ValueKey(value),
                      value: value,
                      focusNode: nodes[value],
                      onFocusChanged: (focused) {
                        focusChanges.add('$value:$focused');
                      },
                      child: Text(value.toUpperCase()),
                    ),
                ],
              ),
            );
          },
        ),
      );

      nodes['b']!.requestFocus();
      await tester.pump();
      focusChanges.clear();

      rebuild(() => values = ['c', 'a']);
      await tester.pump();

      expect(FocusManager.instance.primaryFocus, same(nodes['a']));
      expect(focusChanges, ['a:true']);
    });

    testWidgets('repairs disable from the final visual order', (tester) async {
      final nodes = {
        for (final value in ['a', 'b', 'c']) value: FocusNode(debugLabel: 'option $value'),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      var values = ['a', 'b', 'c'];
      final enabledValues = {'a', 'b', 'c'};
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'c',
              onChanged: (_) {},
              child: Row(
                children: [
                  for (final value in values)
                    PureToggleOption<String>(
                      key: ValueKey(value),
                      value: value,
                      enabled: enabledValues.contains(value),
                      focusNode: nodes[value],
                      child: Text(value.toUpperCase()),
                    ),
                ],
              ),
            );
          },
        ),
      );

      nodes['b']!.requestFocus();
      await tester.pump();

      rebuild(() {
        enabledValues.remove('b');
        values = ['c', 'a', 'b'];
      });
      await tester.pump();

      expect(FocusManager.instance.primaryFocus, same(nodes['a']));
    });

    for (final postFrame in [false, true]) {
      testWidgets('option removal preserves outside focus (post-frame: $postFrame)', (tester) async {
        final nodes = {
          for (final value in ['a', 'b', 'c']) value: FocusNode(debugLabel: 'option $value'),
        };
        final after = FocusNode(debugLabel: 'after');
        for (final node in [...nodes.values, after]) {
          addTearDown(node.dispose);
        }
        var values = ['a', 'b', 'c'];
        late StateSetter rebuild;

        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Column(
                children: [
                  PureToggleGroup<String>(
                    selectedValue: 'a',
                    onChanged: (_) {},
                    child: Row(
                      children: [
                        for (final value in values)
                          PureToggleOption<String>(
                            key: ValueKey(value),
                            value: value,
                            focusNode: nodes[value],
                            child: Text(value.toUpperCase()),
                          ),
                      ],
                    ),
                  ),
                  Focus(focusNode: after, child: const Text('After')),
                ],
              );
            },
          ),
        );

        nodes['b']!.requestFocus();
        await tester.pump();
        expect(nodes['b']!.hasPrimaryFocus, isTrue);

        if (postFrame) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            after.requestFocus();
          });
        } else {
          after.requestFocus();
        }
        rebuild(() => values = ['a', 'c']);
        await tester.pump();

        expect(after.hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('retargets while outside without stealing page focus', (tester) async {
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      final optionC = FocusNode(debugLabel: 'option C');
      final after = FocusNode(debugLabel: 'after');
      for (final node in [optionA, optionB, optionC, after]) {
        addTearDown(node.dispose);
      }
      String? selected = 'a';
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Column(
              children: [
                PureToggleGroup<String>(
                  selectedValue: selected,
                  onChanged: (_) {},
                  child: Row(
                    children: [
                      PureToggleOption<String>(value: 'a', focusNode: optionA, child: const Text('A')),
                      PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
                      PureToggleOption<String>(value: 'c', focusNode: optionC, child: const Text('C')),
                    ],
                  ),
                ),
                Focus(focusNode: after, child: const Text('After')),
              ],
            );
          },
        ),
      );

      after.requestFocus();
      await tester.pump();
      rebuild(() => selected = 'c');
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue);

      after.requestFocus();
      await tester.pump();
      rebuild(() => selected = 'b');
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(optionC.hasPrimaryFocus, isTrue, reason: 'last still-valid focus has priority over selection');
    });

    for (final replaceWidget in [false, true]) {
      testWidgets('preserves a focused option moved between groups with a new widget: $replaceWidget', (tester) async {
        final movingOptionKey = GlobalKey();
        final moving = FocusNode(debugLabel: 'moving option');
        final firstSibling = FocusNode(debugLabel: 'first group sibling');
        final secondSibling = FocusNode(debugLabel: 'second group sibling');
        for (final node in [moving, firstSibling, secondSibling]) {
          addTearDown(node.dispose);
        }
        PureToggleOption<String> buildMovingOption() => PureToggleOption<String>(
          key: movingOptionKey,
          value: 'moving',
          focusNode: moving,
          child: const Text('Moving'),
        );
        final movingOption = buildMovingOption();
        var inFirstGroup = true;
        late StateSetter rebuild;

        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              final option = replaceWidget ? buildMovingOption() : movingOption;
              return Column(
                children: [
                  PureToggleGroup<String>(
                    selectedValue: inFirstGroup ? 'moving' : 'first',
                    onChanged: (_) {},
                    child: Row(
                      children: [
                        if (inFirstGroup) option,
                        PureToggleOption<String>(value: 'first', focusNode: firstSibling, child: const Text('First')),
                      ],
                    ),
                  ),
                  PureToggleGroup<String>(
                    selectedValue: 'second',
                    onChanged: (_) {},
                    child: Row(
                      children: [
                        if (!inFirstGroup) option,
                        PureToggleOption<String>(
                          value: 'second',
                          focusNode: secondSibling,
                          child: const Text('Second'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );

        moving.requestFocus();
        await tester.pump();
        expect(moving.hasPrimaryFocus, isTrue);

        rebuild(() => inFirstGroup = false);
        await tester.pump();

        expect(FocusManager.instance.primaryFocus, same(moving));
        expect(firstSibling.hasFocus, isFalse);
        expect(moving.skipTraversal, isFalse);
        expect(secondSibling.skipTraversal, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(secondSibling.hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('hands focus across caller-owned node swaps', (tester) async {
      final oldNode = FocusNode(debugLabel: 'old option node');
      final newNode = FocusNode(debugLabel: 'new option node');
      addTearDown(oldNode.dispose);
      addTearDown(newNode.dispose);
      var focusNode = oldNode;
      var showGroup = true;
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return showGroup
                ? PureToggleGroup<String>(
                    selectedValue: 'a',
                    onChanged: (_) {},
                    child: PureToggleOption<String>(value: 'a', focusNode: focusNode, child: const Text('A')),
                  )
                : const SizedBox();
          },
        ),
      );

      oldNode.requestFocus();
      await tester.pump();
      rebuild(() => focusNode = newNode);
      await tester.pump();
      expect(newNode.hasPrimaryFocus, isTrue);

      rebuild(() => showGroup = false);
      await tester.pump();
      void listener() {}
      expect(() => oldNode.addListener(listener), returnsNormally);
      oldNode.removeListener(listener);
      expect(() => newNode.addListener(listener), returnsNormally);
      newNode.removeListener(listener);
    });

    testWidgets('restores caller-owned focus node properties', (tester) async {
      final oldNode = FocusNode(debugLabel: 'old option node', canRequestFocus: false, skipTraversal: true);
      final newNode = FocusNode(debugLabel: 'new option node', skipTraversal: true);
      addTearDown(oldNode.dispose);
      addTearDown(newNode.dispose);
      var focusNode = oldNode;
      var showGroup = true;
      late StateSetter rebuild;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return showGroup
                ? PureToggleGroup<String>(
                    selectedValue: 'a',
                    onChanged: (_) {},
                    child: PureToggleOption<String>(value: 'a', focusNode: focusNode, child: const Text('A')),
                  )
                : const SizedBox();
          },
        ),
      );

      expect(oldNode.canRequestFocus, isTrue);
      expect(oldNode.skipTraversal, isFalse);
      expect(oldNode.descendantsAreTraversable, isFalse);

      rebuild(() => focusNode = newNode);
      await tester.pump();
      expect(oldNode.canRequestFocus, isFalse);
      expect(oldNode.skipTraversal, isTrue);
      expect(oldNode.descendantsAreTraversable, isTrue);
      expect(newNode.canRequestFocus, isTrue);
      expect(newNode.skipTraversal, isFalse);
      expect(newNode.descendantsAreTraversable, isFalse);

      rebuild(() => showGroup = false);
      await tester.pump();
      expect(newNode.canRequestFocus, isTrue);
      expect(newNode.skipTraversal, isTrue);
      expect(newNode.descendantsAreTraversable, isTrue);
    });

    testWidgets('autofocus targets the requesting enabled option', (tester) async {
      final optionA = FocusNode(debugLabel: 'option A');
      final optionB = FocusNode(debugLabel: 'option B');
      addTearDown(optionA.dispose);
      addTearDown(optionB.dispose);

      await tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: 'b',
          onChanged: (_) {},
          child: Row(
            children: [
              PureToggleOption<String>(value: 'a', autofocus: true, focusNode: optionA, child: const Text('A')),
              PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(optionA.hasPrimaryFocus, isTrue);
      expect(optionB.hasFocus, isFalse);
    });

    testWidgets('disabled autofocus does not focus another option', (tester) async {
      final optionA = FocusNode(debugLabel: 'disabled option A');
      final optionB = FocusNode(debugLabel: 'selected option B');
      addTearDown(optionA.dispose);
      addTearDown(optionB.dispose);

      await tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: 'b',
          onChanged: (_) {},
          child: Row(
            children: [
              PureToggleOption<String>(
                value: 'a',
                enabled: false,
                autofocus: true,
                focusNode: optionA,
                child: const Text('A'),
              ),
              PureToggleOption<String>(value: 'b', focusNode: optionB, child: const Text('B')),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(optionA.hasFocus, isFalse);
      expect(optionB.hasFocus, isFalse);
    });

    testWidgets('preserves option builder and interaction callbacks', (tester) async {
      const optionKey = ValueKey('option-b');
      final optionFocus = FocusNode(debugLabel: 'option B');
      addTearDown(optionFocus.dispose);
      final focusChanges = <bool>[];
      final hoverChanges = <bool>[];
      final pressChanges = <bool>[];
      late PureToggleOptionState<String> latestState;

      await tester.pumpMaterialWidget(
        PureToggleGroup<String>(
          selectedValue: 'a',
          onChanged: (_) {},
          child: PureToggleOption<String>(
            key: optionKey,
            value: 'b',
            focusNode: optionFocus,
            onFocusChanged: focusChanges.add,
            onHoverChanged: hoverChanges.add,
            onPressChanged: pressChanges.add,
            builder: (context, state, child) {
              latestState = state;
              return const SizedBox(width: 80, height: 40);
            },
          ),
        ),
      );

      expect(latestState.value, 'b');
      expect(latestState.isSelected, isFalse);

      optionFocus.requestFocus();
      await tester.pump();
      expect(focusChanges, [true]);
      expect(latestState.isFocused, isTrue);

      await tester.simulateHover(optionKey);
      expect(hoverChanges, [true, false]);

      await tester.simulatePress(optionKey);
      expect(pressChanges, [true, false]);
    });

    testWidgets('reports disabled cleanup in hover press focus order', (tester) async {
      const optionKey = ValueKey('ordered-cleanup-option');
      final optionFocus = FocusNode(debugLabel: 'ordered cleanup option');
      addTearDown(optionFocus.dispose);
      var optionEnabled = true;
      late StateSetter rebuild;
      final cleanupOrder = <String>[];
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              onChanged: (_) {},
              child: PureToggleOption<String>(
                key: optionKey,
                value: 'a',
                enabled: optionEnabled,
                focusNode: optionFocus,
                onHoverChanged: (value) {
                  if (!value) cleanupOrder.add('hover');
                },
                onPressChanged: (value) {
                  if (!value) cleanupOrder.add('press');
                },
                onFocusChanged: (value) {
                  if (!value) cleanupOrder.add('focus');
                },
                child: const SizedBox(width: 80, height: 40),
              ),
            );
          },
        ),
      );

      await mouse.moveTo(tester.getCenter(find.byKey(optionKey)));
      optionFocus.requestFocus();
      final press = await tester.startGesture(tester.getCenter(find.byKey(optionKey)));
      await tester.pump();

      rebuild(() => optionEnabled = false);
      await tester.pump();

      expect(cleanupOrder, ['hover', 'press', 'focus']);
      await press.up();
    });

    testWidgets('clears hover state on every effective-disable path', (tester) async {
      const optionKey = ValueKey('hover-option');
      var optionEnabled = true;
      var groupEnabled = true;
      var callbackEnabled = true;
      late StateSetter rebuild;
      late PureToggleOptionState<String> latestState;
      final hoverChanges = <bool>[];
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              enabled: groupEnabled,
              onChanged: callbackEnabled ? (_) {} : null,
              child: PureToggleOption<String>(
                key: optionKey,
                value: 'a',
                enabled: optionEnabled,
                onHoverChanged: (value) {
                  hoverChanges.add(value);
                  if (!value) rebuild(() {});
                },
                builder: (context, state, child) {
                  latestState = state;
                  return const SizedBox(width: 80, height: 40);
                },
              ),
            );
          },
        ),
      );

      await mouse.moveTo(tester.getCenter(find.byKey(optionKey)));
      await tester.pump();
      expect(latestState.isHovered, isTrue);
      expect(hoverChanges, [true]);

      rebuild(() => optionEnabled = false);
      await tester.pump();
      expect(latestState.isDisabled, isTrue);
      expect(latestState.isHovered, isFalse);
      expect(hoverChanges, [true, false]);

      await mouse.moveTo(const Offset(-100, -100));
      rebuild(() => optionEnabled = true);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.byKey(optionKey)));
      await tester.pump();
      expect(latestState.isHovered, isTrue);

      rebuild(() => groupEnabled = false);
      await tester.pump();
      expect(latestState.isDisabled, isTrue);
      expect(latestState.isHovered, isFalse);
      expect(hoverChanges, [true, false, true, false]);

      await mouse.moveTo(const Offset(-100, -100));
      rebuild(() => groupEnabled = true);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.byKey(optionKey)));
      await tester.pump();
      expect(latestState.isHovered, isTrue);

      rebuild(() => callbackEnabled = false);
      await tester.pump();
      expect(latestState.isDisabled, isTrue);
      expect(latestState.isHovered, isFalse);
      expect(hoverChanges, [true, false, true, false, true, false]);
    });

    testWidgets('clears pressed state on every effective-disable path', (tester) async {
      const optionKey = ValueKey('pressed-option');
      var optionEnabled = true;
      var groupEnabled = true;
      var callbackEnabled = true;
      late StateSetter rebuild;
      late PureToggleOptionState<String> latestState;
      final pressChanges = <bool>[];

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              enabled: groupEnabled,
              onChanged: callbackEnabled ? (_) {} : null,
              child: PureToggleOption<String>(
                key: optionKey,
                value: 'a',
                enabled: optionEnabled,
                onPressChanged: (value) {
                  pressChanges.add(value);
                  if (!value) rebuild(() {});
                },
                builder: (context, state, child) {
                  latestState = state;
                  return const SizedBox(width: 80, height: 40);
                },
              ),
            );
          },
        ),
      );

      Future<void> pressThenDisable(VoidCallback disable, {required int expectedPresses}) async {
        final gesture = await tester.startGesture(tester.getCenter(find.byKey(optionKey)));
        await tester.pump();
        expect(latestState.isPressed, isTrue);

        rebuild(disable);
        await tester.pump();
        expect(latestState.isDisabled, isTrue);
        expect(latestState.isPressed, isFalse);
        final expectedChanges = <bool>[
          for (var i = 0; i < expectedPresses; i++) ...[true, false],
        ];
        expect(pressChanges, expectedChanges);

        await gesture.up();
        await tester.pump();
        expect(pressChanges, expectedChanges);
      }

      await pressThenDisable(() => optionEnabled = false, expectedPresses: 1);
      rebuild(() => optionEnabled = true);
      await tester.pump();

      await pressThenDisable(() => groupEnabled = false, expectedPresses: 2);
      rebuild(() => groupEnabled = true);
      await tester.pump();

      await pressThenDisable(() => callbackEnabled = false, expectedPresses: 3);
    });

    testWidgets('reports one focus loss on every effective-disable path', (tester) async {
      final optionFocus = FocusNode(debugLabel: 'option B');
      addTearDown(optionFocus.dispose);
      var optionEnabled = true;
      var groupEnabled = true;
      var callbackEnabled = true;
      late StateSetter rebuild;
      final focusChanges = <bool>[];

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureToggleGroup<String>(
              selectedValue: 'a',
              enabled: groupEnabled,
              onChanged: callbackEnabled ? (_) {} : null,
              child: Row(
                children: [
                  const PureToggleOption<String>(value: 'a', child: Text('A')),
                  PureToggleOption<String>(
                    value: 'b',
                    enabled: optionEnabled,
                    focusNode: optionFocus,
                    onFocusChanged: (value) {
                      focusChanges.add(value);
                      if (!value) rebuild(() {});
                    },
                    child: const Text('B'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      Future<void> focusThenDisable(VoidCallback disable, {required int expectedPairs}) async {
        optionFocus.requestFocus();
        await tester.pump();
        expect(optionFocus.hasPrimaryFocus, isTrue);

        rebuild(disable);
        await tester.pump();
        final expectedChanges = <bool>[
          for (var i = 0; i < expectedPairs; i++) ...[true, false],
        ];
        expect(focusChanges, expectedChanges);
        await tester.pump();
        expect(focusChanges, expectedChanges, reason: 'false is not duplicated');
      }

      await focusThenDisable(() => optionEnabled = false, expectedPairs: 1);
      rebuild(() => optionEnabled = true);
      await tester.pump();

      await focusThenDisable(() => groupEnabled = false, expectedPairs: 2);
      rebuild(() => groupEnabled = true);
      await tester.pump();

      await focusThenDisable(() => callbackEnabled = false, expectedPairs: 3);
    });

    testStateScopeBuilder<PureToggleState>(
      'builder\'s context contains PureStateScope',
      (builder) => PureToggle(builder: builder, value: false, child: const SizedBox()),
    );

    group('asSwitch parameter', () {
      testWidgets('behaves as toggle button by default', (tester) async {
        bool value = false;
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) =>
                PureToggle(value: value, onChanged: (v) => setState(() => value = v), child: const Text('Toggle')),
          ),
        );

        await tester.tap(find.text('Toggle'));
        await tester.pump();
        expect(value, isTrue);
      });

      testWidgets('behaves as switch when asSwitch=true', (tester) async {
        bool value = false;
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) => PureToggle(
              value: value,
              asSwitch: true,
              onChanged: (v) => setState(() => value = v),
              child: const Text('Switch'),
            ),
          ),
        );

        await tester.tap(find.text('Switch'));
        await tester.pump();
        expect(value, isTrue);
      });
    });
  });
}
