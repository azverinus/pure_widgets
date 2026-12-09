import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../semantics/semantics_test_utils.dart';
import '../test_helpers.dart';

/// The smallest owner of an [AnchoredOverlay]: a [RawMenuAnchor] whose
/// overlay builder returns one, as every overlay widget does.
class _Anchor extends StatelessWidget {
  const _Anchor({
    required this.controller,
    required this.panel,
    this.child = const SizedBox(width: 80, height: 30),
    this.positioning = const OverlayPositionConfig(),
    this.constrainToAvailableSpace = false,
    this.closeOnTapOutside = true,
    this.initialFocusNode,
    this.avoidViewInsets = false,
    this.useRootOverlay = false,
    this.anchorKey,
    this.onCloseRequested,
  });

  final MenuController controller;
  final Widget panel;
  final Widget child;
  final OverlayPositionConfig positioning;
  final bool constrainToAvailableSpace;
  final bool closeOnTapOutside;
  final FocusNode? initialFocusNode;
  final bool avoidViewInsets;
  final bool useRootOverlay;
  final GlobalKey? anchorKey;
  final RawMenuAnchorCloseRequestedCallback? onCloseRequested;

  @override
  Widget build(BuildContext context) => RawMenuAnchor(
    controller: controller,
    useRootOverlay: useRootOverlay,
    onCloseRequested: onCloseRequested ?? (hide) => hide(),
    overlayBuilder: (context, info) => AnchoredOverlay(
      info: AnchoredOverlay.anchorInfo(context, info, anchorKey: anchorKey),
      positioning: positioning,
      constrainToAvailableSpace: constrainToAvailableSpace,
      closeOnTapOutside: closeOnTapOutside,
      initialFocusNode: initialFocusNode,
      avoidViewInsets: avoidViewInsets,
      child: panel,
    ),
    child: child,
  );
}

/// Panel content that claims focus as it mounts, before the overlay's first
/// frame ends.
class _FocusOnMount extends StatefulWidget {
  const _FocusOnMount({required this.focusNode});

  final FocusNode focusNode;

  @override
  State<_FocusOnMount> createState() => _FocusOnMountState();
}

class _FocusOnMountState extends State<_FocusOnMount> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Focus(focusNode: widget.focusNode, child: const SizedBox.square(dimension: 10));
}

Matcher _closeTo(double value) => moreOrLessEquals(value, epsilon: 0.5);

Widget _items([int count = 2]) => SizedBox(
  width: 120,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [for (var i = 1; i <= count; i++) PureButton(onPressed: () {}, child: Text('Item $i'))],
  ),
);

bool _focused(WidgetTester tester, String label) => Focus.of(tester.element(find.text(label))).hasFocus;

String? _primaryLabel() => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  group('AnchoredOverlay keyboard', () {
    testWidgets('arrow keys and Home/End move focus between overlay items', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, panel: _items()),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 1'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 2'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 1'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 2'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 1'), isTrue);
    });

    testWidgets('Home and End reveal the target in a scrolling panel', (tester) async {
      final controller = MenuController();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            panel: SizedBox(
              width: 120,
              height: 100,
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    for (var i = 1; i <= 20; i++)
                      PureButton(
                        onPressed: () {},
                        child: SizedBox(height: 40, child: Text('Item $i')),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 20'), isTrue);
      expect(scroll.offset, scroll.position.maxScrollExtent);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 1'), isTrue);
      expect(scroll.offset, 0);
    });

    testWidgets('Escape closes through the controller', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, panel: _items()),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(find.text('Item 1'), findsNothing);
    });

    testWidgets('Escape in a nested overlay closes only that level', (tester) async {
      final outer = MenuController();
      final inner = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: outer,
            panel: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Outer panel'),
                _Anchor(controller: inner, panel: const Text('Inner panel')),
              ],
            ),
          ),
        ),
      );
      outer.open();
      await tester.pumpAndSettle();
      inner.open();
      await tester.pumpAndSettle();
      expect(find.text('Inner panel'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(inner.isOpen, isFalse);
      expect(outer.isOpen, isTrue);
      expect(find.text('Outer panel'), findsOneWidget);
    });

    Widget removable(ValueNotifier<bool> showSecond, FocusNode second) => ValueListenableBuilder(
      valueListenable: showSecond,
      builder: (context, show, child) => SizedBox(
        width: 120,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PureButton(key: const ValueKey(1), onPressed: () {}, child: const Text('Item 1')),
            if (show)
              PureButton(key: const ValueKey(2), onPressed: () {}, focusNode: second, child: const Text('Item 2')),
            PureButton(key: const ValueKey(3), onPressed: () {}, child: const Text('Item 3')),
          ],
        ),
      ),
    );

    testWidgets('Home still works after the focused item is removed', (tester) async {
      final controller = MenuController();
      final second = FocusNode(debugLabel: 'second');
      final showSecond = ValueNotifier(true);
      addTearDown(second.dispose);
      addTearDown(showSecond.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, initialFocusNode: second, panel: removable(showSecond, second)),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(second.hasPrimaryFocus, isTrue);

      showSecond.value = false;
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 3'), isTrue);
    });

    testWidgets('Escape still closes one level after the focused item is removed', (tester) async {
      final outer = MenuController();
      final inner = MenuController();
      final second = FocusNode(debugLabel: 'second');
      final showSecond = ValueNotifier(true);
      addTearDown(second.dispose);
      addTearDown(showSecond.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: outer,
            panel: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Outer panel'),
                _Anchor(controller: inner, initialFocusNode: second, panel: removable(showSecond, second)),
              ],
            ),
          ),
        ),
      );
      outer.open();
      await tester.pumpAndSettle();
      inner.open();
      await tester.pumpAndSettle();
      expect(second.hasPrimaryFocus, isTrue);

      showSecond.value = false;
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(inner.isOpen, isFalse);
      expect(outer.isOpen, isTrue);
    });
  });

  group('AnchoredOverlay closing', () {
    testWidgets('Escape and outside taps reach onCloseRequested, which can hold the panel', (tester) async {
      final controller = MenuController();
      var requests = 0;
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, panel: _items(), onCloseRequested: (hide) => requests++),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(controller.isOpen, isTrue);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(requests, 2);
      expect(controller.isOpen, isTrue);
    });

    testWidgets('an outside tap closes; closeOnTapOutside: false keeps it open', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, panel: _items()),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);

      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, panel: _items(), closeOnTapOutside: false),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
    });
  });

  group('AnchoredOverlay container focus', () {
    testWidgets('the container takes focus on open and is not a Tab stop', (tester) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, panel: _items()),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(_primaryLabel(), 'AnchoredOverlay container');

      final visited = <String?>[];
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        visited.add(_primaryLabel());
      }
      expect(visited, isNot(contains('AnchoredOverlay container')));
      expect(_focused(tester, 'Item 1') || _focused(tester, 'Item 2'), isTrue, reason: 'Traversal stays in the panel.');
    });

    testWidgets('content with autofocus takes focus instead of the container', (tester) async {
      final controller = MenuController();
      final field = FocusNode(debugLabel: 'filter');
      addTearDown(field.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            panel: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 120, child: TextField(focusNode: field, autofocus: true)),
                PureButton(onPressed: () {}, child: const Text('Item 1')),
              ],
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue);
    });

    testWidgets('non-interactive content is not marked focusable by the container', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            panel: const Column(mainAxisSize: MainAxisSize.min, children: [Text('Line 1'), Text('Line 2')]),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      // Nothing in the tree may be focusable: the trigger is a plain box and
      // the panel holds only text, so a focusable node can only come from the
      // container's focus node.
      final focusable = <SemanticsNode>[];
      bool visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.flagsCollection.isFocused != Tristate.none || data.hasAction(SemanticsAction.focus)) {
          focusable.add(node);
        }
        node.visitChildren(visit);

        return true;
      }

      visit(semanticsRootOf(tester));
      expect(tester.getSemantics(find.text('Line 1')).label, contains('Line 1'));
      expect(focusable, isEmpty);
      handle.dispose();
    });

    testWidgets('clearItemFocus moves focus from an item to the container', (tester) async {
      final controller = MenuController();
      late BuildContext panelContext;
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            panel: Builder(
              builder: (context) {
                panelContext = context;

                return _items();
              },
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 1'), isTrue);

      AnchoredOverlay.clearItemFocus(panelContext);
      await tester.pump();
      expect(_primaryLabel(), 'AnchoredOverlay container');
    });

    testWidgets('clearItemFocus leaves focus outside the panel alone', (tester) async {
      final controller = MenuController();
      final outside = FocusNode(debugLabel: 'outside');
      addTearDown(outside.dispose);
      late BuildContext panelContext;
      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: outside, child: const SizedBox.square(dimension: 10)),
            _Anchor(
              controller: controller,
              closeOnTapOutside: false,
              panel: Builder(
                builder: (context) {
                  panelContext = context;

                  return _items();
                },
              ),
            ),
          ],
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      outside.requestFocus();
      await tester.pump();

      AnchoredOverlay.clearItemFocus(panelContext);
      await tester.pump();
      expect(outside.hasPrimaryFocus, isTrue);
    });

    testWidgets('focusContainer pulls focus back into the panel', (tester) async {
      final controller = MenuController();
      final outside = FocusNode(debugLabel: 'outside');
      addTearDown(outside.dispose);
      late BuildContext panelContext;
      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: outside, child: const SizedBox.square(dimension: 10)),
            _Anchor(
              controller: controller,
              closeOnTapOutside: false,
              panel: Builder(
                builder: (context) {
                  panelContext = context;

                  return _items();
                },
              ),
            ),
          ],
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      outside.requestFocus();
      await tester.pump();

      AnchoredOverlay.focusContainer(panelContext);
      await tester.pump();
      expect(_primaryLabel(), 'AnchoredOverlay container');
    });

    testWidgets('the helpers do nothing outside an AnchoredOverlay', (tester) async {
      await tester.pumpMaterialWidget(const SizedBox());
      final context = tester.element(find.byType(SizedBox).last);
      AnchoredOverlay.clearItemFocus(context);
      AnchoredOverlay.focusContainer(context);
      expect(tester.takeException(), isNull);
    });
  });

  group('AnchoredOverlay initialFocusNode', () {
    testWidgets('focuses the given item after the first frame', (tester) async {
      final controller = MenuController();
      final second = FocusNode(debugLabel: 'second');
      addTearDown(second.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            initialFocusNode: second,
            panel: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureButton(onPressed: () {}, child: const Text('Item 1')),
                PureButton(onPressed: () {}, focusNode: second, child: const Text('Item 2')),
              ],
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(second.hasPrimaryFocus, isTrue);
    });

    testWidgets('reveals the item in a scrolling panel', (tester) async {
      final controller = MenuController();
      final last = FocusNode(debugLabel: 'last');
      final scroll = ScrollController();
      addTearDown(last.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            initialFocusNode: last,
            panel: SizedBox(
              width: 120,
              height: 100,
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    for (var i = 1; i <= 20; i++)
                      PureButton(
                        onPressed: () {},
                        focusNode: i == 20 ? last : null,
                        child: SizedBox(height: 40, child: Text('Item $i')),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(last.hasPrimaryFocus, isTrue);
      expect(scroll.offset, scroll.position.maxScrollExtent);
    });

    testWidgets('falls back to the first focusable item when the node is not in the panel', (tester) async {
      final controller = MenuController();
      final detached = FocusNode(debugLabel: 'detached');
      addTearDown(detached.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, initialFocusNode: detached, panel: _items()),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 1'), isTrue);
    });

    testWidgets('falls back past a disabled item', (tester) async {
      final controller = MenuController();
      final disabled = FocusNode(debugLabel: 'disabled');
      addTearDown(disabled.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            initialFocusNode: disabled,
            panel: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureButton(enabled: false, onPressed: () {}, focusNode: disabled, child: const Text('Item 1')),
                PureButton(onPressed: () {}, child: const Text('Item 2')),
              ],
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 2'), isTrue);
    });

    testWidgets('stays on the container when nothing can take focus', (tester) async {
      final controller = MenuController();
      final detached = FocusNode(debugLabel: 'detached');
      addTearDown(detached.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(controller: controller, initialFocusNode: detached, panel: const Text('Text only')),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(_primaryLabel(), 'AnchoredOverlay container');
    });

    testWidgets('keeps focus that panel content already took', (tester) async {
      final controller = MenuController();
      final second = FocusNode(debugLabel: 'second');
      final field = FocusNode(debugLabel: 'field');
      addTearDown(second.dispose);
      addTearDown(field.dispose);
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            initialFocusNode: second,
            panel: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FocusOnMount(focusNode: field),
                PureButton(onPressed: () {}, focusNode: second, child: const Text('Item 2')),
              ],
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue);
    });
  });

  group('AnchoredOverlay semantics', () {
    testWidgets("a trigger's merge request does not reach panel buttons", (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();
      // The shape every trigger uses (ticket 05): the trigger owns one node and
      // asks the button inside to merge into it.
      await tester.pumpMaterialWidget(
        Center(
          child: Semantics(
            container: true,
            expanded: true,
            child: MergePureButtonSemantics(
              child: _Anchor(
                controller: controller,
                panel: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      container: true,
                      textField: true,
                      label: 'Search',
                      child: const SizedBox(width: 100, height: 40),
                    ),
                    PureButton(semanticLabel: 'Clear', onPressed: () {}, child: const SizedBox.square(dimension: 24)),
                    PureButton(semanticLabel: 'Apply', onPressed: () {}, child: const SizedBox.square(dimension: 24)),
                  ],
                ),
                child: PureButton(onPressed: () {}, child: const Text('Trigger')),
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final clear = tester.getSemantics(find.bySemanticsLabel('Clear'));
      final data = clear.getSemanticsData();
      expect(data.label, 'Clear');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.focus), isTrue);
      expect(tester.getSemantics(find.bySemanticsLabel('Apply')).getSemanticsData().label, 'Apply');
      expect(tester.getSemantics(find.bySemanticsLabel('Search')).getSemanticsData().label, 'Search');
      expect(tester.getSemantics(find.text('Trigger')).getSemanticsData().label, 'Trigger');
      handle.dispose();
    });
    testWidgets('a panel button stays its own node next to plain text', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Center(
          child: Semantics(
            container: true,
            expanded: true,
            child: MergePureButtonSemantics(
              child: _Anchor(
                controller: controller,
                panel: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('No results'),
                    PureButton(semanticLabel: 'Clear', onPressed: () {}, child: const SizedBox.square(dimension: 24)),
                  ],
                ),
                child: PureButton(onPressed: () {}, child: const Text('Trigger')),
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final clear = tester.getSemantics(find.bySemanticsLabel('Clear')).getSemanticsData();
      expect(clear.label, 'Clear');
      expect(clear.flagsCollection.isButton, isTrue);
      final text = tester.getSemantics(find.text('No results')).getSemanticsData();
      expect(text.label, 'No results');
      expect(text.flagsCollection.isButton, isFalse);
      handle.dispose();
    });
  });

  group('AnchoredOverlay sizing', () {
    testWidgets('constrainToAvailableSpace caps the panel to the space beside the anchor', (tester) async {
      final controller = MenuController();
      BoxConstraints? constraints;
      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 200),
            child: _Anchor(
              controller: controller,
              constrainToAvailableSpace: true,
              positioning: const OverlayPositionConfig(avoidCollisions: false),
              panel: LayoutBuilder(
                builder: (context, value) {
                  constraints = value;

                  return const SizedBox(width: 100, height: 400);
                },
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(constraints?.maxHeight, _closeTo(200));
    });

    testWidgets('without constrainToAvailableSpace the panel may grow past the anchor side', (tester) async {
      final controller = MenuController();
      BoxConstraints? constraints;
      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.bottomCenter,
          child: _Anchor(
            controller: controller,
            panel: LayoutBuilder(
              builder: (context, value) {
                constraints = value;

                return const SizedBox(width: 100, height: 400);
              },
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(constraints?.maxHeight, tester.view.physicalSize.height / tester.view.devicePixelRatio);
    });
  });

  group('AnchoredOverlay view safety', () {
    for (final constrained in [false, true]) {
      testWidgets('excludes the keyboard with collisions off (constrained: $constrained)', (tester) async {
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
                  child: _Anchor(
                    controller: controller,
                    avoidViewInsets: true,
                    constrainToAvailableSpace: constrained,
                    positioning: const OverlayPositionConfig(avoidCollisions: false),
                    panel: const SizedBox(key: panelKey, width: 100, height: 200),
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

    testWidgets('re-fits when consumed safe-area insets change', (tester) async {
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
                child: _Anchor(
                  controller: controller,
                  avoidViewInsets: true,
                  constrainToAvailableSpace: true,
                  positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                  panel: const SizedBox(key: panelKey, width: 100, height: 400),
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

    testWidgets('respects the safe top in a scaled nested Overlay', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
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
                        child: _Anchor(
                          controller: controller,
                          avoidViewInsets: true,
                          panel: const SizedBox(key: panelKey, width: 300, height: 600),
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

    for (final useRootOverlay in [false, true]) {
      for (final offset in [0.0, 200.0]) {
        testWidgets('a nested panel inherits view safety, root=$useRootOverlay at offset $offset', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(800, 600);
          addTearDown(tester.view.reset);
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
                            child: _Anchor(
                              controller: outer,
                              useRootOverlay: useRootOverlay,
                              avoidViewInsets: true,
                              panel: _Anchor(
                                controller: inner,
                                useRootOverlay: !useRootOverlay,
                                positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                                panel: const SizedBox(key: panelKey, width: 300, height: 600),
                              ),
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
                child: _Anchor(
                  controller: outer,
                  avoidViewInsets: true,
                  panel: SizedBox(
                    width: 250,
                    height: 260,
                    child: Overlay.wrap(
                      key: intermediaryKey,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: _Anchor(
                          controller: inner,
                          useRootOverlay: true,
                          positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                          panel: const SizedBox(key: panelKey, width: 300, height: 600),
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

    for (final useRootOverlay in [false, true]) {
      testWidgets('RawMenuAnchorGroup resets overlay inheritance to root=$useRootOverlay', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);
        final outer = MenuController();
        final inner = MenuController();
        final group = MenuController();
        const targetKey = Key('group target overlay');
        const panelKey = Key('group panel');
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(viewPadding: const EdgeInsets.only(top: 80, bottom: 60)),
              child: Overlay.wrap(
                child: Center(
                  child: _Anchor(
                    controller: outer,
                    useRootOverlay: !useRootOverlay,
                    avoidViewInsets: true,
                    panel: SizedBox(
                      width: 250,
                      height: 260,
                      child: Overlay.wrap(
                        key: targetKey,
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: RawMenuAnchorGroup(
                            controller: group,
                            child: _Anchor(
                              controller: inner,
                              useRootOverlay: useRootOverlay,
                              positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
                              panel: const SizedBox(key: panelKey, width: 300, height: 600),
                            ),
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
  });

  group('AnchoredOverlay.anchorInfo', () {
    testWidgets('an anchor key under Transform.scale anchors to the painted rect', (tester) async {
      final controller = MenuController();
      final anchorKey = GlobalKey();
      const overlayKey = Key('overlay');
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            anchorKey: anchorKey,
            positioning: const OverlayPositionConfig(alignment: OverlayAlignment.center, avoidCollisions: false),
            panel: const SizedBox(key: overlayKey, width: 60, height: 30),
            child: Transform.scale(
              scale: 2,
              child: SizedBox(key: anchorKey, width: 50, height: 20, child: const Text('Anchor')),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final anchorRect = tester.getRect(find.byKey(anchorKey));
      final overlayRect = tester.getRect(find.byKey(overlayKey));
      expect(anchorRect.width, 100);
      expect(overlayRect.center.dx, _closeTo(anchorRect.center.dx));
      expect(overlayRect.top, _closeTo(anchorRect.bottom));
    });

    testWidgets('an anchor key under Transform.rotate uses the bounding box', (tester) async {
      final controller = MenuController();
      final anchorKey = GlobalKey();
      const overlayKey = Key('overlay');
      await tester.pumpMaterialWidget(
        Center(
          child: _Anchor(
            controller: controller,
            anchorKey: anchorKey,
            positioning: const OverlayPositionConfig(alignment: OverlayAlignment.center, avoidCollisions: false),
            panel: const SizedBox(key: overlayKey, width: 60, height: 30),
            child: Transform.rotate(
              angle: math.pi / 2,
              child: SizedBox(key: anchorKey, width: 100, height: 20, child: const Text('Anchor')),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final anchorRect = tester.getRect(find.byKey(anchorKey));
      final overlayRect = tester.getRect(find.byKey(overlayKey));
      expect(anchorRect.width, _closeTo(20));
      expect(anchorRect.height, _closeTo(100));
      expect(overlayRect.center.dx, _closeTo(anchorRect.center.dx));
      expect(overlayRect.top, _closeTo(anchorRect.bottom));
    });

    testWidgets('an anchor key elsewhere in the tree anchors the panel to it', (tester) async {
      final controller = MenuController();
      final anchorKey = GlobalKey();
      const overlayKey = Key('overlay');
      await tester.pumpMaterialWidget(
        Column(
          children: [
            _Anchor(
              controller: controller,
              anchorKey: anchorKey,
              positioning: const OverlayPositionConfig(avoidCollisions: false),
              panel: const SizedBox(key: overlayKey, width: 60, height: 30),
            ),
            const SizedBox(height: 100),
            SizedBox(key: anchorKey, width: 40, height: 20),
          ],
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      final anchorRect = tester.getRect(find.byKey(anchorKey));
      final overlayRect = tester.getRect(find.byKey(overlayKey));
      expect(overlayRect.topLeft, anchorRect.bottomLeft);
    });

    testWidgets('without a key, or with an unmounted one, the info is unchanged', (tester) async {
      final controller = MenuController();
      final unmounted = GlobalKey();
      final infos = <(RawMenuOverlayInfo, RawMenuOverlayInfo, RawMenuOverlayInfo)>[];
      await tester.pumpMaterialWidget(
        Center(
          child: RawMenuAnchor(
            controller: controller,
            overlayBuilder: (context, info) {
              infos.add((
                info,
                AnchoredOverlay.anchorInfo(context, info, anchorKey: null),
                AnchoredOverlay.anchorInfo(context, info, anchorKey: unmounted),
              ));

              return AnchoredOverlay(info: info, child: const SizedBox.square(dimension: 10));
            },
            child: const SizedBox(width: 80, height: 30),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(infos, isNotEmpty);
      for (final (info, withoutKey, withUnmounted) in infos) {
        expect(identical(withoutKey, info), isTrue);
        expect(identical(withUnmounted, info), isTrue);
      }
    });
  });

  group('AnchoredOverlay keys and text fields', () {
    Future<MenuController> openPanel(WidgetTester tester, Widget panel) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.topLeft,
          child: _Anchor(controller: controller, panel: panel),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      return controller;
    }

    testWidgets('Home in a text field in the panel moves the caret, not the focus', (tester) async {
      final text = TextEditingController(text: 'hello');
      final field = FocusNode();
      addTearDown(text.dispose);
      addTearDown(field.dispose);
      await openPanel(
        tester,
        SizedBox(
          width: 160,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PureButton(onPressed: () {}, child: const Text('A')),
              TextField(controller: text, focusNode: field),
              PureButton(onPressed: () {}, child: const Text('B')),
            ],
          ),
        ),
      );
      field.requestFocus();
      await tester.pumpAndSettle();
      text.selection = const TextSelection.collapsed(offset: 5);
      expect(field.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue, reason: 'Home moved focus out of the field');
      expect(text.selection.baseOffset, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue, reason: 'End moved focus out of the field');
      expect(text.selection.baseOffset, 5);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('Arrow Up and Down in a multiline field in the panel move the caret, not the focus', (tester) async {
      final text = TextEditingController(text: 'one\ntwo\nthree');
      final field = FocusNode();
      addTearDown(text.dispose);
      addTearDown(field.dispose);
      await openPanel(
        tester,
        SizedBox(
          width: 160,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: text, focusNode: field, maxLines: 3),
              PureButton(onPressed: () {}, child: const Text('B')),
            ],
          ),
        ),
      );
      field.requestFocus();
      await tester.pumpAndSettle();
      text.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();
      expect(field.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue, reason: 'Arrow Down moved focus out of the field');
      final afterDown = text.selection.baseOffset;
      expect(afterDown, 4, reason: 'the caret did not move to the second line');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue, reason: 'Arrow Up moved focus out of the field');
      expect(text.selection.baseOffset, 0, reason: 'the caret did not move up');
    });

    testWidgets('Arrow Down leaves a single-line field for the next item', (tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      await openPanel(
        tester,
        SizedBox(
          width: 160,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(focusNode: field),
              PureButton(onPressed: () {}, child: const Text('B')),
            ],
          ),
        ),
      );
      field.requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'B'), isTrue);
    });

    testWidgets('Escape in a text field in the panel still closes it', (tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      final controller = await openPanel(tester, SizedBox(width: 160, child: TextField(focusNode: field)));
      field.requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
    });

    testWidgets('Arrow Down in the panel does not scroll the list the anchor sits in', (tester) async {
      // A tab's Navigator (nested Overlay) inside a PageView, on the second
      // page; the anchor sits in that page's vertical list.
      final controller = MenuController();
      final page = ScrollController();
      final pages = PageController(initialPage: 1);
      addTearDown(page.dispose);
      addTearDown(pages.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => PageView(
            controller: pages,
            children: [
              const SizedBox.expand(),
              Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (_) => ListView(
                      controller: page,
                      children: [
                        const SizedBox(height: 100),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _Anchor(
                            controller: controller,
                            panel: SizedBox(
                              width: 200,
                              height: 120,
                              child: ListView(
                                children: [
                                  for (var i = 0; i < 8; i++)
                                    PureButton(
                                      onPressed: () {},
                                      child: SizedBox(height: 40, child: Text('Item $i')),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2000),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      // Control: End goes through requestFocusInView and leaves the page alone.
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(page.offset, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();

      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(_focused(tester, 'Item 5'), isTrue);
      expect(page.offset, 0, reason: 'Arrow Down scrolled the page list behind the panel');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Item 6'), isTrue);
      expect(page.offset, 0, reason: 'Tab scrolled the page list behind the panel');
    });

    testWidgets('Arrow Down wraps from a nested anchor trigger at the end of the panel', (tester) async {
      final sub = MenuController();
      await openPanel(
        tester,
        SizedBox(
          width: 160,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PureButton(onPressed: () {}, child: const Text('A')),
              _Anchor(
                controller: sub,
                panel: const SizedBox.square(dimension: 40),
                child: PureButton(onPressed: sub.open, child: const Text('Sub')),
              ),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Sub'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'A'), isTrue, reason: 'Arrow Down did not wrap, as it does from any other item');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Sub'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'A'), isTrue, reason: 'Arrow Up from the nested trigger');
    });

    testWidgets('an initialFocusNode attached outside the panel falls back to the first item', (tester) async {
      final controller = MenuController();
      final trigger = FocusNode(debugLabel: 'trigger');
      addTearDown(trigger.dispose);
      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.topLeft,
          child: _Anchor(
            controller: controller,
            initialFocusNode: trigger,
            panel: _items(1),
            child: PureButton(focusNode: trigger, onPressed: () {}, child: const Text('Trigger')),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();

      expect(_focused(tester, 'Item 1'), isTrue, reason: 'focus went to ${_primaryLabel()}');
    });
  });

  group('AnchoredOverlay at a position', () {
    Future<MenuController> pumpAnchor(WidgetTester tester, {GlobalKey? anchorKey}) async {
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Anchor(
                  controller: controller,
                  anchorKey: anchorKey,
                  panel: const SizedBox.square(key: Key('panel'), dimension: 50),
                  child: const SizedBox.square(dimension: 300),
                ),
                SizedBox.square(key: anchorKey, dimension: 40),
              ],
            ),
          ),
        ),
      );

      return controller;
    }

    testWidgets('MenuController.open(position:) places the panel at the position', (tester) async {
      final controller = await pumpAnchor(tester);
      controller.open(position: const Offset(100, 120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('panel'))), const Offset(120, 130));

      controller.close();
      await tester.pumpAndSettle();
      controller.open();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('panel'))), const Offset(20, 310));
    });

    testWidgets('a positioned panel still avoids collisions', (tester) async {
      final controller = await pumpAnchor(tester);
      controller.open(position: const Offset(100, 900));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(const Key('panel')));
      expect(rect.bottom, lessThanOrEqualTo(600));
    });

    testWidgets('anchorInfo keeps the position on the same point', (tester) async {
      final key = GlobalKey();
      final controller = await pumpAnchor(tester, anchorKey: key);
      controller.open(position: const Offset(100, 120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('panel'))), const Offset(120, 130));
    });
  });
}
