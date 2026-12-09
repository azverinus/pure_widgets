import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../test_helpers.dart';

/// Regression coverage for the public invariant that every
/// `ValueWidgetBuilder<S>` supplied to an overlay item receives a
/// `BuildContext` containing a matching `PureStateScope<S>`.
///
/// Before this was fixed, `PureMenuItem`/`PureSelectOption` builders only had
/// access to the internal `PureButtonState` scope, so `S.of(context)` and
/// `S.controllerOf(context)` threw and downstream libraries had to reach for
/// `PureButtonState` — leaking the fact that items are built on `PureButton`.
const _itemKey = Key('overlay-item');

Future<TestGesture> _hoverOver(WidgetTester tester, Key key) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(tester.getCenter(find.byKey(key)));
  await tester.pump();

  return gesture;
}

// The PureSelectOption group lands with ticket 15.
void main() {
  group('PureMenuItem provides its PureMenuItemState scope to builders', () {
    Future<void> pumpMenu(
      WidgetTester tester,
      MenuController controller,
      ValueWidgetBuilder<PureMenuItemState<String>> itemBuilder, {
      bool enabled = true,
      bool closeOnActivate = true,
    }) async {
      await tester.pumpMaterialWidget(
        PureMenu<String>(
          controller: controller,
          builder: (context, state, child) => const Text('trigger'),
          overlayBuilder: (context, info) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PureMenuItem<String>(
                value: 'copy',
                enabled: enabled,
                closeOnActivate: closeOnActivate,
                builder: itemBuilder,
              ),
            ],
          ),
        ),
      );
      controller.open();
      await tester.pump();
      await tester.pump();
    }

    testWidgets('of<T>() returns the state passed to the builder', (tester) async {
      final controller = MenuController();
      PureMenuItemState<String>? fromBuilder;
      PureMenuItemState<String>? fromOf;

      await pumpMenu(tester, controller, (context, state, child) {
        fromBuilder = state;
        fromOf = PureMenuItemState.of<String>(context);

        return const SizedBox(key: _itemKey, width: 200, height: 44);
      });

      expect(fromOf, isNotNull);
      expect(fromOf, equals(fromBuilder));
      expect(fromOf!.value, 'copy');
    });

    testWidgets('controllerOf<T>() updates for hover, focus, and press', (tester) async {
      final controller = MenuController();
      WidgetStatesController? itemController;
      var controllerValue = <WidgetState>{};
      var builderStates = <WidgetState>{};
      FocusNode? itemFocus;

      await pumpMenu(tester, controller, (context, state, child) {
        itemController = PureMenuItemState.controllerOf<String>(context);
        controllerValue = {...itemController!.value};
        builderStates = state.states;
        itemFocus = Focus.of(context);

        return const SizedBox(key: _itemKey, width: 200, height: 44);
      }, closeOnActivate: false);

      // The scope's controller starts idle and mirrors the builder state.
      expect(itemController, isNotNull);
      expect(controllerValue, isEmpty);
      expect(controllerValue, equals(builderStates));

      // Hover.
      final hover = await _hoverOver(tester, _itemKey);
      expect(controllerValue, contains(WidgetState.hovered));
      expect(controllerValue, equals(builderStates));
      await hover.moveTo(Offset.zero);
      await tester.pump();
      expect(controllerValue, isNot(contains(WidgetState.hovered)));

      // Focus. FocusManager applies focus post-frame, so the `focused`
      // widget-state lands on the following pump.
      itemFocus!.requestFocus();
      await tester.pumpAndSettle();
      expect(controllerValue, contains(WidgetState.focused));
      expect(controllerValue, equals(builderStates));
      itemFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(controllerValue, isNot(contains(WidgetState.focused)));

      // Press.
      final press = await tester.startGesture(tester.getCenter(find.byKey(_itemKey)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controllerValue, contains(WidgetState.pressed));
      expect(controllerValue, equals(builderStates));
      await press.up();
      await tester.pump();
      expect(controllerValue, isNot(contains(WidgetState.pressed)));
    });

    testWidgets('controllerOf<T>() reflects the disabled state', (tester) async {
      final controller = MenuController();
      var controllerValue = <WidgetState>{};
      var builderStates = <WidgetState>{};

      await pumpMenu(tester, controller, (context, state, child) {
        controllerValue = {...PureMenuItemState.controllerOf<String>(context).value};
        builderStates = state.states;

        return const SizedBox(key: _itemKey, width: 200, height: 44);
      }, enabled: false);

      expect(controllerValue, contains(WidgetState.disabled));
      expect(builderStates, contains(WidgetState.disabled));
    });

    testWidgets('downstream binds to the item controller reactively without '
        'PureButtonState', (tester) async {
      final controller = MenuController();
      final observedHover = <bool>[];

      await pumpMenu(tester, controller, (context, _, child) {
        // Realistic downstream usage: subscribe ONLY to the component-specific
        // controller — the exact API that previously forced callers to reach
        // for PureButtonState — and rebuild from its notifications.
        final itemController = PureMenuItemState.controllerOf<String>(context);

        return SizedBox(
          key: _itemKey,
          width: 200,
          height: 44,
          child: ListenableBuilder(
            listenable: itemController,
            builder: (context, _) {
              observedHover.add(itemController.value.contains(WidgetState.hovered));

              return const SizedBox.shrink();
            },
          ),
        );
      }, closeOnActivate: false);

      expect(observedHover.last, isFalse);

      // The item controller notifies the downstream listener directly.
      final hover = await _hoverOver(tester, _itemKey);
      expect(observedHover.last, isTrue);

      await hover.moveTo(Offset.zero);
      await tester.pump();
      expect(observedHover.last, isFalse);
    });

    testWidgets('sibling items each expose their own scoped state', (tester) async {
      final controller = MenuController();
      final resolved = <String, String>{};

      await tester.pumpMaterialWidget(
        PureMenu<String>(
          controller: controller,
          builder: (context, state, child) => const Text('trigger'),
          overlayBuilder: (context, info) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final value in const ['copy', 'paste'])
                PureMenuItem<String>(
                  value: value,
                  builder: (context, state, child) {
                    // Each item resolves its OWN value through the shared
                    // PureMenuItemState<String> type — scopes don't bleed
                    // across siblings.
                    resolved[value] = PureMenuItemState.of<String>(context).value;

                    return SizedBox(key: Key('item-$value'), height: 44);
                  },
                ),
            ],
          ),
        ),
      );
      controller.open();
      await tester.pump();
      await tester.pump();

      expect(resolved['copy'], 'copy');
      expect(resolved['paste'], 'paste');
    });
  });
}
