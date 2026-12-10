import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../helpers/hover.dart';
import '../test_helpers.dart';
import 'helpers/builder_state_scope.dart';

Matcher _closeTo(double v, [double eps = 0.5]) => moreOrLessEquals(v, epsilon: eps);

void main() {
  group('PurePopover', () {
    for (final constrained in [false, true]) {
      testWidgets('view safety excludes keyboard with collisions off (constrained: $constrained)', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        tester.view.viewPadding = const FakeViewPadding(top: 20);
        addTearDown(tester.view.reset);
        final controller = MenuController();
        const panelKey = Key('keyboard-safe panel');
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            builder: (context, child) => Overlay.wrap(
              child: Padding(
                padding: const EdgeInsets.only(top: 410),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: PurePopover(
                    controller: controller,
                    avoidViewInsets: true,
                    constrainToAvailableSpace: constrained,
                    positioning: const OverlayPositionConfig(avoidCollisions: false),
                    popoverBuilder: (context, info) => const SizedBox(key: panelKey, width: 100, height: 200),
                    child: const SizedBox(width: 80, height: 30),
                  ),
                ),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        final panel = tester.getRect(find.byKey(panelKey));
        expect(panel.height, 200, reason: 'View safety must not collapse the panel.');
        expect(panel.top, greaterThanOrEqualTo(20));
        expect(panel.bottom, lessThanOrEqualTo(400));
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('view-safe panel re-fits when consumed safe-area insets change', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      tester.view.padding = const FakeViewPadding(bottom: 20);
      tester.view.viewPadding = const FakeViewPadding(bottom: 20);
      addTearDown(tester.view.reset);
      final controller = MenuController();
      const panelKey = Key('refit panel');
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (context, child) => Overlay.wrap(
            child: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: PurePopover(
                  controller: controller,
                  avoidViewInsets: true,
                  constrainToAvailableSpace: true,
                  positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                  popoverBuilder: (context, info) => const SizedBox(key: panelKey, width: 100, height: 400),
                  child: const SizedBox(width: 80, height: 30),
                ),
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(panelKey)).bottom, greaterThan(192));

      tester.view.padding = const FakeViewPadding(bottom: 400);
      tester.view.viewPadding = const FakeViewPadding(bottom: 400);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(panelKey)).bottom, lessThanOrEqualTo(192));
      expect(controller.isOpen, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('view-safe panel respects safe top in a scaled nested Overlay', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = MenuController();
      const panelKey = Key('panel');
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(viewPadding: const EdgeInsets.only(top: 80)),
            child: Overlay.wrap(
              child: Align(
                alignment: Alignment.topLeft,
                child: Transform.scale(
                  scale: .5,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 400,
                    height: 300,
                    child: Overlay.wrap(
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: PurePopover(
                          controller: controller,
                          avoidViewInsets: true,
                          popoverBuilder: (context, info) => const SizedBox(key: panelKey, width: 300, height: 600),
                          child: const SizedBox(width: 80, height: 30),
                        ),
                      ),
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
      final panel = tester.getRect(find.byKey(panelKey));
      expect(panel.top, greaterThanOrEqualTo(80), reason: 'Panel global rect: $panel');
      expect(tester.takeException(), isNull);
    });
    testWidgets('renders child and is closed by default', (tester) async {
      await tester.pumpMaterialWidget(
        PurePopover(popoverBuilder: (context, info) => const Text('Popover Content'), child: const Text('Trigger')),
      );

      expect(find.text('Trigger'), findsOneWidget);
      expect(find.text('Popover Content'), findsNothing);
    });

    testWidgets('opens on tap and closes on outside tap', (tester) async {
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Content'),
            child: const Text('Trigger'),
          ),
        ),
      );

      expect(find.text('Popover Content'), findsNothing);

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle(); // robust against future animations
      expect(find.text('Popover Content'), findsOneWidget);

      // Tap outside to close
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsNothing);
    });

    testWidgets('toggles via trigger (tap again closes)', (tester) async {
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Content'),
            child: const Text('Trigger'),
          ),
        ),
      );

      await tester.tap(find.text('Trigger')); // open
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsOneWidget);

      await tester.tap(find.text('Trigger')); // close
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsNothing);
    });

    testWidgets('closes on Escape key (overlay had focus) and returns focus to trigger', (tester) async {
      final triggerFocusNode = FocusNode(debugLabel: 'trigger');

      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Content'),
            child: Focus(
              // give the trigger a node we can assert on
              focusNode: triggerFocusNode,
              child: const Text('Trigger'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsOneWidget);

      // Press ESC to dismiss
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsNothing);

      // Focus should return to trigger (RawMenuAnchor.childFocusNode path)
      expect(triggerFocusNode.hasFocus, isTrue);
    });

    testWidgets('a caller-provided Focus child is the only trigger tab stop', (tester) async {
      final before = FocusNode(debugLabel: 'before popover');
      final trigger = FocusNode(debugLabel: 'popover trigger');
      final after = FocusNode(debugLabel: 'after popover');
      addTearDown(before.dispose);
      addTearDown(trigger.dispose);
      addTearDown(after.dispose);

      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 20)),
            PurePopover(
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: Focus(
                focusNode: trigger,
                child: const SizedBox(width: 100, height: 40, child: Text('Trigger')),
              ),
            ),
            Focus(focusNode: after, child: const SizedBox(height: 20)),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(trigger.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
    });

    testWidgets('a Focus child without a node does not add a tab stop', (tester) async {
      final before = FocusNode(debugLabel: 'before popover');
      final after = FocusNode(debugLabel: 'after popover');
      addTearDown(before.dispose);
      addTearDown(after.dispose);

      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 20)),
            PurePopover(
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Focus(child: SizedBox(width: 100, height: 40, child: Text('Trigger'))),
            ),
            Focus(focusNode: after, child: const SizedBox(height: 20)),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
    });

    testWidgets('caller-owned trigger reports keyboard pressed state', (tester) async {
      final trigger = FocusNode(debugLabel: 'popover trigger');
      addTearDown(trigger.dispose);
      Set<WidgetState> states = {};

      await tester.pumpMaterialWidget(
        PurePopover(
          popoverBuilder: (context, info) => const Text('Popover Content'),
          builder: (context, state, child) {
            states = state.states;
            return child!;
          },
          child: Focus(
            focusNode: trigger,
            child: const SizedBox(width: 100, height: 40, child: Text('Trigger')),
          ),
        ),
      );

      trigger.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(states, contains(WidgetState.pressed));
      expect(find.text('Popover Content'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      expect(states, isNot(contains(WidgetState.pressed)));
    });

    testWidgets('opens via Space key on trigger (internal focus)', (tester) async {
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Content'),
            child: const Text('Trigger'),
          ),
        ),
      );

      // Focus the trigger via TAB (FocusTraversal) then activate with Space
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      expect(find.text('Popover Content'), findsOneWidget);
    });

    testWidgets('opens via Enter key on trigger (internal focus)', (tester) async {
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Content'),
            child: const Text('Trigger'),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.text('Popover Content'), findsOneWidget);
    });

    testWidgets('positions popover based on anchors', (tester) async {
      const triggerKey = Key('trigger');
      const popoverKey = Key('popover');

      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            positioning: const OverlayPositionConfig(alignment: OverlayAlignment.center),
            popoverBuilder: (context, info) =>
                const SizedBox(key: popoverKey, width: 100, height: 60, child: Text('Popover Content')),
            child: const SizedBox(key: triggerKey, width: 80, height: 40, child: Text('Trigger')),
          ),
        ),
      );

      await tester.tap(find.byKey(triggerKey));
      await tester.pumpAndSettle();

      final triggerCenter = tester.getCenter(find.byKey(triggerKey));
      final popoverCenter = tester.getCenter(find.byKey(popoverKey));
      expect(popoverCenter.dx, _closeTo(triggerCenter.dx)); // horizontal align

      // Popover top aligns to trigger bottom (follower top to target bottom)
      final triggerBottom = tester.getBottomLeft(find.byKey(triggerKey)).dy;
      final popoverTop = tester.getTopLeft(find.byKey(popoverKey)).dy;
      expect(popoverTop, _closeTo(triggerBottom));
    });

    testWidgets('lets content grow taller than the space beside the trigger', (tester) async {
      const triggerKey = Key('trigger');
      BoxConstraints? constraints;

      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.bottomCenter,
          child: PurePopover(
            popoverBuilder: (context, info) => LayoutBuilder(
              builder: (context, value) {
                constraints = value;
                return const SizedBox(width: 100, height: 400);
              },
            ),
            child: const SizedBox(key: triggerKey, width: 80, height: 40),
          ),
        ),
      );
      await tester.tap(find.byKey(triggerKey));
      await tester.pumpAndSettle();

      expect(constraints?.maxHeight, tester.view.physicalSize.height / tester.view.devicePixelRatio);
    });

    for (final useRootOverlay in [false, true]) {
      for (final offset in [0.0, 200.0]) {
        testWidgets('nested view-safe panel inherits root=$useRootOverlay at offset $offset', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(800, 600);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final outer = MenuController();
          final inner = MenuController();
          const panelKey = Key('nested safe panel');
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(viewPadding: const EdgeInsets.only(top: 80, bottom: 60)),
                child: Overlay.wrap(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: offset, top: offset),
                      child: SizedBox(
                        width: 400,
                        height: 300,
                        child: Overlay.wrap(
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: PurePopover(
                              controller: outer,
                              useRootOverlay: useRootOverlay,
                              avoidViewInsets: true,
                              popoverBuilder: (context, info) => PurePopover(
                                controller: inner,
                                useRootOverlay: !useRootOverlay,
                                positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                                popoverBuilder: (context, info) =>
                                    const SizedBox(key: panelKey, width: 300, height: 600),
                                child: const SizedBox(width: 80, height: 30),
                              ),
                              child: const SizedBox(width: 80, height: 30),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          outer.open();
          await tester.pumpAndSettle();
          inner.open();
          await tester.pumpAndSettle();
          final panel = tester.getRect(find.byKey(panelKey));
          // The oversized panel fills the intersection of the target Overlay
          // and the safe view, with the caller's extra collision padding.
          final top = useRootOverlay || offset == 0 ? 88.0 : 208.0;
          final bottom = useRootOverlay ? 532.0 : offset + 292;
          expect(panel.top, _closeTo(top));
          expect(panel.bottom, _closeTo(bottom));
          expect(panel.width, 300);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('inherited nearest-overlay mode resolves an intermediary Overlay', (tester) async {
      final outer = MenuController();
      final inner = MenuController();
      const intermediaryKey = Key('intermediary overlay');
      const panelKey = Key('intermediary panel');
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(viewPadding: const EdgeInsets.only(top: 80, bottom: 60)),
            child: Overlay.wrap(
              child: Center(
                child: PurePopover(
                  controller: outer,
                  avoidViewInsets: true,
                  popoverBuilder: (context, info) => SizedBox(
                    width: 250,
                    height: 260,
                    child: Overlay.wrap(
                      key: intermediaryKey,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: PurePopover(
                          controller: inner,
                          useRootOverlay: true,
                          positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                          popoverBuilder: (context, info) => const SizedBox(key: panelKey, width: 300, height: 600),
                          child: const SizedBox(width: 80, height: 30),
                        ),
                      ),
                    ),
                  ),
                  child: const SizedBox(width: 80, height: 30),
                ),
              ),
            ),
          ),
        ),
      );
      outer.open();
      await tester.pumpAndSettle();
      inner.open();
      await tester.pumpAndSettle();
      final target = tester.getRect(find.byKey(intermediaryKey));
      final panel = tester.getRect(find.byKey(panelKey));
      final safeView = Rect.fromLTRB(
        0,
        80,
        tester.view.physicalSize.width / tester.view.devicePixelRatio,
        tester.view.physicalSize.height / tester.view.devicePixelRatio - 60,
      );
      expect(panel, target.intersect(safeView).deflate(8));
      expect(tester.takeException(), isNull);
    });

    // The PureMenubar variants of this test land with the menubar (ticket 28).
    for (final useRootOverlay in [false, true]) {
      testWidgets('RawMenuAnchorGroup resets overlay inheritance to root=$useRootOverlay', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final outer = MenuController();
        final inner = MenuController();
        const targetKey = Key('group target overlay');
        const panelKey = Key('group panel');
        const positioning = OverlayPositionConfig(collisionPadding: EdgeInsets.all(8));
        const panel = SizedBox(key: panelKey, width: 300, height: 600);
        const trigger = SizedBox(width: 80, height: 30);
        final group = RawMenuAnchorGroup(
          controller: MenuController(),
          child: RawMenuAnchor(
            controller: inner,
            useRootOverlay: useRootOverlay,
            overlayBuilder: (context, info) => AnchoredOverlay(info: info, positioning: positioning, child: panel),
            child: trigger,
          ),
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(viewPadding: const EdgeInsets.only(top: 80, bottom: 60)),
              child: Overlay.wrap(
                child: Center(
                  child: PurePopover(
                    controller: outer,
                    useRootOverlay: !useRootOverlay,
                    avoidViewInsets: true,
                    popoverBuilder: (context, info) => SizedBox(
                      width: 250,
                      height: 260,
                      child: Overlay.wrap(
                        key: targetKey,
                        child: Align(alignment: Alignment.bottomRight, child: group),
                      ),
                    ),
                    child: trigger,
                  ),
                ),
              ),
            ),
          ),
        );
        outer.open();
        await tester.pumpAndSettle();
        inner.open();
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byKey(panelKey));
        const safeView = Rect.fromLTRB(0, 80, 800, 540);
        if (useRootOverlay) {
          expect(rect.height, safeView.height - 16);
          expect(rect.top, 88);
          expect(rect.bottom, 532);
        } else {
          final target = tester.getRect(find.byKey(targetKey));
          expect(rect, target.intersect(safeView).deflate(8));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('can position against a separate keyed anchor', (tester) async {
      final anchorKey = GlobalKey();
      const triggerKey = Key('separate-trigger');
      const popoverKey = Key('separate-popover');
      Rect? builderAnchorRect;

      await tester.pumpMaterialWidget(
        Stack(
          children: [
            Positioned(left: 80, top: 60, child: SizedBox(key: anchorKey, width: 120, height: 40)),
            Positioned(
              left: 300,
              top: 160,
              child: PurePopover(
                anchorKey: anchorKey,
                positioning: const OverlayPositionConfig(avoidCollisions: false),
                popoverBuilder: (context, info) {
                  builderAnchorRect = info.anchorRect;
                  return const SizedBox(key: popoverKey, width: 80, height: 30, child: Text('Separate content'));
                },
                child: const SizedBox(key: triggerKey, width: 40, height: 30, child: Text('Separate trigger')),
              ),
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(triggerKey));
      await tester.pumpAndSettle();

      final anchorRect = tester.getRect(find.byKey(anchorKey));
      final popoverRect = tester.getRect(find.byKey(popoverKey));
      expect(builderAnchorRect, anchorRect);
      expect(popoverRect.topLeft, anchorRect.bottomLeft);
    });

    testWidgets('outside tap: true swallows, false propagates', (tester) async {
      var backgroundTaps = 0;

      Future<void> mount({required bool consumeOutsideTaps}) async {
        backgroundTaps = 0;
        await tester.pumpMaterialWidget(
          Stack(
            children: [
              // Background tap target to detect propagation
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => backgroundTaps++,
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
              Center(
                child: PurePopover(
                  popoverBuilder: (context, info) =>
                      const SizedBox(width: 100, height: 60, child: Text('Popover Content')),
                  consumeOutsideTaps: consumeOutsideTaps,
                  child: const Text('Trigger'),
                ),
              ),
            ],
          ),
        );
      }

      // consumeOutsideTaps = true: outside tap closes and does not propagate
      await mount(consumeOutsideTaps: true);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsNothing);
      expect(backgroundTaps, 0, reason: 'outside tap is swallowed');

      // consumeOutsideTaps = false: outside tap closes and propagates
      await mount(consumeOutsideTaps: false);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsNothing);
      expect(backgroundTaps, greaterThan(0), reason: 'outside tap propagates when not consumed');
    });

    testWidgets('ESC closes even when no outside space is tappable', (tester) async {
      // Regression test: if the overlay covers the whole screen with hit testing,
      // DismissIntent should still close via ESC.
      await tester.pumpMaterialWidget(
        SizedBox.expand(
          child: Center(
            child: PurePopover(
              popoverBuilder: (context, info) => const SizedBox(width: 120, height: 80, child: Text('Popover Content')),
              child: const Text('Trigger'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Popover Content'), findsNothing);
    });

    testStateScopeBuilder<PurePopoverState>(
      'builder\'s context contains PureStateScope',
      (builder) => PurePopover(
        popoverBuilder: (context, info) => const SizedBox(child: Text('Popover Content')),
        builder: builder,
        child: const Text('Trigger'),
      ),
    );

    testWidgets('builder exposes pressed and open interaction states', (tester) async {
      PurePopoverState? state;

      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Content'),
            builder: (context, value, child) {
              state = value;
              return const SizedBox(key: Key('trigger'), width: 100, height: 40);
            },
          ),
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('trigger'))));
      await tester.pump(const Duration(milliseconds: 100));
      expect(state!.isPressed, isTrue);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(state!.isPressed, isFalse);
      expect(state!.isOpen, isTrue);
    });

    group('openOnTap behavior', () {
      testWidgets('does not open on tap when openOnTap is false', (tester) async {
        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              openOnTap: false,
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();

        expect(find.text('Popover Content'), findsNothing, reason: 'popover should not open when openOnTap is false');
      });

      testWidgets('can still open via controller when openOnTap is false', (tester) async {
        final controller = MenuController();

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              openOnTap: false,
              controller: controller,
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        expect(find.text('Popover Content'), findsNothing);

        controller.open();
        await tester.pumpAndSettle();

        expect(find.text('Popover Content'), findsOneWidget);
      });
    });

    group('openOnTap: false with the caller\'s control', () {
      late FocusNode before;
      late FocusNode after;
      late FocusNode button;
      late MenuController controller;

      setUp(() {
        before = FocusNode(debugLabel: 'before popover');
        after = FocusNode(debugLabel: 'after popover');
        button = FocusNode(debugLabel: 'caller button');
        controller = MenuController();
        addTearDown(before.dispose);
        addTearDown(after.dispose);
        addTearDown(button.dispose);
      });

      Widget row({FocusNode? triggerFocusNode, FocusNode? buttonFocusNode}) => Column(
        children: [
          Focus(focusNode: before, child: const SizedBox(height: 20)),
          PurePopover(
            controller: controller,
            openOnTap: false,
            triggerFocusNode: triggerFocusNode,
            popoverBuilder: (context, info) => const Text('Popover Content'),
            child: PureButton(
              focusNode: buttonFocusNode,
              onPressed: () => controller.isOpen ? controller.close() : controller.open(),
              child: const SizedBox(width: 100, height: 40, child: Text('Trigger')),
            ),
          ),
          Focus(focusNode: after, child: const SizedBox(height: 20)),
        ],
      );

      Future<void> tab(WidgetTester tester) async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }

      testWidgets('the button is the only trigger tab stop', (tester) async {
        await tester.pumpMaterialWidget(row(triggerFocusNode: button, buttonFocusNode: button));
        before.requestFocus();
        await tester.pump();

        await tab(tester);
        expect(button.hasPrimaryFocus, isTrue);

        await tab(tester);
        expect(after.hasPrimaryFocus, isTrue);
      });

      testWidgets('the button is the only tab stop without a triggerFocusNode', (tester) async {
        await tester.pumpMaterialWidget(row(buttonFocusNode: button));
        before.requestFocus();
        await tester.pump();

        await tab(tester);
        expect(button.hasPrimaryFocus, isTrue);

        await tab(tester);
        expect(after.hasPrimaryFocus, isTrue);
      });

      testWidgets('Enter opens the popover and Escape returns focus to the '
          'button that carries triggerFocusNode', (tester) async {
        await tester.pumpMaterialWidget(row(triggerFocusNode: button, buttonFocusNode: button));
        before.requestFocus();
        await tester.pump();
        await tab(tester);
        expect(button.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Popover Content'), findsNothing);
        expect(button.hasPrimaryFocus, isTrue);
      });

      testWidgets('Escape moves focus to the button that carries '
          'triggerFocusNode when it was not focused before opening', (tester) async {
        await tester.pumpMaterialWidget(row(triggerFocusNode: button, buttonFocusNode: button));
        before.requestFocus();
        await tester.pump();

        controller.open();
        await tester.pumpAndSettle();
        expect(button.hasFocus, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(button.hasPrimaryFocus, isTrue);
      });

      testWidgets('Escape returns focus to the button without a '
          'triggerFocusNode', (tester) async {
        await tester.pumpMaterialWidget(row(buttonFocusNode: button));
        before.requestFocus();
        await tester.pump();
        await tab(tester);
        expect(button.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Popover Content'), findsNothing);
        expect(button.hasPrimaryFocus, isTrue);
      });

      testWidgets('without a triggerFocusNode, Escape returns focus to '
          'whatever had it before opening', (tester) async {
        await tester.pumpMaterialWidget(row(buttonFocusNode: button));
        before.requestFocus();
        await tester.pump();

        controller.open();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Popover Content'), findsNothing);
        expect(before.hasPrimaryFocus, isTrue);
      });

      testWidgets('openOnTap: true still makes the trigger the single tab '
          'stop that receives focus back', (tester) async {
        await tester.pumpMaterialWidget(
          Column(
            children: [
              Focus(focusNode: before, child: const SizedBox(height: 20)),
              PurePopover(
                controller: controller,
                triggerFocusNode: button,
                popoverBuilder: (context, info) => const Text('Popover Content'),
                child: const SizedBox(width: 100, height: 40, child: Text('Trigger')),
              ),
              Focus(focusNode: after, child: const SizedBox(height: 20)),
            ],
          ),
        );
        before.requestFocus();
        await tester.pump();

        await tab(tester);
        expect(button.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsNothing);
        expect(button.hasPrimaryFocus, isTrue);

        await tab(tester);
        expect(after.hasPrimaryFocus, isTrue);
      });
    });

    group('lifecycle callbacks', () {
      testWidgets('calls onOpen when popover opens', (tester) async {
        bool onOpenCalled = false;

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              onOpen: () => onOpenCalled = true,
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        expect(onOpenCalled, isFalse);

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();

        expect(onOpenCalled, isTrue);
      });

      testWidgets('calls onClose when popover closes', (tester) async {
        bool onCloseCalled = false;

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              onClose: () => onCloseCalled = true,
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();

        expect(onCloseCalled, isFalse);

        // Close by tapping outside
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(onCloseCalled, isTrue);
      });
    });

    group('custom open/close request handlers', () {
      testWidgets('onOpenRequested can prevent opening', (tester) async {
        bool customShowCalled = false;

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              onOpenRequested: (info, show) {
                customShowCalled = true;
                // Intentionally not calling show() to prevent opening
              },
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();

        expect(customShowCalled, isTrue);
        expect(find.text('Popover Content'), findsNothing, reason: 'popover should not open when show() is not called');
      });

      testWidgets('onCloseRequested can delay closing', (tester) async {
        bool customHideCalled = false;
        VoidCallback? storedHide;

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              onCloseRequested: (hide) {
                customHideCalled = true;
                storedHide = hide;
                // Intentionally not calling hide() immediately
              },
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        // Open popover
        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsOneWidget);

        // Tap outside to trigger close request
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(customHideCalled, isTrue);
        expect(
          find.text('Popover Content'),
          findsOneWidget,
          reason: 'popover should still be open until hide() is called',
        );

        // Now call hide
        storedHide?.call();
        await tester.pumpAndSettle();

        expect(find.text('Popover Content'), findsNothing);
      });
    });

    group('controller', () {
      testWidgets('uses a replacement external controller', (tester) async {
        final firstController = MenuController();
        final secondController = MenuController();
        late StateSetter rebuild;
        MenuController controller = firstController;

        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PurePopover(
                controller: controller,
                popoverBuilder: (context, info) => const Text('Popover Content'),
                child: const Text('Trigger'),
              );
            },
          ),
        );

        rebuild(() => controller = secondController);
        await tester.pump();

        secondController.open();
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsOneWidget);
        expect(secondController.isOpen, isTrue);
      });

      testWidgets('can open and close via external controller', (tester) async {
        final controller = MenuController();

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              controller: controller,
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        expect(find.text('Popover Content'), findsNothing);

        controller.open();
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsOneWidget);

        controller.close();
        await tester.pumpAndSettle();
        expect(find.text('Popover Content'), findsNothing);
      });

      testWidgets('controller.isOpen reflects current state', (tester) async {
        final controller = MenuController();

        await tester.pumpMaterialWidget(
          Center(
            child: PurePopover(
              controller: controller,
              popoverBuilder: (context, info) => const Text('Popover Content'),
              child: const Text('Trigger'),
            ),
          ),
        );

        expect(controller.isOpen, isFalse);

        controller.open();
        await tester.pumpAndSettle();
        expect(controller.isOpen, isTrue);

        controller.close();
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
      });
    });

    testWidgets('reports focused state when triggerFocusNode matches Focus child node', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      Set<WidgetState> latestStates = const {};

      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            triggerFocusNode: focusNode,
            popoverBuilder: (context, info) => const Text('Popover Content'),
            builder: (context, state, child) {
              latestStates = state.states.toSet();
              return child ?? const SizedBox.shrink();
            },
            child: Focus(focusNode: focusNode, child: const Text('Trigger')),
          ),
        ),
      );

      expect(latestStates, isNot(contains(WidgetState.focused)));

      focusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(focusNode.hasFocus, isTrue);
      expect(latestStates, contains(WidgetState.focused));

      focusNode.unfocus();
      await tester.pumpAndSettle();

      expect(focusNode.hasFocus, isFalse);
      expect(latestStates, isNot(contains(WidgetState.focused)));
    });
  });

  group('PurePopover closeOnClickOutside', () {
    testWidgets('false keeps the popover open on outside tap', (tester) async {
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            closeOnClickOutside: false,
            popoverBuilder: (context, info) => const Text('Content'),
            child: const Text('Trigger'),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);

      // Escape still dismisses.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsNothing);
    });
  });

  group('PurePopover open state via inherited scope', () {
    testWidgets('builder sees isOpen from a controller with no tap involved', (tester) async {
      final controller = MenuController();
      final seenIsOpen = <bool>[];
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            controller: controller,
            openOnTap: false,
            popoverBuilder: (context, info) => const Text('Content'),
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

    testWidgets('opening rebuilds the trigger builder at most once per toggle', (tester) async {
      final controller = MenuController();
      var builds = 0;
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            controller: controller,
            openOnTap: false,
            popoverBuilder: (context, info) => const Text('Content'),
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

  group('PurePopover on the overlay core', () {
    testWidgets('initialFocusNode focuses an item in the panel on open', (tester) async {
      final item = FocusNode(debugLabel: 'item');
      addTearDown(item.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            initialFocusNode: item,
            popoverBuilder: (context, info) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureButton(onPressed: () {}, child: const Text('First')),
                PureButton(focusNode: item, onPressed: () {}, child: const Text('Second')),
              ],
            ),
            child: const Text('Trigger'),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(item.hasPrimaryFocus, isTrue);
    });

    testWidgets('without initialFocusNode the panel container takes focus', (tester) async {
      final item = FocusNode(debugLabel: 'item');
      addTearDown(item.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => PureButton(focusNode: item, onPressed: () {}, child: const Text('Item')),
            child: const Text('Trigger'),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(item.hasFocus, isFalse);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'AnchoredOverlay container');
    });

    testWidgets('constrainToAvailableSpace caps the panel to the space below the trigger', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      const triggerKey = Key('trigger');
      BoxConstraints? constraints;

      await tester.pumpMaterialWidget(
        Align(
          alignment: const Alignment(0, 0.5),
          child: PurePopover(
            constrainToAvailableSpace: true,
            positioning: const OverlayPositionConfig(avoidCollisions: false),
            popoverBuilder: (context, info) => LayoutBuilder(
              builder: (context, value) {
                constraints = value;

                return const SizedBox(width: 100, height: 50);
              },
            ),
            child: const SizedBox(key: triggerKey, width: 80, height: 40),
          ),
        ),
      );
      await tester.tap(find.byKey(triggerKey));
      await tester.pumpAndSettle();

      final below = 600 - tester.getRect(find.byKey(triggerKey)).bottom;
      expect(constraints?.maxHeight, moreOrLessEquals(below));
    });

    testWidgets('a scaled keyed anchor places the panel at its painted rect', (tester) async {
      final anchorKey = GlobalKey();
      const triggerKey = Key('scaled-trigger');
      const popoverKey = Key('scaled-popover');

      await tester.pumpMaterialWidget(
        Stack(
          children: [
            Positioned(
              left: 100,
              top: 100,
              child: Transform.scale(
                scale: 2,
                alignment: Alignment.topLeft,
                child: SizedBox(key: anchorKey, width: 60, height: 20),
              ),
            ),
            Positioned(
              left: 400,
              top: 300,
              child: PurePopover(
                anchorKey: anchorKey,
                positioning: const OverlayPositionConfig(avoidCollisions: false),
                popoverBuilder: (context, info) => const SizedBox(key: popoverKey, width: 50, height: 20),
                child: const SizedBox(key: triggerKey, width: 40, height: 30),
              ),
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(triggerKey));
      await tester.pumpAndSettle();

      // The anchor paints at (100, 100) with size 120x40.
      expect(tester.getTopLeft(find.byKey(popoverKey)), const Offset(100, 140));
    });

    testWidgets('Escape, outside taps and the controller all reach onCloseRequested', (tester) async {
      final controller = MenuController();
      var requests = 0;
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            controller: controller,
            onCloseRequested: (hide) {
              requests++;
              hide();
            },
            popoverBuilder: (context, info) => const Text('Content'),
            child: const Text('Trigger'),
          ),
        ),
      );

      Future<void> open() async {
        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsOneWidget);
      }

      await open();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(requests, 1);

      await open();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(requests, 2);

      await open();
      controller.close();
      await tester.pumpAndSettle();
      expect(requests, 3);

      await open();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(requests, 4);
      expect(find.text('Content'), findsNothing);
    });

    testWidgets('a closed nested popover does not see its parent close', (tester) async {
      final outer = MenuController();
      var innerRequests = 0;
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            controller: outer,
            popoverBuilder: (context, info) => PurePopover(
              onCloseRequested: (hide) {
                innerRequests++;
                hide();
              },
              popoverBuilder: (context, info) => const Text('Inner content'),
              child: const Text('Inner trigger'),
            ),
            child: const Text('Outer trigger'),
          ),
        ),
      );

      outer.open();
      await tester.pumpAndSettle();
      expect(find.text('Inner trigger'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Inner trigger'), findsNothing);
      expect(innerRequests, 0);
    });

    testWidgets('Escape in a nested popover closes one level and focuses its trigger', (tester) async {
      final innerTrigger = FocusNode(debugLabel: 'inner trigger');
      addTearDown(innerTrigger.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => PurePopover(
              triggerFocusNode: innerTrigger,
              popoverBuilder: (context, info) => const Text('Inner content'),
              child: const Text('Inner trigger'),
            ),
            child: const Text('Outer trigger'),
          ),
        ),
      );

      await tester.tap(find.text('Outer trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inner trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Inner content'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Inner content'), findsNothing);
      expect(find.text('Inner trigger'), findsOneWidget);
      expect(innerTrigger.hasPrimaryFocus, isTrue);
    });

    testWidgets('closing with focus on a panel item returns focus to the trigger', (tester) async {
      final controller = MenuController();
      final trigger = FocusNode(debugLabel: 'trigger');
      final item = FocusNode(debugLabel: 'item');
      final before = FocusNode(debugLabel: 'before');
      addTearDown(trigger.dispose);
      addTearDown(item.dispose);
      addTearDown(before.dispose);
      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 20)),
            PurePopover(
              controller: controller,
              triggerFocusNode: trigger,
              initialFocusNode: item,
              popoverBuilder: (context, info) =>
                  PureButton(focusNode: item, onPressed: () {}, child: const Text('Item')),
              child: const Text('Trigger'),
            ),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      controller.open();
      await tester.pumpAndSettle();
      expect(item.hasPrimaryFocus, isTrue);

      controller.close();
      await tester.pumpAndSettle();

      expect(trigger.hasPrimaryFocus, isTrue);
    });

    testWidgets('closing keeps focus that moved outside the panel', (tester) async {
      final field = FocusNode(debugLabel: 'field');
      final trigger = FocusNode(debugLabel: 'trigger');
      addTearDown(field.dispose);
      addTearDown(trigger.dispose);
      await tester.pumpMaterialWidget(
        Column(
          children: [
            SizedBox(width: 200, child: TextField(focusNode: field)),
            const SizedBox(height: 100),
            PurePopover(
              consumeOutsideTaps: false,
              triggerFocusNode: trigger,
              popoverBuilder: (context, info) => const Text('Content'),
              child: const Text('Trigger'),
            ),
          ],
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(find.text('Content'), findsNothing);
      expect(field.hasPrimaryFocus, isTrue);
      expect(trigger.hasFocus, isFalse);
    });

    testWidgets('reversing a held exit keeps the popover open without lifecycle callbacks', (tester) async {
      var exiting = false;
      var closeRequests = 0;
      VoidCallback? pendingHide;
      final lifecycle = <String>[];
      final popover = PurePopover(
        onOpen: () => lifecycle.add('open'),
        onClose: () => lifecycle.add('close'),
        onOpenRequested: (_, show) {
          pendingHide = null;
          exiting = false;
          show();
        },
        onCloseRequested: (hide) {
          // An exit animation that has not finished yet.
          closeRequests++;
          pendingHide = hide;
          exiting = true;
        },
        popoverBuilder: (context, info) => const Text('Content'),
        child: const Text('Trigger'),
      );
      await tester.pumpMaterialWidget(
        Center(
          child: OverlayTriggerScope(isExiting: () => exiting, child: popover),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(closeRequests, 1);
      expect(pendingHide, isNotNull);
      expect(find.text('Content'), findsOneWidget);
      expect(lifecycle, ['open']);

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(closeRequests, 1);
      expect(pendingHide, isNull);
      expect(find.text('Content'), findsOneWidget);
      expect(lifecycle, ['open']);

      await tester.tap(find.text('Trigger'));
      pendingHide!();
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsNothing);
      expect(lifecycle, ['open', 'close']);
    });

    testWidgets('a deferred reversal opens the popover if the exit already finished', (tester) async {
      var exiting = false;
      late VoidCallback show;
      late VoidCallback hide;
      final lifecycle = <String>[];
      await tester.pumpMaterialWidget(
        Center(
          child: OverlayTriggerScope(
            isExiting: () => exiting,
            child: PurePopover(
              onOpen: () => lifecycle.add('open'),
              onClose: () => lifecycle.add('close'),
              onOpenRequested: (_, showOverlay) => show = showOverlay,
              onCloseRequested: (hideOverlay) {
                exiting = true;
                hide = hideOverlay;
              },
              popoverBuilder: (context, info) => const Text('Content'),
              child: const Text('Trigger'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      final initialShow = show;
      initialShow();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger'));
      await tester.tap(find.text('Trigger'));
      expect(show, isNot(same(initialShow)));

      hide();
      exiting = false;
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsNothing);

      show();
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);
      expect(lifecycle, ['open', 'close', 'open']);
    });

    testWidgets('a scope around another widget does not make the trigger reopen', (tester) async {
      var closeRequests = 0;
      await tester.pumpMaterialWidget(
        Center(
          child: OverlayTriggerScope(
            isExiting: () => true,
            child: Center(
              child: PurePopover(
                onCloseRequested: (hide) {
                  closeRequests++;
                  hide();
                },
                popoverBuilder: (context, info) => const Text('Content'),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(closeRequests, 1);
      expect(find.text('Content'), findsNothing);
    });

    testWidgets('openOnTap: false with a Focus child adds no focus stop of its own', (tester) async {
      final before = FocusNode(debugLabel: 'before');
      final child = FocusNode(debugLabel: 'child');
      final after = FocusNode(debugLabel: 'after');
      addTearDown(before.dispose);
      addTearDown(child.dispose);
      addTearDown(after.dispose);
      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 20)),
            PurePopover(
              openOnTap: false,
              popoverBuilder: (context, info) => const Text('Content'),
              child: Focus(focusNode: child, child: const SizedBox(width: 100, height: 40)),
            ),
            Focus(focusNode: after, child: const SizedBox(height: 20)),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(child.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);
    });

    testWidgets('leaving the child-owned trigger drops its hover state', (tester) async {
      final child = FocusNode(debugLabel: 'child');
      final other = FocusNode(debugLabel: 'other');
      addTearDown(child.dispose);
      addTearDown(other.dispose);
      late StateSetter rebuild;
      FocusNode? triggerFocusNode;
      Set<WidgetState> states = {};
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;

            return Center(
              child: PurePopover(
                triggerFocusNode: triggerFocusNode,
                popoverBuilder: (context, info) => const Text('Content'),
                builder: (context, state, child) {
                  states = state.states;

                  return child!;
                },
                child: Focus(focusNode: child, child: const SizedBox(width: 100, height: 40)),
              ),
            );
          },
        ),
      );

      final gesture = await startHover(tester, find.byType(Focus).last);
      expect(states, contains(WidgetState.hovered));

      // The trigger becomes a PureButton carrying another node; the pointer
      // leaves while the child-owned trigger is not built.
      rebuild(() => triggerFocusNode = other);
      await tester.pump();
      await endHover(tester, gesture);

      rebuild(() => triggerFocusNode = null);
      await tester.pump();
      expect(states, isNot(contains(WidgetState.hovered)));
    });

    testWidgets('disposing during the keyboard press flash leaves no timer', (tester) async {
      final child = FocusNode(debugLabel: 'child');
      addTearDown(child.dispose);
      await tester.pumpMaterialWidget(
        PurePopover(
          popoverBuilder: (context, info) => const Text('Content'),
          child: Focus(focusNode: child, child: const SizedBox(width: 100, height: 40)),
        ),
      );
      child.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('closeOnClickOutside: false lets outside taps through', (tester) async {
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
                closeOnClickOutside: false,
                popoverBuilder: (context, info) => const Text('Content'),
                child: const Text('Trigger'),
              ),
            ),
          ],
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.text('Content'), findsOneWidget);
      expect(backgroundTaps, 1);
    });

    testWidgets('a view resize reaches onCloseRequested', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      VoidCallback? heldHide;
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            onCloseRequested: (hide) => heldHide = hide,
            popoverBuilder: (context, info) => const Text('Content'),
            child: const Text('Trigger'),
          ),
        ),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(700, 600);
      await tester.pumpAndSettle();
      expect(heldHide, isNotNull);
      expect(find.text('Content'), findsOneWidget);

      heldHide!();
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsNothing);
    });

    testWidgets('openOnTap: false with a Focus child returns focus to that child', (tester) async {
      final controller = MenuController();
      final before = FocusNode(debugLabel: 'before');
      final child = FocusNode(debugLabel: 'child');
      addTearDown(before.dispose);
      addTearDown(child.dispose);
      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 20)),
            PurePopover(
              controller: controller,
              openOnTap: false,
              popoverBuilder: (context, info) => const Text('Content'),
              child: Focus(focusNode: child, child: const SizedBox(width: 100, height: 40)),
            ),
          ],
        ),
      );
      before.requestFocus();
      await tester.pump();

      controller.open();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(child.hasPrimaryFocus, isTrue);
    });

    testWidgets('closing the outer popover with focus in the inner panel focuses the outer trigger', (tester) async {
      final outer = MenuController();
      final outerTrigger = FocusNode(debugLabel: 'outer trigger');
      final innerItem = FocusNode(debugLabel: 'inner item');
      addTearDown(outerTrigger.dispose);
      addTearDown(innerItem.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            controller: outer,
            triggerFocusNode: outerTrigger,
            popoverBuilder: (context, info) => PurePopover(
              initialFocusNode: innerItem,
              popoverBuilder: (context, info) =>
                  PureButton(focusNode: innerItem, onPressed: () {}, child: const Text('Inner item')),
              child: const Text('Inner trigger'),
            ),
            child: const Text('Outer trigger'),
          ),
        ),
      );

      await tester.tap(find.text('Outer trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inner trigger'));
      await tester.pumpAndSettle();
      expect(innerItem.hasPrimaryFocus, isTrue);

      outer.close();
      await tester.pumpAndSettle();

      expect(find.text('Inner trigger'), findsNothing);
      expect(outerTrigger.hasPrimaryFocus, isTrue);
    });

    for (final (name, outer) in <(String, PurePopover Function(Widget))>[
      (
        'closeOnClickOutside: false',
        (panel) => PurePopover(
          closeOnClickOutside: false,
          popoverBuilder: (context, info) => panel,
          child: const Text('Outer trigger'),
        ),
      ),
      (
        'consumeOutsideTaps: false',
        (panel) => PurePopover(
          consumeOutsideTaps: false,
          popoverBuilder: (context, info) => panel,
          child: const Text('Outer trigger'),
        ),
      ),
    ]) {
      testWidgets('a nested popover does not consume taps the outer one lets through ($name)', (tester) async {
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
                child: outer(
                  PurePopover(
                    popoverBuilder: (context, info) => const Text('Inner content'),
                    child: const Text('Inner trigger'),
                  ),
                ),
              ),
            ],
          ),
        );

        await tester.tap(find.text('Outer trigger'));
        await tester.pumpAndSettle();
        expect(find.text('Inner trigger'), findsOneWidget);

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(backgroundTaps, 1);
      });
    }

    testWidgets('an open nested popover follows the outer one on outside taps', (tester) async {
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
                popoverBuilder: (context, info) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(width: 200, height: 40, child: Text('Outer panel')),
                    PurePopover(
                      popoverBuilder: (context, info) => const Text('Inner content'),
                      child: const Text('Inner trigger'),
                    ),
                  ],
                ),
                child: const Text('Outer trigger'),
              ),
            ),
          ],
        ),
      );

      await tester.tap(find.text('Outer trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inner trigger'));
      await tester.pumpAndSettle();

      // A tap elsewhere in the outer panel is inside the shared tap region.
      await tester.tap(find.text('Outer panel'));
      await tester.pumpAndSettle();
      expect(find.text('Inner content'), findsOneWidget);

      // A tap outside both closes both and, as the outer one asks, passes through.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Outer panel'), findsNothing);
      expect(find.text('Inner content'), findsNothing);
      expect(backgroundTaps, 1);
    });

    testWidgets('Enter during a pointer press does not cut the press short', (tester) async {
      final child = FocusNode(debugLabel: 'child');
      addTearDown(child.dispose);
      Set<WidgetState> states = {};
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Content'),
            builder: (context, state, child) {
              states = state.states;

              return child!;
            },
            child: Focus(focusNode: child, child: const SizedBox(width: 100, height: 40)),
          ),
        ),
      );
      child.requestFocus();
      await tester.pump();

      final gesture = await tester.startGesture(tester.getCenter(find.byType(Focus).last));
      await tester.pump();
      expect(states, contains(WidgetState.pressed));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 150));
      expect(states, contains(WidgetState.pressed));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(states, isNot(contains(WidgetState.pressed)));
    });

    testWidgets('a FocusScope child is content, not the trigger node', (tester) async {
      final scope = FocusScopeNode(debugLabel: 'child scope');
      addTearDown(scope.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Content'),
            child: FocusScope(node: scope, child: const Text('Trigger')),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);
    });

    testWidgets('an ancestor scroll reaches onCloseRequested', (tester) async {
      var requests = 0;
      await tester.pumpMaterialWidget(
        ListView(
          children: [
            const SizedBox(height: 100),
            PurePopover(
              onCloseRequested: (hide) {
                requests++;
                hide();
              },
              popoverBuilder: (context, info) => const Text('Content'),
              child: const Text('Trigger'),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -50));
      await tester.pumpAndSettle();

      expect(requests, 1);
      expect(find.text('Content'), findsNothing);
    });

    testWidgets('opening a sibling popover closes the open one', (tester) async {
      await tester.pumpMaterialWidget(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PurePopover(
              consumeOutsideTaps: false,
              popoverBuilder: (context, info) => const Text('Content A'),
              child: const Text('Trigger A'),
            ),
            const SizedBox(height: 100),
            PurePopover(popoverBuilder: (context, info) => const Text('Content B'), child: const Text('Trigger B')),
          ],
        ),
      );

      await tester.tap(find.text('Trigger A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger B'));
      await tester.pumpAndSettle();

      expect(find.text('Content A'), findsNothing);
      expect(find.text('Content B'), findsOneWidget);
    });
  });

  group('PurePopover after the overlay review', () {
    testWidgets('the child-owned keyboard flash does not clear a pointer press started during it', (tester) async {
      final child = FocusNode(debugLabel: 'child');
      addTearDown(child.dispose);
      Set<WidgetState> states = {};
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Content'),
            builder: (context, state, child) {
              states = state.states;

              return child!;
            },
            child: Focus(focusNode: child, child: const SizedBox(width: 100, height: 40)),
          ),
        ),
      );
      child.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 20));
      expect(states, contains(WidgetState.pressed));

      // The panel opened over nothing at this point: press the trigger.
      final trigger = find.byWidgetPredicate((widget) => widget is Focus && widget.focusNode == child);
      final gesture = await tester.startGesture(tester.getCenter(trigger));
      await tester.pump(const Duration(milliseconds: 300));
      expect(states, contains(WidgetState.pressed), reason: 'the finger is still down');

      await gesture.up();
      await tester.pumpAndSettle();
      expect(states, isNot(contains(WidgetState.pressed)));
    });

    testWidgets('Home in a text field in the panel moves the caret, not the focus', (tester) async {
      final text = TextEditingController(text: 'hello');
      final field = FocusNode();
      addTearDown(text.dispose);
      addTearDown(field.dispose);
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            controller: controller,
            popoverBuilder: (context, info) => SizedBox(
              width: 160,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PureButton(onPressed: () {}, child: const Text('A')),
                  TextField(controller: text, focusNode: field),
                ],
              ),
            ),
            child: const Text('Trigger'),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      field.requestFocus();
      await tester.pumpAndSettle();
      text.selection = const TextSelection.collapsed(offset: 5);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue, reason: 'Home moved focus out of the field');
      expect(text.selection.baseOffset, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('initialFocusNode attached to the trigger falls back to the first panel item', (tester) async {
      final trigger = FocusNode(debugLabel: 'trigger');
      addTearDown(trigger.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: PurePopover(
            triggerFocusNode: trigger,
            initialFocusNode: trigger,
            popoverBuilder: (context, info) => PureButton(onPressed: () {}, child: const Text('Item')),
            child: const Text('Trigger'),
          ),
        ),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(Focus.of(tester.element(find.text('Item'))).hasPrimaryFocus, isTrue);
    });

    testWidgets('controller.open(position:) places the panel at the position', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.topLeft,
          child: PurePopover(
            controller: controller,
            popoverBuilder: (context, info) => const SizedBox.square(key: Key('panel'), dimension: 50),
            child: const SizedBox.square(dimension: 300),
          ),
        ),
      );
      controller.open(position: const Offset(100, 120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('panel'))), const Offset(100, 120));
    });
  });
}
