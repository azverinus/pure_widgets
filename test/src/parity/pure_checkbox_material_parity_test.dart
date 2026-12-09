import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../../test_helpers.dart';

void main() {
  group('Material Parity - Checkbox', () {
    testWidgets('basic tap response parity (checked/unchecked)', (tester) async {
      bool? materialValue = false;
      bool? pureValue = false;

      const materialKey = Key('material');
      const pureKey = Key('naked');

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 24,
            children: [
              Checkbox(key: materialKey, value: materialValue, onChanged: (v) => setState(() => materialValue = v)),
              PureCheckbox(
                key: pureKey,
                value: pureValue,
                onChanged: (v) => setState(() => pureValue = v),
                child: const SizedBox(width: 24, height: 24),
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.byKey(materialKey));
      await tester.pump();
      await tester.tap(find.byKey(pureKey));
      await tester.pump();

      expect(materialValue, isTrue);
      expect(pureValue, isTrue);
    });

    testWidgets('keyboard activation parity (Space toggles)', (tester) async {
      bool? materialValue = false;
      bool? pureValue = false;

      final materialFocus = FocusNode();
      final pureFocus = FocusNode();
      addTearDown(() {
        materialFocus.dispose();
        pureFocus.dispose();
      });

      const materialKey = Key('material');
      const pureKey = Key('naked');

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 24,
            children: [
              Checkbox(
                key: materialKey,
                focusNode: materialFocus,
                value: materialValue,
                onChanged: (v) => setState(() => materialValue = v),
              ),
              PureCheckbox(
                key: pureKey,
                focusNode: pureFocus,
                value: pureValue,
                onChanged: (v) => setState(() => pureValue = v),
                child: const SizedBox(width: 24, height: 24),
              ),
            ],
          ),
        ),
      );

      materialFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      pureFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(materialValue, isTrue);
      expect(pureValue, isTrue);
    });

    testWidgets('disabled blocking parity (tap and keyboard)', (tester) async {
      const bool materialValue = false;
      bool? pureValue = false;

      final materialFocus = FocusNode();
      final pureFocus = FocusNode();
      addTearDown(() {
        materialFocus.dispose();
        pureFocus.dispose();
      });

      const materialKey = Key('material-disabled');
      const pureKey = Key('naked-disabled');

      await tester.pumpMaterialWidget(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            Checkbox(
              key: materialKey,
              value: materialValue,
              onChanged: null, // disabled
              focusNode: materialFocus,
            ),
            PureCheckbox(
              key: pureKey,
              value: pureValue,
              enabled: false, // disabled
              onChanged: (v) => pureValue = v,
              focusNode: pureFocus,
              child: const SizedBox(width: 24, height: 24),
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(materialKey));
      await tester.tap(find.byKey(pureKey));
      await tester.pump();

      materialFocus.requestFocus();
      await tester.pump();
      // Focus may land on a scope when control is disabled; no identity assertion.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      pureFocus.requestFocus();
      await tester.pump();
      // Focus may land on a scope when control is disabled; no identity assertion.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(materialValue, isFalse);
      expect(pureValue, isFalse);
    });

    testWidgets('hover cursor parity (enabled vs disabled)', (tester) async {
      const materialEnabledKey = Key('material-enabled');
      const materialDisabledKey = Key('material-disabled');
      const nakedEnabledKey = Key('naked-enabled');
      const nakedDisabledKey = Key('naked-disabled');

      await tester.pumpMaterialWidget(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                Checkbox(key: materialEnabledKey, value: false, onChanged: (_) {}),
                PureCheckbox(key: nakedEnabledKey, onChanged: (_) {}, child: const SizedBox(width: 24, height: 24)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                const Checkbox(key: materialDisabledKey, value: false, onChanged: null),
                PureCheckbox(
                  key: nakedDisabledKey,
                  enabled: false,
                  onChanged: (_) {},
                  child: const SizedBox(width: 24, height: 24),
                ),
              ],
            ),
          ],
        ),
      );

      await tester.expectActiveCursor(SystemMouseCursors.click, on: nakedEnabledKey);

      final materialDisabledCursor = await tester.activeCursorFor(materialDisabledKey);
      expect(
        materialDisabledCursor == SystemMouseCursors.basic || materialDisabledCursor == MouseCursor.defer,
        isTrue,
        reason: 'Material disabled cursor should be basic or defer',
      );
      await tester.expectActiveCursor(SystemMouseCursors.basic, on: nakedDisabledKey);
    });

    testWidgets('tristate behavior parity: activation parity starting from null', (tester) async {
      bool? materialValue;
      bool? pureValue;

      final materialFocus = FocusNode();
      final pureFocus = FocusNode();
      addTearDown(() {
        materialFocus.dispose();
        pureFocus.dispose();
      });

      const materialKey = Key('material');
      const pureKey = Key('naked');

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 24,
            children: [
              Checkbox(
                key: materialKey,
                value: materialValue,
                tristate: true,
                focusNode: materialFocus,
                onChanged: (v) => setState(() => materialValue = v),
              ),
              PureCheckbox(
                key: pureKey,
                value: pureValue,
                tristate: true,
                focusNode: pureFocus,
                onChanged: (v) => setState(() => pureValue = v),
                child: const SizedBox(width: 24, height: 24),
              ),
            ],
          ),
        ),
      );

      // Use keyboard for deterministic tristate parity checks
      // First tap: null → false
      materialFocus.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(materialFocus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(materialValue, equals(false), reason: 'Material checkbox should go null → false');

      pureFocus.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(pureFocus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(pureValue, equals(false), reason: 'Naked checkbox should go null → false');

      // Second tap: false → true
      materialFocus.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(materialFocus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(materialValue, equals(true), reason: 'Material checkbox should go false → true');

      pureFocus.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(pureFocus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(pureValue, equals(true), reason: 'Naked checkbox should go false → true');

      // Third tap: true → null (complete the cycle)
      materialFocus.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(materialFocus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(materialValue, equals(null), reason: 'Material checkbox should go true → null');

      pureFocus.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(pureFocus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(pureValue, equals(null), reason: 'Naked checkbox should go true → null');
    });
  });
}
