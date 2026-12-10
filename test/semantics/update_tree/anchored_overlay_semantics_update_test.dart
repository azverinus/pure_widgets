import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_update_spy.dart';

// Ported from upstream's anchored_overlay_semantics_update_test.dart.
void main() {
  final binding = SemanticsUpdateSpyBinding.instance;
  setUp(binding.resetSemanticsUpdates);

  const triggerLabel = 'Actions';
  const parentLabel = 'Open parent menu';
  const fieldLabel = 'Search customers';
  const buttonLabel = 'Clear search';
  final overlays = <String, Widget Function(Widget, Widget Function(Widget))>{
    'popover': (panel, wrap) =>
        wrap(PurePopover(popoverBuilder: (context, info) => panel, child: const Text(triggerLabel))),
    'menu': (panel, wrap) => wrap(
      PureMenu<String>(
        controller: MenuController(),
        overlayBuilder: (context, info) => panel,
        child: const Text(triggerLabel),
      ),
    ),
    'submenu': (panel, wrap) => PureMenu<String>(
      controller: MenuController(),
      overlayBuilder: (context, info) =>
          wrap(PureMenuSubmenu<String>(overlayBuilder: (context, info) => panel, child: const Text(triggerLabel))),
      child: const Text(parentLabel),
    ),
    'select': (panel, wrap) => wrap(
      PureSelect<String>(onChanged: (_) {}, overlayBuilder: (context, info) => panel, child: const Text(triggerLabel)),
    ),
  };

  for (final useMenu in [true, false]) {
    testWidgets('the panel follows a caller-owned ${useMenu ? 'menu' : 'popover'} trigger', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();
      final trigger = PureButton(onPressed: controller.open, child: const Text(triggerLabel));
      final panel = PureButton(onPressed: () {}, child: const Text(buttonLabel));
      const secondaryLabel = 'More details';
      var secondaryPresses = 0;
      final overlay = useMenu
          ? PureMenu<String>(
              controller: controller,
              openOnTap: false,
              overlayBuilder: (context, info) => panel,
              child: trigger,
            )
          : PurePopover(
              controller: controller,
              openOnTap: false,
              popoverBuilder: (context, info) => panel,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  trigger,
                  PureButton(onPressed: () => secondaryPresses++, child: const Text(secondaryLabel)),
                ],
              ),
            );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: overlay)),
        ),
      );
      tester.semantics.tap(find.semantics.byLabel(triggerLabel));
      await tester.pumpAndSettle();

      expect(binding.detachedNodes, isEmpty);
      final labels = [triggerLabel, if (!useMenu) secondaryLabel, buttonLabel];
      expect(binding.nodesInAccessibilityOrder.map((node) => node.label).where(labels.contains), labels);
      if (!useMenu) {
        tester.semantics.tap(find.semantics.byLabel(secondaryLabel));
        await tester.pumpAndSettle();
        expect(secondaryPresses, 1);
      }
      handle.dispose();
    });
  }

  testWidgets('a caller-owned popover trigger can merge into an enclosing semantics node', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = MenuController();
    var expanded = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => Semantics(
                container: true,
                expanded: expanded,
                child: MergePureButtonSemantics(
                  child: PurePopover(
                    controller: controller,
                    openOnTap: false,
                    onOpen: () => setState(() => expanded = true),
                    popoverBuilder: (context, info) => const Text(buttonLabel),
                    child: PureButton(onPressed: controller.open, child: const Text(triggerLabel)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    SerializedSemanticsNode trigger() => binding.nodes.singleWhere((node) => node.label == triggerLabel);
    expect(trigger().flags.isExpanded, Tristate.isFalse);
    tester.semantics.tap(find.semantics.byLabel(triggerLabel));
    await tester.pumpAndSettle();

    expect(trigger().flags.isExpanded, Tristate.isTrue);
    expect(binding.detachedNodes, isEmpty);
    final labels = [triggerLabel, buttonLabel];
    expect(binding.nodesInAccessibilityOrder.map((node) => node.label).where(labels.contains), labels);
    handle.dispose();
  });

  testWidgets('with excludeSemantics the popover panel stays attached and actionable', (tester) async {
    final handle = tester.ensureSemantics();
    var presses = 0;
    var excludeSemantics = true;
    late StateSetter setHostState;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Center(
                child: PurePopover(
                  excludeSemantics: excludeSemantics,
                  popoverBuilder: (context, info) =>
                      PureButton(onPressed: () => presses++, child: const Text(buttonLabel)),
                  child: const Text(triggerLabel),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text(triggerLabel));
    await tester.pumpAndSettle();
    expect(find.text(buttonLabel), findsOneWidget);
    expect(binding.detachedNodes, isEmpty);
    expect(find.semantics.byLabel(triggerLabel), findsNothing);

    final button = find.semantics.byLabel(buttonLabel);
    expect(button, findsOne);
    tester.semantics.tap(button);
    await tester.pumpAndSettle();
    expect(presses, 1);

    setHostState(() => excludeSemantics = false);
    await tester.pumpAndSettle();
    expect(binding.detachedNodes, isEmpty);
    final labels = [triggerLabel, buttonLabel];
    expect(binding.nodesInAccessibilityOrder.map((node) => node.label).where(labels.contains), labels);
    handle.dispose();
  });

  for (final excluded in [true, false]) {
    testWidgets('two popovers with ${excluded ? 'excluded' : 'caller-owned'} triggers keep both panels', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final controllers = [MenuController(), MenuController()];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Semantics(
                container: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (index, controller) in controllers.indexed)
                      PurePopover(
                        controller: controller,
                        openOnTap: excluded,
                        excludeSemantics: excluded,
                        popoverBuilder: (context, info) => Text('Panel $index'),
                        child: Text('Trigger $index'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      controllers.last.open();
      await tester.pumpAndSettle();
      expect(binding.nodesInAccessibilityOrder.map((node) => node.label), contains('Panel 1'));

      controllers.first.open();
      await tester.pumpAndSettle();
      final labels = [
        for (var index = 0; index < controllers.length; index++) ...[if (!excluded) 'Trigger $index', 'Panel $index'],
      ];
      expect(binding.nodesInAccessibilityOrder.map((node) => node.label).where(labels.contains), labels);
      expect(binding.detachedNodes, isEmpty);
      handle.dispose();
    });
  }

  for (final MapEntry(key: name, value: buildOverlay) in overlays.entries) {
    for (final withTooltip in [false, true]) {
      testWidgets('$name panel keeps its clear button separate${withTooltip ? ' with a tooltip' : ''}', (tester) async {
        final handle = tester.ensureSemantics();
        final tooltip = GlobalKey<RawTooltipState>();
        const tooltipLabel = 'Workspace help';
        var presses = 0;
        final panel = Semantics(
          container: true,
          textField: true,
          label: fieldLabel,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 200, height: 40),
              PureButton(
                semanticLabel: buttonLabel,
                onPressed: () => presses++,
                child: const SizedBox.square(dimension: 24),
              ),
            ],
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: buildOverlay(
                  panel,
                  (trigger) => withTooltip
                      ? PureTooltip(
                          tooltipKey: tooltip,
                          semanticLabel: 'Manage workspace actions',
                          excludeOverlaySemantics: false,
                          isFocusVisible: () => false,
                          animationStyle: AnimationStyle.noAnimation,
                          overlayBuilder: (context, animation) => const Text(tooltipLabel),
                          child: trigger,
                        )
                      : trigger,
                ),
              ),
            ),
          ),
        );
        if (name == 'submenu') {
          await tester.tap(find.text(parentLabel));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(triggerLabel));
        await tester.pumpAndSettle();
        expect(binding.detachedNodes, isEmpty);
        if (withTooltip) {
          expect(tooltip.currentState!.ensureTooltipVisible(), isTrue);
          await tester.pumpAndSettle();
          expect(binding.detachedNodes, isEmpty);
          expect(find.semantics.byLabel(tooltipLabel), findsOneWidget);
        }

        final panelNodes = binding.nodes
            .where((node) => node.label.contains(fieldLabel) || node.label.contains(buttonLabel))
            .map(
              (node) => (
                label: node.label,
                textField: node.flags.isTextField,
                button: node.flags.isButton,
                tap: node.hasAction(SemanticsAction.tap),
                focus: node.hasAction(SemanticsAction.focus),
              ),
            )
            .toList();
        expect(
          panelNodes,
          unorderedEquals([
            (label: fieldLabel, textField: true, button: false, tap: false, focus: false),
            (label: buttonLabel, textField: false, button: true, tap: true, focus: true),
          ]),
        );

        final labels = [triggerLabel, fieldLabel, buttonLabel, if (withTooltip) tooltipLabel];
        expect(binding.nodesInAccessibilityOrder.map((node) => node.label).where(labels.contains), labels);

        tester.semantics.tap(find.semantics.byLabel(buttonLabel));
        await tester.pumpAndSettle();
        expect(presses, 1);
        handle.dispose();
      });
    }
  }
}
