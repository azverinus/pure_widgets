// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

int _accessibleLabelCount(WidgetTester tester, String label) =>
    tester.semantics.simulatedAccessibilityTraversal().where((node) => node.getSemanticsData().label == label).length;

String _controlledIdentifier(SemanticsNode trigger) {
  final controlsNodes = trigger.getSemanticsData().controlsNodes;
  expect(controlsNodes, hasLength(1));
  return controlsNodes!.single;
}

SemanticsNode _nodeWithIdentifier(SemanticsNode root, String identifier) {
  final matches = collectSemanticsNodes(
    root,
    (node) => node.getSemanticsData().identifier == identifier,
    includeMerged: true,
  );
  expect(matches, hasLength(1), reason: 'Expected exactly one semantics node with identifier $identifier.');
  return matches.single;
}

bool _subtreeContainsLabel(SemanticsNode root, String label) {
  final matchingNode = findSemanticsNode(root, (node) => node.getSemanticsData().label.contains(label));
  return matchingNode != null;
}

void main() {
  Widget buildApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  group('PureDisclosure semantics', () {
    testWidgets('relinks the trigger to each remounted panel', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(const PureDisclosure(defaultExpanded: true, panel: Text('Panel'), child: Text('Trigger'))),
      );

      final expandedTrigger = tester.getSemantics(find.text('Trigger'));
      final initialTriggerId = expandedTrigger.id;
      final initialPanelIdentifier = _controlledIdentifier(expandedTrigger);
      final initialPanel = _nodeWithIdentifier(tester.getSemantics(find.byType(Scaffold)), initialPanelIdentifier);
      expect(initialPanelIdentifier, isNotEmpty);
      expect(initialPanel.id, isNot(expandedTrigger.id));
      expect(_subtreeContainsLabel(initialPanel, 'Panel'), isTrue);

      await tester.tap(find.text('Trigger'));
      await tester.pump();

      expect(tester.getSemantics(find.text('Trigger')).getSemanticsData().controlsNodes, isNull);
      expect(find.text('Panel'), findsNothing);

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      final reopenedTrigger = tester.getSemantics(find.text('Trigger'));
      final reopenedPanelIdentifier = _controlledIdentifier(reopenedTrigger);
      final reopenedPanel = _nodeWithIdentifier(tester.getSemantics(find.byType(Scaffold)), reopenedPanelIdentifier);
      // Web resolves the relationship once per trigger node; it uses fresh
      // identities for each mount. Native keeps both identities stable.
      expect(reopenedTrigger.id, kIsWeb ? isNot(initialTriggerId) : initialTriggerId);
      expect(reopenedPanelIdentifier, kIsWeb ? isNot(initialPanelIdentifier) : initialPanelIdentifier);
      expect(reopenedPanel.id, isNot(reopenedTrigger.id));
      expect(_subtreeContainsLabel(reopenedPanel, 'Panel'), isTrue);

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      final secondReopenedTrigger = tester.getSemantics(find.text('Trigger'));
      final secondReopenedIdentifier = _controlledIdentifier(secondReopenedTrigger);
      final secondReopenedPanel = _nodeWithIdentifier(
        tester.getSemantics(find.byType(Scaffold)),
        secondReopenedIdentifier,
      );
      expect(secondReopenedTrigger.id, kIsWeb ? isNot(reopenedTrigger.id) : initialTriggerId);
      expect(secondReopenedIdentifier, kIsWeb ? isNot(reopenedPanelIdentifier) : initialPanelIdentifier);
      expect(secondReopenedPanel.id, isNot(secondReopenedTrigger.id));
      expect(_subtreeContainsLabel(secondReopenedPanel, 'Panel'), isTrue);
      handle.dispose();
    });

    testWidgets('relinks when the owner reopens a controlled disclosure', (tester) async {
      final handle = tester.ensureSemantics();
      var expanded = true;
      late StateSetter rebuild;
      await tester.pumpWidget(
        buildApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PureDisclosure(
                expanded: expanded,
                onExpandedChanged: (_) {},
                panel: const Text('Controlled panel'),
                child: const Text('Controlled trigger'),
              );
            },
          ),
        ),
      );

      final initialTrigger = tester.getSemantics(find.text('Controlled trigger'));
      final initialTriggerId = initialTrigger.id;
      final initialIdentifier = _controlledIdentifier(initialTrigger);

      rebuild(() => expanded = false);
      await tester.pump();
      expect(tester.getSemantics(find.text('Controlled trigger')).getSemanticsData().controlsNodes, isNull);

      rebuild(() => expanded = true);
      await tester.pumpAndSettle();
      final reopenedTrigger = tester.getSemantics(find.text('Controlled trigger'));
      final reopenedIdentifier = _controlledIdentifier(reopenedTrigger);

      expect(reopenedTrigger.id, kIsWeb ? isNot(initialTriggerId) : initialTriggerId);
      expect(reopenedIdentifier, kIsWeb ? isNot(initialIdentifier) : initialIdentifier);
      final reopenedPanel = _nodeWithIdentifier(tester.getSemantics(find.byType(Scaffold)), reopenedIdentifier);
      expect(_subtreeContainsLabel(reopenedPanel, 'Controlled panel'), isTrue);
      handle.dispose();
    });

    testWidgets('uses unique panel identifiers for multiple disclosures', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(
          const Column(
            children: [
              PureDisclosure(defaultExpanded: true, panel: Text('First panel'), child: Text('First trigger')),
              PureDisclosure(defaultExpanded: true, panel: Text('Second panel'), child: Text('Second trigger')),
            ],
          ),
        ),
      );

      final firstTrigger = tester.getSemantics(find.text('First trigger'));
      final secondTrigger = tester.getSemantics(find.text('Second trigger'));
      final firstPanelIdentifier = _controlledIdentifier(firstTrigger);
      final secondPanelIdentifier = _controlledIdentifier(secondTrigger);
      final root = tester.getSemantics(find.byType(Scaffold));
      final firstPanel = _nodeWithIdentifier(root, firstPanelIdentifier);
      final secondPanel = _nodeWithIdentifier(root, secondPanelIdentifier);
      expect(firstPanelIdentifier, isNotEmpty);
      expect(secondPanelIdentifier, isNotEmpty);
      expect(firstPanelIdentifier, isNot(secondPanelIdentifier));
      expect(firstPanel.id, isNot(firstTrigger.id));
      expect(secondPanel.id, isNot(secondTrigger.id));
      expect(_subtreeContainsLabel(firstPanel, 'First panel'), isTrue);
      expect(_subtreeContainsLabel(secondPanel, 'Second panel'), isTrue);
      handle.dispose();
    });

    testWidgets('controls a distinct panel beneath a semantics container', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(
          Semantics(
            container: true,
            label: 'Outer container',
            child: const PureDisclosure(
              defaultExpanded: true,
              panel: Text('Nested panel'),
              child: Text('Nested trigger'),
            ),
          ),
        ),
      );

      final trigger = tester.getSemantics(find.text('Nested trigger'));
      final panel = _nodeWithIdentifier(tester.getSemantics(find.byType(Scaffold)), _controlledIdentifier(trigger));

      expect(panel.id, isNot(trigger.id));
      expect(_subtreeContainsLabel(panel, 'Nested panel'), isTrue);
      expect(_subtreeContainsLabel(panel, 'Nested trigger'), isFalse);
      handle.dispose();
    });

    testWidgets('preserves consumer semantics within the controlled panel', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(
          PureDisclosure(
            defaultExpanded: true,
            panel: Column(
              children: [
                Semantics(identifier: 'consumer-panel-id', child: const Text('Consumer panel')),
                TextButton(onPressed: () {}, child: const Text('Panel action')),
              ],
            ),
            child: const Text('Trigger'),
          ),
        ),
      );

      final trigger = tester.getSemantics(find.text('Trigger'));
      final relationshipIdentifier = _controlledIdentifier(trigger);
      final root = tester.getSemantics(find.byType(Scaffold));
      final relationshipTarget = _nodeWithIdentifier(root, relationshipIdentifier);
      final consumerNode = _nodeWithIdentifier(root, 'consumer-panel-id');

      expect(relationshipIdentifier, isNot('consumer-panel-id'));
      expect(relationshipTarget.id, isNot(trigger.id));
      expect(consumerNode.id, isNot(relationshipTarget.id));
      expect(_subtreeContainsLabel(relationshipTarget, 'Consumer panel'), isTrue);
      expect(tester.getSemantics(find.text('Panel action')).getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('exposes one named button with enabled and expanded flags', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(const PureDisclosure(defaultExpanded: true, panel: Text('Panel content'), child: Text('Details'))),
      );

      expect(
        tester.getSemantics(find.text('Details')),
        matchesSemantics(
          label: 'Details',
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
      final root = tester.getSemantics(find.byType(Scaffold));
      expect(countSemanticsNodes(root, (node) => node.getSemanticsData().flagsCollection.isButton), 1);
      handle.dispose();
      expect(countSemanticsNodes(root, (node) => node.getSemanticsData().hasAction(SemanticsAction.tap)), 1);
    });

    testWidgets('uses visible label for empty or whitespace labels', (tester) async {
      final handle = tester.ensureSemantics();
      for (final semanticLabel in ['', '   ']) {
        await tester.pumpWidget(
          buildApp(
            PureDisclosure(
              semanticLabel: semanticLabel,
              panel: const Text('Panel'),
              child: const Text('Visible label'),
            ),
          ),
        );

        expect(
          tester.getSemantics(find.text('Visible label')),
          matchesSemantics(
            label: 'Visible label',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasExpandedState: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
      }
      handle.dispose();
    });

    testWidgets('explicit label and hint replace descendants without duplication', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(
          const PureDisclosure(
            semanticLabel: 'Accessible details',
            semanticHint: 'Shows technical information',
            panel: Text('Panel'),
            child: Text('Visible details'),
          ),
        ),
      );

      final node = tester.getSemantics(find.text('Visible details'));
      final data = node.getSemanticsData();
      expect(data.label, 'Accessible details');
      expect(data.hint, 'Shows technical information');
      expect(data.label, isNot(contains('Visible details')));
      final root = tester.getSemantics(find.byType(Scaffold));
      expect(
        countSemanticsNodes(root, (candidate) => candidate.getSemanticsData().label.contains('Accessible details')),
        1,
      );
      handle.dispose();
    });

    testWidgets('an explicit label keeps the focus action and focused state', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await withSemantics(tester, () async {
        final focusChanges = <bool>[];
        await tester.pumpWidget(
          buildApp(
            PureDisclosure(
              focusNode: focusNode,
              onFocusChanged: focusChanges.add,
              semanticLabel: 'Accessible details',
              panel: const Text('Panel'),
              child: const Text('Visible details'),
            ),
          ),
        );

        final label = find.semantics.byLabel('Accessible details');
        SemanticsData trigger() => label.evaluate().single.getSemanticsData();
        expect(trigger().hasAction(SemanticsAction.focus), isTrue);
        expect(trigger().hasAction(SemanticsAction.tap), isTrue);
        expect(trigger().flagsCollection.isFocused, Tristate.isFalse);
        expect(find.semantics.byLabel('Visible details'), findsNothing);

        tester.semantics.performAction(label, SemanticsAction.focus);
        await tester.pump();
        expect(focusNode.hasPrimaryFocus, isTrue);
        expect(focusChanges, [true]);
        expect(trigger().flagsCollection.isFocused, Tristate.isTrue);
      });
    });

    testWidgets('read-only controlled trigger is disabled with no tap action', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(const PureDisclosure(expanded: true, panel: Text('Available panel'), child: Text('Read only'))),
      );

      final data = tester.getSemantics(find.text('Read only')).getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.flagsCollection.isExpanded, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(find.bySemanticsLabel('Available panel'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('expanded panel is exposed and closing panel is excluded', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildApp(
          PureDisclosure(
            defaultExpanded: true,
            panel: const Text('Panel semantics'),
            transitionBuilder: (context, animation, child) => FadeTransition(opacity: animation, child: child),
            child: const Text('Trigger'),
          ),
        ),
      );
      expect(_accessibleLabelCount(tester, 'Panel semantics'), 1);

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel semantics'), findsOneWidget);
      expect(_accessibleLabelCount(tester, 'Panel semantics'), 0);
      await tester.pumpAndSettle();
      expect(find.text('Panel semantics'), findsNothing);
      handle.dispose();
    });

    testWidgets('excludeSemantics updates without remounting or leaking', (tester) async {
      final handle = tester.ensureSemantics();
      var excludeSemantics = false;
      late StateSetter rebuild;
      await tester.pumpWidget(
        buildApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PureDisclosure(
                excludeSemantics: excludeSemantics,
                defaultExpanded: true,
                panel: const Text('Toggleable panel'),
                child: const Text('Toggleable trigger'),
              );
            },
          ),
        ),
      );

      expect(_accessibleLabelCount(tester, 'Toggleable trigger'), 1);
      expect(_accessibleLabelCount(tester, 'Toggleable panel'), 1);

      rebuild(() => excludeSemantics = true);
      await tester.pump();

      expect(_accessibleLabelCount(tester, 'Toggleable trigger'), 0);
      expect(_accessibleLabelCount(tester, 'Toggleable panel'), 0);
      final leaked = tester.semantics.simulatedAccessibilityTraversal().where((node) {
        final data = node.getSemanticsData();
        return data.flagsCollection.isButton ||
            data.flagsCollection.isExpanded != Tristate.none ||
            data.hasAction(SemanticsAction.tap) ||
            data.hasAction(SemanticsAction.focus);
      }).toList();
      expect(leaked, isEmpty);

      rebuild(() => excludeSemantics = false);
      await tester.pump();
      expect(_accessibleLabelCount(tester, 'Toggleable trigger'), 1);
      expect(_accessibleLabelCount(tester, 'Toggleable panel'), 1);
      handle.dispose();
    });
  });
}
