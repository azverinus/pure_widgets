import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  group('PureTextField Semantics', () {
    testWidgets('the editable merges into the explicit text-field node without a Material host', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(width: 200, child: PureTextField(builder: (context, state, child) => child)),
          ),
        ),
      );

      final data = tester.getSemantics(find.byType(EditableText)).getSemanticsData();
      expect(data.flagsCollection.isTextField, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    });

    testWidgets('enabled empty field exposes text-field contract', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(PureTextField(builder: (context, state, editable) => editable)));

      final summary = summarizeMergedFromRoot(tester, control: ControlType.textField);
      expect(summary.flags, containsAll(['isTextField', 'hasEnabledState']));
      expect(summary.flags, contains('isEnabled'));
      expect(summary.flags, contains('isFocusable'));
      expect(summary.actions, contains('tap'));

      handle.dispose();
    });

    testWidgets('ignoring pointers preserves semantic text editing and a separate builder action', (tester) async {
      final controller = TextEditingController(text: 'seed');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      final changes = <String>[];
      final taps = <String>[];
      await tester.pumpWidget(
        buildTestApp(
          PureTextField(
            controller: controller,
            focusNode: focusNode,
            semanticLabel: 'Email',
            ignorePointers: true,
            onTap: () => taps.add(controller.text),
            onChanged: changes.add,
            builder: (context, state, editable) => Row(
              children: [
                Expanded(child: editable),
                Semantics(
                  container: true,
                  button: true,
                  label: 'Clear email',
                  onTap: controller.clear,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ],
            ),
          ),
        ),
      );

      final field = find.semantics.byPredicate(
        (node) => !node.isMergedIntoParent && node.getSemanticsData().flagsCollection.isTextField,
      );
      final initial = field.evaluate().single.getSemanticsData();
      expect(initial.flagsCollection.isTextField, isTrue);
      expect(initial.value, 'seed');
      tester.semantics.tap(field);
      await tester.pump();
      expect(taps, ['seed']);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      tester.semantics.performAction(field, SemanticsAction.setText, args: 'new');
      await tester.pump();
      expect(controller.text, 'new');
      expect(changes, ['new']);
      expect(field.evaluate().single.getSemanticsData().value, 'new');

      final clear = find.semantics.byPredicate((node) {
        final data = node.getSemanticsData();
        return !node.isMergedIntoParent && data.label == 'Clear email' && data.flagsCollection.isButton;
      });
      tester.semantics.tap(clear);
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(field.evaluate().single.getSemanticsData().label, 'Email');
      expect(taps, ['seed']);
    });

    testWidgets('focus action focuses the merged node without invoking onTap', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var taps = 0;
      await tester.pumpWidget(
        buildTestApp(
          PureTextField(
            focusNode: focusNode,
            semanticLabel: 'Email',
            onTap: () => taps++,
            builder: (context, state, editable) => editable,
          ),
        ),
      );

      final field = find.semantics.byPredicate(
        (node) => !node.isMergedIntoParent && node.getSemanticsData().label == 'Email',
      );
      tester.semantics.performAction(field, SemanticsAction.focus);
      await tester.pump();

      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(field.evaluate().single.getSemanticsData().flagsCollection.isFocused, Tristate.isTrue);
      expect(taps, 0);
    });

    testWidgets('disabled field exposes read-only disabled contract', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(PureTextField(enabled: false, builder: (context, state, editable) => editable)),
      );

      final summary = summarizeMergedFromRoot(tester, control: ControlType.textField);
      expect(summary.flags, contains('isTextField'));
      expect(summary.flags, contains('hasEnabledState'));
      expect(summary.flags, isNot(contains('isEnabled')));
      expect(summary.flags, contains('isReadOnly'));
      expect(summary.actions, isNot(contains('tap')));

      handle.dispose();
    });

    testWidgets('disabled field keeps its value but exposes no focus or editing actions', (tester) async {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(text: 'secret', selection: TextSelection.collapsed(offset: 3)),
      );
      addTearDown(controller.dispose);
      final field = find.semantics.byPredicate(
        (node) => !node.isMergedIntoParent && node.getSemanticsData().label == 'Field',
      );
      for (final obscure in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            PureTextField(
              controller: controller,
              obscureText: obscure,
              obscuringCharacter: '*',
              enabled: false,
              ignorePointers: false,
              semanticLabel: 'Field',
              builder: (context, state, editable) => editable,
            ),
          ),
        );

        final data = field.evaluate().single.getSemanticsData();
        expect(data.flagsCollection.isTextField, isTrue);
        expect(data.flagsCollection.isReadOnly, isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.value, obscure ? '******' : 'secret');
        for (final action in [
          SemanticsAction.focus,
          SemanticsAction.tap,
          SemanticsAction.setSelection,
          SemanticsAction.setText,
          SemanticsAction.copy,
          SemanticsAction.cut,
          SemanticsAction.paste,
          SemanticsAction.moveCursorForwardByCharacter,
          SemanticsAction.moveCursorBackwardByCharacter,
          SemanticsAction.moveCursorForwardByWord,
          SemanticsAction.moveCursorBackwardByWord,
        ]) {
          expect(data.hasAction(action), isFalse, reason: '$action is not available on disabled fields');
        }
        expect(data.flagsCollection.isFocused, Tristate.none);
      }
    });

    testWidgets('focused field exposes focus semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final fn = FocusNode();

      await tester.pumpWidget(
        buildTestApp(PureTextField(focusNode: fn, builder: (context, state, editable) => editable)),
      );
      fn.requestFocus();
      await tester.pump();
      final summary = summarizeMergedFromRoot(tester, control: ControlType.textField);
      expect(summary.flags, contains('isTextField'));
      expect(summary.flags, contains('isFocused'));
      expect(summary.flags, contains('isFocusable'));
      expect(summary.actions, contains('focus'));

      fn.dispose();
      handle.dispose();
    });

    testWidgets('read-only multiline field exposes text-field flags', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(PureTextField(maxLines: 3, readOnly: true, builder: (context, state, editable) => editable)),
      );
      final summary = summarizeMergedFromRoot(tester, control: ControlType.textField);
      expect(summary.flags, contains('isTextField'));
      expect(summary.flags, contains('isReadOnly'));
      expect(summary.flags, contains('isMultiline'));

      handle.dispose();
    });

    testWidgets('error text is associated with a live text field node', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController(text: 'bad');

      await tester.pumpWidget(
        buildTestApp(
          PureTextField(
            controller: controller,
            error: true,
            semanticLabel: 'Email',
            semanticHint: 'Enter your email',
            semanticErrorText: 'Enter a valid email address',
            builder: (context, state, editable) => editable,
          ),
        ),
      );

      final root = tester.getSemantics(find.byType(Scaffold));
      final textFieldNodes = collectSemanticsNodes(root, (node) => node.getSemanticsData().flagsCollection.isTextField);
      expect(textFieldNodes, hasLength(1));
      expectNoNestedSemanticsNodes(
        root,
        predicate: (node) => node.getSemanticsData().flagsCollection.isTextField,
        debugName: 'text field',
      );

      final data = textFieldNodes.single.getSemanticsData();
      expect(data.label, 'Email');
      expect(data.hint, contains('Enter your email'));
      expect(data.hint, contains('Enter a valid email address'));
      expect(data.flagsCollection.isLiveRegion, isTrue);
      expect(data.flagsCollection.isTextField, isTrue);
      expect(data.flagsCollection.isFocused, isNot(Tristate.none));

      controller.dispose();
      handle.dispose();
    });

    testWidgets('semanticErrorText is silent when error is false', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          PureTextField(
            semanticLabel: 'Email',
            semanticHint: 'Enter your email',
            semanticErrorText: 'Enter a valid email address',
            builder: (context, state, editable) => editable,
          ),
        ),
      );

      final root = tester.getSemantics(find.byType(Scaffold));
      final node = findSemanticsNode(root, (node) => node.getSemanticsData().flagsCollection.isTextField);

      expect(node, isNotNull);
      final data = node!.getSemanticsData();
      expect(data.label, 'Email');
      expect(data.hint, 'Enter your email');
      expect(data.hint, isNot(contains('Enter a valid email address')));
      expect(data.flagsCollection.isLiveRegion, isFalse);

      handle.dispose();
    });
  });
}
