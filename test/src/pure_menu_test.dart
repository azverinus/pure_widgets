import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../helpers/focus_request_counter.dart';
import '../test_helpers.dart';
import 'helpers/builder_state_scope.dart';

extension _PureMenuTester on WidgetTester {
  Future<void> pressEsc() async {
    await sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpAndSettle();
  }

  Future<void> tapOutsideMenu() async {
    await tapAt(const Offset(10, 10));
    await pump();
  }
}

void main() {
  group('PureMenu', () {
    group('Basic Functionality', () {
      PureMenu<String> buildBasicMenu(MenuController controller) => PureMenu<String>(
        controller: controller,
        builder: (context, state, child) => const Text('child'),
        overlayBuilder: (context, info) => const Column(
          mainAxisSize: MainAxisSize.min,
          children: [PureMenuItem<String>(value: 'menu', child: Text('Menu Content'))],
        ),
      );

      testWidgets('Renders child widget', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(buildBasicMenu(controller));

        expect(find.text('child'), findsOneWidget);
        expect(find.text('Menu Content'), findsNothing);
      });

      testWidgets('Renders menu content when open', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(buildBasicMenu(controller));
        controller.open();
        await tester.pump();

        expect(find.text('child'), findsOneWidget);
        expect(find.text('Menu Content'), findsOneWidget);
      });

      testWidgets('Opens when controller.show() is called', (tester) async {
        final controller = MenuController();

        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                PureButton(onPressed: () => controller.open(), child: const Text('Open Menu')),
                PureMenu<String>(
                  controller: controller,
                  builder: (context, state, child) => const Text('child'),
                  overlayBuilder: (context, info) => const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [PureMenuItem<String>(value: 'menu', child: Text('Menu Content'))],
                  ),
                ),
              ],
            ),
          ),
        );

        expect(find.text('Menu Content'), findsNothing);
        await tester.tap(find.text('Open Menu'));
        await tester.pumpAndSettle();
        expect(find.text('Menu Content'), findsOneWidget);
      });

      testWidgets('Places menu according to menuAlignment parameter', (tester) async {
        final controller = MenuController();
        const trigger = Key('trigger');
        const menu = Key('menu');
        await tester.pumpMaterialWidget(
          Center(
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => Container(
                key: trigger,
                width: 100,
                height: 40,
                color: Colors.blue,
                child: const Center(child: Text('child')),
              ),
              overlayBuilder: (context, info) => const Column(
                key: menu,
                mainAxisSize: MainAxisSize.min,
                children: [
                  PureMenuItem<String>(
                    value: 'menu',
                    child: SizedBox(width: 200, height: 100, child: Center(child: Text('Menu Content'))),
                  ),
                ],
              ),
            ),
          ),
        );

        controller.open();

        await tester.pump();
        expect(find.byKey(menu), findsOneWidget);

        // Get the positions of the trigger and menu
        final triggerBottomLeft = tester.getBottomLeft(find.byKey(trigger));
        final menuTopLeft = tester.getTopLeft(find.byKey(menu));

        // Menu should be positioned below the trigger (or above if near bottom)
        expect(menuTopLeft.dy, triggerBottomLeft.dy);

        // Get the positions of the trigger and menu
        final triggerLeft = tester.getTopLeft(find.byKey(trigger));
        final menuLeft = tester.getTopLeft(find.byKey(menu));

        // Menu should be left-aligned with trigger (current behavior)
        expect(menuLeft.dx, triggerLeft.dx);
      });

      testStateScopeBuilder<PureMenuState>(
        'builder\'s context contains PureStateScope',
        (builder) => PureMenu<String>(
          controller: MenuController(),
          builder: builder,
          overlayBuilder: (context, info) => const SizedBox(),
        ),
      );
    });

    group('State Management', () {
      testWidgets('calls onMenuClose when Escape key pressed', (tester) async {
        bool onMenuCloseCalled = false;

        final controller = MenuController();
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) => PureMenu<String>(
              onClose: () => onMenuCloseCalled = true,
              controller: controller,
              builder: (context, state, child) => const Text('child'),
              overlayBuilder: (context, info) => const Column(
                mainAxisSize: MainAxisSize.min,
                children: [PureMenuItem<String>(value: 'menu', child: Text('Menu Content'))],
              ),
            ),
          ),
        );
        controller.open();

        await tester.pumpAndSettle();
        expect(find.text('Menu Content'), findsOneWidget);

        await tester.pressEsc();
        await tester.pumpAndSettle();
        expect(onMenuCloseCalled, true);
      });

      testWidgets('calls onMenuClose when menu item is selected (default behavior)', (tester) async {
        bool onMenuCloseCalled = false;
        final controller = MenuController();
        String? selectedValue;

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            onClose: () => onMenuCloseCalled = true,
            onSelected: (value) => selectedValue = value,
            builder: (context, state, child) => const Text('Menu trigger'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuItem<String>(value: 'item1', child: Text('Item 1')),
                PureMenuItem<String>(value: 'item2', child: Text('Item 2')),
              ],
            ),
          ),
        );

        // Open menu
        controller.open();
        await tester.pumpAndSettle();

        expect(find.text('Item 1'), findsOneWidget);
        expect(onMenuCloseCalled, false);

        // Select an item - should close menu by default
        await tester.tap(find.text('Item 1'));
        await tester.pumpAndSettle();

        expect(onMenuCloseCalled, true);
        expect(selectedValue, 'item1');
        expect(find.text('Item 1'), findsNothing); // Menu should be closed
      });
      testWidgets('keeps menu open when closeOnActivate is false on menu item', (tester) async {
        bool onMenuCloseCalled = false;
        final selections = <String>[];
        const menuKey = Key('menu');
        const item1Key = Key('item1');
        final controller = MenuController();

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            onSelected: selections.add,
            onClose: () => onMenuCloseCalled = true,
            overlayBuilder: (context, info) => Container(
              key: menuKey,
              constraints: const BoxConstraints(maxWidth: 100, maxHeight: 100),
              child: const PureMenuItem<String>(
                key: item1Key,
                value: 'item1',
                closeOnActivate: false,
                child: Text('Item 1'),
              ),
            ),
            builder: (context, state, child) => const Text('child'),
          ),
        );

        controller.open();

        await tester.pump();
        expect(find.byKey(menuKey), findsOneWidget);

        await tester.tap(find.text('Item 1'));
        await tester.pumpAndSettle();

        expect(selections, ['item1']);
        // Menu should still be open since closeOnActivate is false
        expect(onMenuCloseCalled, false);
        expect(find.byKey(menuKey), findsOneWidget);
      });
    });
    group('Keyboard Interaction', () {
      testWidgets('Traps focus within menu when opens', (tester) async {
        // Remove unused variables
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          Center(
            child: PureMenu<String>(
              controller: controller,
              overlayBuilder: (context, info) => const Column(
                children: [
                  PureMenuItem<String>(value: 'item1', child: Text('Item 1')),
                  PureMenuItem<String>(value: 'item2', child: Text('Item 2')),
                ],
              ),
              builder: (context, state, child) => const Text('child'),
            ),
          ),
        );

        controller.open();

        await tester.pump();
        expect(find.text('Item 1'), findsOneWidget);
        expect(find.text('Item 2'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        // Menu items should still be visible after tab navigation
        expect(find.text('Item 1'), findsOneWidget);
        expect(find.text('Item 2'), findsOneWidget);
      });

      testWidgets('Home and End stay within the open menu', (tester) async {
        final controller = MenuController();
        final before = FocusNode(debugLabel: 'before menu');
        final after = FocusNode(debugLabel: 'after menu');
        addTearDown(before.dispose);
        addTearDown(after.dispose);
        var firstFocused = false;
        var lastFocused = false;

        await tester.pumpMaterialWidget(
          Column(
            children: [
              Focus(focusNode: before, child: const SizedBox(height: 20)),
              PureMenu<String>(
                controller: controller,
                builder: (context, state, child) => const Text('Open'),
                overlayBuilder: (context, info) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PureMenuItem<String>(
                      value: 'first',
                      builder: (context, state, child) {
                        firstFocused = state.isFocused;
                        return child!;
                      },
                      child: const Text('First'),
                    ),
                    const PureMenuItem<String>(value: 'middle', child: Text('Middle')),
                    PureMenuItem<String>(
                      value: 'last',
                      builder: (context, state, child) {
                        lastFocused = state.isFocused;
                        return child!;
                      },
                      child: const Text('Last'),
                    ),
                  ],
                ),
              ),
              Focus(focusNode: after, child: const SizedBox(height: 20)),
            ],
          ),
        );

        controller.open();
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(firstFocused, isTrue);
        expect(before.hasFocus, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(lastFocused, isTrue);
        expect(after.hasFocus, isFalse);
      });

      group('Home and End with a scrolling item list', () {
        const itemCount = 30;
        const viewportKey = Key('items viewport');
        late MenuController controller;
        late ScrollController scrollController;
        late List<bool> focusStates;

        setUp(() {
          controller = MenuController();
          scrollController = ScrollController();
          focusStates = List<bool>.filled(itemCount, false);
        });

        tearDown(() => scrollController.dispose());

        Future<void> openScrollingMenu(WidgetTester tester) async {
          await tester.pumpMaterialWidget(
            PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => SizedBox(
                key: viewportKey,
                height: 120,
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    children: List.generate(
                      itemCount,
                      (index) => PureMenuItem<String>(
                        value: 'item$index',
                        builder: (context, state, child) {
                          focusStates[index] = state.isFocused;
                          return child!;
                        },
                        child: SizedBox(height: 40, child: Text('Item $index')),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          controller.open();
          await tester.pumpAndSettle();
        }

        bool isInViewport(WidgetTester tester, int index) {
          final viewport = tester.getRect(find.byKey(viewportKey));
          final item = tester.getRect(find.widgetWithText(PureMenuItem<String>, 'Item $index'));
          return item.top >= viewport.top && item.bottom <= viewport.bottom;
        }

        testWidgets('End focuses the last item and scrolls it into view', (tester) async {
          await openScrollingMenu(tester);
          expect(isInViewport(tester, itemCount - 1), isFalse);

          await tester.sendKeyEvent(LogicalKeyboardKey.end);
          await tester.pumpAndSettle();

          expect(focusStates.indexWhere((focused) => focused), itemCount - 1);
          expect(isInViewport(tester, itemCount - 1), isTrue);
        });

        testWidgets('Home focuses the first item and scrolls it into view', (tester) async {
          await openScrollingMenu(tester);
          scrollController.jumpTo(scrollController.position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(isInViewport(tester, 0), isFalse);

          await tester.sendKeyEvent(LogicalKeyboardKey.home);
          await tester.pumpAndSettle();

          expect(focusStates.indexWhere((focused) => focused), 0);
          expect(isInViewport(tester, 0), isTrue);
        });
      });
    });

    group('Structured items and submenus', () {
      testWidgets('checkbox and radio items update controlled values', (tester) async {
        final controller = MenuController();
        bool? checkboxValue;
        String? radioValue;

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuCheckboxItem<String>(
                  value: 'notifications',
                  checked: false,
                  closeOnActivate: false,
                  onChanged: (value) => checkboxValue = value,
                  child: const Text('Notifications'),
                ),
                PureMenuRadioGroup<String>(
                  value: 'compact',
                  onChanged: (value) => radioValue = value,
                  child: const PureMenuRadioItem<String>(
                    value: 'comfortable',
                    closeOnActivate: false,
                    child: Text('Comfortable'),
                  ),
                ),
              ],
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Notifications'));
        await tester.tap(find.text('Comfortable'));

        expect(checkboxValue, isTrue);
        expect(radioValue, 'comfortable');
        expect(controller.isOpen, isTrue);
      });

      testWidgets('hover opens a submenu only after its delay', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const PureMenuSubmenu<String>(
              overlayBuilder: _submenuContent,
              child: SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('More')));
        await tester.pump(const Duration(milliseconds: 99));
        expect(find.text('Child item'), findsNothing);

        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump();
        expect(find.text('Child item'), findsOneWidget);
      });

      testWidgets('moving within a submenu trigger does not restart its delay', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const PureMenuSubmenu<String>(
              overlayBuilder: _submenuContent,
              child: SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        final triggerCenter = tester.getCenter(find.text('More'));
        await mouse.moveTo(triggerCenter);

        for (var move = 1; move <= 4; move++) {
          await tester.pump(const Duration(milliseconds: 20));
          await mouse.moveTo(triggerCenter + Offset(move.toDouble(), 0));
          expect(find.text('Child item'), findsNothing);
        }
        await tester.pump(const Duration(milliseconds: 19));
        expect(find.text('Child item'), findsNothing);

        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump();
        expect(find.text('Child item'), findsOneWidget);
      });

      testWidgets('keyboard opens, closes, and restores submenu focus', (tester) async {
        final controller = MenuController();
        final submenuFocus = FocusNode();
        addTearDown(submenuFocus.dispose);

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              focusNode: submenuFocus,
              overlayBuilder: _submenuContent,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        submenuFocus.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsNothing);
        expect(find.text('More'), findsOneWidget);
        expect(submenuFocus.hasFocus, isTrue);
      });

      testWidgets('a submenu without onCloseRequested hides at once', (tester) async {
        final controller = MenuController();
        final submenuController = MenuController();
        var closes = 0;
        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              controller: submenuController,
              onClose: () => closes++,
              overlayBuilder: _submenuContent,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        submenuController.open();
        await tester.pump();
        expect(find.text('Child item'), findsOneWidget);

        submenuController.close();
        expect(submenuController.isOpen, isFalse);
        expect(closes, 1);
        await tester.pump();
        expect(find.text('Child item'), findsNothing);
      });

      testWidgets('onCloseRequested holds the submenu until hideOverlay', (tester) async {
        final controller = MenuController();
        final submenuController = MenuController();
        final submenuFocus = FocusNode();
        addTearDown(submenuFocus.dispose);
        final requests = <VoidCallback>[];
        var closes = 0;

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              controller: submenuController,
              focusNode: submenuFocus,
              onCloseRequested: requests.add,
              onClose: () => closes++,
              overlayBuilder: _submenuContent,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        submenuFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(requests, hasLength(1));
        expect(find.text('Child item'), findsOneWidget);
        expect(submenuController.isOpen, isTrue);
        expect(closes, 0);

        requests.single();
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsNothing);
        expect(submenuController.isOpen, isFalse);
        expect(closes, 1);
        expect(submenuFocus.hasFocus, isTrue);
        expect(controller.isOpen, isTrue);
      });

      testWidgets('opening a sibling requests the open submenu to close', (tester) async {
        final controller = MenuController();
        final first = MenuController();
        final requests = <VoidCallback>[];

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuSubmenu<String>(
                  controller: first,
                  onCloseRequested: requests.add,
                  overlayBuilder: _submenuContent,
                  child: const SizedBox(width: 120, height: 40, child: Text('First')),
                ),
                PureMenuSubmenu<String>(
                  child: const SizedBox(width: 120, height: 40, child: Text('Second')),
                  overlayBuilder: (context, info) => const PureMenuItem<String>(
                    value: 'sibling',
                    child: SizedBox(height: 40, child: Text('Sibling item')),
                  ),
                ),
              ],
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        first.open();
        await tester.pump();
        expect(find.text('Child item'), findsOneWidget);

        await tester.tap(find.text('Second'));
        await tester.pump();
        expect(requests, isNotEmpty);
        expect(find.text('Sibling item'), findsOneWidget);
        expect(find.text('Child item'), findsOneWidget);

        requests.first();
        await tester.pump();
        expect(find.text('Child item'), findsNothing);
        expect(find.text('Sibling item'), findsOneWidget);
      });

      testWidgets('a delayed root close also asks its submenu, then hides it', (tester) async {
        final controller = MenuController();
        final submenuController = MenuController();
        final rootRequests = <VoidCallback>[];
        final submenuRequests = <VoidCallback>[];

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            onCloseRequested: rootRequests.add,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              controller: submenuController,
              onCloseRequested: submenuRequests.add,
              overlayBuilder: _submenuContent,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        submenuController.open();
        await tester.pump();

        controller.close();
        await tester.pump();
        expect(rootRequests, hasLength(1));
        expect(submenuRequests, hasLength(1));
        expect(find.text('Child item'), findsOneWidget);

        rootRequests.single();
        await tester.pump();
        expect(find.text('More'), findsNothing);
        expect(find.text('Child item'), findsNothing);
        expect(submenuController.isOpen, isFalse);
      });

      testWidgets('a submenu already hidden with its root gets no close hook', (tester) async {
        final controller = MenuController();
        final submenuController = MenuController();
        var submenuRequests = 0;

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              controller: submenuController,
              onCloseRequested: (hideOverlay) {
                submenuRequests++;
                hideOverlay();
              },
              overlayBuilder: _submenuContent,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        submenuController.open();
        await tester.pump();

        // A resize closes the menus during a build, so Flutter defers every
        // close request to after the frame. The root's runs first and hides
        // the submenu with it.
        tester.view.physicalSize = tester.view.physicalSize * 1.1;
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpAndSettle();

        expect(controller.isOpen, isFalse);
        expect(submenuController.isOpen, isFalse);
        expect(submenuRequests, 0);
      });

      testWidgets('onOpenRequested can defer showing a submenu', (tester) async {
        final controller = MenuController();
        final submenuController = MenuController();
        final requests = <VoidCallback>[];
        var opens = 0;

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              controller: submenuController,
              onOpenRequested: (position, showOverlay) => requests.add(showOverlay),
              onOpen: () => opens++,
              overlayBuilder: _submenuContent,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        expect(requests, hasLength(1));
        expect(find.text('Child item'), findsNothing);
        expect(submenuController.isOpen, isFalse);
        expect(opens, 0);

        requests.single();
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsOneWidget);
        expect(submenuController.isOpen, isTrue);
        expect(opens, 1);
      });

      testWidgets('submenu direction handoff follows RTL', (tester) async {
        final controller = MenuController();
        final submenuFocus = FocusNode();
        addTearDown(submenuFocus.dispose);

        await tester.pumpMaterialWidget(
          Directionality(
            textDirection: TextDirection.rtl,
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => PureMenuSubmenu<String>(
                focusNode: submenuFocus,
                overlayBuilder: _submenuContent,
                child: const SizedBox(width: 120, height: 40, child: Text('More')),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        submenuFocus.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsNothing);
        expect(submenuFocus.hasFocus, isTrue);
      });

      testWidgets('activating a nested item closes the root menu', (tester) async {
        final controller = MenuController();
        String? selected;
        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            onSelected: (value) => selected = value,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => const PureMenuSubmenu<String>(
              overlayBuilder: _submenuContent,
              child: SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Child item'));
        await tester.pumpAndSettle();

        expect(selected, 'child');
        expect(controller.isOpen, isFalse);
        expect(find.text('More'), findsNothing);
      });

      testWidgets('submenus can recurse with keyboard handoff', (tester) async {
        final controller = MenuController();
        final outerFocus = FocusNode();
        final innerFocus = FocusNode();
        addTearDown(outerFocus.dispose);
        addTearDown(innerFocus.dispose);

        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: controller,
            builder: (context, state, child) => const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              focusNode: outerFocus,
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
              overlayBuilder: (context, info) => PureMenuSubmenu<String>(
                focusNode: innerFocus,
                child: const SizedBox(width: 120, height: 40, child: Text('Even more')),
                overlayBuilder: (context, info) => const PureMenuItem<String>(
                  value: 'grandchild',
                  child: SizedBox(height: 40, child: Text('Grandchild item')),
                ),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        outerFocus.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Even more'), findsOneWidget);
        expect(innerFocus.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Grandchild item'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Grandchild item'), findsNothing);
        expect(find.text('Even more'), findsOneWidget);
        expect(innerFocus.hasFocus, isTrue);
      });
    });

    group('openOnTap: false', () {
      Widget menu({
        required MenuController controller,
        bool openOnTap = false,
        Widget child = const Text('Trigger'),
        ValueWidgetBuilder<PureMenuState>? builder,
        FocusNode? triggerFocusNode,
        ValueChanged<String>? onSelected,
      }) => PureMenu<String>(
        controller: controller,
        openOnTap: openOnTap,
        triggerFocusNode: triggerFocusNode,
        onSelected: onSelected,
        builder: builder,
        overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'item', child: Text('Item')),
        child: builder == null ? child : null,
      );

      PureButton ownButton(MenuController controller, {FocusNode? focusNode}) => PureButton(
        focusNode: focusNode,
        onPressed: () => controller.isOpen ? controller.close() : controller.open(),
        child: const Text('Trigger'),
      );

      testWidgets('tapping the child does not open the menu', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(menu(controller: controller));

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();

        expect(controller.isOpen, isFalse);
        expect(find.text('Item'), findsNothing);
      });

      testWidgets('the controller opens the menu and items select and close', (tester) async {
        final controller = MenuController();
        final selected = <String>[];
        await tester.pumpMaterialWidget(menu(controller: controller, onSelected: selected.add));

        controller.open();
        await tester.pumpAndSettle();
        expect(find.text('Item'), findsOneWidget);

        await tester.tap(find.text('Item'));
        await tester.pumpAndSettle();

        expect(selected, ['item']);
        expect(controller.isOpen, isFalse);
        expect(find.text('Item'), findsNothing);
      });

      testWidgets('the menu draws no trigger button of its own', (tester) async {
        final controller = MenuController();
        final trigger = find.descendant(of: find.byType(PureMenu<String>), matching: find.byType(PureButton));

        await tester.pumpMaterialWidget(menu(controller: controller));
        expect(trigger, findsNothing);

        await tester.pumpMaterialWidget(menu(controller: controller, openOnTap: true));
        expect(trigger, findsOneWidget);
      });

      testWidgets('Enter and Space on the focused child do not open the menu', (tester) async {
        final controller = MenuController();
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpMaterialWidget(
          menu(
            controller: controller,
            child: Focus(focusNode: node, child: const Text('Trigger')),
          ),
        );

        node.requestFocus();
        await tester.pump();

        for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(controller.isOpen, isFalse, reason: '$key opened the menu');
          expect(find.text('Item'), findsNothing);
        }
      });

      testWidgets('adds no focus stop of its own', (tester) async {
        final before = FocusNode();
        final menuNode = FocusNode();
        final after = FocusNode();
        addTearDown(before.dispose);
        addTearDown(menuNode.dispose);
        addTearDown(after.dispose);
        final controller = MenuController();

        Widget row({required bool openOnTap}) => Column(
          children: [
            PureButton(focusNode: before, onPressed: () {}, child: const Text('Before')),
            menu(controller: controller, openOnTap: openOnTap, triggerFocusNode: menuNode),
            PureButton(focusNode: after, onPressed: () {}, child: const Text('After')),
          ],
        );

        await tester.pumpMaterialWidget(row(openOnTap: false));
        before.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(after.hasPrimaryFocus, isTrue);

        await tester.pumpMaterialWidget(row(openOnTap: true));
        before.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(menuNode.hasPrimaryFocus, isTrue);
      });

      testWidgets('the caller\'s control toggles the menu', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(menu(controller: controller, child: ownButton(controller)));

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isTrue);
        expect(find.text('Item'), findsOneWidget);

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
        expect(find.text('Item'), findsNothing);
      });

      final closers = <String, Future<void> Function(WidgetTester, MenuController)>{
        'Escape': (tester, _) => tester.pressEsc(),
        'selecting an item': (tester, _) async {
          await tester.tap(find.text('Item'));
          await tester.pumpAndSettle();
        },
        'tapping outside the menu': (tester, _) async {
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
        },
        'controller.close()': (tester, controller) async {
          controller.close();
          await tester.pumpAndSettle();
        },
      };

      for (final MapEntry(key: closer, value: close) in closers.entries) {
        testWidgets('closing with $closer returns focus to the triggerFocusNode on the '
            'caller\'s control', (tester) async {
          final controller = MenuController();
          final node = FocusNode();
          addTearDown(node.dispose);
          await tester.pumpMaterialWidget(
            Center(
              child: menu(
                controller: controller,
                triggerFocusNode: node,
                child: ownButton(controller, focusNode: node),
              ),
            ),
          );

          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          expect(find.text('Item'), findsOneWidget);
          expect(node.hasPrimaryFocus, isFalse);

          await close(tester, controller);

          expect(controller.isOpen, isFalse);
          expect(find.text('Item'), findsNothing);
          expect(node.hasPrimaryFocus, isTrue);
        });
      }

      testWidgets('the builder sees whether the menu is open', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          menu(controller: controller, builder: (context, state, child) => Text(state.isOpen ? 'open' : 'closed')),
        );
        expect(find.text('closed'), findsOneWidget);

        controller.open();
        await tester.pumpAndSettle();
        expect(find.text('open'), findsOneWidget);

        controller.close();
        await tester.pumpAndSettle();
        expect(find.text('closed'), findsOneWidget);
      });

      testWidgets('the default still opens the menu when the child is tapped', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(menu(controller: controller, openOnTap: true));

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();

        expect(controller.isOpen, isTrue);
        expect(find.text('Item'), findsOneWidget);
      });

      testWidgets('asserts when semanticLabel is set', (tester) async {
        expect(
          () => PureMenu<String>(
            controller: MenuController(),
            openOnTap: false,
            semanticLabel: 'Actions',
            child: const Text('Trigger'),
            overlayBuilder: (context, info) => const SizedBox.shrink(),
          ),
          throwsA(isA<AssertionError>().having((error) => error.message, 'message', contains('semanticLabel'))),
        );
      });
    });
    group('focus on close', () {
      // Counting requests tells a deliberate restore from focus that merely
      // landed on the trigger, which also happens as the menu opens.
      late FocusRequestCounter trigger;
      late MenuController controller;

      setUp(() {
        trigger = FocusRequestCounter(debugLabel: 'trigger');
        addTearDown(trigger.dispose);
        controller = MenuController();
      });

      Widget app({FocusNode? field, ValueChanged<VoidCallback>? onCloseRequested, ValueChanged<String>? onSelected}) =>
          Column(
            children: [
              if (field != null)
                SizedBox(
                  width: 200,
                  child: TextField(key: const Key('field'), focusNode: field),
                ),
              const SizedBox(height: 200),
              PureMenu<String>(
                controller: controller,
                triggerFocusNode: trigger,
                consumeOutsideTaps: false,
                onSelected: onSelected,
                onCloseRequested: onCloseRequested == null ? null : (hide) => onCloseRequested(hide),
                child: const Text('Trigger'),
                overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'item', child: Text('Item')),
              ),
            ],
          );

      Future<int> openMenu(WidgetTester tester) async {
        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(find.text('Item'), findsOneWidget);
        expect(trigger.hasPrimaryFocus, isFalse, reason: 'opening moves focus into the panel');
        return trigger.requestCount;
      }

      testWidgets('Escape restores the trigger', (tester) async {
        await tester.pumpMaterialWidget(app());
        final before = await openMenu(tester);

        await tester.pressEsc();

        expect(find.text('Item'), findsNothing);
        expect(trigger.requestCount - before, 1);
        expect(trigger.hasPrimaryFocus, isTrue);
      });

      testWidgets('selecting an item restores the trigger', (tester) async {
        final selected = <String>[];
        await tester.pumpMaterialWidget(app(onSelected: selected.add));
        final before = await openMenu(tester);

        await tester.tap(find.text('Item'));
        await tester.pumpAndSettle();

        expect(selected, ['item']);
        expect(find.text('Item'), findsNothing);
        expect(trigger.requestCount - before, 1);
        expect(trigger.hasPrimaryFocus, isTrue);
      });

      testWidgets('a deferred close after focus moved elsewhere keeps it', (tester) async {
        final field = FocusNode(debugLabel: 'field');
        addTearDown(field.dispose);
        VoidCallback? finishClose;
        await tester.pumpMaterialWidget(
          // Mirrors an exit animation that hides the panel later.
          app(field: field, onCloseRequested: (hide) => finishClose = hide),
        );
        final before = await openMenu(tester);

        await tester.tap(find.byKey(const Key('field')));
        await tester.pump();
        expect(field.hasPrimaryFocus, isTrue);
        finishClose!();
        await tester.pumpAndSettle();

        expect(find.text('Item'), findsNothing);
        expect(trigger.requestCount - before, 0);
        expect(field.hasPrimaryFocus, isTrue);
      });

      testWidgets('closing and reopening in one event does not restore', (tester) async {
        // Only a root menu asks for its trigger as it opens, so a nested one
        // shows whether the restore queued by the close stands down.
        final parent = MenuController();
        await tester.pumpMaterialWidget(
          PureMenu<String>(
            controller: parent,
            child: const Text('Parent trigger'),
            overlayBuilder: (context, info) => PureMenu<String>(
              controller: controller,
              triggerFocusNode: trigger,
              child: const Text('Trigger'),
              overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'item', child: Text('Item')),
            ),
          ),
        );
        parent.open();
        await tester.pumpAndSettle();
        final before = await openMenu(tester);

        controller
          ..close()
          ..open();
        await tester.pumpAndSettle();

        expect(controller.isOpen, isTrue);
        expect(find.text('Item'), findsOneWidget);
        expect(trigger.requestCount - before, 0);
        expect(trigger.hasPrimaryFocus, isFalse);
      });
    });

    group('Panel height', () {
      const triggerKey = Key('trigger');
      const panelKey = Key('panel');
      const sideOffset = 8.0;

      Widget tallPanel({int items = 30}) => SingleChildScrollView(
        key: panelKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < items; i++)
              PureMenuItem<String>(
                value: 'item $i',
                child: SizedBox(width: 120, height: 40, child: Text('Item $i')),
              ),
          ],
        ),
      );

      // A null [constrainToAvailableSpace] leaves the argument out so the
      // widget's own default applies.
      Widget buildPanelMenu(
        MenuController controller, {
        Alignment alignment = Alignment.topLeft,
        int items = 30,
        bool? constrainToAvailableSpace,
      }) {
        const positioning = OverlayPositionConfig(sideOffset: sideOffset);
        Widget builder(BuildContext context, PureMenuState state, Widget? _) =>
            const SizedBox(key: triggerKey, width: 120, height: 40);
        Widget overlayBuilder(BuildContext context, RawMenuOverlayInfo info) => tallPanel(items: items);

        return Align(
          alignment: alignment,
          child: constrainToAvailableSpace == null
              ? PureMenu<String>(
                  controller: controller,
                  positioning: positioning,
                  builder: builder,
                  overlayBuilder: overlayBuilder,
                )
              : PureMenu<String>(
                  controller: controller,
                  positioning: positioning,
                  constrainToAvailableSpace: constrainToAvailableSpace,
                  builder: builder,
                  overlayBuilder: overlayBuilder,
                ),
        );
      }

      double screenHeight(WidgetTester tester) => tester.view.physicalSize.height / tester.view.devicePixelRatio;

      Future<({Rect trigger, Rect panel})> openPanel(WidgetTester tester, MenuController controller) async {
        controller.open();
        await tester.pumpAndSettle();

        return (trigger: tester.getRect(find.byKey(triggerKey)), panel: tester.getRect(find.byKey(panelKey)));
      }

      testWidgets('fits a long menu below a trigger near the top', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(buildPanelMenu(controller, constrainToAvailableSpace: true));
        final (:trigger, :panel) = await openPanel(tester, controller);

        expect(panel.top, trigger.bottom + sideOffset);
        expect(panel.bottom, screenHeight(tester));
        expect(panel.overlaps(trigger), isFalse);
      });

      testWidgets('flips above and fits when the trigger is near the bottom', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          buildPanelMenu(controller, alignment: Alignment.bottomLeft, constrainToAvailableSpace: true),
        );
        final (:trigger, :panel) = await openPanel(tester, controller);

        expect(panel.bottom, trigger.top - sideOffset);
        expect(panel.top, 0);
        expect(panel.overlaps(trigger), isFalse);
      });

      testWidgets('lets a menu grow to the whole overlay by default', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(buildPanelMenu(controller));
        final (:trigger, :panel) = await openPanel(tester, controller);

        expect(panel.height, screenHeight(tester));
        expect(panel.overlaps(trigger), isTrue);
      });

      testWidgets('keeps a short menu at its natural height', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(buildPanelMenu(controller, alignment: Alignment.centerLeft, items: 3));
        final (:trigger, :panel) = await openPanel(tester, controller);

        expect(panel.top, trigger.bottom + sideOffset);
        expect(panel.height, 120);
      });
    });
  });

  group('PureMenuContent', () {
    testWidgets('Renders child widget(s)', (tester) async {
      await tester.pumpMaterialWidget(const Text('Menu Content'));

      expect(find.text('Menu Content'), findsOneWidget);
    });

    testWidgets('calls onMenuClose when clicking outside (if consumeOutsideTaps is true)', (tester) async {
      bool onMenuCloseCalled = false;

      final controller = MenuController();

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Stack(
            children: [
              Positioned(
                top: 10,
                left: 10,
                child: GestureDetector(
                  onTap: () {},
                  child: const SizedBox(width: 50, height: 50, child: ColoredBox(color: Colors.red)),
                ),
              ),
              Positioned(
                top: 100,
                left: 100,
                child: PureMenu<String>(
                  controller: controller,
                  onClose: () => onMenuCloseCalled = true,
                  overlayBuilder: (context, info) =>
                      const SizedBox(width: 100, height: 50, child: Center(child: Text('Menu Content'))),
                  builder: (context, state, child) => const Text('child'),
                ),
              ),
            ],
          ),
        ),
      );
      controller.open();

      await tester.pump();
      expect(find.text('Menu Content'), findsOneWidget);

      // Tap outside the menu
      await tester.tapOutsideMenu();
      expect(onMenuCloseCalled, true);
    });

    group('Audit Regression Tests (1.2.0)', () {
      testWidgets('hover-opened submenu: Escape returns focus to submenu trigger', (tester) async {
        final controller = MenuController();
        final submenuFocus = FocusNode(debugLabel: 'submenu');
        addTearDown(submenuFocus.dispose);

        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => PureMenuSubmenu<String>(
                focusNode: submenuFocus,
                overlayBuilder: _submenuContent,
                child: const SizedBox(width: 120, height: 30, child: Text('More')),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('More')));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsOneWidget);
        // Ours: hover focuses the trigger and a hover-opened panel leaves it
        // there (upstream clears it to the panel container).
        expect(submenuFocus.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsNothing);
        expect(submenuFocus.hasFocus, isTrue);
      });

      testWidgets('submenu closing with focus elsewhere does not steal focus', (tester) async {
        final controller = MenuController();
        final submenuFocus = FocusNode(debugLabel: 'submenu');
        final elsewhere = FocusNode(debugLabel: 'elsewhere');
        addTearDown(submenuFocus.dispose);
        addTearDown(elsewhere.dispose);

        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PureMenu<String>(
                  controller: controller,
                  builder: (context, state, child) => const Text('Open'),
                  overlayBuilder: (context, info) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PureMenuItem<String>(
                        value: 'a',
                        child: SizedBox(width: 120, height: 30, child: Text('A')),
                      ),
                      PureMenuSubmenu<String>(
                        focusNode: submenuFocus,
                        overlayBuilder: _submenuContent,
                        child: const SizedBox(width: 120, height: 30, child: Text('More')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 400),
                Focus(focusNode: elsewhere, child: const Text('Elsewhere')),
              ],
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('More')));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsOneWidget);

        elsewhere.requestFocus();
        await tester.pump();
        await mouse.moveTo(tester.getCenter(find.text('A')));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(find.text('Child item'), findsNothing);
        expect(elsewhere.hasFocus, isTrue);
      });

      testWidgets(
        'hovering from a submenu or its panel to a sibling item closes the submenu without focusing the submenu trigger',
        (tester) async {
          final controller = MenuController();
          final submenuFocus = FocusNode(debugLabel: 'submenu');
          addTearDown(submenuFocus.dispose);
          var siblingHovered = false;

          await tester.pumpMaterialWidget(
            Align(
              alignment: Alignment.topLeft,
              child: PureMenu<String>(
                controller: controller,
                builder: (context, state, child) => const Text('Open'),
                overlayBuilder: (context, info) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PureMenuItem<String>(
                      value: 'a',
                      builder: (context, state, child) {
                        siblingHovered = state.isHovered;
                        return child!;
                      },
                      child: const SizedBox(width: 120, height: 30, child: Text('A')),
                    ),
                    PureMenuSubmenu<String>(
                      focusNode: submenuFocus,
                      overlayBuilder: _submenuContent,
                      child: const SizedBox(width: 120, height: 30, child: Text('More')),
                    ),
                  ],
                ),
              ),
            ),
          );
          controller.open();
          await tester.pumpAndSettle();

          final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await mouse.addPointer(location: const Offset(700, 500));
          addTearDown(mouse.removePointer);

          // 1. Hover submenu trigger -> opens submenu -> move to sibling item 'A'.
          await mouse.moveTo(tester.getCenter(find.text('More')));
          await tester.pump(const Duration(milliseconds: 150));
          await tester.pumpAndSettle();
          expect(find.text('Child item'), findsOneWidget);

          await mouse.moveTo(tester.getCenter(find.text('A')));
          await tester.pump(const Duration(milliseconds: 150));
          await tester.pumpAndSettle();
          expect(find.text('Child item'), findsNothing);
          expect(siblingHovered, isTrue);
          expect(submenuFocus.hasFocus, isFalse);

          // 2. Hover submenu trigger -> enter submenu panel -> exit panel to 'A'.
          await mouse.moveTo(tester.getCenter(find.text('More')));
          await tester.pump(const Duration(milliseconds: 150));
          await tester.pumpAndSettle();
          expect(find.text('Child item'), findsOneWidget);

          await mouse.moveTo(tester.getCenter(find.text('Child item')));
          await tester.pump(const Duration(milliseconds: 150));
          expect(find.text('Child item'), findsOneWidget);

          await mouse.moveTo(tester.getCenter(find.text('A')));
          await tester.pump(const Duration(milliseconds: 150));
          await tester.pumpAndSettle();
          expect(find.text('Child item'), findsNothing);
          expect(siblingHovered, isTrue);
          expect(submenuFocus.hasFocus, isFalse);
        },
      );

      testWidgets('hovering a menu item clears keyboard focus on a sibling item', (tester) async {
        final controller = MenuController();
        var firstFocused = false;
        var secondHovered = false;

        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PureMenuItem<String>(
                    value: 'one',
                    builder: (context, state, child) {
                      firstFocused = state.isFocused;
                      return child!;
                    },
                    child: const SizedBox(width: 120, height: 30, child: Text('One')),
                  ),
                  PureMenuItem<String>(
                    value: 'two',
                    builder: (context, state, child) {
                      secondHovered = state.isFocused || state.isHovered;
                      return child!;
                    },
                    child: const SizedBox(width: 120, height: 30, child: Text('Two')),
                  ),
                ],
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(firstFocused, isTrue);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('Two')));
        await tester.pump();

        expect(firstFocused, isFalse);
        expect(secondHovered, isTrue);
      });

      testWidgets('a resting mouse does not clear keyboard focus while the items scroll', (tester) async {
        final controller = MenuController();
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        const panelKey = Key('panel');
        final focused = List<bool>.filled(5, false);

        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => SizedBox(
                key: panelKey,
                height: 60,
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    children: List.generate(
                      5,
                      (index) => PureMenuItem<String>(
                        value: 'item$index',
                        builder: (context, state, child) {
                          focused[index] = state.isFocused;
                          return child!;
                        },
                        child: SizedBox(width: 120, height: 30, child: Text('Item $index')),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: tester.getTopLeft(find.byKey(panelKey)) + const Offset(10, 15));
        await tester.pumpAndSettle();

        for (var press = 0; press < 3; press++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
        }

        expect(scrollController.offset, greaterThan(0));
        expect(focused.indexWhere((isFocused) => isFocused), 2);
      });

      testWidgets('a resting mouse neither clears focus nor opens a submenu row that '
          'scrolls under it', (tester) async {
        final controller = MenuController();
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        const panelKey = Key('panel');
        final focused = List<bool>.filled(5, false);
        await tester.pumpMaterialWidget(
          _scrollingMenuWithSubmenu(
            controller: controller,
            scrollController: scrollController,
            panelKey: panelKey,
            focused: focused,
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: tester.getTopLeft(find.byKey(panelKey)) + const Offset(10, 15));
        await tester.pumpAndSettle();

        for (var press = 0; press < 4; press++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
        }
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();

        expect(scrollController.offset, greaterThan(0));
        expect(focused.indexWhere((isFocused) => isFocused), 3);
        expect(find.text('Child item'), findsNothing);
      });

      testWidgets('moving the mouse onto a disabled submenu row keeps focus', (tester) async {
        final controller = MenuController();
        final focused = List<bool>.filled(5, false);
        await tester.pumpMaterialWidget(
          _scrollingMenuWithSubmenu(controller: controller, focused: focused, panelHeight: 150, submenuEnabled: false),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(focused.indexWhere((isFocused) => isFocused), 0);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        await mouse.moveTo(tester.getCenter(find.text('More')));
        await tester.pump(const Duration(milliseconds: 200));

        expect(focused.indexWhere((isFocused) => isFocused), 0);
      });

      testWidgets('a hover that does not move the pointer does not open a submenu', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          _scrollingMenuWithSubmenu(controller: controller, focused: List<bool>.filled(5, false), panelHeight: 150),
        );
        controller.open();
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        final resting = tester.getCenter(find.text('More'));
        await mouse.addPointer(location: resting);
        await tester.pump();

        await mouse.moveTo(resting);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();

        expect(find.text('Child item'), findsNothing);
      });

      testWidgets('Arrow Down and Up move through items and wrap', (tester) async {
        final controller = MenuController();
        final focused = <String>[];
        Widget item(String value) => PureMenuItem<String>(
          value: value,
          builder: (context, state, child) {
            if (state.isFocused && (focused.isEmpty || focused.last != value)) {
              focused.add(value);
            }
            return child!;
          },
          child: SizedBox(height: 30, width: 100, child: Text(value)),
        );

        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) =>
                  Column(mainAxisSize: MainAxisSize.min, children: [item('one'), item('two'), item('three')]),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(focused, ['one', 'two']);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        expect(focused.last, 'three');
      });

      testWidgets('closeOnClickOutside false keeps the menu open on outside tap', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              closeOnClickOutside: false,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => const PureMenuItem<String>(
                value: 'x',
                child: SizedBox(height: 30, width: 100, child: Text('X')),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(700, 500));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
      });

      testWidgets('onCloseRequested sees Escape, outside tap, and selection', (tester) async {
        final controller = MenuController();
        var requests = 0;
        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              onCloseRequested: (hide) {
                requests++;
                hide();
              },
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => const PureMenuItem<String>(
                value: 'x',
                child: SizedBox(height: 30, width: 100, child: Text('X')),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(requests, 1);

        controller.open();
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(700, 500));
        await tester.pumpAndSettle();
        expect(requests, 2);

        controller.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('X'));
        await tester.pumpAndSettle();
        expect(requests, 3);
        expect(controller.isOpen, isFalse);
      });

      testWidgets('submenu opens to the right of its trigger by default', (tester) async {
        final controller = MenuController();
        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => const PureMenuSubmenu<String>(
                overlayBuilder: _submenuContent,
                child: SizedBox(width: 120, height: 30, child: Text('More')),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        final trigger = tester.getRect(find.text('More'));
        final child = tester.getRect(find.text('Child item'));
        expect(child.left, greaterThanOrEqualTo(trigger.right));
      });

      testWidgets('onOpenRequested can defer showing the overlay', (tester) async {
        final controller = MenuController();
        VoidCallback? show;
        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.topLeft,
            child: PureMenu<String>(
              controller: controller,
              onOpenRequested: (position, showOverlay) => show = showOverlay,
              builder: (context, state, child) => const Text('Open'),
              overlayBuilder: (context, info) => const PureMenuItem<String>(
                value: 'x',
                child: SizedBox(height: 30, width: 100, child: Text('X')),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        expect(find.text('X'), findsNothing);
        show!();
        await tester.pumpAndSettle();
        expect(find.text('X'), findsOneWidget);
      });

      testWidgets('useRootOverlay mounts the panel in the root overlay', (tester) async {
        final controller = MenuController();
        OverlayState? nearest;
        OverlayState? root;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (context) => Align(
                      alignment: Alignment.topLeft,
                      child: Builder(
                        builder: (context) {
                          nearest = Overlay.of(context);
                          root = Overlay.of(context, rootOverlay: true);
                          return PureMenu<String>(
                            controller: controller,
                            useRootOverlay: true,
                            builder: (context, state, child) => const Text('Open'),
                            overlayBuilder: (context, info) => const PureMenuItem<String>(
                              value: 'x',
                              child: SizedBox(height: 30, width: 100, child: Text('X')),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        expect(nearest, isNot(same(root)));
        final innerTheatre = nearest!.context.findRenderObject();
        RenderObject? parent = tester.renderObject(find.text('X'));
        var inInner = false;
        while (parent != null) {
          if (identical(parent, innerTheatre)) {
            inInner = true;
          }
          parent = parent.parent;
        }
        expect(inInner, isFalse);
      });
    });
  });

  // PureMenuItem functionality is tested as part of PureMenu tests above
  // since PureMenuItem requires the menu scope to function properly.
  // See tests like "calls onMenuClose when menu item is selected" and
  // "keeps menu open when closeOnActivate is false on menu item".

  group('PureMenu open state via inherited scope', () {
    testWidgets('builder sees isOpen from the controller with no tap involved', (tester) async {
      final controller = MenuController();
      final seenIsOpen = <bool>[];
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: controller,
            overlayBuilder: (context, info) => const PureMenuItem(value: 'a', child: Text('Item')),
            builder: (context, state, child) {
              seenIsOpen.add(state.isOpen);

              return const Text('Trigger');
            },
          ),
        ),
      );
      expect(seenIsOpen.last, isFalse);

      controller.open();
      await tester.pumpAndSettle();
      expect(seenIsOpen.last, isTrue);

      controller.close();
      await tester.pumpAndSettle();
      expect(seenIsOpen.last, isFalse);
    });

    testWidgets('opening rebuilds the trigger builder once per toggle', (tester) async {
      final controller = MenuController();
      var builds = 0;
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: controller,
            // The caller's control: no focus or hover changes, only isOpen.
            openOnTap: false,
            overlayBuilder: (context, info) => const PureMenuItem(value: 'a', child: Text('Item')),
            builder: (context, state, child) {
              builds++;

              return const Text('Trigger');
            },
          ),
        ),
      );
      final baseline = builds;

      controller.open();
      await tester.pumpAndSettle();
      expect(builds - baseline, 1);

      controller.close();
      await tester.pumpAndSettle();
      expect(builds - baseline, 2);
    });
  });

  group('PureMenu on the overlay core', () {
    Widget menu(
      MenuController controller, {
      FocusNode? submenuFocus,
      ValueChanged<String>? onSelected,
      bool closeOnClickOutside = true,
      bool consumeOutsideTaps = true,
    }) => PureMenu<String>(
      controller: controller,
      onSelected: onSelected,
      closeOnClickOutside: closeOnClickOutside,
      consumeOutsideTaps: consumeOutsideTaps,
      child: const Text('Open'),
      overlayBuilder: (context, info) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PureMenuItem<String>(
            value: 'copy',
            typeaheadLabel: 'Copy',
            child: SizedBox(width: 120, height: 40, child: Text('Copy')),
          ),
          PureMenuSubmenu<String>(
            focusNode: submenuFocus,
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuItem<String>(
                  value: 'pdf',
                  typeaheadLabel: 'PDF',
                  child: SizedBox(width: 120, height: 40, child: Text('PDF')),
                ),
                PureMenuItem<String>(
                  value: 'png',
                  typeaheadLabel: 'PNG',
                  child: SizedBox(width: 120, height: 40, child: Text('PNG')),
                ),
              ],
            ),
            typeaheadLabel: 'Export',
            child: const SizedBox(width: 120, height: 40, child: Text('Export')),
          ),
          const PureMenuItem<String>(
            value: 'paste',
            typeaheadLabel: 'Paste',
            child: SizedBox(width: 120, height: 40, child: Text('Paste')),
          ),
        ],
      ),
    );

    testWidgets('the built-in trigger gets focus back after Escape without a triggerFocusNode', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller)));

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(controller.isOpen, isFalse);
      expect(Focus.of(tester.element(find.text('Open'))).hasPrimaryFocus, isTrue);
    });

    testWidgets('Escape on the trigger of an open submenu closes only the submenu', (tester) async {
      final controller = MenuController();
      final submenuFocus = FocusNode();
      addTearDown(submenuFocus.dispose);
      await tester.pumpMaterialWidget(Center(child: menu(controller, submenuFocus: submenuFocus)));
      controller.open();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);
      submenuFocus.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('PDF'), findsNothing);
      expect(controller.isOpen, isTrue);
      expect(submenuFocus.hasPrimaryFocus, isTrue);

      // With the submenu closed, Escape closes the menu one level.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
    });

    testWidgets('moving the pointer over a submenu trigger focuses it, as for the other items', (tester) async {
      final controller = MenuController();
      final submenuFocus = FocusNode();
      addTearDown(submenuFocus.dispose);
      await tester.pumpMaterialWidget(Center(child: menu(controller, submenuFocus: submenuFocus)));
      controller.open();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(Focus.of(tester.element(find.text('Copy'))).hasPrimaryFocus, isTrue);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Export')));
      await tester.pump();

      expect(submenuFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets('moving the pointer from a submenu trigger onto a submenu item focuses that item', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller)));
      controller.open();
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Export')));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('PNG'), findsOneWidget);

      await mouse.moveTo(tester.getCenter(find.text('PNG')));
      await tester.pump();

      expect(Focus.of(tester.element(find.text('PNG'))).hasPrimaryFocus, isTrue);
    });

    testWidgets('typing focuses the matching item, a submenu trigger included', (tester) async {
      final controller = MenuController();
      final submenuFocus = FocusNode();
      addTearDown(submenuFocus.dispose);
      await tester.pumpMaterialWidget(Center(child: menu(controller, submenuFocus: submenuFocus)));
      controller.open();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyP, character: 'p');
      await tester.pump();
      expect(Focus.of(tester.element(find.text('Paste'))).hasPrimaryFocus, isTrue);

      await tester.pump(const Duration(seconds: 2));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE, character: 'e');
      await tester.pump();
      expect(submenuFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets('typing in an open submenu moves among its items only', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller)));
      controller.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      // Opening by activation focuses the first item.
      expect(Focus.of(tester.element(find.text('PDF'))).hasPrimaryFocus, isTrue);

      // The next item starting with "p" in this panel, not Paste in the parent.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyP, character: 'p');
      await tester.pump();
      expect(Focus.of(tester.element(find.text('PNG'))).hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyP, character: 'p');
      await tester.pump();
      expect(Focus.of(tester.element(find.text('PDF'))).hasPrimaryFocus, isTrue);
    });

    testWidgets('closeOnClickOutside: false lets outside taps through', (tester) async {
      final controller = MenuController();
      var backgroundTaps = 0;
      await tester.pumpMaterialWidget(
        Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => backgroundTaps++,
                child: const ColoredBox(color: Colors.transparent),
              ),
            ),
            Center(child: menu(controller, closeOnClickOutside: false)),
          ],
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(controller.isOpen, isTrue);
      expect(backgroundTaps, 1);
    });

    testWidgets('a menu in a popover panel does not consume taps the popover lets through', (tester) async {
      var backgroundTaps = 0;
      await tester.pumpMaterialWidget(
        Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => backgroundTaps++,
                child: const ColoredBox(color: Colors.transparent),
              ),
            ),
            Center(
              child: PurePopover(
                consumeOutsideTaps: false,
                popoverBuilder: (context, info) => PureMenu<String>(
                  controller: MenuController(),
                  overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'a', child: Text('Item')),
                  child: const Text('Inner menu'),
                ),
                child: const Text('Outer trigger'),
              ),
            ),
          ],
        ),
      );
      await tester.tap(find.text('Outer trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Inner menu'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.text('Inner menu'), findsNothing);
      expect(backgroundTaps, 1);
    });

    testWidgets('reversing a held exit keeps the menu open without lifecycle callbacks', (tester) async {
      final controller = MenuController();
      final lifecycle = <String>[];
      var exiting = false;
      VoidCallback? pendingHide;
      late final Widget menuWidget = PureMenu<String>(
        controller: controller,
        onOpen: () => lifecycle.add('open'),
        onClose: () => lifecycle.add('close'),
        onCanceled: () => lifecycle.add('canceled'),
        onOpenRequested: (_, show) {
          pendingHide = null;
          exiting = false;
          show();
        },
        onCloseRequested: (hide) {
          exiting = true;
          pendingHide = hide;
        },
        overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'a', child: Text('Item')),
        child: const Text('Open'),
      );
      await tester.pumpMaterialWidget(
        Center(
          child: OverlayTriggerScope(isExiting: () => exiting, child: menuWidget),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(pendingHide, isNotNull);
      expect(controller.isOpen, isTrue);
      expect(lifecycle, ['open']);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(pendingHide, isNull);
      expect(controller.isOpen, isTrue);
      expect(lifecycle, ['open']);
    });

    testWidgets('a deferred reversal keeps the menu open after its controller is replaced', (tester) async {
      var controller = MenuController();
      var exiting = false;
      VoidCallback? showAfterReopen;
      late StateSetter setHostState;
      final lifecycle = <String>[];
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;

            return Center(
              child: OverlayTriggerScope(
                isExiting: () => exiting,
                child: PureMenu<String>(
                  controller: controller,
                  onOpen: () => lifecycle.add('open'),
                  onClose: () => lifecycle.add('close'),
                  onOpenRequested: (_, show) {
                    if (exiting) {
                      exiting = false;
                      showAfterReopen = show;
                    } else {
                      show();
                    }
                  },
                  onCloseRequested: (_) => exiting = true,
                  overlayBuilder: (context, info) => const PureMenuItem<String>(value: 'a', child: Text('Item')),
                  child: const Text('Open'),
                ),
              ),
            );
          },
        ),
      );
      for (var tap = 0; tap < 3; tap++) {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }
      expect(showAfterReopen, isNotNull);

      setHostState(() => controller = MenuController());
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
      showAfterReopen!();
      await tester.pumpAndSettle();

      expect(find.text('Item'), findsOneWidget);
      expect(lifecycle, ['open']);
    });

    testWidgets('a submenu removed while its hover delay runs does not throw', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller)));
      controller.open();
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Export')));
      await tester.pump();
      controller.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.text('PDF'), findsNothing);
    });

    testWidgets('Arrow Down from a submenu trigger moves on in the parent panel', (tester) async {
      final controller = MenuController();
      final submenuFocus = FocusNode();
      addTearDown(submenuFocus.dispose);
      await tester.pumpMaterialWidget(Center(child: menu(controller, submenuFocus: submenuFocus)));
      controller.open();
      await tester.pumpAndSettle();
      submenuFocus.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(Focus.of(tester.element(find.text('Paste'))).hasPrimaryFocus, isTrue);
    });
  });

  group('PureMenu review fixes', () {
    Widget row(String label) => PureMenuItem<String>(
      value: label,
      typeaheadLabel: label,
      child: SizedBox(width: 120, height: 40, child: Text(label)),
    );

    Widget menu(
      MenuController controller, {
      FocusNode? submenuFocus,
      MenuController? submenuController,
      bool submenuEnabled = true,
      bool closeOnClickOutside = true,
      List<String>? log,
    }) => PureMenu<String>(
      controller: controller,
      closeOnClickOutside: closeOnClickOutside,
      child: const Text('Open'),
      overlayBuilder: (context, info) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row('Copy'),
          PureMenuSubmenu<String>(
            focusNode: submenuFocus,
            controller: submenuController,
            enabled: submenuEnabled,
            onOpen: () => log?.add('open'),
            onClose: () => log?.add('close'),
            overlayBuilder: (context, info) =>
                Column(mainAxisSize: MainAxisSize.min, children: [row('PDF'), row('PNG')]),
            child: const SizedBox(width: 120, height: 40, child: Text('Export')),
          ),
          row('Paste'),
        ],
      ),
    );

    bool hasFocus(WidgetTester tester, String text) => Focus.of(tester.element(find.text(text))).hasPrimaryFocus;

    Future<TestGesture> mouse(WidgetTester tester) async {
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      return gesture;
    }

    testWidgets('a hover-opened submenu leaves focus on its trigger', (tester) async {
      final controller = MenuController();
      final submenuFocus = FocusNode();
      addTearDown(submenuFocus.dispose);
      await tester.pumpMaterialWidget(Center(child: menu(controller, submenuFocus: submenuFocus)));
      controller.open();
      await tester.pumpAndSettle();

      final pointer = await mouse(tester);
      await pointer.moveTo(tester.getCenter(find.text('Export')));
      await tester.pump();
      expect(submenuFocus.hasPrimaryFocus, isTrue);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);
      expect(submenuFocus.hasPrimaryFocus, isTrue);

      // The keys continue in the parent panel; Arrow Right enters the submenu.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, 'PDF'), isTrue);
    });

    testWidgets('Arrow Down after a hover-opened submenu moves on in the parent panel', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller)));
      controller.open();
      await tester.pumpAndSettle();

      final pointer = await mouse(tester);
      await pointer.moveTo(tester.getCenter(find.text('Export')));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(hasFocus(tester, 'Paste'), isTrue);
    });

    testWidgets('with closeOnClickOutside false an outside tap closes open submenus only', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller, closeOnClickOutside: false)));
      controller.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(controller.isOpen, isTrue);
      expect(find.text('PDF'), findsNothing);
    });

    testWidgets('a submenu panel opens on the trailing side in right-to-left text', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: menu(controller)),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();

      expect(tester.getRect(find.text('PDF')).right, lessThanOrEqualTo(tester.getRect(find.text('Export')).left));
    });

    testWidgets('a click that closes a hovered submenu is not undone by pointer jitter', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(Center(child: menu(controller)));
      controller.open();
      await tester.pumpAndSettle();

      final pointer = await mouse(tester);
      final center = tester.getCenter(find.text('Export'));
      await pointer.moveTo(center);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);

      await pointer.down(center);
      await pointer.up();
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsNothing);

      await pointer.moveTo(center + const Offset(2, 0));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsNothing);

      // Leaving the row and coming back opens it on hover again.
      await pointer.moveTo(tester.getCenter(find.text('Paste')));
      await tester.pump();
      await pointer.moveTo(center);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);
    });

    testWidgets('Escape while a hover close is pending returns focus to the submenu trigger', (tester) async {
      final controller = MenuController();
      final submenuFocus = FocusNode();
      addTearDown(submenuFocus.dispose);
      await tester.pumpMaterialWidget(Center(child: menu(controller, submenuFocus: submenuFocus)));
      controller.open();
      await tester.pumpAndSettle();

      final pointer = await mouse(tester);
      await pointer.moveTo(tester.getCenter(find.text('Export')));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      await pointer.moveTo(tester.getCenter(find.text('PNG')));
      await tester.pump();
      expect(hasFocus(tester, 'PNG'), isTrue);

      await pointer.moveTo(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('PDF'), findsNothing);
      expect(controller.isOpen, isTrue);
      expect(submenuFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets('a submenu disabled during its hover delay opens on hover once enabled again', (tester) async {
      final controller = MenuController();
      var enabled = true;
      late StateSetter setOuter;
      await tester.pumpMaterialWidget(
        Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;

              return menu(controller, submenuEnabled: enabled);
            },
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final pointer = await mouse(tester);
      final center = tester.getCenter(find.text('Export'));
      await pointer.moveTo(center);
      await tester.pump(const Duration(milliseconds: 20));
      setOuter(() => enabled = false);
      await tester.pump();
      // The delay ends while the submenu is disabled.
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('PDF'), findsNothing);

      setOuter(() => enabled = true);
      await tester.pump();
      await pointer.moveTo(center + const Offset(3, 0));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.text('PDF'), findsOneWidget);
    });

    testWidgets('a disabled submenu does not open through its controller', (tester) async {
      final controller = MenuController();
      final submenuController = MenuController();
      final log = <String>[];
      await tester.pumpMaterialWidget(
        Center(
          child: menu(controller, submenuController: submenuController, submenuEnabled: false, log: log),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      submenuController.open();
      await tester.pumpAndSettle();

      expect(find.text('PDF'), findsNothing);
      expect(log, isEmpty);
    });

    testWidgets('the back arrow on a closed nested submenu trigger closes the enclosing submenu', (tester) async {
      final controller = MenuController();
      final outerFocus = FocusNode();
      final innerFocus = FocusNode();
      addTearDown(outerFocus.dispose);
      addTearDown(innerFocus.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: controller,
            child: const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              focusNode: outerFocus,
              overlayBuilder: (context, info) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  row('Plain'),
                  PureMenuSubmenu<String>(
                    focusNode: innerFocus,
                    overlayBuilder: (context, info) => row('Leaf'),
                    child: const SizedBox(width: 120, height: 40, child: Text('Even more')),
                  ),
                ],
              ),
              child: const SizedBox(width: 120, height: 40, child: Text('More')),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      outerFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(innerFocus.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();

      expect(find.text('Even more'), findsNothing);
      expect(outerFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets('Escape on the trigger of an open nested menu closes only that menu', (tester) async {
      final outer = MenuController();
      final inner = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: outer,
            child: const Text('Open'),
            overlayBuilder: (context, info) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row('Copy'),
                PureMenu<String>(
                  controller: inner,
                  child: const SizedBox(width: 120, height: 40, child: Text('Inner')),
                  overlayBuilder: (context, info) => row('Leaf'),
                ),
              ],
            ),
          ),
        ),
      );
      outer.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inner'));
      await tester.pumpAndSettle();

      final pointer = await mouse(tester);
      await pointer.moveTo(tester.getCenter(find.text('Copy')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(hasFocus(tester, 'Inner'), isTrue);
      expect(inner.isOpen, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(inner.isOpen, isFalse);
      expect(outer.isOpen, isTrue);
      expect(hasFocus(tester, 'Inner'), isTrue);
    });

    for (final innerReports in [false, true]) {
      testWidgets('a selection in a nested menu cancels neither menu (inner onSelected: $innerReports)', (
        tester,
      ) async {
        final outer = MenuController();
        final inner = MenuController();
        final log = <String>[];
        await tester.pumpMaterialWidget(
          Center(
            child: PureMenu<String>(
              controller: outer,
              onSelected: (value) => log.add('outer selected $value'),
              onCanceled: () => log.add('outer canceled'),
              child: const Text('Open'),
              overlayBuilder: (context, info) => PureMenu<String>(
                controller: inner,
                onSelected: innerReports ? (value) => log.add('inner selected $value') : null,
                onCanceled: () => log.add('inner canceled'),
                child: const Text('Inner'),
                overlayBuilder: (context, info) => row('Leaf'),
              ),
            ),
          ),
        );
        outer.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Inner'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Leaf'));
        await tester.pumpAndSettle();

        expect(log, [if (innerReports) 'inner selected Leaf' else 'outer selected Leaf']);
        expect(outer.isOpen, isFalse);
        expect(inner.isOpen, isFalse);
      });
    }

    for (final submenu in [false, true]) {
      testWidgets('a keep-open item follows the outer menu handler (submenu: $submenu)', (tester) async {
        const item = PureMenuItem<String>(value: 'leaf', closeOnActivate: false, child: Text('Leaf'));
        final outer = MenuController();
        final inner = MenuController();
        final selections = <String>[];
        late StateSetter rebuild;
        var handled = true;
        await tester.pumpMaterialWidget(
          Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return PureMenu<String>(
                  controller: outer,
                  onSelected: handled ? selections.add : null,
                  child: const Text('Open'),
                  overlayBuilder: (context, info) => submenu
                      ? PureMenuSubmenu<String>(overlayBuilder: (context, info) => item, child: const Text('Inner'))
                      : PureMenu<String>(
                          controller: inner,
                          overlayBuilder: (context, info) => item,
                          child: const Text('Inner'),
                        ),
                );
              },
            ),
          ),
        );
        outer.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Inner'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Leaf'));
        await tester.pumpAndSettle();
        expect(selections, ['leaf']);

        // Losing the handler mid-press disables the item without a selection.
        final gesture = await tester.startGesture(tester.getCenter(find.text('Leaf')));
        await tester.pump(kPressTimeout);
        rebuild(() => handled = false);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(selections, ['leaf']);
        final button = find.ancestor(of: find.text('Leaf'), matching: find.byType(PureButton)).first;
        expect(tester.widget<PureButton>(button).enabled, isFalse);
      });
    }

    testWidgets('checkable items with nothing to report to are disabled', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: controller,
            child: const Text('Open'),
            overlayBuilder: (context, info) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureMenuCheckboxItem<String>(value: 'check', checked: false, child: Text('Check')),
                PureMenuRadioGroup<String>(
                  value: 'a',
                  onChanged: null,
                  child: PureMenuRadioItem<String>(value: 'b', child: Text('Radio')),
                ),
              ],
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
      await tester.tap(find.text('Radio'));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
    });

    testWidgets('a checkbox item with no onChanged reports to the menu through a submenu', (tester) async {
      final controller = MenuController();
      final selected = <String>[];
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: controller,
            onSelected: selected.add,
            child: const Text('Open'),
            overlayBuilder: (context, info) => PureMenuSubmenu<String>(
              overlayBuilder: (context, info) =>
                  const PureMenuCheckboxItem<String>(value: 'check', checked: false, child: Text('Check')),
              child: const Text('More'),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();

      expect(selected, ['check']);
      expect(controller.isOpen, isFalse);
    });

    testWidgets('a submenu without the menu type argument names itself in the error', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: PureMenu<String>(
            controller: controller,
            child: const Text('Open'),
            overlayBuilder: (context, info) =>
                // What `PureMenuSubmenu(...)` infers to here.
                PureMenuSubmenu<dynamic>(overlayBuilder: (context, info) => row('Leaf'), child: const Text('More')),
          ),
        ),
      );
      controller.open();
      await tester.pump();

      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(error.toString(), contains('PureMenuSubmenu<dynamic> requires a PureMenu<dynamic> ancestor'));
    });
  });
}

Widget _scrollingMenuWithSubmenu({
  required MenuController controller,
  required List<bool> focused,
  ScrollController? scrollController,
  Key? panelKey,
  double panelHeight = 60,
  bool submenuEnabled = true,
}) => Align(
  alignment: Alignment.topLeft,
  child: PureMenu<String>(
    controller: controller,
    builder: (context, state, child) => const Text('Open'),
    overlayBuilder: (context, info) => SizedBox(
      key: panelKey,
      height: panelHeight,
      child: SingleChildScrollView(
        controller: scrollController,
        child: Column(
          children: [
            for (var index = 0; index < 5; index++)
              if (index == 2)
                PureMenuSubmenu<String>(
                  enabled: submenuEnabled,
                  overlayBuilder: _submenuContent,
                  child: const SizedBox(width: 120, height: 30, child: Text('More')),
                )
              else
                PureMenuItem<String>(
                  value: 'item$index',
                  builder: (context, state, child) {
                    focused[index] = state.isFocused;
                    return child!;
                  },
                  child: SizedBox(width: 120, height: 30, child: Text('Item $index')),
                ),
          ],
        ),
      ),
    ),
  ),
);

Widget _submenuContent(BuildContext context, RawMenuOverlayInfo info) => const SizedBox(
  width: 140,
  child: PureMenuItem<String>(
    value: 'child',
    child: SizedBox(height: 40, child: Text('Child item')),
  ),
);
