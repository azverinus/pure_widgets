// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: cascade_invocations

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show kLongPressTimeout, kPressTimeout;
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
      await tester.pumpMaterialWidget(PureButton(child: const Text('Test Button'), onPressed: () {}));

      expect(find.text('Test Button'), findsOneWidget);
    });

    testWidgets('handles tap when enabled', (tester) async {
      bool wasPressed = false;
      await tester.pumpMaterialWidget(PureButton(onPressed: () => wasPressed = true, child: const Text('Test Button')));

      await tester.tap(find.byType(PureButton));
      expect(wasPressed, isTrue);
    });

    testWidgets('does not respond when disabled', (tester) async {
      bool wasPressed = false;
      await tester.pumpMaterialWidget(
        PureButton(onPressed: () => wasPressed = true, enabled: false, child: const Text('Test Button')),
      );

      await tester.tap(find.byType(PureButton));
      expect(wasPressed, isFalse);
    });

    testWidgets('does not respond to keyboard when disabled', (tester) async {
      bool wasPressed = false;
      await tester.pumpMaterialWidget(
        PureButton(
          autofocus: true,
          onPressed: () => wasPressed = true,
          enabled: false,
          child: const Text('Test Button'),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(wasPressed, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(wasPressed, isFalse);
    });

    testWidgets('does not respond when onPressed is null', (tester) async {
      await tester.pumpMaterialWidget(const PureButton(child: Text('Test Button')));

      await tester.tap(find.byType(PureButton));
      // No error should occur
    });

    testStateScopeBuilder<PureButtonState>(
      'builder\'s context contains PureStateScope',
      (builder) => PureButton(onPressed: () {}, builder: builder),
    );
  });

  group('State Callbacks', () {
    testWidgets('does not trigger callbacks when disabled', (tester) async {
      bool hoverCalled = false;
      bool pressCalled = false;
      final key = UniqueKey();

      await tester.pumpMaterialWidget(
        PureButton(
          key: key,
          onPressed: () {},
          enabled: false,
          onHoverChanged: (hovered) => hoverCalled = true,
          onPressChanged: (pressed) => pressCalled = true,
          child: const Text('Test Button'),
        ),
      );

      await tester.simulateHover(key);
      expect(hoverCalled, isFalse);

      await tester.simulatePress(key);
      expect(pressCalled, isFalse);
    });

    testWidgets('reports hover state changes', (tester) async {
      bool isHovered = false;

      final key = UniqueKey();

      await tester.pumpMaterialWidget(
        Padding(
          padding: const EdgeInsets.all(1),
          child: PureButton(
            key: key,
            onPressed: () {},
            onHoverChanged: (hovered) => isHovered = hovered,
            child: const Text('Test Button'),
          ),
        ),
      );

      await tester.simulateHover(
        key,
        onHover: () {
          expect(isHovered, isTrue);
        },
      );

      expect(isHovered, isFalse);
    });

    testWidgets('reports press state changes on tap down/up', (tester) async {
      final pressStates = <bool>[];
      final key = UniqueKey();
      await tester.pumpMaterialWidget(
        PureButton(
          key: key,
          onPressed: () {},
          onPressChanged: (pressed) => pressStates.add(pressed),
          child: const Text('Test Button'),
        ),
      );

      await tester.simulatePress(key);

      // Expect pressed true on down, then false on up
      expect(pressStates, equals([true, false]));
    });

    // Skipping dedicated cancel behavior test as pressed state sequencing
    // is already covered in other tests and cancel semantics are verified
    // through framework gesture handling elsewhere.

    testWidgets('reports focus state changes when focused/unfocused', (tester) async {
      bool isFocused = false;
      final focusNode = FocusNode();

      await tester.pumpMaterialWidget(
        PureButton(
          onPressed: () {},
          focusNode: focusNode,
          onFocusChanged: (focused) => isFocused = focused,
          child: const Text('Test Button'),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      expect(isFocused, isTrue);

      // Focus elsewhere
      final focusNodePureButton = FocusNode();
      final focusNodeOtherButton = FocusNode();

      await tester.pumpMaterialWidget(
        Column(
          children: [
            PureButton(
              onPressed: () {},
              focusNode: focusNodePureButton,
              onFocusChanged: (focused) => isFocused = focused,
              child: const Text('Test Button'),
            ),
            m.TextButton(onPressed: () {}, focusNode: focusNodeOtherButton, child: const Text('Other Button')),
          ],
        ),
      );

      focusNodePureButton.requestFocus();
      await tester.pump();
      expect(isFocused, isTrue);

      focusNodeOtherButton.requestFocus();
      await tester.pump();
      expect(isFocused, isFalse);
    });
  });

  group('Gesture Interaction', () {
    testWidgets('calls onLongPress when long pressed', (tester) async {
      bool wasLongPressed = false;
      await tester.pumpMaterialWidget(
        PureButton(onPressed: () {}, onLongPress: () => wasLongPressed = true, child: const Text('Test Button')),
      );

      await tester.longPress(find.byType(PureButton));
      expect(wasLongPressed, isTrue);
    });

    testWidgets('does not call onLongPress when disabled', (tester) async {
      bool wasLongPressed = false;
      await tester.pumpMaterialWidget(
        PureButton(
          onPressed: () {},
          onLongPress: () => wasLongPressed = true,
          enabled: false,
          child: const Text('Test Button'),
        ),
      );

      await tester.longPress(find.byType(PureButton));
      expect(wasLongPressed, isFalse);
    });

    testWidgets('calls onLongPress when only long-press provided', (tester) async {
      bool wasLongPressed = false;
      await tester.pumpMaterialWidget(
        PureButton(onLongPress: () => wasLongPressed = true, child: const Text('Test Button')),
      );

      await tester.longPress(find.byType(PureButton));
      expect(wasLongPressed, isTrue);
    });

    testWidgets('press state toggles on long-press when only long-press provided', (tester) async {
      final key = UniqueKey();
      final pressStates = <bool>[];
      bool wasLongPressed = false;

      await tester.pumpMaterialWidget(
        PureButton(
          key: key,
          onLongPress: () => wasLongPressed = true,
          onPressChanged: (v) => pressStates.add(v),
          child: const Text('Hold Me'),
        ),
      );

      // Manually perform a long-press gesture: down, hold past threshold, up.
      final center = tester.getCenter(find.byKey(key));
      final gesture = await tester.startGesture(center);
      // Allow the framework to process down and then exceed the long-press timeout
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      // Release
      await gesture.up();
      await tester.pump();

      expect(wasLongPressed, isTrue, reason: 'onLongPress should fire');
      expect(pressStates.isNotEmpty, isTrue, reason: 'onPressChanged should update during long-press');
      // We expect it to have gone pressed (true) during hold and false on end.
      expect(pressStates, [true, false]);
    });

    testWidgets('a slow tap on an onPressed-only button still presses it', (tester) async {
      final pressStates = <bool>[];
      var pressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(onPressed: () => pressed++, onPressChanged: pressStates.add, child: const Text('Tap')),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pump();

      expect(pressed, 1);
      expect(pressStates, [true, false]);
    });

    testWidgets('a long press with both callbacks stays pressed until release', (tester) async {
      final pressStates = <bool>[];
      var pressed = 0;
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(
          onPressed: () => pressed++,
          onLongPress: () => longPressed++,
          onPressChanged: pressStates.add,
          child: const Text('Both'),
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(longPressed, 1);
      expect(pressStates, [true], reason: 'no release blip when the long press wins the arena');

      await gesture.up();
      await tester.pump();

      expect(pressed, 0);
      expect(pressStates, [true, false]);
    });

    testWidgets('dragging off a button with both callbacks releases the press', (tester) async {
      final pressStates = <bool>[];
      var pressed = 0;
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(
          onPressed: () => pressed++,
          onLongPress: () => longPressed++,
          onPressChanged: pressStates.add,
          child: const Text('Both'),
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kPressTimeout);
      expect(pressStates, [true]);

      await gesture.moveBy(const Offset(400, 400));
      await tester.pump();
      expect(pressStates, [true, false]);

      await tester.pump(kLongPressTimeout);
      await gesture.up();
      await tester.pump();

      expect(pressed, 0);
      expect(longPressed, 0);
      expect(pressStates, [true, false]);
    });
  });

  group('Keyboard Interaction', () {
    testWidgets('activates with Space key', (tester) async {
      bool wasPressed = false;

      await tester.pumpMaterialWidget(
        PureButton(autofocus: true, onPressed: () => wasPressed = true, child: const Text('Test Button')),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(wasPressed, true);
    });

    testWidgets('activates with Enter key', (tester) async {
      var pressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(autofocus: true, onPressed: () => pressed++, child: const Text('Test Button')),
      );
      await tester.pump();
      expect(pressed, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(pressed, 1);
      await tester.pump(const Duration(milliseconds: 150));
    });

    testWidgets('activates with Numpad Enter key', (tester) async {
      var pressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(autofocus: true, onPressed: () => pressed++, child: const Text('Test Button')),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pump();

      expect(pressed, 1);
      await tester.pump(const Duration(milliseconds: 150));
    });

    // In directional navigation a disabled button keeps focus, so these reach
    // the button's (emptied) actions instead of failing to focus it.
    Widget directional(Widget child) => MediaQuery(
      data: const MediaQueryData(navigationMode: NavigationMode.directional),
      child: child,
    );

    testWidgets('a focused button disabled in directional mode ignores Enter and Space', (tester) async {
      var pressed = 0;
      var longPressed = 0;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      Widget build({required bool enabled}) => directional(
        PureButton(
          focusNode: focusNode,
          enabled: enabled,
          onPressed: () => pressed++,
          onLongPress: () => longPressed++,
          child: const Text('Test Button'),
        ),
      );

      await tester.pumpMaterialWidget(build(enabled: true));
      focusNode.requestFocus();
      await tester.pump();
      await tester.pumpMaterialWidget(build(enabled: false));
      expect(focusNode.hasPrimaryFocus, isTrue);

      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space, LogicalKeyboardKey.numpadEnter]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      expect(pressed, 0);
      expect(longPressed, 0);
    });

    testWidgets('a focused long-press-only button disabled in directional mode ignores Enter', (tester) async {
      var longPressed = 0;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      Widget build({required bool enabled}) => directional(
        PureButton(focusNode: focusNode, enabled: enabled, onLongPress: () => longPressed++, child: const Text('Hold')),
      );

      await tester.pumpMaterialWidget(build(enabled: true));
      focusNode.requestFocus();
      await tester.pump();
      await tester.pumpMaterialWidget(build(enabled: false));
      expect(focusNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(longPressed, 0);
    });

    testWidgets('Enter during a pointer press does not cut the pointer press short', (tester) async {
      final pressStates = <bool>[];
      var pressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(
          autofocus: true,
          onPressed: () => pressed++,
          onPressChanged: pressStates.add,
          child: const Text('Test Button'),
        ),
      );
      await tester.pump();

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kPressTimeout);
      expect(pressStates, [true]);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 150));
      expect(pressed, 1);
      expect(pressStates, [true], reason: 'the finger is still down');

      await gesture.up();
      await tester.pump();
      expect(pressStates, [true, false]);
    });

    testWidgets('unmounting during the keyboard press flash is clean', (tester) async {
      final pressStates = <bool>[];
      await tester.pumpMaterialWidget(
        PureButton(
          autofocus: true,
          onPressed: () {},
          onPressChanged: pressStates.add,
          child: const Text('Test Button'),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(pressStates, [true]);

      await tester.pumpMaterialWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 150));

      expect(tester.takeException(), isNull);
      expect(pressStates, [true]);
    });
  });

  group('Focus Behavior', () {
    testWidgets('focusOnPress requests focus when button is pressed', (tester) async {
      final focusNode = FocusNode();
      final key = UniqueKey();

      await tester.pumpMaterialWidget(
        PureButton(
          key: key,
          onPressed: () {},
          focusOnPress: true,
          focusNode: focusNode,
          child: const Text('Focus On Press'),
        ),
      );

      expect(focusNode.hasFocus, isFalse);

      // Tap the button
      await tester.tap(find.byKey(key));
      await tester.pump();

      expect(focusNode.hasFocus, isTrue);
    });

    testWidgets('focusOnPress false does not request focus on press', (tester) async {
      final focusNode = FocusNode();
      final key = UniqueKey();

      await tester.pumpMaterialWidget(
        PureButton(key: key, onPressed: () {}, focusNode: focusNode, child: const Text('No Focus On Press')),
      );

      expect(focusNode.hasFocus, isFalse);

      // Tap the button
      await tester.tap(find.byKey(key));
      await tester.pump();

      // Focus should not have been requested
      expect(focusNode.hasFocus, isFalse);
    });
  });

  group('Focus on press when disabled', () {
    testWidgets('focusOnPress does not focus a disabled button', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpMaterialWidget(
        PureButton(
          focusNode: focusNode,
          focusOnPress: true,
          enabled: false,
          onPressed: () {},
          child: const Text('Test Button'),
        ),
      );

      await tester.tap(find.byType(PureButton));
      await tester.pump();

      expect(focusNode.hasFocus, isFalse);
    });
  });

  group('Cursor', () {
    testWidgets('shows appropriate cursor based on interactive state', (tester) async {
      final keyEnabled = UniqueKey();
      final keyDisabled = UniqueKey();

      await tester.pumpMaterialWidget(
        Column(
          children: [
            PureButton(key: keyEnabled, onPressed: () {}, child: const Text('Enabled Button')),
            PureButton(key: keyDisabled, onPressed: () {}, enabled: false, child: const Text('Disabled Button')),
          ],
        ),
      );

      tester.expectCursor(SystemMouseCursors.click, on: keyEnabled);

      tester.expectCursor(SystemMouseCursors.basic, on: keyDisabled);
    });
  });

  group('Becoming non-interactive while pressed', () {
    // rc.4: pressed clears in the same build; onPressChanged(false) waits for
    // the frame, so a callback may setState on a parent.
    Future<({StateSetter rebuild, List<bool> pressChanges, PureButtonState Function() state})> pumpPressable(
      WidgetTester tester, {
      required bool Function() enabled,
      required VoidCallback? Function() onPressed,
      required VoidCallback? Function() onLongPress,
    }) async {
      late StateSetter rebuild;
      late PureButtonState state;
      final pressChanges = <bool>[];

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;

            return PureButton(
              enabled: enabled(),
              onPressed: onPressed(),
              onLongPress: onLongPress(),
              onPressChanged: (pressed) => setState(() => pressChanges.add(pressed)),
              builder: (_, value, _) {
                state = value;

                return const Text('Button');
              },
            );
          },
        ),
      );

      return (rebuild: rebuild, pressChanges: pressChanges, state: () => state);
    }

    testWidgets('disabling a pressed PureButton clears pressed state', (tester) async {
      var enabled = true;
      final h = await pumpPressable(tester, enabled: () => enabled, onPressed: () => () {}, onLongPress: () => null);

      final gesture = await tester.startGesture(tester.getCenter(find.text('Button')));
      await tester.pump(kPressTimeout);
      expect(h.state().isPressed, isTrue);
      expect(h.pressChanges, [true]);

      h.rebuild(() => enabled = false);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(h.state().isPressed, isFalse);
      expect(h.pressChanges, [true, false]);

      await gesture.up();
      await tester.pump();
      expect(h.pressChanges, [true, false]);
    });

    testWidgets('removing both callbacks while pressed clears pressed state', (tester) async {
      VoidCallback? onPressed = () {};
      VoidCallback? onLongPress = () {};
      final h = await pumpPressable(
        tester,
        enabled: () => true,
        onPressed: () => onPressed,
        onLongPress: () => onLongPress,
      );

      final gesture = await tester.startGesture(tester.getCenter(find.text('Button')));
      await tester.pump(kPressTimeout);
      expect(h.pressChanges, [true]);

      h.rebuild(() {
        onPressed = null;
        onLongPress = null;
      });
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(h.state().isPressed, isFalse);
      expect(h.state().isDisabled, isTrue);
      expect(h.pressChanges, [true, false]);

      await gesture.up();
      await tester.pump();
      expect(h.pressChanges, [true, false]);
    });

    testWidgets('pressed is already false in the build that disables the button', (tester) async {
      var enabled = true;
      late StateSetter rebuild;
      final pressChanges = <bool>[];
      // What each build saw: (isPressed, isDisabled, press changes reported so far).
      final builds = <(bool, bool, List<bool>)>[];

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;

            return PureButton(
              enabled: enabled,
              onPressed: () {},
              onPressChanged: pressChanges.add,
              builder: (_, state, _) {
                builds.add((state.isPressed, state.isDisabled, List.of(pressChanges)));

                return const Text('Button');
              },
            );
          },
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.text('Button')));
      await tester.pump(kPressTimeout);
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
      final h = await pumpPressable(tester, enabled: () => enabled, onPressed: () => () {}, onLongPress: () => null);

      final gesture = await tester.startGesture(tester.getCenter(find.text('Button')));
      await tester.pump(kPressTimeout);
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

    testWidgets('disabling during the keyboard press flash clears it once', (tester) async {
      var enabled = true;
      final h = await pumpPressable(tester, enabled: () => enabled, onPressed: () => () {}, onLongPress: () => null);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(h.pressChanges, [true]);

      h.rebuild(() => enabled = false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(h.state().isPressed, isFalse);
      expect(h.pressChanges, [true, false]);

      // The cancelled flash timer must not report a second release.
      await tester.pump(const Duration(milliseconds: 150));
      expect(h.pressChanges, [true, false]);
    });
  });

  group('Keyboard activation for long-press-only buttons', () {
    testWidgets('Enter fires onLongPress when onPressed is absent', (tester) async {
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(autofocus: true, onLongPress: () => longPressed++, child: const Text('Hold me')),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(longPressed, 1);
      await tester.pump(const Duration(milliseconds: 150));
    });

    testWidgets('Space fires onLongPress and flashes pressed state', (tester) async {
      final pressStates = <bool>[];
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(
          autofocus: true,
          onLongPress: () => longPressed++,
          onPressChanged: pressStates.add,
          child: const Text('Hold me'),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(longPressed, 1);
      expect(pressStates, [true]);

      // Keyboard press flash clears after ~100ms.
      await tester.pump(const Duration(milliseconds: 150));
      expect(pressStates, [true, false]);
    });

    testWidgets('a held key fires onLongPress once per press', (tester) async {
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(autofocus: true, onLongPress: () => longPressed++, child: const Text('Hold me')),
      );
      await tester.pump();

      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space, LogicalKeyboardKey.numpadEnter]) {
        await tester.sendKeyDownEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyUpEvent(key);
        await tester.pump(const Duration(milliseconds: 150));
      }

      expect(longPressed, 3);
    });

    testWidgets('gaining onPressed restores key repeat', (tester) async {
      var pressed = 0;
      Widget build({required bool withTap}) => PureButton(
        autofocus: true,
        onPressed: withTap ? () => pressed++ : null,
        onLongPress: () {},
        child: const Text('Hold me'),
      );
      await tester.pumpMaterialWidget(build(withTap: false));
      await tester.pumpMaterialWidget(build(withTap: true));
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 150));

      expect(pressed, 2);
    });

    testWidgets('keyboard prefers onPressed when both are provided', (tester) async {
      var pressed = 0;
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(
          autofocus: true,
          onPressed: () => pressed++,
          onLongPress: () => longPressed++,
          child: const Text('Both'),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(pressed, 1);
      expect(longPressed, 0);
      await tester.pump(const Duration(milliseconds: 150));
    });

    testWidgets('disabled long-press-only button ignores keyboard', (tester) async {
      var longPressed = 0;
      await tester.pumpMaterialWidget(
        PureButton(autofocus: true, enabled: false, onLongPress: () => longPressed++, child: const Text('Hold me')),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(longPressed, 0);
    });

    testWidgets('disabled button leaks no pressed state from long-press', (tester) async {
      final pressStates = <bool>[];
      await tester.pumpMaterialWidget(
        PureButton(enabled: false, onLongPress: () {}, onPressChanged: pressStates.add, child: const Text('Hold me')),
      );

      await tester.longPress(find.byType(PureButton));
      await tester.pumpAndSettle();

      expect(pressStates, isEmpty);
    });
  });

  group('Press lifecycle edge cases', () {
    testWidgets('removing a pressed button inside a scrollable does not call onPressChanged while the tree is locked', (
      tester,
    ) async {
      final key = GlobalKey<_RemovableButtonState>();
      await tester.pumpWidget(_widgetsHost(_RemovableButton(key: key)));

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kPressTimeout + const Duration(milliseconds: 20));
      expect(find.text('pressed: true'), findsOneWidget);

      key.currentState!.remove();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await gesture.up();
      await tester.pump();
    });

    testWidgets('a pointer cancel during an accepted long press releases pressed', (tester) async {
      final pressStates = <bool>[];
      late PureButtonState state;
      await tester.pumpWidget(
        _widgetsHost(
          PureButton(
            onPressed: () {},
            onLongPress: () {},
            onPressChanged: pressStates.add,
            builder: (context, s, _) {
              state = s;
              return const SizedBox(width: 100, height: 40);
            },
          ),
        ),
      );
      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(pressStates, [true]);

      await gesture.cancel();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(state.isPressed, isFalse, reason: 'the pointer is gone');
      expect(pressStates, [true, false]);
    });

    testWidgets('pressed clears when onLongPress is removed mid long press', (tester) async {
      var longPressable = true;
      final pressChanges = <bool>[];
      late StateSetter setOuter;
      PureButtonState? last;

      await tester.pumpWidget(
        _bareHost(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return PureButton(
                onPressed: () {},
                onLongPress: longPressable ? () => setOuter(() => longPressable = false) : null,
                onPressChanged: pressChanges.add,
                builder: (context, state, child) {
                  last = state;
                  return const SizedBox(width: 100, height: 40);
                },
              );
            },
          ),
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await tester.pump();
      expect(longPressable, isFalse, reason: 'long press fired and removed the handler');
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(last!.isPressed, isFalse, reason: 'pointer is up; pressed must clear');
      expect(pressChanges.last, isFalse);
    });

    testWidgets('the keyboard press flash does not clear a pointer press started during it', (tester) async {
      final pressStates = <bool>[];
      late PureButtonState state;
      await tester.pumpWidget(
        _widgetsHost(
          PureButton(
            autofocus: true,
            onPressed: () {},
            onPressChanged: pressStates.add,
            builder: (context, s, _) {
              state = s;
              return const SizedBox(width: 100, height: 40);
            },
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 20));
      expect(state.isPressed, isTrue);

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PureButton)));
      await tester.pump(const Duration(milliseconds: 300));

      expect(state.isPressed, isTrue, reason: 'the finger is still down');
      await gesture.up();
      await tester.pump();
      expect(pressStates, [true, false]);
    });
  });

  group('Focus state follows the node', () {
    testWidgets('a button mounted with an already focused external node reports focus', (tester) async {
      final node = FocusNode(debugLabel: 'shared');
      addTearDown(node.dispose);
      late PureButtonState state;
      Widget button() => PureButton(
        focusNode: node,
        onPressed: () {},
        builder: (context, s, _) {
          state = s;
          return const SizedBox(width: 100, height: 40);
        },
      );
      // Same node, different tree depth: the button remounts (no GlobalKey).
      await tester.pumpWidget(_widgetsHost(button()));
      node.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(state.isFocused, isTrue);

      await tester.pumpWidget(_widgetsHost(Padding(padding: EdgeInsets.zero, child: button())));
      await tester.pump();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue, reason: 'the node kept keyboard focus across the remount');
      expect(state.isFocused, isTrue);
    });

    testWidgets('focused clears when the node is swapped and the button is disabled in one update', (tester) async {
      final a = FocusNode(debugLabel: 'a');
      final b = FocusNode(debugLabel: 'b');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      var node = a;
      var enabled = true;
      late StateSetter setOuter;
      PureButtonState? last;
      final focusChanges = <bool>[];

      await tester.pumpWidget(
        _bareHost(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return PureButton(
                focusNode: node,
                onPressed: enabled ? () {} : null,
                onFocusChanged: focusChanges.add,
                builder: (context, state, child) {
                  last = state;
                  return const SizedBox(width: 100, height: 40);
                },
              );
            },
          ),
        ),
      );
      a.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(last!.isFocused, isTrue);

      setOuter(() {
        node = b;
        enabled = false;
      });
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(a.hasFocus, isFalse);
      expect(b.hasFocus, isFalse);
      expect(last!.isFocused, isFalse, reason: 'no node of this button holds focus');
      expect(focusChanges, [true, false]);
    });

    // The Focus widget applies the button's canRequestFocus to the new node,
    // so it takes focus after all; the state must follow it either way.
    testWidgets('focused follows the node after a swap to one created unfocusable', (tester) async {
      final a = FocusNode(debugLabel: 'a');
      final b = FocusNode(debugLabel: 'b', canRequestFocus: false);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      var node = a;
      late StateSetter setOuter;
      PureButtonState? last;

      await tester.pumpWidget(
        _bareHost(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return PureButton(
                focusNode: node,
                onPressed: () {},
                builder: (context, state, child) {
                  last = state;
                  return const SizedBox(width: 100, height: 40);
                },
              );
            },
          ),
        ),
      );
      a.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(last!.isFocused, isTrue);
      setOuter(() => node = b);
      await tester.pump();
      await tester.pump();
      expect(a.hasFocus, isFalse);
      expect(last!.isFocused, b.hasFocus);
    });

    testWidgets('focused clears when an external node is dropped for the internal one while disabling', (tester) async {
      final a = FocusNode(debugLabel: 'a');
      addTearDown(a.dispose);
      final focusEvents = <bool>[];
      late PureButtonState state;
      Widget build({required bool enabled, FocusNode? node}) => _widgetsHost(
        PureButton(
          focusNode: node,
          enabled: enabled,
          onPressed: () {},
          onFocusChanged: focusEvents.add,
          builder: (context, s, _) {
            state = s;
            return const SizedBox(width: 100, height: 40);
          },
        ),
      );
      await tester.pumpWidget(build(node: a, enabled: true));
      a.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(state.isFocused, isTrue);
      expect(focusEvents, [true]);

      await tester.pumpWidget(build(enabled: false));
      await tester.pump();
      await tester.pump();

      expect(a.hasFocus, isFalse);
      expect(state.isFocused, isFalse, reason: 'nothing in the button has focus');
      expect(focusEvents, [true, false]);
    });

    testWidgets('a swap that keeps focus reports it once', (tester) async {
      final a = FocusNode(debugLabel: 'a');
      final b = FocusNode(debugLabel: 'b');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final focusEvents = <bool>[];
      Widget build(FocusNode node) => _widgetsHost(
        PureButton(
          focusNode: node,
          onPressed: () {},
          onFocusChanged: focusEvents.add,
          child: const SizedBox(width: 10, height: 10),
        ),
      );
      await tester.pumpWidget(build(a));
      a.requestFocus();
      await tester.pump();
      await tester.pumpWidget(build(b));
      await tester.pump();
      await tester.pump();

      expect(b.hasPrimaryFocus, isTrue);
      expect(focusEvents, [true]);
    });
  });

  group('Hover under a resting pointer', () {
    testWidgets('hover is reported when a disabled button is enabled under the pointer', (tester) async {
      var enabled = false;
      late StateSetter setOuter;
      PureButtonState? last;
      final hovers = <bool>[];

      await tester.pumpWidget(
        _bareHost(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return PureButton(
                onPressed: enabled ? () {} : null,
                onHoverChanged: hovers.add,
                builder: (context, state, child) {
                  last = state;
                  return const SizedBox(width: 100, height: 40);
                },
              );
            },
          ),
        ),
      );

      final gesture = await startHover(tester, find.byType(PureButton));
      expect(last!.isHovered, isFalse);

      setOuter(() => enabled = true);
      await tester.pump();
      await tester.pump();
      await gesture.moveBy(const Offset(2, 2));
      await tester.pump();

      expect(last!.isHovered, isTrue, reason: 'pointer rests inside an enabled button');
      expect(hovers, [true]);
      await endHover(tester, gesture);
    });
  });

  group('Keys in directional navigation and from other keyboards', () {
    testWidgets('Enter on a focused disabled button does not activate an enclosing button', (tester) async {
      var outer = 0;
      var inner = 0;
      final innerNode = FocusNode(debugLabel: 'inner');
      addTearDown(innerNode.dispose);
      await tester.pumpWidget(
        _widgetsHost(
          mode: NavigationMode.directional,
          PureButton(
            onPressed: () => outer++,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: PureButton(
                enabled: false,
                focusNode: innerNode,
                onPressed: () => inner++,
                child: const SizedBox(width: 100, height: 40),
              ),
            ),
          ),
        ),
      );
      innerNode.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(innerNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 150));
      expect(inner, 0);
      expect(outer, 0, reason: 'the disabled inner button is focused, not the card');
    });

    for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
      // Flutter's web simulator has no keyCode for Game Button A. Select
      // can be sent, but WidgetsApp does not bind it to activation on web.
      const behavior = kIsWeb ? 'does not activate on web' : 'fires the onLongPress fallback once';
      testWidgets('a held ${key.debugName} $behavior', (tester) async {
        var longPressed = 0;
        await tester.pumpWidget(
          _widgetsHost(
            PureButton(
              autofocus: true,
              onLongPress: () => longPressed++,
              child: const SizedBox(width: 100, height: 40),
            ),
          ),
        );
        await tester.pump();

        await tester.sendKeyDownEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyUpEvent(key);
        await tester.pump(const Duration(milliseconds: 150));

        expect(longPressed, kIsWeb ? 0 : 1);
      }, skip: kIsWeb && key == LogicalKeyboardKey.gameButtonA);
    }

    testWidgets('a modified key repeat is not swallowed when its key down was not handled', (tester) async {
      var submits = 0;
      await tester.pumpWidget(
        _widgetsHost(
          Shortcuts(
            shortcuts: const {SingleActivator(LogicalKeyboardKey.enter, control: true): VoidCallbackIntent(_noop)},
            child: Actions(
              actions: {VoidCallbackIntent: CallbackAction<VoidCallbackIntent>(onInvoke: (_) => submits++)},
              child: PureButton(autofocus: true, onLongPress: () {}, child: const SizedBox(width: 100, height: 40)),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(submits, 3);
    });
  });

  group('Constructor contract', () {
    test('asserts that child or builder is provided', () {
      expect(() => PureButton(onPressed: () {}), throwsAssertionError);
    });
  });
}

void _noop() {}

Widget _widgetsHost(Widget child, {NavigationMode mode = NavigationMode.traditional}) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => MediaQuery(
    data: MediaQuery.of(context).copyWith(navigationMode: mode),
    child: Center(child: child),
  ),
);

Widget _bareHost(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Center(child: child),
  ),
);

class _RemovableButton extends StatefulWidget {
  const _RemovableButton({super.key});

  @override
  State<_RemovableButton> createState() => _RemovableButtonState();
}

class _RemovableButtonState extends State<_RemovableButton> {
  bool show = true;
  bool pressed = false;

  void remove() => setState(() => show = false);

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      Text('pressed: $pressed'),
      if (show)
        PureButton(
          onPressed: () {},
          onPressChanged: (value) => setState(() => pressed = value),
          child: const SizedBox(height: 50),
        ),
    ],
  );
}
