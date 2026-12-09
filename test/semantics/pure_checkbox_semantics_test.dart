import 'dart:ui' show CheckedState, SemanticsAction, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  group('PureCheckbox Semantics', () {
    testWidgets('parity with Material Checkbox - unchecked enabled', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(Checkbox(value: false, onChanged: (_) {})),
        naked: buildTestApp(PureCheckbox(onChanged: (_) {}, child: const SizedBox(width: 20, height: 20))),
        control: ControlType.checkbox,
      );
      handle.dispose();
    });

    testWidgets('parity with Material Checkbox - checked enabled', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(Checkbox(value: true, onChanged: (_) {})),
        naked: buildTestApp(PureCheckbox(value: true, onChanged: (_) {}, child: const SizedBox(width: 20, height: 20))),
        control: ControlType.checkbox,
      );
      handle.dispose();
    });

    testWidgets('parity with Material Checkbox - tristate null enabled', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(Checkbox(value: null, tristate: true, onChanged: (_) {})),
        naked: buildTestApp(
          PureCheckbox(value: null, tristate: true, onChanged: (_) {}, child: const SizedBox(width: 20, height: 20)),
        ),
        control: ControlType.checkbox,
      );
      handle.dispose();
    });

    testWidgets('parity with Material Checkbox - disabled unchecked', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(const Checkbox(value: false, onChanged: null)),
        naked: buildTestApp(const PureCheckbox(child: SizedBox(width: 20, height: 20))),
        control: ControlType.checkbox,
      );
      handle.dispose();
    });

    testWidgets('focus parity', (tester) async {
      final handle = tester.ensureSemantics();
      final focusMat = FocusNode();
      final focusNaked = FocusNode();

      await tester.pumpWidget(buildTestApp(Checkbox(value: false, onChanged: (_) {}, focusNode: focusMat)));
      focusMat.requestFocus();
      await tester.pump();
      final matFocused = summarizeMergedFromRoot(tester, control: ControlType.checkbox);

      await tester.pumpWidget(
        buildTestApp(
          PureCheckbox(onChanged: (_) {}, focusNode: focusNaked, child: const SizedBox(width: 20, height: 20)),
        ),
      );
      focusNaked.requestFocus();
      await tester.pump();
      final pureFocused = summarizeMergedFromRoot(tester, control: ControlType.checkbox);

      expect(pureFocused, equals(matFocused));
      focusMat.dispose();
      focusNaked.dispose();
      handle.dispose();
    });

    testWidgets('hover parity', (tester) async {
      final handle = tester.ensureSemantics();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await tester.pump();

      await tester.pumpWidget(buildTestApp(Checkbox(value: false, onChanged: (_) {})));
      await mouse.moveTo(tester.getCenter(find.byType(Checkbox)));
      await tester.pump();
      final matHovered = summarizeMergedFromRoot(tester, control: ControlType.checkbox);

      await tester.pumpWidget(
        buildTestApp(PureCheckbox(onChanged: (_) {}, child: const SizedBox(width: 20, height: 20))),
      );
      await mouse.moveTo(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      final nakedHovered = summarizeMergedFromRoot(tester, control: ControlType.checkbox);

      expect(nakedHovered, equals(matHovered));
      await mouse.removePointer();
      handle.dispose();
    });
  });

  group('PureCheckbox Strict Parity (no utils)', () {
    testWidgets('unchecked enabled strict parity', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(Checkbox(value: false, onChanged: (_) {})));
      final mNode = tester.getSemantics(find.byType(Checkbox));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());
      expect(mNode, strict);

      await tester.pumpWidget(
        buildTestApp(PureCheckbox(onChanged: (_) {}, child: const SizedBox(width: 20, height: 20))),
      );
      expect(tester.getSemantics(find.byType(PureCheckbox)), strict);

      handle.dispose();
    });

    testWidgets('checked enabled strict parity', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(Checkbox(value: true, onChanged: (_) {})));
      final mNode = tester.getSemantics(find.byType(Checkbox));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());

      await tester.pumpWidget(
        buildTestApp(PureCheckbox(value: true, onChanged: (_) {}, child: const SizedBox(width: 20, height: 20))),
      );
      expect(tester.getSemantics(find.byType(PureCheckbox)), strict);

      handle.dispose();
    });

    testWidgets('tristate null enabled strict parity', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(Checkbox(value: null, tristate: true, onChanged: (_) {})));
      final mNode = tester.getSemantics(find.byType(Checkbox));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());

      await tester.pumpWidget(
        buildTestApp(
          PureCheckbox(value: null, tristate: true, onChanged: (_) {}, child: const SizedBox(width: 20, height: 20)),
        ),
      );
      expect(tester.getSemantics(find.byType(PureCheckbox)), strict);

      handle.dispose();
    });

    testWidgets('disabled unchecked strict parity', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(const Checkbox(value: false, onChanged: null)));
      final mNode = tester.getSemantics(find.byType(Checkbox));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());

      await tester.pumpWidget(buildTestApp(const PureCheckbox(child: SizedBox(width: 20, height: 20))));
      expect(tester.getSemantics(find.byType(PureCheckbox)), strict);

      handle.dispose();
    });

    testWidgets('focused strict parity', (tester) async {
      final handle = tester.ensureSemantics();
      final fm = FocusNode();
      final fn = FocusNode();

      await tester.pumpWidget(buildTestApp(Checkbox(value: false, onChanged: (_) {}, focusNode: fm)));
      fm.requestFocus();
      await tester.pump();
      final mNode = tester.getSemantics(find.byType(Checkbox));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());

      await tester.pumpWidget(
        buildTestApp(PureCheckbox(onChanged: (_) {}, focusNode: fn, child: const SizedBox(width: 20, height: 20))),
      );
      fn.requestFocus();
      await tester.pump();
      expect(tester.getSemantics(find.byType(PureCheckbox)), strict);

      fm.dispose();
      fn.dispose();
      handle.dispose();
    });

    testWidgets('hovered strict parity', (tester) async {
      final handle = tester.ensureSemantics();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await tester.pump();

      await tester.pumpWidget(buildTestApp(Checkbox(value: false, onChanged: (_) {})));
      await mouse.moveTo(tester.getCenter(find.byType(Checkbox)));
      await tester.pump();
      final mNode = tester.getSemantics(find.byType(Checkbox));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());

      await tester.pumpWidget(
        buildTestApp(PureCheckbox(onChanged: (_) {}, child: const SizedBox(width: 20, height: 20))),
      );
      await mouse.moveTo(tester.getCenter(find.byType(PureCheckbox)));
      await tester.pump();
      expect(tester.getSemantics(find.byType(PureCheckbox)), strict);

      await mouse.removePointer();
      handle.dispose();
    });
  });

  group('PureCheckbox semantic label', () {
    testWidgets('semanticLabel replaces visible child text while keeping focus semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        buildTestApp(
          PureCheckbox(
            value: true,
            onChanged: (_) {},
            focusNode: focusNode,
            semanticLabel: 'Accept terms and conditions',
            child: const Text('Accept'),
          ),
        ),
      );

      final data = tester.getSemantics(find.byType(PureCheckbox)).getSemanticsData();
      expect(data.label, 'Accept terms and conditions');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.focus), isTrue);

      handle.dispose();
    });

    testWidgets('without semanticLabel the child text is the label', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(PureCheckbox(onChanged: (_) {}, child: const Text('Accept'))));

      final data = tester.getSemantics(find.byType(PureCheckbox)).getSemanticsData();
      expect(data.label, 'Accept');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.focus), isTrue);

      handle.dispose();
    });
  });

  group('PureCheckbox semantics actions', () {
    testWidgets('the tap action toggles a two-state checkbox both ways', (tester) async {
      final handle = tester.ensureSemantics();
      bool? value = false;
      final changes = <bool?>[];

      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) => PureCheckbox(
              value: value,
              onChanged: (v) => setState(() {
                changes.add(v);
                value = v;
              }),
              child: const Text('Box'),
            ),
          ),
        ),
      );

      tester.semantics.tap(find.semantics.byLabel('Box'));
      await tester.pump();
      tester.semantics.tap(find.semantics.byLabel('Box'));
      await tester.pump();

      expect(changes, [true, false]);

      handle.dispose();
    });

    testWidgets('the tap action cycles a tristate checkbox', (tester) async {
      final handle = tester.ensureSemantics();
      bool? value = false;
      final changes = <bool?>[];

      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) => PureCheckbox(
              value: value,
              tristate: true,
              onChanged: (v) => setState(() {
                changes.add(v);
                value = v;
              }),
              child: const Text('Box'),
            ),
          ),
        ),
      );

      for (var i = 0; i < 3; i++) {
        tester.semantics.tap(find.semantics.byLabel('Box'));
        await tester.pump();
      }

      expect(changes, [true, null, false]);

      handle.dispose();
    });

    testWidgets('a disabled mixed checkbox is mixed, disabled and offers no tap', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(const PureCheckbox(value: null, tristate: true, enabled: false, child: Text('Box'))),
      );

      final data = tester.getSemantics(find.byType(PureCheckbox)).getSemanticsData();
      expect(data.flagsCollection.isChecked, CheckedState.mixed);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);

      handle.dispose();
    });

    testWidgets('excludeSemantics without a label hides the child text and the focus node', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(PureCheckbox(onChanged: (_) {}, excludeSemantics: true, child: const Text('Box'))),
      );

      expect(find.semantics.byLabel('Box'), findsNothing);
      expect(
        tester.semantics.simulatedAccessibilityTraversal().map((node) => node.getSemanticsData()),
        isNot(
          contains(
            predicate<SemanticsData>(
              (data) => data.flagsCollection.isFocused != Tristate.none || data.hasAction(SemanticsAction.tap),
              'a focusable node or a tap action',
            ),
          ),
        ),
      );

      handle.dispose();
    });
  });
}
