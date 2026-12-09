import 'dart:ui' show CheckedState, SemanticsAction, SemanticsRole, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';
import 'package:pure_widgets/src/overlay/overlay_item.dart';

import '../test_helpers.dart';

class _ItemState extends PureState {
  _ItemState({required super.states});

  static _ItemState of(BuildContext context) => PureState.of(context);
}

class _Item extends OverlayItem<String, _ItemState> {
  const _Item({
    required super.value,
    super.enabled,
    super.child,
    super.builder,
    this.focusNode,
    this.selected,
    this.checked,
    this.exclusive,
    this.role,
  });

  final FocusNode? focusNode;
  final bool? selected;
  final bool? checked;
  final bool? exclusive;
  final SemanticsRole? role;

  @override
  Widget build(BuildContext context) => buildButton(
    onPressed: () {},
    effectiveEnabled: enabled,
    focusNode: focusNode,
    isSelected: selected,
    isChecked: checked,
    inMutuallyExclusiveGroup: exclusive,
    semanticsRole: role ?? (selected == null ? null : SemanticsRole.menuItem),
    mapStates: (states) => _ItemState(states: states),
  );
}

Future<MenuController> _open(WidgetTester tester, Widget panel, {FocusNode? initialFocusNode}) async {
  final controller = MenuController();
  await tester.pumpMaterialWidget(
    Center(
      child: RawMenuAnchor(
        controller: controller,
        overlayBuilder: (context, info) => AnchoredOverlay(
          info: info,
          initialFocusNode: initialFocusNode,
          child: OverlayTypeahead(child: panel),
        ),
        child: const SizedBox(width: 80, height: 30),
      ),
    ),
  );
  controller.open();
  await tester.pumpAndSettle();

  return controller;
}

// Menu items must sit in a menu node, as the menu and select panels build it.
Widget _column(List<Widget> children) => Semantics(
  role: SemanticsRole.menu,
  container: true,
  explicitChildNodes: true,
  child: SizedBox(
    width: 120,
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  ),
);

bool _focused(WidgetTester tester, String label) => Focus.of(tester.element(find.text(label))).hasFocus;

void main() {
  group('OverlayItem focus node', () {
    testWidgets('the item uses the owner node, so initialFocusNode can open on it', (tester) async {
      final owner = FocusNode(debugLabel: 'owner');
      addTearDown(owner.dispose);
      await _open(
        tester,
        _column([
          const _Item(value: 'a', child: Text('Apple')),
          _Item(value: 'b', focusNode: owner, child: const Text('Banana')),
        ]),
        initialFocusNode: owner,
      );
      expect(owner.hasPrimaryFocus, isTrue);
      expect(_focused(tester, 'Banana'), isTrue);
    });

    testWidgets('typeahead moves focus to an item with an owner node', (tester) async {
      final owner = FocusNode(debugLabel: 'owner');
      addTearDown(owner.dispose);
      await _open(
        tester,
        _column([
          const _Item(value: 'a', child: Text('Apple')),
          _Item(value: 'b', focusNode: owner, child: const Text('Banana')),
        ]),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB, character: 'b');
      await tester.pumpAndSettle();
      expect(owner.hasPrimaryFocus, isTrue);
    });
    testWidgets('dropping the owner node registers the item node instead', (tester) async {
      final owner = FocusNode(debugLabel: 'owner');
      final useOwner = ValueNotifier(true);
      addTearDown(owner.dispose);
      addTearDown(useOwner.dispose);
      await _open(
        tester,
        _column([
          const _Item(value: 'a', child: Text('Apple')),
          ValueListenableBuilder(
            valueListenable: useOwner,
            builder: (context, value, child) =>
                _Item(value: 'b', focusNode: value ? owner : null, child: const Text('Banana')),
          ),
        ]),
      );
      useOwner.value = false;
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyB, character: 'b');
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Banana'), isTrue);
      expect(owner.hasFocus, isFalse);
    });
  });

  group('OverlayItem hover', () {
    Future<TestGesture> mouseAt(WidgetTester tester, Offset position) async {
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: position);
      addTearDown(gesture.removePointer);
      await tester.pump();

      return gesture;
    }

    testWidgets('moving the pointer over an item focuses it, and arrows continue from it', (tester) async {
      await _open(
        tester,
        _column([
          const _Item(value: 'a', child: Text('Apple')),
          const _Item(value: 'b', child: Text('Banana')),
          const _Item(value: 'c', child: Text('Cherry')),
        ]),
      );
      final gesture = await mouseAt(tester, Offset.zero);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Apple'), isTrue);

      await gesture.moveTo(tester.getCenter(find.text('Banana')));
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Banana'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Cherry'), isTrue);
    });

    testWidgets('hover does not pull focus in from outside the panel', (tester) async {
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
                child: _column([const _Item(value: 'a', child: Text('Apple'))]),
              ),
              child: const SizedBox(width: 80, height: 30),
            ),
          ],
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      outside.requestFocus();
      await tester.pump();

      final gesture = await mouseAt(tester, const Offset(400, 590));
      await gesture.moveTo(tester.getCenter(find.text('Apple')));
      await tester.pumpAndSettle();
      expect(outside.hasPrimaryFocus, isTrue);
    });

    testWidgets('a hover that does not move the pointer keeps keyboard focus', (tester) async {
      await _open(
        tester,
        _column([const _Item(value: 'a', child: Text('Apple')), const _Item(value: 'b', child: Text('Banana'))]),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Apple'), isTrue);

      final center = tester.getCenter(find.text('Banana'));
      await mouseAt(tester, center);
      tester.binding.handlePointerEvent(PointerHoverEvent(position: center, kind: PointerDeviceKind.mouse, device: 1));
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Apple'), isTrue);
    });

    testWidgets('moving over a disabled item keeps keyboard focus', (tester) async {
      await _open(
        tester,
        _column([
          const _Item(value: 'a', child: Text('Apple')),
          const _Item(value: 'b', enabled: false, child: Text('Banana')),
        ]),
      );
      final gesture = await mouseAt(tester, Offset.zero);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Apple'), isTrue);

      await gesture.moveTo(tester.getCenter(find.text('Banana')));
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Apple'), isTrue);
    });
  });

  group('OverlayItem builder and semantics', () {
    testWidgets('the builder reads the mapped item state from its context', (tester) async {
      final seen = <_ItemState>[];
      await _open(
        tester,
        _column([
          _Item(
            value: 'a',
            selected: true,
            builder: (context, state, child) {
              seen.add(_ItemState.of(context));

              return const Text('Apple');
            },
          ),
        ]),
      );
      expect(seen, isNotEmpty);
      expect(seen.last.isSelected, isTrue);
    });

    testWidgets('role and selection merge into the button node', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        _column([
          const _Item(value: 'a', selected: true, child: Text('Apple')),
          const _Item(value: 'b', selected: false, child: Text('Banana')),
        ]),
      );
      final apple = tester.getSemantics(find.text('Apple')).getSemanticsData();
      expect(apple.label, 'Apple');
      expect(apple.role, SemanticsRole.menuItem);
      expect(apple.flagsCollection.isSelected, Tristate.isTrue);
      expect(apple.flagsCollection.isButton, isTrue);
      expect(apple.hasAction(SemanticsAction.tap), isTrue);
      expect(apple.hasAction(SemanticsAction.focus), isTrue);
      final banana = tester.getSemantics(find.text('Banana')).getSemanticsData();
      expect(banana.label, 'Banana');
      expect(banana.flagsCollection.isSelected, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('checked, group and role-only items merge into the button node', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        _column([
          const _Item(value: 'a', checked: true, role: SemanticsRole.menuItemCheckbox, child: Text('Bold')),
          const _Item(
            value: 'b',
            checked: false,
            exclusive: true,
            role: SemanticsRole.menuItemRadio,
            child: Text('Left'),
          ),
          const _Item(value: 'c', role: SemanticsRole.menuItem, child: Text('Plain')),
        ]),
      );
      final bold = tester.getSemantics(find.text('Bold')).getSemanticsData();
      expect(bold.label, 'Bold');
      expect(bold.role, SemanticsRole.menuItemCheckbox);
      expect(bold.flagsCollection.isChecked, CheckedState.isTrue);
      expect(bold.hasAction(SemanticsAction.tap), isTrue);
      final left = tester.getSemantics(find.text('Left')).getSemanticsData();
      expect(left.role, SemanticsRole.menuItemRadio);
      expect(left.flagsCollection.isChecked, CheckedState.isFalse);
      expect(left.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      final plain = tester.getSemantics(find.text('Plain')).getSemanticsData();
      expect(plain.role, SemanticsRole.menuItem);
      expect(plain.flagsCollection.isButton, isTrue);
      expect(plain.label, 'Plain');
      handle.dispose();
    });
  });

  group('OverlayItem hover and other focus owners', () {
    Future<TestGesture> mouse(WidgetTester tester) async {
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(1, 1));
      addTearDown(gesture.removePointer);
      await tester.pump();

      return gesture;
    }

    testWidgets('moving the pointer over an item keeps focus in a text field of the same panel', (tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      await _open(
        tester,
        _column([
          TextField(focusNode: field),
          const _Item(value: 'a', child: Text('Apple')),
          const _Item(value: 'b', child: Text('Banana')),
        ]),
      );
      field.requestFocus();
      await tester.pumpAndSettle();

      final gesture = await mouse(tester);
      expect(field.hasPrimaryFocus, isTrue);
      await gesture.moveTo(tester.getCenter(find.text('Banana')));
      await tester.pumpAndSettle();

      expect(field.hasPrimaryFocus, isTrue, reason: 'hover took focus from the filter field');
    });

    testWidgets('hovering a submenu item focuses it while focus is on the parent panel', (tester) async {
      final sub = MenuController();
      await _open(
        tester,
        _column([
          const _Item(value: 'a', child: Text('A')),
          RawMenuAnchor(
            controller: sub,
            overlayBuilder: (context, info) => AnchoredOverlay(
              info: info,
              positioning: const OverlayPositionConfig(side: OverlaySide.right),
              child: OverlayTypeahead(
                child: _column([
                  const _Item(value: 's1', child: Text('S1')),
                  const _Item(value: 's2', child: Text('S2')),
                ]),
              ),
            ),
            child: const _Item(value: 'sub', child: Text('Sub')),
          ),
        ]),
      );
      final gesture = await mouse(tester);
      await gesture.moveTo(tester.getCenter(find.text('Sub')));
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Sub'), isTrue);

      // The submenu opens (as after a hover delay) and takes focus; the pointer
      // keeps moving on the trigger, which takes focus back to the parent panel.
      sub.open();
      await tester.pumpAndSettle();
      await gesture.moveTo(tester.getCenter(find.text('Sub')) + const Offset(2, 0));
      await tester.pumpAndSettle();
      expect(_focused(tester, 'Sub'), isTrue);

      await gesture.moveTo(tester.getCenter(find.text('S2')));
      await tester.pumpAndSettle();
      expect(_focused(tester, 'S2'), isTrue, reason: 'the hovered submenu item did not take focus');
    });

    testWidgets('a child-only item exposes its mapped state to the child', (tester) async {
      _ItemState? seen;
      await _open(
        tester,
        _column([
          _Item(
            value: 'a',
            selected: true,
            child: Builder(
              builder: (context) {
                seen = PureState.maybeOf<_ItemState>(context);

                return const Text('Apple');
              },
            ),
          ),
        ]),
      );
      expect(seen?.states, contains(WidgetState.selected));
    });
  });
}
