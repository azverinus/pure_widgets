import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

void main() {
  testWidgets('arrow key navigation updates selection', (tester) async {
    String? groupValue = 'b';
    final nodes = [FocusNode(), FocusNode(), FocusNode()];
    for (final node in nodes) {
      addTearDown(node.dispose);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => RadioGroup<String>(
              groupValue: groupValue,
              onChanged: (v) => setState(() => groupValue = v),
              child: Row(
                children: [
                  PureRadio<String>(value: 'a', focusNode: nodes[0], child: const SizedBox(width: 24, height: 24)),
                  PureRadio<String>(value: 'b', focusNode: nodes[1], child: const SizedBox(width: 24, height: 24)),
                  PureRadio<String>(value: 'c', focusNode: nodes[2], child: const SizedBox(width: 24, height: 24)),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Focus the currently-selected radio ('b')
    nodes[1].requestFocus();
    await tester.pump();
    expect(groupValue, 'b');

    // Right arrow should move selection to next ('c')
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(groupValue, 'c');

    // Left arrow should move selection back to previous ('b')
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(groupValue, 'b');
  });

  for (final direction in TextDirection.values) {
    testWidgets('Tab and arrow selection follow SDK reading order in ${direction.name}', (tester) async {
      const values = ['a', 'b', 'c'];
      var selected = 'b';
      final requests = <String?>[];
      final nodes = {
        for (final value in ['before', ...values, 'after']) value: FocusNode(),
      };
      for (final node in nodes.values) {
        addTearDown(node.dispose);
      }
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (context, _) => Directionality(
            textDirection: direction,
            child: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  Focus(focusNode: nodes['before'], child: const Text('Before')),
                  PureRadioGroup<String>(
                    groupValue: selected,
                    onChanged: (value) => setState(() {
                      requests.add(value);
                      selected = value!;
                    }),
                    child: Row(
                      children: [
                        for (final value in values)
                          PureRadio<String>(value: value, focusNode: nodes[value], child: Text(value)),
                      ],
                    ),
                  ),
                  Focus(focusNode: nodes['after'], child: const Text('After')),
                ],
              ),
            ),
          ),
        ),
      );

      Future<void> press(LogicalKeyboardKey key, String focused) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(nodes[focused]!.hasPrimaryFocus, isTrue, reason: '$focused after ${key.keyLabel}');
      }

      nodes['before']!.requestFocus();
      await tester.pumpAndSettle();
      await press(LogicalKeyboardKey.tab, 'b');
      expect(requests, isEmpty);
      await press(LogicalKeyboardKey.arrowRight, 'c');
      await press(LogicalKeyboardKey.arrowDown, 'a');
      await press(LogicalKeyboardKey.arrowLeft, 'c');
      await press(LogicalKeyboardKey.arrowUp, 'b');
      await press(LogicalKeyboardKey.tab, 'after');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(LogicalKeyboardKey.tab, 'b');
      await press(LogicalKeyboardKey.tab, 'before');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(requests, ['c', 'a', 'c', 'b']);
    });
  }

  testWidgets('Tab and Shift+Tab skip a disabled option in directional mode', (tester) async {
    final nodes = {
      for (final value in ['before', 'disabled', 'selected', 'after']) value: FocusNode(),
    };
    for (final node in nodes.values) {
      addTearDown(node.dispose);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(navigationMode: NavigationMode.directional),
          child: Scaffold(
            body: Column(
              children: [
                Focus(focusNode: nodes['before'], child: const Text('Before')),
                PureRadioGroup<String>(
                  groupValue: 'selected',
                  onChanged: (_) => fail('Tab must not change selection'),
                  child: Column(
                    children: [
                      for (final value in ['disabled', 'selected'])
                        PureRadio<String>(
                          value: value,
                          enabled: value != 'disabled',
                          focusNode: nodes[value],
                          child: Text(value),
                        ),
                    ],
                  ),
                ),
                Focus(focusNode: nodes['after'], child: const Text('After')),
              ],
            ),
          ),
        ),
      ),
    );

    Future<void> tabTo(String value) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(nodes[value]!.hasPrimaryFocus, isTrue, reason: 'Tab should reach $value');
    }

    nodes['before']!.requestFocus();
    await tester.pumpAndSettle();
    await tabTo('selected');
    await tabTo('after');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tabTo('selected');
    await tabTo('before');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  });

  for (final disableGroup in [true, false]) {
    testWidgets('directional focus cannot activate a disabled ${disableGroup ? 'group' : 'option'}', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final requests = <String?>[];
      final enclosingActivations = <Intent>[];
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(navigationMode: NavigationMode.directional),
            child: Scaffold(
              body: Actions(
                actions: {
                  ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: enclosingActivations.add),
                  ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: enclosingActivations.add),
                },
                child: PureRadioGroup<String>(
                  groupValue: 'b',
                  enabled: !disableGroup,
                  onChanged: requests.add,
                  child: Column(
                    children: [
                      Builder(
                        builder: (context) => PureRadio<String>(
                          value: 'a',
                          enabled: disableGroup,
                          focusNode: node,
                          groupRegistry: disableGroup ? null : RadioGroup.maybeOf<String>(context),
                          child: const Text('A'),
                        ),
                      ),
                      const PureRadio<String>(value: 'b', child: Text('B')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isTrue, reason: 'directional navigation can focus disabled radios');
      for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowDown]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(requests, isEmpty, reason: 'disabled radio must not select in response to $key');
        expect(enclosingActivations, isEmpty, reason: 'disabled radio must not activate an ancestor with $key');
      }
    });
  }
}
