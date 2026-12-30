import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as m;
import 'package:pure_widgets/pure_widgets.dart';

import '../helpers/hover.dart';
import '../test_helpers.dart';
import 'helpers/builder_state_scope.dart';

void main() {
  group('Basic Functionality', () {
    testWidgets('renders child widget', (tester) async {
      await tester.pumpMaterialWidget(PureCheckbox(onChanged: (_) {}, child: const Text('Checkbox Label')));

      expect(find.text('Checkbox Label'), findsOneWidget);
    });

    testWidgets('handles tap to toggle state', (tester) async {
      bool isChecked = false;
      await tester.pumpMaterialWidget(
        PureCheckbox(value: isChecked, onChanged: (value) => isChecked = value!, child: const Text('Checkbox Label')),
      );

      await tester.tap(find.byType(PureCheckbox));
      expect(isChecked, isTrue);
    });

    testWidgets('does not respond when disabled', (tester) async {
      bool isChecked = false;
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: isChecked,
          onChanged: (value) => isChecked = value!,
          enabled: false,
          child: const Text('Checkbox Label'),
        ),
      );

      await tester.tap(find.byType(PureCheckbox));
      expect(isChecked, isFalse);
    });

    testWidgets('does not respond when onChanged is null', (tester) async {
      late PureCheckboxState state;
      await tester.pumpMaterialWidget(
        PureCheckbox(
          builder: (_, value, _) {
            state = value;

            return const Text('Checkbox Label');
          },
        ),
      );

      await tester.tap(find.byType(PureCheckbox));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(state.isDisabled, isTrue);
      expect(state.isPressed, isFalse);
    });

    testStateScopeBuilder<PureCheckboxState>(
      'builder\'s context contains PureStateScope',
      (builder) => PureCheckbox(onChanged: (_) {}, builder: builder),
    );
  });

  group('State Callbacks', () {
    testWidgets('does not call state callbacks when disabled', (tester) async {
      final key = UniqueKey();

      bool isHovered = false;
      bool isPressed = false;
      bool isFocused = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpMaterialWidget(
        PureCheckbox(
          key: key,
          onChanged: (_) {},
          enabled: false,
          focusNode: focusNode,
          onFocusChanged: (focused) => isFocused = focused,
          onHoverChanged: (hovered) => isHovered = hovered,
          onPressChanged: (pressed) => isPressed = pressed,
          child: const Text('Checkbox Label'),
        ),
      );

      await tester.simulateHover(
        key,
        onHover: () {
          expect(isHovered, false);
        },
      );

      expect(isHovered, false);

      final pressGesture = await tester.press(find.byType(PureCheckbox));
      await tester.pump();
      expect(isPressed, false);
      await pressGesture.up();
      await tester.pump();
      expect(isPressed, false);

      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isFalse);
      expect(isFocused, false);
      focusNode.unfocus();
      await tester.pump();
      expect(isFocused, false);
    });

    testWidgets('calls onHoverChanged when hovered', (tester) async {
      final textKey = GlobalKey();

      bool isHovered = false;
      await tester.pumpMaterialWidget(
        Padding(
          padding: const EdgeInsets.all(1),
          child: PureCheckbox(
            onChanged: (_) {},
            onHoverChanged: (hovered) => isHovered = hovered,
            child: Text('Checkbox Label', key: textKey),
          ),
        ),
      );

      // Use helper to simulate hover enter/exit robustly
      await tester.simulateHover(
        textKey,
        onHover: () {
          expect(isHovered, isTrue);
        },
      );
      expect(isHovered, isFalse);
    });

    testWidgets('calls onPressChanged on tap down/up', (tester) async {
      bool isPressed = false;
      await tester.pumpMaterialWidget(
        PureCheckbox(
          onChanged: (_) {},
          onPressChanged: (pressed) => isPressed = pressed,
          child: const Text('Checkbox Label'),
        ),
      );

      final gesture = await tester.press(find.byType(PureCheckbox));
      await tester.pump();
      expect(isPressed, true);

      await gesture.up();
      await tester.pump();
      expect(isPressed, false);
    });

    testWidgets('calls onPressChanged on tap cancel when gesture leaves and releases', (tester) async {
      bool? lastPressedState;
      final key = UniqueKey();

      await tester.pumpMaterialWidget(
        PureCheckbox(
          key: key,
          onChanged: (_) {},
          onPressChanged: (pressed) => lastPressedState = pressed,
          child: const Text('Checkbox Label'),
        ),
      );

      final center = tester.getCenter(find.byKey(key));
      final gesture = await tester.startGesture(center);
      await tester.pump();
      expect(lastPressedState, true);

      // Drag off the checkbox to trigger cancel
      await gesture.moveTo(Offset.zero);
      await tester.pump();

      await gesture.up();
      await tester.pump();

      expect(lastPressedState, false);
    }, timeout: const Timeout(Duration(seconds: 15)));

    testWidgets('calls onFocusChanged when focused/unfocused', (tester) async {
      bool isFocused = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpMaterialWidget(
        PureCheckbox(
          onChanged: (_) {},
          focusNode: focusNode,
          onFocusChanged: (focused) => isFocused = focused,
          child: const Text('Checkbox Label'),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      expect(isFocused, true);

      // Focus elsewhere
      final focusNodeCheckbox = FocusNode();
      addTearDown(focusNodeCheckbox.dispose);
      final focusNodeOther = FocusNode();
      addTearDown(focusNodeOther.dispose);

      await tester.pumpMaterialWidget(
        Column(
          children: [
            PureCheckbox(
              onChanged: (_) {},
              focusNode: focusNodeCheckbox,
              onFocusChanged: (focused) => isFocused = focused,
              child: const Text('Checkbox Label'),
            ),
            m.TextButton(onPressed: () {}, focusNode: focusNodeOther, child: const Text('Other Element')),
          ],
        ),
      );

      focusNodeCheckbox.requestFocus();
      await tester.pump();
      expect(isFocused, true);

      focusNodeOther.requestFocus();
      await tester.pump();
      expect(isFocused, false);
    });
  });

  group('Keyboard Interaction', () {
    testWidgets('toggles with Space key', (tester) async {
      bool isChecked = false;

      final focusNode = FocusNode();

      addTearDown(focusNode.dispose);
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: isChecked,
          autofocus: true,
          onChanged: (value) => isChecked = value!,
          focusNode: focusNode,
          child: const Text('Checkbox Label'),
        ),
      );

      // Give time for autofocus to take effect
      await tester.pump();

      expect(isChecked, false);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(isChecked, true);
    });

    testWidgets('toggles with Enter key', (tester) async {
      bool isChecked = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: isChecked,
          onChanged: (value) => isChecked = value!,
          focusNode: focusNode,
          autofocus: true,
          child: const Text('Checkbox Label'),
        ),
      );

      // Give time for autofocus to take effect
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(isChecked, true);
    });

    testWidgets('unchecks a checked two-state checkbox with Space, Enter and Numpad Enter', (tester) async {
      final changes = <bool?>[];
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: true,
          onChanged: changes.add,
          focusNode: focusNode,
          autofocus: true,
          child: const Text('Box'),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pump();

      expect(changes, [false, false, false]);
    });

    testWidgets('a held Space toggles on every repeat, as Material does', (tester) async {
      final changes = <bool?>[];
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpMaterialWidget(
        PureCheckbox(onChanged: changes.add, focusNode: focusNode, autofocus: true, child: const Text('Box')),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();

      // The value is controlled and not updated here, so each repeat sends true.
      expect(changes, [true, true, true]);
    });

    testWidgets('a focused checkbox disabled in directional mode ignores Space and Enter', (tester) async {
      final changes = <bool?>[];
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var enabled = true;
      late StateSetter rebuild;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(navigationMode: NavigationMode.directional),
          child: m.MaterialApp(
            home: m.Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  rebuild = setState;

                  return PureCheckbox(
                    enabled: enabled,
                    onChanged: changes.add,
                    focusNode: focusNode,
                    autofocus: true,
                    child: const Text('Box'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      rebuild(() => enabled = false);
      await tester.pump();
      expect(focusNode.hasFocus, isTrue, reason: 'directional mode keeps a disabled control focusable');

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(changes, isEmpty);
    });
  });

  group('Two-state', () {
    testWidgets('tap unchecks a checked checkbox', (tester) async {
      final changes = <bool?>[];
      await tester.pumpMaterialWidget(PureCheckbox(value: true, onChanged: changes.add, child: const Text('Box')));

      await tester.tap(find.byType(PureCheckbox));
      expect(changes, [false]);
    });
  });

  group('Feedback', () {
    Future<List<MethodCall>> tapWithFeedback(WidgetTester tester, {required bool enableFeedback}) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call);

        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

      await tester.pumpMaterialWidget(
        PureCheckbox(onChanged: (_) {}, enableFeedback: enableFeedback, child: const Text('Box')),
      );
      await tester.tap(find.byType(PureCheckbox));
      await tester.pump();

      return calls;
    }

    testWidgets('plays the tap feedback on activation', (tester) async {
      final calls = await tapWithFeedback(tester, enableFeedback: true);

      expect(calls.where((c) => c.method == 'SystemSound.play'), hasLength(1));
      expect(calls.where((c) => c.method == 'HapticFeedback.vibrate'), isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('enableFeedback: false plays nothing', (tester) async {
      final calls = await tapWithFeedback(tester, enableFeedback: false);

      expect(calls.where((c) => c.method == 'SystemSound.play' || c.method == 'HapticFeedback.vibrate'), isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('Lifecycle', () {
    testWidgets('unmounting while pressed reports the release without errors', (tester) async {
      final pressChanges = <bool>[];
      await tester.pumpMaterialWidget(
        PureCheckbox(onChanged: (_) {}, onPressChanged: pressChanges.add, child: const Text('Box')),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      expect(pressChanges, [true]);

      await tester.pumpMaterialWidget(const SizedBox());
      await gesture.up();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(pressChanges, [true, false]);
    });

    testWidgets('swapping the focus node moves focus reporting to the new node', (tester) async {
      final focusChanges = <bool>[];
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      Widget build(FocusNode node) =>
          PureCheckbox(onChanged: (_) {}, focusNode: node, onFocusChanged: focusChanges.add, child: const Text('Box'));

      await tester.pumpMaterialWidget(build(first));
      await tester.pumpMaterialWidget(build(second));
      second.requestFocus();
      await tester.pump();
      expect(focusChanges, [true]);

      second.unfocus();
      await tester.pump();
      expect(focusChanges, [true, false]);
    });
  });

  group('Tristate', () {
    testWidgets('cycles false → true → null → false when tristate is enabled (Material parity)', (tester) async {
      bool? value = false;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureCheckbox(
            value: value,
            tristate: true,
            onChanged: (newValue) {
              setState(() {
                value = newValue;
              });
            },
            child: const Text('Checkbox Label'),
          ),
        ),
      );

      await tester.tap(find.byType(PureCheckbox));
      expect(value, true);

      await tester.pump();
      await tester.tap(find.byType(PureCheckbox));
      expect(value, isNull);

      await tester.pump();
      await tester.tap(find.byType(PureCheckbox));
      expect(value, false);
    });

    testWidgets(
      'throws assertion error when value is null but tristate is false, since null values are only allowed in tristate mode',
      (tester) async {
        expect(
          () => PureCheckbox(value: null, onChanged: (_) {}, child: const Text('Checkbox Label')),
          throwsAssertionError,
        );
      },
    );

    testWidgets('isMixed returns true only when tristate and value is null', (tester) async {
      PureCheckboxState? capturedState;

      // Test: tristate=true, value=null -> isMixed=true
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: null,
          tristate: true,
          onChanged: (_) {},
          builder: (context, state, child) {
            capturedState = state;
            return child ?? const SizedBox();
          },
        ),
      );

      expect(capturedState, isNotNull);
      expect(capturedState!.isMixed, isTrue);
      expect(capturedState!.isChecked, isNull);

      // Test: tristate=true, value=true -> isMixed=false
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: true,
          tristate: true,
          onChanged: (_) {},
          builder: (context, state, child) {
            capturedState = state;
            return child ?? const SizedBox();
          },
        ),
      );

      expect(capturedState!.isMixed, isFalse);
      expect(capturedState!.isChecked, isTrue);

      // Test: tristate=true, value=false -> isMixed=false
      await tester.pumpMaterialWidget(
        PureCheckbox(
          tristate: true,
          onChanged: (_) {},
          builder: (context, state, child) {
            capturedState = state;
            return child ?? const SizedBox();
          },
        ),
      );

      expect(capturedState!.isMixed, isFalse);
      expect(capturedState!.isChecked, isFalse);

      // Test: tristate=false, value=true -> isMixed=false
      await tester.pumpMaterialWidget(
        PureCheckbox(
          value: true,
          onChanged: (_) {},
          builder: (context, state, child) {
            capturedState = state;
            return child ?? const SizedBox();
          },
        ),
      );

      expect(capturedState!.isMixed, isFalse);
      expect(capturedState!.tristate, isFalse);
    });
  });

  group('Becoming disabled while pressed', () {
    // Pressed clears in the same build; onPressChanged(false) waits for the
    // frame, so a callback may setState on a parent.
    Future<({StateSetter rebuild, List<bool> pressChanges, PureCheckboxState Function() state})> pumpPressable(
      WidgetTester tester, {
      required bool Function() enabled,
      required ValueChanged<bool?>? Function() onChanged,
    }) async {
      late StateSetter rebuild;
      late PureCheckboxState state;
      final pressChanges = <bool>[];

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;

            return PureCheckbox(
              enabled: enabled(),
              onChanged: onChanged(),
              onPressChanged: (pressed) => setState(() => pressChanges.add(pressed)),
              builder: (_, value, _) {
                state = value;

                return const Text('Checkbox Label');
              },
            );
          },
        ),
      );

      return (rebuild: rebuild, pressChanges: pressChanges, state: () => state);
    }

    testWidgets('disabling a pressed PureCheckbox clears pressed state', (tester) async {
      var enabled = true;
      final h = await pumpPressable(tester, enabled: () => enabled, onChanged: () => (_) {});

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      expect(h.state().isPressed, isTrue);
      expect(h.pressChanges, [true]);

      h.rebuild(() => enabled = false);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(h.state().isPressed, isFalse);
      expect(h.state().isDisabled, isTrue);
      expect(h.pressChanges, [true, false]);

      await gesture.up();
      await tester.pump();
      expect(h.pressChanges, [true, false]);
    });

    testWidgets('removing onChanged while pressed clears pressed state', (tester) async {
      ValueChanged<bool?>? onChanged = (_) {};
      final h = await pumpPressable(tester, enabled: () => true, onChanged: () => onChanged);

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      expect(h.pressChanges, [true]);

      h.rebuild(() => onChanged = null);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(h.state().isPressed, isFalse);
      expect(h.state().isDisabled, isTrue);
      expect(h.pressChanges, [true, false]);

      await gesture.up();
      await tester.pump();
      expect(h.pressChanges, [true, false]);
    });

    testWidgets('pressed is already false in the build that disables the checkbox', (tester) async {
      var enabled = true;
      late StateSetter rebuild;
      final pressChanges = <bool>[];
      // What each build saw: (isPressed, isDisabled, press changes reported so far).
      final builds = <(bool, bool, List<bool>)>[];

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;

            return PureCheckbox(
              enabled: enabled,
              onChanged: (_) {},
              onPressChanged: pressChanges.add,
              builder: (_, state, _) {
                builds.add((state.isPressed, state.isDisabled, List.of(pressChanges)));

                return const Text('Checkbox Label');
              },
            );
          },
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      addTearDown(gesture.up);

      builds.clear();
      rebuild(() => enabled = false);
      await tester.pump();

      final (pressed, disabled, reported) = builds.first;
      expect(pressed, isFalse, reason: 'pressed clears in the build that disables');
      expect(disabled, isTrue);
      expect(reported, [true], reason: 'the release is reported after the frame');
      expect(pressChanges, [true, false]);
    });

    testWidgets('re-enabling before the frame still reports the release once', (tester) async {
      var enabled = true;
      final h = await pumpPressable(tester, enabled: () => enabled, onChanged: () => (_) {});

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      addTearDown(gesture.up);

      h.rebuild(() => enabled = false);
      await tester.pump(Duration.zero, EnginePhase.build);
      h.rebuild(() => enabled = true);
      await tester.pump();
      await tester.pump();

      expect(h.state().isPressed, isFalse);
      expect(h.state().isDisabled, isFalse);
      expect(h.pressChanges, [true, false]);
    });

    testWidgets('clears pressed when disabled while held down', (tester) async {
      final pressStates = <bool>[];
      const key = Key('box');

      Widget build({required bool enabled}) => PureCheckbox(
        key: key,
        enabled: enabled,
        onChanged: (_) {},
        onPressChanged: pressStates.add,
        child: const SizedBox(width: 40, height: 40),
      );

      await tester.pumpMaterialWidget(build(enabled: true));

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await tester.pump();
      expect(pressStates, [true]);

      // Disable while the pointer is still down: gesture handlers detach,
      // no up/cancel will arrive, so the widget must clear pressed itself.
      await tester.pumpMaterialWidget(build(enabled: false));
      expect(pressStates, [true, false]);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(pressStates, [true, false]);
    });
  });

  group('Selected state', () {
    testWidgets('follows value changes', (tester) async {
      bool? value = false;
      late StateSetter rebuild;
      late PureCheckboxState state;

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;

            return PureCheckbox(
              value: value,
              tristate: true,
              onChanged: (_) {},
              builder: (_, value, _) {
                state = value;

                return const SizedBox(width: 20, height: 20);
              },
            );
          },
        ),
      );
      expect(state.isSelected, isFalse);

      rebuild(() => value = true);
      await tester.pump();
      expect(state.isSelected, isTrue);
      expect(state.isChecked, isTrue);

      rebuild(() => value = null);
      await tester.pump();
      expect(state.isSelected, isFalse, reason: 'mixed is not selected');
      expect(state.isMixed, isTrue);

      rebuild(() => value = false);
      await tester.pump();
      expect(state.isSelected, isFalse);
    });
  });

  group('Constructor contract', () {
    test('asserts when neither child nor builder is provided', () {
      expect(() => PureCheckbox(onChanged: (_) {}), throwsAssertionError);
    });

    test('accepts child alone and builder alone', () {
      expect(() => PureCheckbox(onChanged: (_) {}, child: const SizedBox()), returnsNormally);
      expect(
        () => PureCheckbox(onChanged: (_) {}, builder: (context, state, child) => const SizedBox()),
        returnsNormally,
      );
    });
  });

  group('PureCheckboxState equality', () {
    test('compares checked value and tristate with the states', () {
      PureCheckboxState make({bool? isChecked = true, bool tristate = false}) =>
          PureCheckboxState(states: const {WidgetState.hovered}, isChecked: isChecked, tristate: tristate);

      expect(make(), make());
      expect(make().hashCode, make().hashCode);
      expect(make(), isNot(make(isChecked: false)));
      expect(make(isChecked: null, tristate: true), isNot(make(isChecked: false, tristate: true)));
      expect(make(), isNot(make(tristate: true)));
      expect(make(), isNot(PureCheckboxState(states: const {}, isChecked: true, tristate: false)));
    });
  });

  group('Cursor', () {
    testWidgets('shows appropriate cursor based on interactive state', (tester) async {
      final keyEnabled = UniqueKey();
      final keyDisabled = UniqueKey();

      await tester.pumpMaterialWidget(
        Column(
          children: [
            PureCheckbox(key: keyEnabled, onChanged: (_) {}, child: const Text('Enabled Checkbox')),
            PureCheckbox(key: keyDisabled, onChanged: (_) {}, enabled: false, child: const Text('Disabled Checkbox')),
          ],
        ),
      );

      tester
        ..expectCursor(SystemMouseCursors.click, on: keyEnabled)
        ..expectCursor(SystemMouseCursors.basic, on: keyDisabled);
    });

    testWidgets('supports custom cursor', (tester) async {
      final key = UniqueKey();

      await tester.pumpMaterialWidget(
        PureCheckbox(
          key: key,
          onChanged: (_) {},
          mouseCursor: SystemMouseCursors.help,
          child: const Text('Custom Cursor Checkbox'),
        ),
      );

      tester.expectCursor(SystemMouseCursors.help, on: key);
    });
  });

  group('Foundation fixes after review', () {
    Widget host(Widget child, {NavigationMode mode = NavigationMode.traditional}) => WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => MediaQuery(
        data: MediaQuery.of(context).copyWith(navigationMode: mode),
        child: Center(child: child),
      ),
    );

    testWidgets(
      'removing a pressed checkbox inside a scrollable does not call onPressChanged while the tree is locked',
      (tester) async {
        var show = true;
        var pressed = false;
        late StateSetter setOuter;
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) {
                setOuter = setState;
                return ListView(
                  children: [
                    Text('pressed: $pressed'),
                    if (show)
                      PureCheckbox(
                        onChanged: (_) {},
                        onPressChanged: (value) => setState(() => pressed = value),
                        child: const SizedBox(height: 50),
                      ),
                  ],
                );
              },
            ),
          ),
        );
        final gesture = await tester.startGesture(tester.getCenter(find.byType(PureCheckbox)));
        await tester.pump(kPressTimeout + const Duration(milliseconds: 20));
        expect(find.text('pressed: true'), findsOneWidget);

        setOuter(() => show = false);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await gesture.up();
        await tester.pump();
      },
    );

    testWidgets('Enter on a focused disabled checkbox does not activate an enclosing button', (tester) async {
      var outer = 0;
      final node = FocusNode(debugLabel: 'checkbox');
      addTearDown(node.dispose);
      await tester.pumpWidget(
        host(
          mode: NavigationMode.directional,
          PureButton(
            onPressed: () => outer++,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: PureCheckbox(
                enabled: false,
                focusNode: node,
                onChanged: (_) {},
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 150));
      expect(outer, 0, reason: 'the disabled checkbox is focused, not the card');
    });

    testWidgets('a checkbox mounted with an already focused external node reports focus', (tester) async {
      final node = FocusNode(debugLabel: 'shared');
      addTearDown(node.dispose);
      late PureCheckboxState state;
      Widget checkbox() => PureCheckbox(
        focusNode: node,
        onChanged: (_) {},
        builder: (context, s, _) {
          state = s;
          return const SizedBox(width: 40, height: 40);
        },
      );
      await tester.pumpWidget(host(checkbox()));
      node.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(state.isFocused, isTrue);

      await tester.pumpWidget(host(Padding(padding: EdgeInsets.zero, child: checkbox())));
      await tester.pump();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      expect(state.isFocused, isTrue);
    });

    testWidgets('focused clears when the node is swapped and the checkbox is disabled in one update', (tester) async {
      final a = FocusNode(debugLabel: 'a');
      final b = FocusNode(debugLabel: 'b');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final focusChanges = <bool>[];
      late PureCheckboxState state;
      Widget build(FocusNode node, {required bool enabled}) => host(
        PureCheckbox(
          enabled: enabled,
          focusNode: node,
          onChanged: (_) {},
          onFocusChanged: focusChanges.add,
          builder: (context, s, _) {
            state = s;
            return const SizedBox(width: 40, height: 40);
          },
        ),
      );
      await tester.pumpWidget(build(a, enabled: true));
      a.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(state.isFocused, isTrue);

      await tester.pumpWidget(build(b, enabled: false));
      await tester.pump();
      await tester.pump();
      expect(b.hasFocus, isFalse);
      expect(state.isFocused, isFalse);
      expect(focusChanges, [true, false]);
    });

    testWidgets('hover is reported when a disabled checkbox is enabled under the pointer', (tester) async {
      final hovers = <bool>[];
      late PureCheckboxState state;
      Widget build({required bool enabled}) => host(
        PureCheckbox(
          enabled: enabled,
          onChanged: (_) {},
          onHoverChanged: hovers.add,
          builder: (context, s, _) {
            state = s;
            return const SizedBox(width: 40, height: 40);
          },
        ),
      );
      await tester.pumpWidget(build(enabled: false));
      final gesture = await startHover(tester, find.byType(PureCheckbox));
      expect(state.isHovered, isFalse);

      await tester.pumpWidget(build(enabled: true));
      await tester.pump();
      expect(state.isHovered, isTrue, reason: 'pointer rests inside an enabled checkbox');
      expect(hovers, [true]);
      await endHover(tester, gesture);
    });
  });
}
