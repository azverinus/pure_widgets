import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../semantics_test_utils.dart';
import 'semantics_update_spy.dart';

Tristate expandedOf(WidgetTester tester) => collectSemanticsNodes(
  semanticsRootOf(tester),
  (node) => node.getSemanticsData().label.startsWith('Account actions'),
).single.getSemanticsData().flagsCollection.isExpanded;

void main() {
  final binding = SemanticsUpdateSpyBinding.instance;

  setUp(binding.resetSemanticsUpdates);

  // The tooltip-wrapped trigger variants land with PureTooltip (ticket 16).
  testWidgets('the control node stays attached while a loading announcement comes and goes', (tester) async {
    final handle = tester.ensureSemantics();
    final menu = MenuController();
    final loading = ValueNotifier(true);
    addTearDown(loading.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Semantics(
            container: true,
            label: 'Workspace',
            child: PureMenu<String>(
              controller: menu,
              openOnTap: false,
              child: ValueListenableBuilder<bool>(
                valueListenable: loading,
                builder: (context, isLoading, child) => Stack(
                  children: [
                    PureButton(
                      enabled: !isLoading,
                      onPressed: menu.open,
                      semanticLabel: 'Account actions',
                      child: const SizedBox(width: 160, height: 40),
                    ),
                    if (isLoading)
                      Semantics(
                        liveRegion: true,
                        label: 'Account actions, loading',
                        child: const SizedBox.square(dimension: 1),
                      ),
                  ],
                ),
              ),
              overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'item', child: Text('Item')),
            ),
          ),
        ),
      ),
    );

    for (final isLoading in [true, false, true]) {
      loading.value = isLoading;
      await tester.pump();
      // PureButton exposes its focus action one frame after it is enabled.
      await tester.pump();
      // The announcement merges into the control's node on Flutter 3.50
      // (see the openOnTap: false semantics tests).
      final buttons = collectSemanticsNodes(
        semanticsRootOf(tester),
        (node) => node.getSemanticsData().flagsCollection.isButton,
      );
      expect(buttons, hasLength(1));
      final button = buttons.single;
      final parent = find.semantics.byLabel('Workspace').evaluate().single;
      expect(button.id, isNot(parent.id));
      final data = button.getSemanticsData();
      expect(data.label, isLoading ? 'Account actions\nAccount actions, loading' : 'Account actions');
      expect(data.hasAction(SemanticsAction.focus), !isLoading);
      expect(binding.detachedNodes, isEmpty);
    }

    menu.open();
    await tester.pumpAndSettle();
    expect(expandedOf(tester), Tristate.isTrue);
    expect(binding.detachedNodes, isEmpty);
    menu.close();
    await tester.pumpAndSettle();
    expect(expandedOf(tester), Tristate.isFalse);
    expect(binding.detachedNodes, isEmpty);
    handle.dispose();
  });
}
