import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';
import 'package:pure_widgets/src/overlay/overlay_item.dart';

import '../test_helpers.dart';

class _Item extends OverlayItem<String, PureButtonState> {
  const _Item({required super.value, super.enabled, super.typeaheadLabel, super.child, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => buildButton(
    onPressed: onPressed ?? () {},
    effectiveEnabled: enabled,
    mapStates: (states) => PureButtonState(states: states),
  );
}

void main() {
  Future<void> typeChar(WidgetTester tester, String char) async {
    await tester.sendKeyEvent(LogicalKeyboardKey(char.codeUnitAt(0)), character: char);
    await tester.pumpAndSettle();
  }

  bool focused(WidgetTester tester, String label) => Focus.of(tester.element(find.text(label))).hasFocus;

  Future<MenuController> pumpPanel(WidgetTester tester, List<Widget> items) async {
    final controller = MenuController();
    await tester.pumpMaterialWidget(
      Center(
        child: RawMenuAnchor(
          controller: controller,
          overlayBuilder: (context, info) => AnchoredOverlay(
            info: info,
            child: OverlayTypeahead(
              child: Column(mainAxisSize: MainAxisSize.min, children: items),
            ),
          ),
          child: const Text('Trigger'),
        ),
      ),
    );
    controller.open();
    await tester.pumpAndSettle();

    return controller;
  }

  Future<void> pumpItems(
    WidgetTester tester, {
    List<String> items = const ['Copy', 'Cut', 'Paste', 'Delete'],
    Set<String> disabled = const {},
  }) => pumpPanel(tester, [
    for (final item in items) _Item(value: item.toLowerCase(), enabled: !disabled.contains(item), child: Text(item)),
  ]);

  group('OverlayTypeahead', () {
    testWidgets('typing a letter focuses the first matching item', (tester) async {
      await pumpItems(tester);
      await typeChar(tester, 'p');
      expect(focused(tester, 'Paste'), isTrue);
    });

    testWidgets('a growing buffer narrows the match', (tester) async {
      await pumpItems(tester);
      await typeChar(tester, 'c');
      expect(focused(tester, 'Copy'), isTrue);
      await typeChar(tester, 'u');
      expect(focused(tester, 'Cut'), isTrue);
    });

    testWidgets('repeating the first letter cycles through matches', (tester) async {
      await pumpItems(tester);
      await typeChar(tester, 'c');
      expect(focused(tester, 'Copy'), isTrue);
      await typeChar(tester, 'c');
      expect(focused(tester, 'Cut'), isTrue);
      await typeChar(tester, 'c');
      expect(focused(tester, 'Copy'), isTrue);
    });

    testWidgets('the buffer resets after the timeout', (tester) async {
      await pumpItems(tester);
      await typeChar(tester, 'c');
      expect(focused(tester, 'Copy'), isTrue);
      await tester.pump(const Duration(milliseconds: 1100));
      await typeChar(tester, 'd');
      expect(focused(tester, 'Delete'), isTrue);
    });

    testWidgets('disabled items are skipped', (tester) async {
      await pumpItems(tester, disabled: {'Copy'});
      await typeChar(tester, 'c');
      expect(focused(tester, 'Cut'), isTrue);
    });

    testWidgets('typeaheadLabel overrides the child text', (tester) async {
      await pumpPanel(tester, const [
        _Item(value: 'a', typeaheadLabel: 'zebra', child: Text('First')),
        _Item(value: 'b', child: Text('Second')),
      ]);

      await typeChar(tester, 'z');
      expect(focused(tester, 'First'), isTrue);
    });

    testWidgets('a jump reveals the item in a scrolling panel', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpPanel(tester, [
        SizedBox(
          width: 120,
          height: 100,
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                for (final item in ['Apple', 'Banana', 'Cherry', 'Date', 'Elder', 'Fig', 'Grape', 'Kiwi'])
                  SizedBox(
                    height: 40,
                    child: _Item(value: item, child: Text(item)),
                  ),
              ],
            ),
          ),
        ),
      ]);

      await typeChar(tester, 'k');
      expect(focused(tester, 'Kiwi'), isTrue);
      expect(scroll.offset, scroll.position.maxScrollExtent);
    });

    testWidgets('a text field in the panel keeps its keys', (tester) async {
      final field = FocusNode(debugLabel: 'filter');
      addTearDown(field.dispose);
      await pumpPanel(tester, [
        SizedBox(width: 120, child: TextField(focusNode: field)),
        const _Item(value: 'apple', child: Text('Apple')),
      ]);
      field.requestFocus();
      await tester.pumpAndSettle();

      await typeChar(tester, 'a');
      expect(field.hasPrimaryFocus, isTrue);
    });

    testWidgets('a shortcut in the panel wins over typeahead', (tester) async {
      var shortcut = 0;
      await pumpPanel(tester, [
        CallbackShortcuts(
          bindings: {const CharacterActivator('b'): () => shortcut++},
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Item(value: 'apple', child: Text('Apple')),
              _Item(value: 'banana', child: Text('Banana')),
            ],
          ),
        ),
      ]);
      await typeChar(tester, 'a');
      expect(focused(tester, 'Apple'), isTrue);

      // Let the buffer reset, so typeahead alone would move to Banana.
      await tester.pump(const Duration(milliseconds: 1100));
      await typeChar(tester, 'b');
      expect(shortcut, 1);
      expect(focused(tester, 'Apple'), isTrue);
    });

    testWidgets('modifier chords pass through', (tester) async {
      await pumpItems(tester);
      await typeChar(tester, 'p');
      expect(focused(tester, 'Paste'), isTrue);

      for (final modifier in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.altLeft,
      ]) {
        await tester.pump(const Duration(seconds: 2));
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
        await tester.sendKeyUpEvent(modifier);
        await tester.pumpAndSettle();
        expect(focused(tester, 'Paste'), isTrue, reason: '$modifier');
      }
    });

    testWidgets('focus outside the panel is left alone', (tester) async {
      final outside = FocusNode(debugLabel: 'outside');
      addTearDown(outside.dispose);
      final controller = MenuController();
      await tester.pumpMaterialWidget(
        Column(
          children: [
            Focus(focusNode: outside, child: const SizedBox.square(dimension: 10)),
            RawMenuAnchor(
              controller: controller,
              overlayBuilder: (context, info) => AnchoredOverlay(
                info: info,
                closeOnTapOutside: false,
                child: const OverlayTypeahead(
                  child: _Item(value: 'apple', child: Text('Apple')),
                ),
              ),
              child: const Text('Trigger'),
            ),
          ],
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      outside.requestFocus();
      await tester.pump();

      await typeChar(tester, 'a');
      expect(outside.hasPrimaryFocus, isTrue);
    });

    testWidgets('order follows the layout, not registration', (tester) async {
      final label = ValueNotifier('Apple');
      addTearDown(label.dispose);
      await pumpPanel(tester, [
        ValueListenableBuilder(
          valueListenable: label,
          builder: (context, value, child) => _Item(value: 'first', child: Text(value)),
        ),
        const _Item(value: 'second', child: Text('Avocado')),
      ]);
      label.value = 'Apricot';
      await tester.pumpAndSettle();

      await typeChar(tester, 'a');
      expect(focused(tester, 'Apricot'), isTrue);
      await typeChar(tester, 'a');
      expect(focused(tester, 'Avocado'), isTrue);
    });

    testWidgets("a nested panel's items stay out of the parent's typeahead", (tester) async {
      final outer = MenuController();
      final inner = MenuController();
      late BuildContext outerPanel;
      await tester.pumpMaterialWidget(
        Center(
          child: RawMenuAnchor(
            controller: outer,
            overlayBuilder: (context, info) => AnchoredOverlay(
              info: info,
              closeOnTapOutside: false,
              child: OverlayTypeahead(
                child: Builder(
                  builder: (context) {
                    outerPanel = context;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _Item(value: 'apple', child: Text('Apple')),
                        RawMenuAnchor(
                          controller: inner,
                          overlayBuilder: (context, info) => AnchoredOverlay(
                            info: info,
                            closeOnTapOutside: false,
                            child: const _Item(value: 'zebra', child: Text('Zebra')),
                          ),
                          child: const Text('More'),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            child: const Text('Trigger'),
          ),
        ),
      );
      outer.open();
      await tester.pumpAndSettle();
      inner.open();
      await tester.pumpAndSettle();
      AnchoredOverlay.focusContainer(outerPanel);
      await tester.pump();

      await typeChar(tester, 'z');
      expect(focused(tester, 'Zebra'), isFalse);
    });
  });

  group('TypeaheadItem', () {
    Widget host({required Widget child, bool registry = true}) => Directionality(
      textDirection: TextDirection.ltr,
      child: registry ? OverlayTypeahead(child: child) : child,
    );

    testWidgets('always passes a node, its own unless the owner gives one', (tester) async {
      final nodes = <FocusNode>[];
      Widget item(String? label, {bool registry = true}) => host(
        registry: registry,
        child: TypeaheadItem(
          label: label,
          builder: (context, node) {
            nodes.add(node);

            return const SizedBox();
          },
        ),
      );

      await tester.pumpWidget(item('Apple'));
      final own = nodes.last;
      await tester.pumpWidget(item(''));
      expect(nodes.last, same(own), reason: 'An empty label never matches but keeps the node.');
      await tester.pumpWidget(item('Apple', registry: false));
      expect(nodes.last, isA<FocusNode>(), reason: 'No OverlayTypeahead above, still a node.');
    });

    testWidgets('adopts an owner node in every case and never disposes it', (tester) async {
      final owner = FocusNode(debugLabel: 'owner');
      addTearDown(owner.dispose);
      final nodes = <FocusNode>[];
      Widget item(String? label, {bool registry = true, FocusNode? focusNode}) => host(
        registry: registry,
        child: TypeaheadItem(
          label: label,
          focusNode: focusNode,
          builder: (context, node) {
            nodes.add(node);

            return Focus(focusNode: node, child: const SizedBox());
          },
        ),
      );

      await tester.pumpWidget(item('Apple', focusNode: owner));
      expect(nodes.last, same(owner));
      await tester.pumpWidget(item(null, focusNode: owner));
      expect(nodes.last, same(owner));
      await tester.pumpWidget(item('Apple', registry: false, focusNode: owner));
      expect(nodes.last, same(owner));
      await tester.pumpWidget(item('Apple'));
      expect(nodes.last, isNot(same(owner)));
      await tester.pumpWidget(item('Apple', focusNode: owner));
      expect(nodes.last, same(owner));

      await tester.pumpWidget(const SizedBox());
      // A disposed node throws when listened to in debug builds.
      expect(() => owner.addListener(() {}), returnsNormally);
    });
  });

  group('OverlayTypeahead after review', () {
    Future<void> type(WidgetTester tester, String text) async {
      for (final char in text.split('')) {
        final key = char == ' ' ? LogicalKeyboardKey.space : LogicalKeyboardKey(char.codeUnitAt(0));
        await tester.sendKeyEvent(key, character: char);
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('Space while typing ahead extends the search instead of activating', (tester) async {
      final activated = <String>[];
      await pumpPanel(tester, [
        for (final label in ['New File', 'New Folder', 'Open'])
          _Item(value: label, onPressed: () => activated.add(label), child: Text(label)),
      ]);
      await type(tester, 'new fo');

      expect(activated, isEmpty, reason: 'Space activated the item mid-search');
      expect(focused(tester, 'New Folder'), isTrue);
    });

    testWidgets('Space activates the focused item once the search has timed out', (tester) async {
      final activated = <String>[];
      await pumpPanel(tester, [
        for (final label in ['New File', 'Open'])
          _Item(value: label, onPressed: () => activated.add(label), child: Text(label)),
      ]);
      await type(tester, 'o');
      expect(focused(tester, 'Open'), isTrue);
      await tester.pump(const Duration(seconds: 2));

      await tester.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');
      await tester.pumpAndSettle();
      expect(activated, ['Open']);
    });

    testWidgets('Space with no search activates the focused item', (tester) async {
      final activated = <String>[];
      await pumpPanel(tester, [
        for (final label in ['New File', 'Open'])
          _Item(value: label, onPressed: () => activated.add(label), child: Text(label)),
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(focused(tester, 'New File'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');
      await tester.pumpAndSettle();
      expect(activated, ['New File']);
    });

    testWidgets('an inline OverlayTypeahead leaves typing on unrelated widgets alone', (tester) async {
      final other = FocusNode(debugLabel: 'other');
      addTearDown(other.dispose);
      await tester.pumpMaterialWidget(
        Column(
          children: [
            PureButton(focusNode: other, onPressed: () {}, child: const Text('Other')),
            const OverlayTypeahead(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Item(value: 'copy', child: Text('Copy')),
                  _Item(value: 'paste', child: Text('Paste')),
                ],
              ),
            ),
          ],
        ),
      );
      other.requestFocus();
      await tester.pump();

      await type(tester, 'p');
      expect(other.hasPrimaryFocus, isTrue, reason: 'typing on an unrelated button moved focus into the list');

      // Focus inside the list still types ahead.
      Focus.of(tester.element(find.text('Copy'))).requestFocus();
      await tester.pump();
      await type(tester, 'p');
      expect(focused(tester, 'Paste'), isTrue);
    });
  });
}
