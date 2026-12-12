// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  group('PureAccordion Semantics', () {
    testWidgets('header uses visible text when semanticLabel is omitted', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          PureAccordionGroup<String>(
            controller: PureAccordionController<String>(),
            child: PureAccordion<String>(
              value: 'item',
              builder: (context, itemState) => const Text('Visible Header'),
              child: const Text('Body'),
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.text('Visible Header')),
        matchesSemantics(
          label: 'Visible Header',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      handle.dispose();
    });

    testWidgets('header actions and focus are separate from an ancestor label and panel', (tester) async {
      final controller = PureAccordionController<String>()..open('item');
      final headerFocus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(headerFocus.dispose);
      var panelPresses = 0;
      await withSemantics(tester, () async {
        await tester.pumpWidget(
          buildTestApp(
            Semantics(
              container: true,
              label: 'Section list',
              child: PureAccordionGroup<String>(
                controller: controller,
                child: PureAccordion<String>(
                  value: 'item',
                  focusNode: headerFocus,
                  semanticLabel: '  ',
                  builder: (_, _) => const Text('Visible header'),
                  child: PureButton(onPressed: () => panelPresses++, child: const Text('Panel action')),
                ),
              ),
            ),
          ),
        );

        final parent = find.semantics.byLabel('Section list');
        final header = find.semantics.byLabel('Visible header');
        final panel = find.semantics.byLabel('Panel action');
        final parentData = parent.evaluate().single.getSemanticsData();
        final headerData = header.evaluate().single.getSemanticsData();
        final panelData = panel.evaluate().single.getSemanticsData();
        expect(parentData.flagsCollection.isButton, isFalse);
        expect(parentData.hasAction(SemanticsAction.tap), isFalse);
        expect(parentData.hasAction(SemanticsAction.focus), isFalse);
        expect(headerData.flagsCollection.isButton, isTrue);
        expect(headerData.flagsCollection.isExpanded, Tristate.isTrue);
        expect(panelData.flagsCollection.isExpanded, Tristate.none);

        tester.semantics.performAction(header, SemanticsAction.focus);
        await tester.pump();
        expect(headerFocus.hasPrimaryFocus, isTrue);
        tester.semantics.performAction(panel, SemanticsAction.tap);
        await tester.pump();
        expect(panelPresses, 1);
        expect(controller.values, ['item']);
        tester.semantics.performAction(header, SemanticsAction.tap);
        await tester.pump();
        expect(controller.values, isEmpty);
        expect(panel, findsNothing);
      });
    });

    testWidgets('semanticLabel overrides visible header text', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          PureAccordionGroup<String>(
            controller: PureAccordionController<String>(),
            child: PureAccordion<String>(
              value: 'item',
              semanticLabel: 'Semantic Header',
              builder: (context, itemState) => const Text('Visible Header'),
              child: const Text('Body'),
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.text('Visible Header')),
        matchesSemantics(
          label: 'Semantic Header',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      handle.dispose();
    });

    testWidgets('semantics updates preserve the focused header and interactive panel', (tester) async {
      final controller = PureAccordionController<String>()..open('item');
      final headerFocus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(headerFocus.dispose);
      var excluded = false;
      String? label;
      late StateSetter rebuild;
      var panelPresses = 0;
      await withSemantics(tester, () async {
        await tester.pumpWidget(
          buildTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return PureAccordionGroup<String>(
                  controller: controller,
                  child: PureAccordion<String>(
                    value: 'item',
                    focusNode: headerFocus,
                    semanticLabel: label,
                    excludeSemantics: excluded,
                    builder: (_, _) => const Text('Visible header'),
                    child: PureButton(onPressed: () => panelPresses++, child: const Text('Panel action')),
                  ),
                );
              },
            ),
          ),
        );

        final header = find.text('Visible header');
        final panel = find.text('Panel action');
        final headerElement = tester.element(header);
        final panelElement = tester.element(panel);
        tester.semantics.performAction(find.semantics.byLabel('Visible header'), SemanticsAction.focus);
        await tester.pump();
        expect(headerFocus.hasPrimaryFocus, isTrue);

        rebuild(() => label = 'Accessible header');
        await tester.pump();
        expect(tester.element(header), same(headerElement));
        expect(find.semantics.byLabel('Visible header'), findsNothing);
        final renamed = find.semantics.byLabel('Accessible header').evaluate().single.getSemanticsData();
        expect(renamed.flagsCollection.isFocused, Tristate.isTrue);
        expect(renamed.hasAction(SemanticsAction.focus), isTrue);

        rebuild(() => excluded = true);
        await tester.pump();
        expect(tester.element(header), same(headerElement));
        expect(tester.element(panel), same(panelElement));
        expect(headerFocus.hasPrimaryFocus, isTrue);
        final leaked = collectSemanticsNodes(semanticsRootOf(tester), (node) {
          final data = node.getSemanticsData();
          return data.flagsCollection.isButton ||
              data.flagsCollection.isExpanded != Tristate.none ||
              data.hasAction(SemanticsAction.tap) ||
              data.hasAction(SemanticsAction.focus);
        });
        expect(leaked, isEmpty);
        await tester.tap(panel);
        await tester.pump();
        expect(controller.values, ['item']);
        expect(panelPresses, 1);
      });
    });

    testWidgets('collapsed header exposes explicit disclosure contract', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          PureAccordionGroup<String>(
            controller: PureAccordionController<String>(),
            child: Column(
              children: [
                PureAccordion<String>(
                  value: 'item',
                  semanticLabel: 'Header',
                  builder: (context, itemState) => const Text('Header'),
                  child: const Text('Body'),
                ),
              ],
            ),
          ),
        ),
      );
      // Use label to target the header semantics node.
      expect(
        tester.getSemantics(find.text('Header')),
        matchesSemantics(
          label: 'Header',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      handle.dispose();
    });

    testWidgets('expanded semantic properties vs ExpansionTile', (tester) async {
      final handle = tester.ensureSemantics();

      // Test our PureAccordion expanded state
      await tester.pumpWidget(
        buildTestApp(
          PureAccordionGroup<String>(
            controller: PureAccordionController<String>(),
            initialExpandedValues: const ['item'],
            child: Column(
              children: [
                PureAccordion<String>(
                  value: 'item',
                  semanticLabel: 'Header',
                  builder: (context, itemState) => const Text('Header'),
                  child: const Text('Body'),
                ),
              ],
            ),
          ),
        ),
      );

      // Verify header has correct semantic properties
      final headerNode = tester.getSemantics(find.text('Header'));
      final headerData = headerNode.getSemanticsData();

      // Core semantic properties should match Material patterns
      expect(headerData.hasAction(SemanticsAction.tap), isTrue);
      expect(headerData.hasAction(SemanticsAction.focus), isTrue);
      expect(headerData.flagsCollection.isButton, isTrue);
      expect(headerData.flagsCollection.isExpanded, Tristate.isTrue);
      expect(headerData.flagsCollection.isFocused != Tristate.none, isTrue);
      expect(headerData.flagsCollection.isEnabled != Tristate.none, isTrue);
      expect(headerData.flagsCollection.isEnabled == Tristate.isTrue, isTrue);
      expect(headerData.label, 'Header'); // Our better approach: clean header label

      // Verify body content is accessible separately (better than Material's merged approach)
      final bodyFinder = find.text('Body');
      expect(bodyFinder, findsOneWidget);

      handle.dispose();
    });

    testWidgets('itemBuilder preserves disclosure semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = PureAccordionController<String>();
      addTearDown(controller.dispose);
      var enabled = true;
      late StateSetter rebuild;

      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PureAccordionGroup<String>(
                controller: controller,
                initialExpandedValues: const ['item'],
                child: PureAccordion<String>(
                  value: 'item',
                  enabled: enabled,
                  semanticLabel: 'Header',
                  builder: (_, _) => const Text('Header'),
                  itemBuilder: (_, _, child) => KeyedSubtree(key: const Key('item'), child: child!),
                  child: const Text('Body'),
                ),
              );
            },
          ),
        ),
      );

      expect(
        tester.getSemantics(find.text('Header')),
        matchesSemantics(
          label: 'Header',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          isExpanded: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(find.descendant(of: find.byKey(const Key('item')), matching: find.text('Body')), findsOneWidget);

      rebuild(() => enabled = false);
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.text('Header')),
        matchesSemantics(
          label: 'Header',
          isButton: true,
          hasEnabledState: true,
          hasExpandedState: true,
          isExpanded: true,
        ),
      );

      handle.dispose();
    });
  });
}
