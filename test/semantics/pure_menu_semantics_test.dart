import 'dart:ui' show CheckedState, SemanticsRole, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

void _ignoreBool(bool _) {}

void _ignoreString(String _) {}

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  Widget buildPureMenu() {
    final controller = MenuController();
    return PureMenu<String>(
      controller: controller,
      builder: (context, state, child) => const Text('Show Menu'),
      overlayBuilder: (context, info) => Container(
        width: 200,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PureMenuItem(value: 'item1', child: Text('Item 1')),
            PureMenuItem(value: 'item2', child: Text('Item 2')),
            PureMenuItem(value: 'disabled', enabled: false, child: Text('Disabled Item')),
          ],
        ),
      ),
    );
  }

  group('PureMenu Semantics', () {
    testWidgets('the menu panel follows its trigger in accessibility traversal', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildTestApp(buildPureMenu()));

      final trigger = find.semantics.byLabel('Show Menu');
      tester.semantics.tap(trigger);
      await tester.pumpAndSettle();

      final parentId = trigger.evaluate().single.getSemanticsData().traversalParentIdentifier;
      expect(parentId, isNotNull);
      final panel = collectSemanticsNodes(
        semanticsRootOf(tester),
        (node) => node.getSemanticsData().traversalChildIdentifier == parentId,
      ).single;
      expect(findSemanticsNode(panel, (node) => node.getSemanticsData().label == 'Item 1'), isNotNull);
      handle.dispose();
    });

    testWidgets('menu trigger button semantics', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(buildPureMenu()));

      // Verify trigger has button semantics
      final summary = summarizeMergedFromRoot(tester, control: ControlType.button);
      expect(summary.flags.contains('isButton'), isTrue);
      expect(summary.flags.contains('isFocusable'), isTrue);
      expect(summary.actions.contains('tap'), isTrue);

      handle.dispose();
    });

    testWidgets('trigger owns expanded state independently of its parent', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(Semantics(container: true, label: 'Workspace', child: buildPureMenu())));

      final parent = find.semantics.byLabel('Workspace');
      final trigger = find.semantics.byLabel('Show Menu');

      void expectTrigger(Tristate expanded) {
        final parentNode = parent.evaluate().single;
        final triggerNode = trigger.evaluate().single;
        expect(triggerNode.id, isNot(parentNode.id));
        final parentData = parentNode.getSemanticsData();
        expect(parentData.flagsCollection.isButton, isFalse);
        expect(parentData.flagsCollection.isExpanded, Tristate.none);
        final triggerData = triggerNode.getSemanticsData();
        expect(triggerData.flagsCollection.isButton, isTrue);
        expect(triggerData.flagsCollection.isExpanded, expanded);
        expect(triggerData.flagsCollection.isToggled, Tristate.none);
        expect(triggerData.hasAction(SemanticsAction.focus), isTrue);
      }

      expectTrigger(Tristate.isFalse);
      tester.semantics.tap(trigger);
      await tester.pumpAndSettle();
      expectTrigger(Tristate.isTrue);
      tester.semantics.tap(trigger);
      await tester.pumpAndSettle();
      expectTrigger(Tristate.isFalse);

      handle.dispose();
    });

    testWidgets('trigger semanticLabel overrides visible trigger text', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            semanticLabel: 'Application menu',
            builder: (context, state, child) => const Text('File'),
            overlayBuilder: (context, info) => const SizedBox.shrink(),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.text('File')),
        matchesSemantics(
          label: 'Application menu',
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

    group('openOnTap: false', () {
      Widget buildMenu(MenuController controller, Widget Function(VoidCallback toggle) control) => PureMenu<String>(
        controller: controller,
        openOnTap: false,
        child: control(() => controller.isOpen ? controller.close() : controller.open()),
        overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'item', child: Text('Item')),
      );

      Widget buildOwnButtonMenu(MenuController controller) =>
          buildMenu(controller, (toggle) => PureButton(onPressed: toggle, child: const Text('Actions')));

      testWidgets('the caller\'s button is the only button node and carries '
          'the expanded state', (tester) async {
        final handle = tester.ensureSemantics();
        final controller = MenuController();

        await tester.pumpWidget(buildTestApp(buildOwnButtonMenu(controller)));

        final buttons = collectSemanticsNodes(
          semanticsRootOf(tester),
          (node) => node.getSemanticsData().flagsCollection.isButton,
        );
        expect(buttons, hasLength(1));
        expect(
          tester.getSemantics(find.text('Actions')),
          matchesSemantics(
            label: 'Actions',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasExpandedState: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );

        await tester.tap(find.text('Actions'));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.text('Actions')).getSemanticsData().flagsCollection.isExpanded,
          Tristate.isTrue,
        );
        await tester.tap(find.text('Actions'));
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.text('Actions')).getSemanticsData().flagsCollection.isExpanded,
          Tristate.isFalse,
        );

        handle.dispose();
      });

      final controls = <String, Widget Function(VoidCallback toggle)>{
        'a Material TextButton': (toggle) => TextButton(onPressed: toggle, child: const Text('Actions')),
        'a PureButton in Semantics(container: true)': (toggle) => Semantics(
          container: true,
          child: PureButton(onPressed: toggle, child: const Text('Actions')),
        ),
        'a PureButton in MergeSemantics': (toggle) => MergeSemantics(
          child: PureButton(onPressed: toggle, child: const Text('Actions')),
        ),
      };

      for (final MapEntry(key: shape, value: control) in controls.entries) {
        testWidgets('the expanded state lands on the button node of $shape', (tester) async {
          final handle = tester.ensureSemantics();
          final controller = MenuController();

          await tester.pumpWidget(buildTestApp(buildMenu(controller, control)));

          SemanticsData actionsButton() {
            final buttons = collectSemanticsNodes(semanticsRootOf(tester), (node) {
              final data = node.getSemanticsData();
              return data.flagsCollection.isButton && data.label == 'Actions';
            });
            expect(buttons, hasLength(1));
            return buttons.single.getSemanticsData();
          }

          for (final expanded in [Tristate.isFalse, Tristate.isTrue]) {
            final data = actionsButton();
            expect(data.flagsCollection.isExpanded, expanded);
            expect(data.hasAction(SemanticsAction.tap), isTrue);
            await tester.tap(find.text('Actions'));
            await tester.pumpAndSettle();
          }
          expect(actionsButton().flagsCollection.isExpanded, Tristate.isFalse);

          handle.dispose();
        });
      }

      for (final material in [false, true]) {
        testWidgets('a live-region ${material ? 'Material' : 'Pure'} button keeps '
            'expanded state through open and close', (tester) async {
          final handle = tester.ensureSemantics();
          final controller = MenuController();

          await tester.pumpWidget(
            buildTestApp(
              buildMenu(
                controller,
                (toggle) => Semantics(
                  liveRegion: true,
                  child: material
                      ? TextButton(onPressed: toggle, child: const Text('Actions'))
                      : PureButton(onPressed: toggle, child: const Text('Actions')),
                ),
              ),
            ),
          );

          void expectControl(Tristate expanded) {
            final root = semanticsRootOf(tester);
            final buttons = collectSemanticsNodes(root, (node) {
              final data = node.getSemanticsData();
              return data.flagsCollection.isButton && data.label == 'Actions';
            });
            expect(buttons, hasLength(1));
            final data = buttons.single.getSemanticsData();
            expect(data.flagsCollection.isLiveRegion, isTrue);
            expect(data.flagsCollection.isExpanded, expanded);
            expect(data.hasAction(SemanticsAction.tap), isTrue);
            expect(
              collectSemanticsNodes(
                root,
                (node) => node.getSemanticsData().flagsCollection.isExpanded != Tristate.none,
              ),
              buttons,
            );
          }

          expectControl(Tristate.isFalse);
          controller.open();
          await tester.pumpAndSettle();
          expectControl(Tristate.isTrue);
          controller.close();
          await tester.pumpAndSettle();
          expectControl(Tristate.isFalse);
          handle.dispose();
        });
      }

      for (final material in [false, true]) {
        // Upstream keeps the announcement a sibling node through a
        // childConfigurationsDelegate on a merging render object. Flutter 3.50
        // merges every sibling a merging node produces into itself, so the
        // announcement joins the control's node (upstream's test fails on 3.50
        // too). Pinned here so a Flutter change that lifts it is noticed.
        testWidgets('a loading announcement inside the '
            '${material ? 'Material' : 'Pure'} button merges into its node', (tester) async {
          final handle = tester.ensureSemantics();
          final controller = MenuController();

          await tester.pumpWidget(
            buildTestApp(
              buildMenu(
                controller,
                (toggle) => Stack(
                  children: [
                    if (material)
                      const TextButton(onPressed: null, child: Text('Account actions'))
                    else
                      const PureButton(
                        enabled: false,
                        semanticLabel: 'Account actions',
                        child: SizedBox(width: 160, height: 40),
                      ),
                    Semantics(
                      liveRegion: true,
                      label: 'Account actions, loading',
                      child: const SizedBox.square(dimension: 1),
                    ),
                  ],
                ),
              ),
            ),
          );

          final buttons = collectSemanticsNodes(
            semanticsRootOf(tester),
            (node) => node.getSemanticsData().flagsCollection.isButton,
          );
          expect(buttons, hasLength(1));
          final data = buttons.single.getSemanticsData();
          expect(data.label.split('\n'), unorderedEquals(['Account actions', 'Account actions, loading']));
          expect(data.flagsCollection.isExpanded, Tristate.isFalse);
          expect(data.flagsCollection.isLiveRegion, isTrue);
          handle.dispose();
        });
      }

      testWidgets('a non-interactive child is not exposed as a button', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          buildTestApp(
            PureMenu<String>(
              controller: MenuController(),
              openOnTap: false,
              child: const Text('Avatar'),
              overlayBuilder: (context, info) => const SizedBox.shrink(),
            ),
          ),
        );

        final data = tester.getSemantics(find.text('Avatar')).getSemanticsData();
        expect(data.flagsCollection.isButton, isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);

        handle.dispose();
      });
    });

    testWidgets('menu opens and closes semantics', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(buildPureMenu()));

      // Initially closed
      expect(find.text('Show Menu'), findsOneWidget);
      expect(find.text('Item 1'), findsNothing);

      // Tap to open
      await tester.tap(find.text('Show Menu'));
      await tester.pumpAndSettle();

      // Verify menu is open
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('Item 2'), findsOneWidget);
      expect(find.text('Disabled Item'), findsOneWidget);

      // Tap outside to close
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Verify menu is closed
      expect(find.text('Item 1'), findsNothing);

      handle.dispose();
    });

    testWidgets('menu item semantics', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(buildPureMenu()));

      // Open menu
      await tester.tap(find.text('Show Menu'));
      await tester.pumpAndSettle();

      // Find menu items and check their semantics
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('Item 2'), findsOneWidget);
      expect(find.text('Disabled Item'), findsOneWidget);

      final items = [
        tester.getSemantics(find.text('Item 1')),
        tester.getSemantics(find.text('Item 2')),
        tester.getSemantics(find.text('Disabled Item')),
      ];
      for (final item in items) {
        expect(item.getSemanticsData().role, SemanticsRole.menuItem);
      }

      SemanticsNode? ancestor = items.first.parent;
      var hasMenuAncestor = false;
      while (ancestor != null) {
        if (ancestor.getSemanticsData().role == SemanticsRole.menu) {
          hasMenuAncestor = true;
          break;
        }
        ancestor = ancestor.parent;
      }
      expect(hasMenuAncestor, isTrue);

      handle.dispose();
    });

    testWidgets('checkbox and radio items expose checked menu roles', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuCheckboxItem<String>(
                  value: 'notifications',
                  checked: true,
                  onChanged: _ignoreBool,
                  child: Text('Notifications'),
                ),
                PureMenuRadioGroup<String>(
                  value: 'compact',
                  onChanged: _ignoreString,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PureMenuRadioItem<String>(value: 'compact', child: Text('Compact')),
                      PureMenuRadioItem<String>(value: 'comfortable', child: Text('Comfortable')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final checkbox = tester.getSemantics(find.text('Notifications')).getSemanticsData();
      final selectedRadio = tester.getSemantics(find.text('Compact')).getSemanticsData();
      final unselectedRadio = tester.getSemantics(find.text('Comfortable')).getSemanticsData();

      expect(checkbox.role, SemanticsRole.menuItemCheckbox);
      expect(checkbox.flagsCollection.isChecked, CheckedState.isTrue);
      expect(selectedRadio.role, SemanticsRole.menuItemRadio);
      expect(selectedRadio.flagsCollection.isChecked, CheckedState.isTrue);
      expect(selectedRadio.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(unselectedRadio.role, SemanticsRole.menuItemRadio);
      expect(unselectedRadio.flagsCollection.isChecked, CheckedState.isFalse);
      expect(unselectedRadio.flagsCollection.isInMutuallyExclusiveGroup, isTrue);

      handle.dispose();
    });

    testWidgets('submenu trigger has one named expandable menu-item node', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();
      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const PureMenuSubmenu<String>(
              semanticLabel: 'More options',
              overlayBuilder: _emptySubmenu,
              child: Text('More'),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final data = tester.getSemantics(find.text('More')).getSemanticsData();
      expect(data.role, SemanticsRole.menuItem);
      expect(data.label, 'More options');
      expect(data.flagsCollection.isExpanded, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      handle.dispose();
    });

    testWidgets('menu role stays valid while item semantics are faded out', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: MenuController(),
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const FadeTransition(
              opacity: AlwaysStoppedAnimation<double>(0),
              child: PureMenuItem<String>(value: 'item', child: Text('Item')),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('submenu role stays valid while item semantics are faded out', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: MenuController(),
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              overlayBuilder: (context, info) => const FadeTransition(
                opacity: AlwaysStoppedAnimation<double>(0),
                child: PureMenuItem<String>(value: 'item', child: Text('Item')),
              ),
              child: const Text('More'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('disabled menu item semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuItem(value: 'enabled', child: Text('Enabled Item')),
                PureMenuItem(value: 'disabled', enabled: false, child: Text('Disabled Item')),
                PureMenuItem(value: 'inert', closeOnActivate: false, child: Text('No action')),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final enabledData = tester.getSemantics(find.text('Enabled Item')).getSemanticsData();
      expect(enabledData.flagsCollection.isEnabled, Tristate.isTrue);
      expect(enabledData.hasAction(SemanticsAction.tap), isTrue);

      final disabledData = tester.getSemantics(find.text('Disabled Item')).getSemanticsData();
      expect(disabledData.flagsCollection.isEnabled, Tristate.isFalse);
      expect(disabledData.hasAction(SemanticsAction.tap), isFalse);

      final inert = tester.getSemantics(find.text('No action')).getSemanticsData();
      expect(inert.flagsCollection.isEnabled, Tristate.isFalse);
      expect(inert.hasAction(SemanticsAction.tap), isFalse);

      handle.dispose();
    });

    testWidgets('menu item selection semantics', (tester) async {
      final handle = tester.ensureSemantics();
      bool itemPressed = false;
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            onSelected: (v) {
              if (v == 'selectable') {
                itemPressed = true;
              }
            },
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [PureMenuItem(value: 'selectable', child: Text('Selectable Item'))],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Tap the item
      await tester.tap(find.text('Selectable Item'));
      await tester.pump();

      // Verify callback was called
      expect(itemPressed, isTrue);

      handle.dispose();
    });

    testWidgets('menu focus management semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNode = FocusNode();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            triggerFocusNode: focusNode,
            builder: (context, state, child) => const Text('Focusable Menu'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [PureMenuItem(value: 'v', child: Text('Item'))],
            ),
          ),
        ),
      );

      // Request focus
      focusNode.requestFocus();
      await tester.pump();

      // Verify focus
      expect(focusNode.hasFocus, isTrue);

      focusNode.dispose();
      handle.dispose();
    });

    testWidgets('keyboard navigation semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Menu trigger'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuItem<String>(value: 'item1', child: Text('Item 1')),
                PureMenuItem<String>(value: 'item2', child: Text('Item 2')),
              ],
            ),
          ),
        ),
      );

      // Open the menu
      controller.open();
      await tester.pumpAndSettle();

      // Verify menu items have keyboard semantics
      final item1Semantics = tester.getSemantics(find.text('Item 1'));
      expect(item1Semantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      final item2Semantics = tester.getSemantics(find.text('Item 2'));
      expect(item2Semantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      // Verify trigger has keyboard semantics
      final triggerSemantics = tester.getSemantics(find.text('Menu trigger'));
      expect(triggerSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      handle.dispose();
    });

    testWidgets('hover semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await tester.pump();

      await tester.pumpWidget(buildTestApp(buildPureMenu()));

      // Hover over trigger
      await mouse.moveTo(tester.getCenter(find.text('Show Menu')));
      await tester.pump();

      // Verify trigger responds to hover
      expect(find.text('Show Menu'), findsOneWidget);

      await mouse.removePointer();
      handle.dispose();
    });

    testWidgets('menu with semantic labels', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Labeled Menu'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [PureMenuItem(value: 'save', semanticLabel: 'Save document', child: Text('Save'))],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Labeled Menu'));
      await tester.pumpAndSettle();

      final saveData = tester.getSemantics(find.text('Save')).getSemanticsData();
      expect(saveData.label, contains('Save document'));
      expect(saveData.hasAction(SemanticsAction.tap), isTrue);

      handle.dispose();
    });

    testWidgets('controller changes update trigger expanded semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Menu trigger'),
            overlayBuilder: (context, info) => const SizedBox.shrink(),
          ),
        ),
      );

      var data = tester.getSemantics(find.text('Menu trigger')).getSemanticsData();
      expect(data.flagsCollection.isExpanded, Tristate.isFalse);

      controller.open();
      await tester.pumpAndSettle();

      data = tester.getSemantics(find.text('Menu trigger')).getSemanticsData();
      expect(data.flagsCollection.isExpanded, Tristate.isTrue);

      controller.close();
      await tester.pumpAndSettle();

      data = tester.getSemantics(find.text('Menu trigger')).getSemanticsData();
      expect(data.flagsCollection.isExpanded, Tristate.isFalse);

      handle.dispose();
    });

    testWidgets('complex menu structure semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();

      await tester.pumpWidget(
        buildTestApp(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('File'),
            overlayBuilder: (context, info) => Container(
              width: 150,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PureMenuItem(value: 'new', child: Text('New')),
                  PureMenuItem(value: 'open', child: Text('Open')),
                  Divider(height: 1),
                  PureMenuItem(value: 'save', child: Text('Save')),
                  PureMenuItem(value: 'saveAs', child: Text('Save As...')),
                  Divider(height: 1),
                  PureMenuItem(value: 'exit', child: Text('Exit')),
                ],
              ),
            ),
          ),
        ),
      );

      // Open menu
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();

      // Verify all items are accessible
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Save As...'), findsOneWidget);
      expect(find.text('Exit'), findsOneWidget);

      handle.dispose();
    });
  });
}

Widget _emptySubmenu(BuildContext context, RawMenuOverlayInfo info) => const SizedBox.shrink();
