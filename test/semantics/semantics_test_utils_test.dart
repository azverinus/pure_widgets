import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'semantics_test_utils.dart';

void main() {
  testWidgets('summarizeNode includes extended semantics fields', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Semantics(
            label: 'Details',
            value: 'Current',
            increasedValue: 'Next',
            decreasedValue: 'Previous',
            expanded: true,
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            identifier: 'details-trigger',
            child: const SizedBox(width: 10, height: 10),
          ),
        ),
      ),
    );

    final node = tester.getSemantics(find.byType(SizedBox));
    final summary = summarizeNode(node);

    expect(summary.label, 'Details');
    expect(summary.value, 'Current');
    expect(summary.increasedValue, 'Next');
    expect(summary.decreasedValue, 'Previous');
    expect(summary.identifier, 'details-trigger');
    expect(summary.flags, contains('isExpanded'));
    expect(summary.flags, contains('scopesRoute'));
    expect(summary.flags, contains('namesRoute'));
    expect(node.getSemanticsData().flagsCollection.isExpanded, Tristate.isTrue);

    handle.dispose();
  });

  testWidgets('summarizeNode distinguishes collapsed expanded state', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Semantics(label: 'Details', expanded: false, child: const SizedBox(width: 10, height: 10)),
        ),
      ),
    );

    final summary = summarizeNode(tester.getSemantics(find.byType(SizedBox)));

    expect(summary.flags, contains('hasExpandedState'));
    expect(summary.flags, isNot(contains('isExpanded')));

    handle.dispose();
  });

  testWidgets('tree helpers count matching nodes and detect nesting', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Semantics(
            container: true,
            textField: true,
            child: Semantics(container: true, textField: true, child: const SizedBox(width: 10, height: 10)),
          ),
        ),
      ),
    );

    final root = tester.getSemantics(find.byType(Scaffold));
    bool isTextField(SemanticsNode node) => node.getSemanticsData().flagsCollection.isTextField;

    expect(countSemanticsNodes(root, isTextField), 2);
    expect(
      () => expectNoNestedSemanticsNodes(root, predicate: isTextField, debugName: 'text field'),
      throwsA(isA<TestFailure>()),
    );

    handle.dispose();
  });

  testWidgets('summarizeNode keeps every line of a multi-line label', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Semantics(
            container: true,
            label: ' Title \n\n  Subtitle ',
            child: const SizedBox(width: 10, height: 10),
          ),
        ),
      ),
    );

    final summary = summarizeNode(tester.getSemantics(find.byType(SizedBox)));

    expect(summary.label, 'Title\nSubtitle');

    handle.dispose();
  });

  testWidgets('semanticsRootOf returns the root semantics node', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Semantics(label: 'Inside', child: const SizedBox(width: 10, height: 10)),
        ),
      ),
    );

    final root = semanticsRootOf(tester);

    expect(root.parent, isNull);
    expect(findSemanticsNode(root, (node) => node.label == 'Inside'), isNotNull);

    handle.dispose();
  });
}
