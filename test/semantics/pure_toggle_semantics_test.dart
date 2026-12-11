// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  Widget buildMaterialSwitch({required bool value, required bool enabled}) =>
      Switch(value: value, onChanged: enabled ? (_) {} : null);

  Widget buildPureToggleAsSwitch({required bool value, required bool enabled}) => PureToggle(
    value: value,
    onChanged: enabled ? (_) {} : null,
    asSwitch: true,
    child: const SizedBox(width: 40, height: 20), // No text to match Material Switch
  );

  Widget buildPureToggleAsButton({required bool value, required bool enabled}) =>
      PureToggle(value: value, onChanged: enabled ? (_) {} : null, child: const Text('Toggle'));

  group('PureToggle Semantics', () {
    group('Switch-like semantics (asSwitch: true)', () {
      testWidgets('parity with Material Switch when off', (tester) async {
        final handle = tester.ensureSemantics();
        await expectSemanticsParity(
          tester: tester,
          material: buildTestApp(buildMaterialSwitch(value: false, enabled: true)),
          naked: buildTestApp(buildPureToggleAsSwitch(value: false, enabled: true)),
          control: ControlType.toggle,
        );
        handle.dispose();
      });

      testWidgets('parity with Material Switch when on', (tester) async {
        final handle = tester.ensureSemantics();
        await expectSemanticsParity(
          tester: tester,
          material: buildTestApp(buildMaterialSwitch(value: true, enabled: true)),
          naked: buildTestApp(buildPureToggleAsSwitch(value: true, enabled: true)),
          control: ControlType.toggle,
        );
        handle.dispose();
      });

      testWidgets('parity with Material Switch when disabled', (tester) async {
        final handle = tester.ensureSemantics();
        await expectSemanticsParity(
          tester: tester,
          material: buildTestApp(buildMaterialSwitch(value: false, enabled: false)),
          naked: buildTestApp(buildPureToggleAsSwitch(value: false, enabled: false)),
          control: ControlType.toggle,
        );
        handle.dispose();
      });
    });

    group('Button-like semantics (asSwitch: false)', () {
      testWidgets('button toggle semantics when off', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(buildTestApp(buildPureToggleAsButton(value: false, enabled: true)));

        final summary = summarizeMergedFromRoot(tester, control: ControlType.button);

        // Verify it has button semantics with toggle state
        expect(summary.flags.contains('isButton'), isTrue);
        expect(summary.flags.contains('hasToggledState'), isTrue);
        expect(summary.flags.contains('isToggled'), isFalse);
        expect(summary.actions.contains('tap'), isTrue);

        handle.dispose();
      });

      testWidgets('button toggle semantics when on', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(buildTestApp(buildPureToggleAsButton(value: true, enabled: true)));

        final summary = summarizeMergedFromRoot(tester, control: ControlType.button);

        // Verify it has button semantics with toggle state
        expect(summary.flags.contains('isButton'), isTrue);
        expect(summary.flags.contains('hasToggledState'), isTrue);
        expect(summary.flags.contains('isToggled'), isTrue);
        expect(summary.actions.contains('tap'), isTrue);

        handle.dispose();
      });
    });

    group('Focus and hover states', () {
      testWidgets('switch focus parity', (tester) async {
        final handle = tester.ensureSemantics();
        final focusNodeMaterial = FocusNode();
        final focusNodeNaked = FocusNode();

        // Material focused
        await tester.pumpWidget(buildTestApp(Switch(value: false, onChanged: (_) {}, focusNode: focusNodeMaterial)));
        focusNodeMaterial.requestFocus();
        await tester.pump();
        final materialFocused = summarizeMergedFromRoot(tester, control: ControlType.toggle);

        // Naked focused
        await tester.pumpWidget(
          buildTestApp(
            PureToggle(
              value: false,
              onChanged: (_) {},
              asSwitch: true,
              focusNode: focusNodeNaked,
              child: const SizedBox(width: 40, height: 20), // No text to match Material Switch
            ),
          ),
        );
        focusNodeNaked.requestFocus();
        await tester.pump();
        final pureFocused = summarizeMergedFromRoot(tester, control: ControlType.toggle);

        expect(pureFocused, equals(materialFocused));

        focusNodeMaterial.dispose();
        focusNodeNaked.dispose();
        handle.dispose();
      });

      testWidgets('switch hover parity', (tester) async {
        final handle = tester.ensureSemantics();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        await tester.pump();

        // Material hovered
        await tester.pumpWidget(buildTestApp(buildMaterialSwitch(value: false, enabled: true)));
        await mouse.moveTo(tester.getCenter(find.byType(Switch)));
        await tester.pump();
        final materialHovered = summarizeMergedFromRoot(tester, control: ControlType.toggle);

        // Naked hovered
        await tester.pumpWidget(buildTestApp(buildPureToggleAsSwitch(value: false, enabled: true)));
        await mouse.moveTo(tester.getCenter(find.byType(PureToggle)));
        await tester.pump();
        final nakedHovered = summarizeMergedFromRoot(tester, control: ControlType.toggle);

        expect(nakedHovered, equals(materialHovered));

        await mouse.removePointer();
        handle.dispose();
      });
    });

    group('PureToggleGroup semantics', () {
      testWidgets('toggle group basic functionality', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildTestApp(
            PureToggleGroup<String>(
              selectedValue: 'option1',
              onChanged: (_) {},
              child: const Column(
                children: [
                  PureToggleOption<String>(value: 'option1', child: Text('Option 1')),
                  PureToggleOption<String>(value: 'option2', child: Text('Option 2')),
                ],
              ),
            ),
          ),
        );

        // Verify toggle group renders correctly
        expect(find.text('Option 1'), findsOneWidget);
        expect(find.text('Option 2'), findsOneWidget);

        handle.dispose();
      });

      testWidgets('uses one group label and button plus selected options', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildTestApp(
            PureToggleGroup<String>(
              selectedValue: 'bold',
              onChanged: (_) {},
              semanticLabel: 'Formatting',
              child: const Row(
                children: [
                  PureToggleOption<String>(
                    value: 'bold',
                    semanticLabel: 'Bold',
                    child: SizedBox(width: 20, height: 20),
                  ),
                  PureToggleOption<String>(
                    value: 'italic',
                    semanticLabel: 'Italic',
                    child: SizedBox(width: 20, height: 20),
                  ),
                ],
              ),
            ),
          ),
        );

        final root = tester.getSemantics(find.byType(Scaffold));
        final groupNodes = collectSemanticsNodes(root, (node) => node.getSemanticsData().label == 'Formatting');
        expect(groupNodes, hasLength(1));

        final optionNodes = collectSemanticsNodes(
          groupNodes.single,
          (node) => node.getSemanticsData().flagsCollection.isButton,
        );
        expect(optionNodes, hasLength(2));

        final bold = optionNodes.singleWhere((node) => node.getSemanticsData().label == 'Bold');
        final italic = optionNodes.singleWhere((node) => node.getSemanticsData().label == 'Italic');
        expect(bold.getSemanticsData().flagsCollection.isSelected, Tristate.isTrue);
        expect(italic.getSemanticsData().flagsCollection.isSelected, Tristate.isFalse);
        for (final option in optionNodes) {
          final summary = summarizeNode(option);
          expect(summary.flags, isNot(contains('hasToggledState')));
          expect(summary.flags, isNot(contains('hasCheckedState')));
          expect(summary.flags, contains('isInMutuallyExclusiveGroup'));
        }

        handle.dispose();
      });

      testWidgets('disabled options have no tap action', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildTestApp(
            PureToggleGroup<String>(
              selectedValue: 'bold',
              onChanged: (_) {},
              child: const Row(
                children: [
                  PureToggleOption<String>(
                    value: 'bold',
                    semanticLabel: 'Bold',
                    child: SizedBox(width: 20, height: 20),
                  ),
                  PureToggleOption<String>(
                    value: 'italic',
                    enabled: false,
                    semanticLabel: 'Italic',
                    child: SizedBox(width: 20, height: 20),
                  ),
                ],
              ),
            ),
          ),
        );

        final root = tester.getSemantics(find.byType(Scaffold));
        final italic = findSemanticsNode(root, (node) => node.getSemanticsData().label == 'Italic')!;
        final data = italic.getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);

        handle.dispose();
      });

      testWidgets('semantic taps emit once and selected activation is a no-op', (tester) async {
        final handle = tester.ensureSemantics();
        final proposedValues = <String?>[];

        await tester.pumpWidget(
          buildTestApp(
            PureToggleGroup<String>(
              selectedValue: 'bold',
              onChanged: proposedValues.add,
              child: const Row(
                children: [
                  PureToggleOption<String>(
                    value: 'bold',
                    semanticLabel: 'Bold',
                    child: SizedBox(width: 20, height: 20),
                  ),
                  PureToggleOption<String>(
                    value: 'italic',
                    semanticLabel: 'Italic',
                    child: SizedBox(width: 20, height: 20),
                  ),
                ],
              ),
            ),
          ),
        );

        final root = tester.getSemantics(find.byType(Scaffold));
        final bold = findSemanticsNode(root, (node) => node.getSemanticsData().label == 'Bold')!;
        final italic = findSemanticsNode(root, (node) => node.getSemanticsData().label == 'Italic')!;

        italic.owner!.performAction(italic.id, SemanticsAction.tap);
        await tester.pump();
        expect(proposedValues, ['italic']);

        bold.owner!.performAction(bold.id, SemanticsAction.tap);
        await tester.pump();
        expect(proposedValues, ['italic']);

        handle.dispose();
      });

      testWidgets('excludeSemantics hides the group and all options', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildTestApp(
            PureToggleGroup<String>(
              selectedValue: 'bold',
              onChanged: (_) {},
              semanticLabel: 'Formatting',
              excludeSemantics: true,
              child: const PureToggleOption<String>(
                value: 'bold',
                semanticLabel: 'Bold',
                child: SizedBox(width: 20, height: 20),
              ),
            ),
          ),
        );

        final root = tester.getSemantics(find.byType(Scaffold));
        expect(collectSemanticsNodes(root, (node) => node.getSemanticsData().flagsCollection.isButton), isEmpty);
        expect(
          collectSemanticsNodes(root, (node) => const {'Formatting', 'Bold'}.contains(node.getSemanticsData().label)),
          isEmpty,
        );

        handle.dispose();
      });
    });

    for (final target in ['toggle', 'group', 'option']) {
      testWidgets('excluding $target semantics keeps the focused keyboard control mounted', (tester) async {
        final handle = tester.ensureSemantics();
        final focus = FocusNode();
        addTearDown(focus.dispose);
        var exclude = false;
        var activations = 0;
        late StateSetter rebuild;
        const visual = Text('Visible label');

        await tester.pumpWidget(
          buildTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return target == 'toggle'
                    ? PureToggle(
                        value: false,
                        onChanged: (_) => activations++,
                        excludeSemantics: exclude,
                        focusNode: focus,
                        child: visual,
                      )
                    : PureToggleGroup<String>(
                        selectedValue: null,
                        onChanged: (_) => activations++,
                        excludeSemantics: exclude && target == 'group',
                        child: PureToggleOption<String>(
                          value: 'option',
                          excludeSemantics: exclude && target == 'option',
                          focusNode: focus,
                          child: visual,
                        ),
                      );
              },
            ),
          ),
        );

        focus.requestFocus();
        await tester.pumpAndSettle();
        final element = tester.element(find.text('Visible label'));
        expect(find.semantics.byLabel('Visible label'), findsOne);

        rebuild(() => exclude = true);
        await tester.pumpAndSettle();
        expect(tester.element(find.text('Visible label')), same(element));
        expect(focus.hasPrimaryFocus, isTrue);
        expect(find.semantics.byLabel('Visible label'), findsNothing);
        final root = tester.getSemantics(find.byType(Scaffold));
        expect(
          collectSemanticsNodes(root, (node) {
            final data = node.getSemanticsData();
            return data.flagsCollection.isFocused != Tristate.none ||
                data.hasAction(SemanticsAction.focus) ||
                data.hasAction(SemanticsAction.tap);
          }),
          isEmpty,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(activations, 1);
        rebuild(() => exclude = false);
        await tester.pumpAndSettle();
        expect(tester.element(find.text('Visible label')), same(element));
        expect(find.semantics.byLabel('Visible label'), findsOne);
        handle.dispose();
      });
    }

    testWidgets('an unlabeled toggle preserves an independently actionable child', (tester) async {
      final handle = tester.ensureSemantics();
      var childTaps = 0;
      await tester.pumpWidget(
        buildTestApp(
          PureToggle(
            value: false,
            onChanged: (_) => fail('The child action should not activate the toggle'),
            child: Semantics(
              container: true,
              label: 'Child action',
              onTap: () => childTaps++,
              child: const SizedBox(width: 60, height: 40),
            ),
          ),
        ),
      );

      tester.semantics.tap(find.semantics.byLabel('Child action'));
      expect(childTaps, 1);
      handle.dispose();
    });

    testWidgets('toggle and toggle option semanticLabel replace visible child text while keeping focus semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PureToggle(
                value: false,
                onChanged: (_) {},
                semanticLabel: 'Enable notifications',
                asSwitch: true,
                child: const Text('Notifications'),
              ),
              PureToggleGroup<String>(
                selectedValue: 'bold',
                onChanged: (_) {},
                child: const PureToggleOption<String>(
                  value: 'bold',
                  semanticLabel: 'Bold formatting',
                  child: Text('B'),
                ),
              ),
            ],
          ),
        ),
      );

      final root = tester.getSemantics(find.byType(Scaffold));
      for (final label in ['Enable notifications', 'Bold formatting']) {
        final data = collectSemanticsNodes(
          root,
          (node) => node.getSemanticsData().label == label,
        ).single.getSemanticsData();
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(data.hasAction(SemanticsAction.focus), isTrue);
      }
      expect(find.semantics.byLabel('Notifications'), findsNothing);
      expect(find.semantics.byLabel('B'), findsNothing);

      handle.dispose();
    });
  });
}
