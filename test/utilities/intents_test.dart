import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/utils/intents.dart';

/// Hosts a focused child under [shortcuts] and [actions], with an outer
/// [DismissIntent] handler that records when Escape passes through.
Future<FocusNode> _pumpBindings(
  WidgetTester tester, {
  required Map<ShortcutActivator, Intent> shortcuts,
  required Map<Type, Action<Intent>> actions,
  VoidCallback? onOuterDismiss,
}) async {
  final node = FocusNode(debugLabel: 'bound');
  addTearDown(node.dispose);

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Actions(
        actions: {DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => onOuterDismiss?.call())},
        child: Shortcuts(
          shortcuts: shortcuts,
          child: Actions(
            actions: actions,
            child: Focus(focusNode: node, autofocus: true, child: const SizedBox()),
          ),
        ),
      ),
    ),
  );
  await tester.pump();

  return node;
}

void main() {
  group('activation namespaces', () {
    final namespaces = <String, Map<Type, Action<Intent>> Function(VoidCallback)>{
      'button': (cb) => PureIntentActions.button.actions(onPressed: cb),
      'checkbox': (cb) => PureIntentActions.checkbox.actions(onToggle: cb),
      'toggle': (cb) => PureIntentActions.toggle.actions(onToggle: cb),
      'accordion': (cb) => PureIntentActions.accordion.actions(onToggle: cb),
      'tab': (cb) => PureIntentActions.tab.actions(onActivate: cb, onDirectionalFocus: (_) {}),
    };

    for (final MapEntry(key: name, value: build) in namespaces.entries) {
      test('$name binds both ActivateIntent and ButtonActivateIntent', () {
        var calls = 0;
        final actions = build(() => calls++);

        expect(actions.keys, containsAll(<Type>[ActivateIntent, ButtonActivateIntent]));
        (actions[ActivateIntent]! as CallbackAction<ActivateIntent>).invoke(const ActivateIntent());
        (actions[ButtonActivateIntent]! as CallbackAction<ButtonActivateIntent>).invoke(const ButtonActivateIntent());
        expect(calls, 2);
      });
    }
  });

  group('button non-repeating shortcuts', () {
    // Hosts the button bindings under an outer activation shortcut that does
    // take repeats, as WidgetsApp's default shortcuts do.
    Future<void> pump(WidgetTester tester, {required VoidCallback onActivate}) async {
      final node = FocusNode(debugLabel: 'button');
      addTearDown(node.dispose);
      await tester.pumpWidget(
        Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          },
          child: Shortcuts(
            shortcuts: PureIntentActions.button.nonRepeatingShortcuts,
            child: Actions(
              actions: PureIntentActions.button.actions(onPressed: onActivate),
              child: Focus(focusNode: node, autofocus: true, child: const SizedBox()),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space, LogicalKeyboardKey.numpadEnter]) {
      testWidgets('a held ${key.debugName} activates once', (tester) async {
        var calls = 0;
        await pump(tester, onActivate: () => calls++);

        await tester.sendKeyDownEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyUpEvent(key);

        expect(calls, 1);
      });
    }

    test('the repeating shortcuts still take repeats', () {
      for (final activator in PureIntentActions.button.shortcuts.keys) {
        expect((activator as SingleActivator).includeRepeats, isTrue);
      }
    });
  });

  group('menu', () {
    test('binds next, previous and directional focus', () {
      final actions = PureIntentActions.menu.actions(onDismiss: () {}, onFirstFocus: () {}, onLastFocus: () {});

      expect(actions[NextFocusIntent]!.isEnabled(const NextFocusIntent()), isTrue);
      expect(actions[PreviousFocusIntent]!.isEnabled(const PreviousFocusIntent()), isTrue);
      expect(actions, contains(DirectionalFocusIntent));
    });

    testWidgets('Escape dismisses and Home/End reach the first and last callbacks', (tester) async {
      final calls = <String>[];
      await _pumpBindings(
        tester,
        shortcuts: PureIntentActions.menu.shortcuts,
        actions: PureIntentActions.menu.actions(
          onDismiss: () => calls.add('dismiss'),
          onFirstFocus: () => calls.add('first'),
          onLastFocus: () => calls.add('last'),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(calls, ['first', 'last', 'dismiss']);
    });
  });

  group('select', () {
    test('trigger shortcuts do not bind Home or End', () {
      final keys = PureIntentActions.select.shortcuts.keys.whereType<SingleActivator>().map(
        (activator) => activator.trigger,
      );

      expect(keys, isNot(contains(LogicalKeyboardKey.home)));
      expect(keys, isNot(contains(LogicalKeyboardKey.end)));
    });

    testWidgets('Escape passes to an enclosing dismiss action without onDismiss', (tester) async {
      var outer = 0;
      await _pumpBindings(
        tester,
        shortcuts: PureIntentActions.select.shortcuts,
        actions: PureIntentActions.select.actions(onOpenOverlay: () {}),
        onOuterDismiss: () => outer++,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(outer, 1);
    });

    testWidgets('Escape calls onDismiss when given and stops there', (tester) async {
      var outer = 0;
      var dismissed = 0;
      await _pumpBindings(
        tester,
        shortcuts: PureIntentActions.select.shortcuts,
        actions: PureIntentActions.select.actions(onDismiss: () => dismissed++),
        onOuterDismiss: () => outer++,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(dismissed, 1);
      expect(outer, 0);
    });
  });

  group('menubar', () {
    Future<List<String>> pressBarKeys(WidgetTester tester, TextDirection direction) async {
      final calls = <String>[];
      await _pumpBindings(
        tester,
        shortcuts: PureIntentActions.menubar.barShortcuts(direction),
        actions: PureIntentActions.menubar.barActions(
          onNext: () => calls.add('next'),
          onPrevious: () => calls.add('previous'),
          onFirst: () => calls.add('first'),
          onLast: () => calls.add('last'),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);

      return calls;
    }

    testWidgets('left to right: Right is next, Left is previous', (tester) async {
      expect(await pressBarKeys(tester, TextDirection.ltr), ['next', 'previous', 'first', 'last']);
    });

    testWidgets('right to left: Left is next, Right is previous', (tester) async {
      expect(await pressBarKeys(tester, TextDirection.rtl), ['previous', 'next', 'first', 'last']);
    });

    testWidgets('Up and Down on a trigger open its menu', (tester) async {
      var opened = 0;
      await _pumpBindings(
        tester,
        shortcuts: PureIntentActions.menubar.triggerShortcuts,
        actions: PureIntentActions.menubar.triggerActions(onOpen: () => opened++),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);

      expect(opened, 2);
    });
  });
}
