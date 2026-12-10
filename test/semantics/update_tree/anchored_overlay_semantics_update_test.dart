import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_update_spy.dart';

// Ported from upstream's anchored_overlay_semantics_update_test.dart. The
// tooltip-wrapped variant lands with ticket 16.
void main() {
  final binding = SemanticsUpdateSpyBinding.instance;
  setUp(binding.resetSemanticsUpdates);

  const triggerLabel = 'Actions';
  const parentLabel = 'Open parent menu';
  const fieldLabel = 'Search customers';
  const buttonLabel = 'Clear search';
  final overlays = <String, Widget Function(Widget)>{
    'popover': (panel) => PurePopover(popoverBuilder: (context, info) => panel, child: const Text(triggerLabel)),
    'menu': (panel) => PureMenu<String>(
      controller: MenuController(),
      overlayBuilder: (context, info) => panel,
      child: const Text(triggerLabel),
    ),
    'submenu': (panel) => PureMenu<String>(
      controller: MenuController(),
      overlayBuilder: (context, info) =>
          PureMenuSubmenu<String>(overlayBuilder: (context, info) => panel, child: const Text(triggerLabel)),
      child: const Text(parentLabel),
    ),
    'select': (panel) => PureSelect<String>(
      onChanged: (_) {},
      overlayBuilder: (context, info) => panel,
      child: const Text(triggerLabel),
    ),
  };

  for (final MapEntry(key: name, value: buildOverlay) in overlays.entries) {
    testWidgets('$name panel keeps its clear button separate', (tester) async {
      final handle = tester.ensureSemantics();

      final panel = Semantics(
        container: true,
        textField: true,
        label: fieldLabel,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 200, height: 40),
            PureButton(semanticLabel: buttonLabel, onPressed: () {}, child: const SizedBox.square(dimension: 24)),
          ],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: buildOverlay(panel))),
        ),
      );
      if (name == 'submenu') {
        await tester.tap(find.text(parentLabel));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(triggerLabel));
      await tester.pumpAndSettle();
      expect(binding.detachedNodes, isEmpty);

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
      handle.dispose();
    });
  }
}
