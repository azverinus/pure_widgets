import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics/semantics_test_utils.dart';

void main() {
  group('excludeSemantics', () {
    testWidgets('PureButton respects excludeSemantics', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      Future<void> pumpButton({bool excludeSemantics = false}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureButton(
              onPressed: () {},
              semanticLabel: 'Test Button',
              excludeSemantics: excludeSemantics,
              child: const Text('Button'),
            ),
          ),
        ),
      );

      try {
        await pumpButton();
        final button = find.semantics.byLabel(RegExp('Test Button'));
        expect(button, findsOne);
        expect(
          button.evaluate().single,
          isSemantics(label: 'Test Button', isButton: true, hasTapAction: true, hasFocusAction: true),
        );

        await pumpButton(excludeSemantics: true);
        expect(button, findsNothing);
        expect(find.semantics.byLabel('Button'), findsNothing);
        expect(
          tester.semantics.simulatedAccessibilityTraversal().map((node) => node.getSemanticsData()),
          isNot(
            contains(
              predicate<SemanticsData>(
                (data) =>
                    data.flagsCollection.isButton ||
                    data.hasAction(SemanticsAction.tap) ||
                    data.hasAction(SemanticsAction.focus),
                'a button role, tap action, or focus action',
              ),
            ),
          ),
        );
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets('PureCheckbox respects excludeSemantics', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      Future<void> pumpCheckbox({bool excludeSemantics = false}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureCheckbox(
              value: true,
              onChanged: (_) {},
              semanticLabel: 'Test Checkbox',
              excludeSemantics: excludeSemantics,
              child: const Text('Checkbox'),
            ),
          ),
        ),
      );

      try {
        await pumpCheckbox();
        final checkbox = find.semantics.byLabel(RegExp('Test Checkbox'));
        expect(checkbox, findsOne);
        expect(
          checkbox.evaluate().single,
          isSemantics(label: 'Test Checkbox', hasCheckedState: true, hasTapAction: true, hasFocusAction: true),
        );

        await pumpCheckbox(excludeSemantics: true);
        expect(checkbox, findsNothing);
        expect(find.semantics.byLabel('Checkbox'), findsNothing);
        expect(
          tester.semantics.simulatedAccessibilityTraversal().map((node) => node.getSemanticsData()),
          isNot(
            contains(
              predicate<SemanticsData>(
                (data) =>
                    data.flagsCollection.isChecked != CheckedState.none ||
                    data.flagsCollection.isFocused != Tristate.none ||
                    data.hasAction(SemanticsAction.tap) ||
                    data.hasAction(SemanticsAction.focus),
                'a checked state, focusable state, tap action, or focus action',
              ),
            ),
          ),
        );
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets('PureRadio excludeSemantics hides the option including focus and tap', (tester) async {
      final handle = tester.ensureSemantics();
      final node = FocusNode();
      addTearDown(node.dispose);
      final requests = <String?>[];
      final radio = find.byType(PureRadio<String>);
      Future<void> pump({bool excluded = false, String? label}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureRadioGroup<String>(
              groupValue: 'b',
              onChanged: requests.add,
              child: PureRadio<String>(
                value: 'a',
                focusNode: node,
                semanticLabel: label,
                excludeSemantics: excluded,
                child: const Text('Visible option'),
              ),
            ),
          ),
        ),
      );

      try {
        await pump();
        node.requestFocus();
        await tester.pump();
        expect(find.semantics.byLabel('Visible option'), findsOne);
        final option = tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.getSemanticsData())
            .singleWhere((data) => data.label == 'Visible option');
        expect(option.hasAction(SemanticsAction.focus), isTrue);

        for (final label in [null, 'Accessible option']) {
          await pump(excluded: true, label: label);
          expect(node.hasPrimaryFocus, isTrue);
          expect(find.semantics.byLabel(RegExp('Visible option|Accessible option')), findsNothing);
          final nodes = tester.semantics.simulatedAccessibilityTraversal().map((node) => node.getSemanticsData());
          expect(
            nodes,
            isNot(
              contains(
                predicate<SemanticsData>(
                  (data) =>
                      data.flagsCollection.isInMutuallyExclusiveGroup ||
                      data.flagsCollection.isFocused != Tristate.none ||
                      data.hasAction(SemanticsAction.focus) ||
                      data.hasAction(SemanticsAction.tap),
                ),
              ),
            ),
          );
        }
        await tester.tap(radio);
        expect(requests, ['a']);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('PureSlider excludes every thumb and the visual subtree without dropping focus', (tester) async {
      final upperFocus = FocusNode();
      addTearDown(upperFocus.dispose);

      Future<void> pump({required bool exclude}) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: PureSlider(
              values: const [25, 75],
              semanticLabels: const ['Lower', 'Upper'],
              focusNodes: [null, upperFocus],
              onChanged: (_) {},
              excludeSemantics: exclude,
              child: const SizedBox(width: 200, height: 48, child: Text('Track')),
            ),
          ),
        ),
      );

      await pump(exclude: false);
      upperFocus.requestFocus();
      await tester.pump();
      final labels = find.semantics.byLabel(RegExp('Lower|Upper'));
      expect(labels, findsNWidgets(2));

      await pump(exclude: true);
      expect(upperFocus.hasPrimaryFocus, isTrue);
      expect(labels, findsNothing);
      expect(find.semantics.byLabel('Track'), findsNothing);
      final leaked = tester.semantics.simulatedAccessibilityTraversal().where((node) {
        final data = node.getSemanticsData();
        return data.flagsCollection.isSlider ||
            data.hasAction(SemanticsAction.focus) ||
            data.hasAction(SemanticsAction.increase) ||
            data.hasAction(SemanticsAction.decrease);
      });
      expect(leaked, isEmpty);
    });

    testWidgets('PureTextField hides its role and actions without dropping editing focus', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final changes = <String>[];
      Future<void> pump({required bool excluded}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureTextField(
              focusNode: focusNode,
              onChanged: changes.add,
              semanticLabel: 'Field label',
              excludeSemantics: excluded,
              builder: (context, state, editable) => Column(children: [const Text('Decoration'), editable]),
            ),
          ),
        ),
      );

      await pump(excluded: false);
      focusNode.requestFocus();
      await tester.pump();
      final visible = find.semantics.byLabel(RegExp('Field label|Decoration'));
      expect(visible, findsWidgets);

      await pump(excluded: true);
      expect(visible, findsNothing);
      final leaked = tester.semantics.simulatedAccessibilityTraversal().where((node) {
        final data = node.getSemanticsData();
        return data.flagsCollection.isTextField ||
            data.hasAction(SemanticsAction.focus) ||
            data.hasAction(SemanticsAction.tap) ||
            data.hasAction(SemanticsAction.setText);
      });
      expect(leaked, isEmpty);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('still editable');
      await tester.pump();
      expect(changes, ['still editable']);

      await pump(excluded: false);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(visible, findsWidgets);
      expect(changes, ['still editable']);
    });

    testWidgets('PurePopover respects excludeSemantics', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PurePopover(
              semanticLabel: 'Test Popover',
              excludeSemantics: true,
              popoverBuilder: (context, info) => const Text('Overlay'),
              child: const Text('Popover'),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel(RegExp('Test Popover|Popover')), findsNothing);
      semanticsHandle.dispose();
    });

    testWidgets('PureMenu respects excludeSemantics', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureMenu<String>(
              controller: MenuController(),
              semanticLabel: 'Test Menu',
              builder: (context, state, child) => const Text('Menu'),
              overlayBuilder: (context, info) => const SizedBox.shrink(),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel(RegExp(r'Test Menu')), findsOneWidget);
      expect(find.bySemanticsLabel('Menu'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureMenu<String>(
              controller: MenuController(),
              semanticLabel: 'Test Menu',
              excludeSemantics: true,
              builder: (context, state, child) => const Text('Menu'),
              overlayBuilder: (context, info) => const SizedBox.shrink(),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel(RegExp(r'Test Menu')), findsNothing);
      expect(find.bySemanticsLabel('Menu'), findsNothing);

      final root = tester.getSemantics(find.byType(Scaffold));
      final leakedTriggerNodes = collectSemanticsNodes(root, (node) {
        final data = node.getSemanticsData();
        return data.label.contains('Test Menu') ||
            data.label.contains('Menu') ||
            data.flagsCollection.isButton ||
            data.flagsCollection.isExpanded != Tristate.none ||
            data.hasAction(SemanticsAction.tap);
      });
      expect(leakedTriggerNodes, isEmpty);

      semanticsHandle.dispose();
    });

    testWidgets('PureSelect respects excludeSemantics', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      Widget select({required bool exclude}) => MaterialApp(
        home: Scaffold(
          body: PureSelect<String>(
            value: 'apple',
            onChanged: (_) {},
            semanticLabel: 'Test Select',
            excludeSemantics: exclude,
            builder: (context, state, child) => const Text('Select'),
            overlayBuilder: (context, info) => const SizedBox.shrink(),
          ),
        ),
      );

      await tester.pumpWidget(select(exclude: false));
      expect(find.bySemanticsLabel(RegExp('Test Select')), findsOneWidget);

      await tester.pumpWidget(select(exclude: true));
      expect(find.bySemanticsLabel(RegExp('Test Select')), findsNothing);
      expect(find.bySemanticsLabel('Select'), findsNothing);

      final root = tester.getSemantics(find.byType(Scaffold));
      final leakedTriggerNodes = collectSemanticsNodes(root, (node) {
        final data = node.getSemanticsData();
        return data.label.contains('Select') ||
            data.value.isNotEmpty ||
            data.flagsCollection.isButton ||
            data.flagsCollection.isExpanded != Tristate.none ||
            data.hasAction(SemanticsAction.tap);
      });
      expect(leakedTriggerNodes, isEmpty);

      semanticsHandle.dispose();
    });
  });
}
