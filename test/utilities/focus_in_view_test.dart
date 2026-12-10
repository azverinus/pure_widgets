import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';
import 'package:pure_widgets/src/utils/focus_in_view.dart';

const double _itemExtent = 100;
const double _viewport = 300;

/// A widgets-only host: an [Overlay] (for overlay content) in a fixed box.
Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (_) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: _viewport, height: _viewport, child: child),
          ),
        ),
      ],
    ),
  ),
);

List<FocusNode> _nodes(int count) {
  final nodes = List.generate(count, (i) => FocusNode(debugLabel: 'item $i'));
  addTearDown(() {
    for (final node in nodes) {
      node.dispose();
    }
  });

  return nodes;
}

Widget _item(FocusNode node, {Axis axis = Axis.vertical}) => Focus(
  focusNode: node,
  child: SizedBox(
    width: axis == Axis.horizontal ? _itemExtent : null,
    height: axis == Axis.vertical ? _itemExtent : null,
  ),
);

// Ported from upstream (focus_in_view_test.dart): Home and End in a select or menu panel.
const _itemCount = 30;
const _panelKey = Key('panel');

enum _Anchor { select, menu }

enum _Host { pageScrollView, listInPageScrollView, nestedNavigatorInPageView }

void main() {
  group('requestFocusInView', () {
    testWidgets('scrolls forward just far enough to show the item at the end', (tester) async {
      final nodes = _nodes(20);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(ListView(controller: controller, children: [for (final n in nodes) _item(n)])));

      requestFocusInView(nodes[5]);
      await tester.pump();

      expect(nodes[5].hasPrimaryFocus, isTrue);
      expect(controller.offset, 6 * _itemExtent - _viewport);
    });

    testWidgets('scrolls back just far enough to show the item at the start', (tester) async {
      final nodes = _nodes(20);
      final controller = ScrollController(initialScrollOffset: 800);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(ListView(controller: controller, children: [for (final n in nodes) _item(n)])));

      requestFocusInView(nodes[5]);
      await tester.pump();

      expect(nodes[5].hasPrimaryFocus, isTrue);
      expect(controller.offset, 5 * _itemExtent);
    });

    testWidgets('leaves an item that is already visible where it is', (tester) async {
      final nodes = _nodes(20);
      final controller = ScrollController(initialScrollOffset: 250);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(ListView(controller: controller, children: [for (final n in nodes) _item(n)])));

      requestFocusInView(nodes[4]);
      await tester.pump();

      expect(nodes[4].hasPrimaryFocus, isTrue);
      expect(controller.offset, 250);
    });

    testWidgets('reveals the item through nested scrollables', (tester) async {
      final nodes = _nodes(10);
      final outer = ScrollController();
      final inner = ScrollController();
      addTearDown(outer.dispose);
      addTearDown(inner.dispose);
      await tester.pumpWidget(
        _host(
          ListView(
            controller: outer,
            children: [
              const SizedBox(height: 400),
              SizedBox(
                height: _itemExtent,
                child: ListView(
                  controller: inner,
                  scrollDirection: Axis.horizontal,
                  children: [for (final n in nodes) _item(n, axis: Axis.horizontal)],
                ),
              ),
              const SizedBox(height: 400),
            ],
          ),
        ),
      );

      requestFocusInView(nodes[4]);
      await tester.pump();

      expect(inner.offset, 5 * _itemExtent - _viewport);
      expect(outer.offset, 400 + _itemExtent - _viewport);
      final item = tester.getRect(find.byWidgetPredicate((w) => w is Focus && w.focusNode == nodes[4]));
      expect(const Rect.fromLTWH(0, 0, _viewport, _viewport).intersect(item), item);
    });

    testWidgets('stops at an anchor list that does not render the overlay content', (tester) async {
      // The Overlay sits inside an outer horizontal list (like a nested
      // Navigator in a PageView), so the anchor list's position would resolve
      // the outer viewport for the panel if the walk did not stop there.
      final nodes = _nodes(6);
      final outer = ScrollController();
      final page = ScrollController(initialScrollOffset: 150);
      final panel = ScrollController();
      final portal = OverlayPortalController();
      addTearDown(outer.dispose);
      addTearDown(page.dispose);
      addTearDown(panel.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: _viewport,
                height: _viewport,
                child: ListView(
                  controller: outer,
                  scrollDirection: Axis.horizontal,
                  children: [
                    const SizedBox(width: 50),
                    SizedBox(
                      width: _viewport,
                      child: Overlay(
                        initialEntries: [
                          OverlayEntry(
                            builder: (_) => ListView(
                              controller: page,
                              children: [
                                const SizedBox(height: 200),
                                OverlayPortal(
                                  controller: portal,
                                  // Built under the page list, rendered in the overlay.
                                  overlayChildBuilder: (_) => Positioned(
                                    left: 0,
                                    top: 0,
                                    width: 100,
                                    height: 200,
                                    child: ListView(controller: panel, children: [for (final n in nodes) _item(n)]),
                                  ),
                                  child: const SizedBox(height: _itemExtent),
                                ),
                                const SizedBox(height: 600),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 600),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      portal.show();
      await tester.pump();

      requestFocusInView(nodes[3]);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(nodes[3].hasPrimaryFocus, isTrue);
      expect(panel.offset, 4 * _itemExtent - 200);
      expect(page.offset, 150);
      expect(outer.offset, 0);
    });

    testWidgets('reveals an item through two nested lists on the same axis', (tester) async {
      final nodes = List.generate(10, (i) => FocusNode(debugLabel: 'item $i'));
      final outer = ScrollController();
      final inner = ScrollController();
      addTearDown(() {
        outer.dispose();
        inner.dispose();
        for (final node in nodes) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 300,
              child: ListView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
                controller: outer,
                children: [
                  const SizedBox(height: 250),
                  SizedBox(
                    height: 200,
                    child: ListView(
                      scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
                      controller: inner,
                      children: [for (final node in nodes) Focus(focusNode: node, child: const SizedBox(height: 100))],
                    ),
                  ),
                  const SizedBox(height: 1000),
                ],
              ),
            ),
          ),
        ),
      );

      requestFocusInView(nodes[7]);
      await tester.pump();

      final item = nodes[7].rect;
      expect(inner.offset, 600);
      expect(outer.offset, 150);
      expect(const Rect.fromLTWH(0, 0, 300, 300).intersect(item), item, reason: 'the focused item is off screen');

      // And back up: the outer list reveals the inner list's new top.
      requestFocusInView(nodes[0]);
      await tester.pump();
      expect(inner.offset, 0);
      expect(outer.offset, 150);
      expect(nodes[0].rect.top, 100);
    });

    testWidgets('an inner SingleChildScrollView that scrolls leaves a visible outer list alone', (tester) async {
      // SingleChildScrollView applies a jump to its paint transform at once,
      // a sliver list only at the next layout; the reveal must read the inner
      // rect before the jump either way.
      final nodes = List.generate(10, (i) => FocusNode(debugLabel: 'item $i'));
      final outer = ScrollController();
      final inner = ScrollController();
      addTearDown(() {
        outer.dispose();
        inner.dispose();
        for (final node in nodes) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 300,
              child: SingleChildScrollView(
                controller: outer,
                child: Column(
                  children: [
                    const SizedBox(height: 250),
                    SizedBox(
                      height: 200,
                      child: SingleChildScrollView(
                        controller: inner,
                        child: Column(
                          children: [
                            for (final node in nodes) Focus(focusNode: node, child: const SizedBox(height: 100)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 1000),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      outer.jumpTo(200);
      await tester.pump();

      requestFocusInView(nodes[9]);
      await tester.pump();

      expect(inner.offset, 800);
      expect(outer.offset, 200);
      expect(nodes[9].hasFocus, isTrue);
    });

    testWidgets('reveals an item through nested reversed lists', (tester) async {
      final nodes = List.generate(10, (i) => FocusNode(debugLabel: 'item $i'));
      final outer = ScrollController();
      addTearDown(() {
        outer.dispose();
        for (final node in nodes) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 300,
              child: ListView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
                controller: outer,
                reverse: true,
                children: [
                  const SizedBox(height: 250),
                  SizedBox(
                    height: 200,
                    child: ListView(
                      scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
                      reverse: true,
                      children: [for (final node in nodes) Focus(focusNode: node, child: const SizedBox(height: 100))],
                    ),
                  ),
                  const SizedBox(height: 1000),
                ],
              ),
            ),
          ),
        ),
      );

      requestFocusInView(nodes[7]);
      await tester.pump();

      final item = nodes[7].rect;
      expect(outer.offset, 150);
      expect(const Rect.fromLTWH(0, 0, 300, 300).intersect(item), item, reason: 'the focused item is off screen');
    });

    testWidgets('only focuses a node that has no context yet', (tester) async {
      final node = _nodes(1).single;
      await tester.pumpWidget(_host(const SizedBox()));

      expect(() => requestFocusInView(node), returnsNormally);
    });
  });

  group('revealInView', () {
    testWidgets('scrolls without moving focus', (tester) async {
      final nodes = _nodes(20);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(ListView(controller: controller, children: [for (final n in nodes) _item(n)])));

      revealInView(nodes[4].context!);
      await tester.pump();

      expect(nodes[4].hasFocus, isFalse);
      expect(controller.offset, 5 * _itemExtent - _viewport);
    });
  });

  group('Home and End in an overlay hosted inside another scroll view', () {
    late ScrollController panelController;
    late ScrollController pageController;
    late ScrollController listController;
    late PageController pageViewController;
    late MenuController menuController;
    late List<bool> focusStates;

    setUp(() {
      panelController = ScrollController();
      pageController = ScrollController();
      listController = ScrollController();
      pageViewController = PageController();
      menuController = MenuController();
      focusStates = List<bool>.filled(_itemCount, false);
    });

    tearDown(() {
      panelController.dispose();
      pageController.dispose();
      listController.dispose();
      pageViewController.dispose();
    });

    Widget panel(Widget Function(int index) item) => SizedBox(
      key: _panelKey,
      height: 120,
      child: SingleChildScrollView(
        controller: panelController,
        child: Column(children: [for (var index = 0; index < _itemCount; index++) item(index)]),
      ),
    );

    Widget item(int index) => SizedBox(key: Key('item$index'), height: 40, child: Text('Item $index'));

    Widget anchor(_Anchor anchor) => switch (anchor) {
      _Anchor.select => PureSelect<String>(
        onChanged: (_) {},
        builder: (context, state, child) => const Text('Open'),
        overlayBuilder: (context, info) => panel(
          (index) => PureSelectOption<String>(
            value: 'item$index',
            builder: (context, state, child) {
              focusStates[index] = state.isFocused;
              return child!;
            },
            child: item(index),
          ),
        ),
      ),
      _Anchor.menu => PureMenu<String>(
        controller: menuController,
        builder: (context, state, child) => const Text('Open'),
        overlayBuilder: (context, info) => panel(
          (index) => PureMenuItem<String>(
            value: 'item$index',
            builder: (context, state, child) {
              focusStates[index] = state.isFocused;
              return child!;
            },
            child: item(index),
          ),
        ),
      ),
    };

    Widget page(_Anchor anchorKind) => Column(
      children: [
        const SizedBox(height: 1000),
        Align(alignment: Alignment.topLeft, child: anchor(anchorKind)),
      ],
    );

    Future<List<ScrollController>> pumpHost(WidgetTester tester, _Host host, _Anchor anchorKind) async {
      final theme = ThemeData(splashFactory: NoSplash.splashFactory);
      switch (host) {
        case _Host.pageScrollView:
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (context, child) => SingleChildScrollView(
                controller: pageController,
                child: SizedBox(height: 2000, child: child),
              ),
              home: Scaffold(body: page(anchorKind)),
            ),
          );
          await tester.pump();
          pageController.jumpTo(800);
          await tester.pump();
          return [pageController];
        case _Host.listInPageScrollView:
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (context, child) => SingleChildScrollView(
                controller: pageController,
                child: SizedBox(height: 2000, child: child),
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  controller: listController,
                  child: SizedBox(height: 3000, child: page(anchorKind)),
                ),
              ),
            ),
          );
          await tester.pump();
          pageController.jumpTo(100);
          listController.jumpTo(800);
          await tester.pump();
          return [pageController, listController];
        case _Host.nestedNavigatorInPageView:
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: PageView(
                  controller: pageViewController,
                  children: [
                    Navigator(
                      onGenerateRoute: (settings) => MaterialPageRoute<void>(
                        settings: settings,
                        builder: (context) => SingleChildScrollView(
                          controller: listController,
                          child: SizedBox(height: 2000, child: page(anchorKind)),
                        ),
                      ),
                    ),
                    const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          listController.jumpTo(800);
          await tester.pump();
          return [pageViewController, listController];
      }
    }

    Future<void> open(WidgetTester tester, _Anchor anchorKind) async {
      switch (anchorKind) {
        case _Anchor.select:
          await tester.tap(find.text('Open'));
        case _Anchor.menu:
          menuController.open();
      }
      await tester.pumpAndSettle();
    }

    bool isInPanel(WidgetTester tester, int index) {
      final panelRect = tester.getRect(find.byKey(_panelKey));
      final itemRect = tester.getRect(find.byKey(Key('item$index')));
      return itemRect.top >= panelRect.top && itemRect.bottom <= panelRect.bottom;
    }

    for (final host in _Host.values) {
      for (final anchorKind in _Anchor.values) {
        testWidgets('End reveals the last item and leaves the page alone '
            '($anchorKind in $host)', (tester) async {
          final hosts = await pumpHost(tester, host, anchorKind);
          await open(tester, anchorKind);
          final offsets = [for (final controller in hosts) controller.offset];
          expect(isInPanel(tester, _itemCount - 1), isFalse);

          await tester.sendKeyEvent(LogicalKeyboardKey.end);
          await tester.pumpAndSettle();

          expect(focusStates.indexWhere((focused) => focused), _itemCount - 1);
          expect(isInPanel(tester, _itemCount - 1), isTrue);
          expect([for (final controller in hosts) controller.offset], offsets);
        });

        testWidgets('Home reveals the first item and leaves the page alone '
            '($anchorKind in $host)', (tester) async {
          final hosts = await pumpHost(tester, host, anchorKind);
          await open(tester, anchorKind);
          panelController.jumpTo(panelController.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final offsets = [for (final controller in hosts) controller.offset];
          expect(isInPanel(tester, 0), isFalse);

          await tester.sendKeyEvent(LogicalKeyboardKey.home);
          await tester.pumpAndSettle();

          expect(focusStates.indexWhere((focused) => focused), 0);
          expect(isInPanel(tester, 0), isTrue);
          expect([for (final controller in hosts) controller.offset], offsets);
        });
      }
    }
  });
}
