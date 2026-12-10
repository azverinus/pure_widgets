import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_update_spy.dart';

void main() {
  final binding = SemanticsUpdateSpyBinding.instance;
  setUp(binding.resetSemanticsUpdates);

  for (final (controlled, label) in [(false, 'Hint'), (true, 'Hint'), (false, null)]) {
    testWidgets('a tooltip inside a popover trigger keeps both panels attached ($controlled, $label)', (tester) async {
      final handle = tester.ensureSemantics();
      final key = GlobalKey<RawTooltipState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PurePopover(
                popoverBuilder: (context, info) => const Text('Popover content'),
                child: PureTooltip(
                  open: controlled ? true : null,
                  tooltipKey: controlled ? null : key,
                  isFocusVisible: () => false,
                  semanticLabel: label,
                  excludeOverlaySemantics: false,
                  overlayBuilder: (context, animation) => const Text('Tooltip content'),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      key.currentState?.ensureTooltipVisible();
      await tester.pumpAndSettle();
      final open = find.semantics.byLabel('Open');
      expect(open.evaluate().single.getSemanticsData().tooltip, label ?? '');
      tester.semantics.tap(open);
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Tooltip content'), findsOne);
      expect(find.semantics.byLabel('Popover content'), findsOne);
      expect(binding.detachedNodes, isEmpty);
      handle.dispose();
    });
  }

  testWidgets('two controlled tooltips in a merge scope have distinct panels', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Semantics(
              container: true,
              child: MergePureButtonSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final index in [1, 2])
                      PureTooltip(
                        open: true,
                        animationStyle: AnimationStyle.noAnimation,
                        semanticLabel: 'Hint $index',
                        excludeOverlaySemantics: false,
                        overlayBuilder: (context, animation) => Text('Panel $index'),
                        child: Text('Trigger $index'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(binding.detachedNodes, isEmpty);
    expect(binding.nodesInAccessibilityOrder.map((node) => node.label), containsAll(['Panel 1', 'Panel 2']));
    handle.dispose();
  });

  final triggers = <String, Widget Function(FocusNode)>{
    'menu': (focusNode) => PureMenu<String>(
      controller: MenuController(),
      triggerFocusNode: focusNode,
      overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'item', child: Text('Overlay item')),
      child: const Text('Actions'),
    ),
    'popover': (focusNode) => PurePopover(
      triggerFocusNode: focusNode,
      popoverBuilder: (context, info) => const Text('Overlay item'),
      child: const Text('Actions'),
    ),
    'popover with child-owned focus': (focusNode) => PurePopover(
      popoverBuilder: (context, info) => const Text('Overlay item'),
      child: Focus(focusNode: focusNode, child: const Text('Actions')),
    ),
  };

  for (final MapEntry(key: name, value: buildTrigger) in triggers.entries) {
    testWidgets('tooltip preserves the $name trigger and both overlay trees', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final tooltip = GlobalKey<RawTooltipState>();
      final trigger = find.semantics.byLabel('Actions');
      final overlay = find.semantics.byLabel('Overlay item');
      const description = 'Manage workspace actions';
      final announcements = <String>[];
      binding.defaultBinaryMessenger.setMockDecodedMessageHandler(SystemChannels.accessibility, (message) async {
        if (message case {'type': 'tooltip', 'data': {'message': final String text}}) {
          announcements.add(text);
        }
        return null;
      });
      addTearDown(() {
        binding.defaultBinaryMessenger.setMockDecodedMessageHandler(SystemChannels.accessibility, null);
      });

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Semantics(
                  container: true,
                  label: 'Workspace',
                  child: PureTooltip(
                    tooltipKey: tooltip,
                    isFocusVisible: () => false,
                    semanticLabel: description,
                    excludeOverlaySemantics: false,
                    overlayBuilder: (context, animation) => const Text('Tooltip content'),
                    child: buildTrigger(focusNode),
                  ),
                ),
              ),
            ),
          ),
        );

        int expectTrigger(Tristate expanded) {
          expect(trigger, findsOne);
          final node = trigger.evaluate().single;
          final data = node.getSemanticsData();
          expect(data.tooltip, description);
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isExpanded, expanded);
          expect(data.hasAction(SemanticsAction.tap), isTrue);
          expect(data.hasAction(SemanticsAction.focus), isTrue);
          expect(find.semantics.byPredicate((node) => node.getSemanticsData().tooltip == description).evaluate(), [
            node,
          ]);
          expect(binding.detachedNodes, isEmpty);
          return node.id;
        }

        final triggerId = expectTrigger(Tristate.isFalse);
        expect(find.semantics.byLabel('Workspace'), findsOne);

        tester.semantics.performAction(trigger, SemanticsAction.focus);
        await tester.pumpAndSettle();
        expect(focusNode.hasPrimaryFocus, isTrue);

        tester.semantics.tap(trigger);
        await tester.pumpAndSettle();
        expect(expectTrigger(Tristate.isTrue), triggerId);
        expect(overlay, findsOne);

        tester.semantics.tap(trigger);
        await tester.pumpAndSettle();
        expect(expectTrigger(Tristate.isFalse), triggerId);
        expect(overlay, findsNothing);
        expect(announcements, isEmpty);

        tooltip.currentState!.ensureTooltipVisible();
        await tester.pumpAndSettle();
        expect(find.semantics.byLabel('Tooltip content'), findsOne);
        expect(expectTrigger(Tristate.isFalse), triggerId);
        expect(announcements, [description]);

        tester.semantics.tap(trigger);
        await tester.pumpAndSettle();
        expect(expectTrigger(Tristate.isTrue), triggerId);
        expect(overlay, findsOne);
        expect(find.semantics.byLabel('Tooltip content'), findsOne);
        expect(announcements, [description]);
      } finally {
        handle.dispose();
      }
    });
  }
}
