import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../../test_helpers.dart';

void main() {
  group('Material Parity - Button', () {
    testWidgets('basic tap response parity', (tester) async {
      int nakedPressed = 0;
      int materialPressed = 0;

      const nakedKey = Key('naked');
      const materialKey = Key('material');

      await tester.pumpMaterialWidget(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            TextButton(key: materialKey, onPressed: () => materialPressed++, child: const Text('Material')),
            PureButton(key: nakedKey, onPressed: () => nakedPressed++, child: const Text('Naked')),
          ],
        ),
      );

      await tester.tap(find.byKey(materialKey));
      await tester.pump();
      await tester.tap(find.byKey(nakedKey));
      await tester.pump();

      expect(materialPressed, 1);
      expect(nakedPressed, 1);
    });

    // A held key repeats activation, as Flutter's default activation
    // shortcuts and Material buttons do. The long-press keyboard fallback
    // (not in Material) fires once per key press.
    for (final (name, key) in [('Space', LogicalKeyboardKey.space), ('Enter', LogicalKeyboardKey.enter)]) {
      testWidgets('held $name repeats activation like Material', (tester) async {
        var materialPressed = 0;
        var purePressed = 0;
        var pureLongPressed = 0;
        final materialFocus = FocusNode();
        final pureFocus = FocusNode();
        final longPressFocus = FocusNode();
        addTearDown(() {
          materialFocus.dispose();
          pureFocus.dispose();
          longPressFocus.dispose();
        });

        await tester.pumpMaterialWidget(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(focusNode: materialFocus, onPressed: () => materialPressed++, child: const Text('Material')),
              PureButton(focusNode: pureFocus, onPressed: () => purePressed++, child: const Text('Pure')),
              PureButton(focusNode: longPressFocus, onLongPress: () => pureLongPressed++, child: const Text('Hold')),
            ],
          ),
        );

        Future<void> hold(FocusNode node) async {
          node.requestFocus();
          await tester.pump();
          await tester.sendKeyDownEvent(key);
          await tester.sendKeyRepeatEvent(key);
          await tester.sendKeyRepeatEvent(key);
          await tester.sendKeyUpEvent(key);
          await tester.pump(const Duration(milliseconds: 150));
        }

        await hold(materialFocus);
        await hold(pureFocus);
        await hold(longPressFocus);

        expect(materialPressed, 3);
        expect(purePressed, materialPressed);
        expect(pureLongPressed, 1);
      });
    }

    testWidgets('keyboard activation parity (Space/Enter)', (tester) async {
      int nakedPressed = 0;
      int materialPressed = 0;

      final nakedFocus = FocusNode();
      final materialFocus = FocusNode();

      addTearDown(() {
        nakedFocus.dispose();
        materialFocus.dispose();
      });

      const nakedKey = Key('naked');
      const materialKey = Key('material');

      await tester.pumpMaterialWidget(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            TextButton(
              key: materialKey,
              focusNode: materialFocus,
              onPressed: () => materialPressed++,
              child: const Text('Material'),
            ),
            PureButton(
              key: nakedKey,
              focusNode: nakedFocus,
              onPressed: () => nakedPressed++,
              child: const Text('Naked'),
            ),
          ],
        ),
      );

      // Focus Material then press Space and Enter
      materialFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      // Focus Naked then press Space and Enter
      nakedFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(materialPressed, 2, reason: 'Material should activate on Space and Enter');
      expect(nakedPressed, 2, reason: 'Naked should activate on Space and Enter');
    });

    testWidgets('disabled blocking parity (tap and keyboard)', (tester) async {
      int nakedPressed = 0;
      const int materialPressed = 0;

      final nakedFocus = FocusNode();
      final materialFocus = FocusNode();
      addTearDown(() {
        nakedFocus.dispose();
        materialFocus.dispose();
      });

      const nakedKey = Key('naked');
      const materialKey = Key('material');

      await tester.pumpMaterialWidget(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            // Disabled Material (onPressed: null)
            TextButton(key: materialKey, onPressed: null, focusNode: materialFocus, child: const Text('Material')),
            // Disabled Naked (enabled: false)
            PureButton(
              key: nakedKey,
              enabled: false,
              onPressed: () => nakedPressed++,
              focusNode: nakedFocus,
              child: const Text('Naked'),
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(materialKey));
      await tester.tap(find.byKey(nakedKey));
      await tester.pump();

      // Focus Material (disabled) and send keys
      materialFocus.requestFocus();
      await tester.pump();
      // Focus may land on a scope when control is disabled; no identity assertion.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      // Focus Naked (disabled) and send keys
      nakedFocus.requestFocus();
      await tester.pump();
      // Focus may land on a scope when control is disabled; no identity assertion.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(materialPressed, 0);
      expect(nakedPressed, 0);
    });

    testWidgets('hover cursor parity (enabled vs disabled)', (tester) async {
      const nakedEnabledKey = Key('naked-enabled');
      const nakedDisabledKey = Key('naked-disabled');
      const materialEnabledKey = Key('material-enabled');
      const materialDisabledKey = Key('material-disabled');

      await tester.pumpMaterialWidget(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                TextButton(key: materialEnabledKey, onPressed: () {}, child: const Text('Material Enabled')),
                PureButton(key: nakedEnabledKey, onPressed: () {}, child: const Text('Naked Enabled')),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                const TextButton(key: materialDisabledKey, onPressed: null, child: Text('Material Disabled')),
                PureButton(
                  key: nakedDisabledKey,
                  enabled: false,
                  onPressed: () {},
                  child: const Text('Naked Disabled'),
                ),
              ],
            ),
          ],
        ),
      );

      await tester.expectActiveCursor(SystemMouseCursors.click, on: nakedEnabledKey);

      final materialDisabledCursor = await tester.activeCursorFor(materialDisabledKey);
      final nakedDisabledCursor = await tester.activeCursorFor(nakedDisabledKey);
      expect(
        nakedDisabledCursor,
        equals(materialDisabledCursor),
        reason: 'Disabled cursor must be identical for parity',
      );
    });
  });
}
