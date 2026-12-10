import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../../test_helpers.dart';

void main() {
  group('Material Parity - Radio', () {
    testWidgets('basic tap response parity (select within group)', (tester) async {
      String? mValue = 'b';
      String? nValue = 'b';

      const mA = Key('m-a');
      const mB = Key('m-b');
      const nA = Key('n-a');
      const nB = Key('n-b');

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 48,
            children: [
              // Material group
              RadioGroup<String>(
                groupValue: mValue,
                onChanged: (v) => setState(() => mValue = v),
                child: const Row(
                  key: Key('material'),
                  mainAxisSize: MainAxisSize.min,
                  spacing: 24,
                  children: [
                    Radio<String>(key: mA, value: 'a'),
                    Radio<String>(key: mB, value: 'b'),
                  ],
                ),
              ),
              // Pure group
              RadioGroup<String>(
                groupValue: nValue,
                onChanged: (v) => setState(() => nValue = v),
                child: const Row(
                  key: Key('naked'),
                  mainAxisSize: MainAxisSize.min,
                  spacing: 24,
                  children: [
                    PureRadio<String>(key: nA, value: 'a', child: SizedBox(width: 20, height: 20)),
                    PureRadio<String>(key: nB, value: 'b', child: SizedBox(width: 20, height: 20)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      // Initial
      expect(mValue, 'b');
      expect(nValue, 'b');

      // Select 'a' on both
      await tester.tap(find.byKey(mA));
      await tester.pump();
      await tester.tap(find.byKey(nA));
      await tester.pump();
      expect(mValue, 'a');
      expect(nValue, 'a');

      // Select 'b' on both
      await tester.tap(find.byKey(mB));
      await tester.pump();
      await tester.tap(find.byKey(nB));
      await tester.pump();
      expect(mValue, 'b');
      expect(nValue, 'b');
    });

    testWidgets('keyboard activation parity (Space selects; no toggle)', (tester) async {
      String? mValue = 'a';
      String? nValue = 'a';

      final mFocusA = FocusNode();
      final mFocusB = FocusNode();
      final nFocusA = FocusNode();
      final nFocusB = FocusNode();
      addTearDown(() {
        mFocusA.dispose();
        mFocusB.dispose();
        nFocusA.dispose();
        nFocusB.dispose();
      });

      const mA = Key('m-a');
      const mB = Key('m-b');
      const nA = Key('n-a');
      const nB = Key('n-b');

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 48,
            children: [
              RadioGroup<String>(
                groupValue: mValue,
                onChanged: (v) => setState(() => mValue = v),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 24,
                  children: [
                    Radio<String>(key: mA, value: 'a', focusNode: mFocusA),
                    Radio<String>(key: mB, value: 'b', focusNode: mFocusB),
                  ],
                ),
              ),
              RadioGroup<String>(
                groupValue: nValue,
                onChanged: (v) => setState(() => nValue = v),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 24,
                  children: [
                    PureRadio<String>(
                      key: nA,
                      value: 'a',
                      focusNode: nFocusA,
                      child: const SizedBox(width: 20, height: 20),
                    ),
                    PureRadio<String>(
                      key: nB,
                      value: 'b',
                      focusNode: nFocusB,
                      child: const SizedBox(width: 20, height: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      // Focus 'b' (unselected) and press Space => select it
      mFocusB.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      nFocusB.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(mValue, 'b');
      expect(nValue, 'b');

      // Press Space again on selected 'b' => no change (non-toggleable)
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(mValue, 'b');
      expect(nValue, 'b');
    });

    testWidgets('disabled blocking parity (tap and keyboard)', (tester) async {
      bool enabledMaterial = false;
      bool enabledPure = false;
      String? mValue = 'b';
      String? nValue = 'b';

      final mFocusA = FocusNode();
      final nFocusA = FocusNode();
      addTearDown(() {
        mFocusA.dispose();
        nFocusA.dispose();
      });

      const mA = Key('m-a');
      const nA = Key('n-a');

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 48,
            children: [
              RadioGroup<String>(
                groupValue: mValue,
                onChanged: (v) => setState(() => mValue = v),
                child: Radio<String>(key: mA, value: 'a', focusNode: mFocusA, enabled: enabledMaterial),
              ),
              RadioGroup<String>(
                groupValue: nValue,
                onChanged: (v) => setState(() => nValue = v),
                child: PureRadio<String>(
                  key: nA,
                  value: 'a',
                  focusNode: nFocusA,
                  enabled: enabledPure,
                  child: const SizedBox(width: 20, height: 20),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  enabledMaterial = !enabledMaterial;
                  enabledPure = !enabledPure;
                }),
                child: const Text('Toggle'),
              ),
            ],
          ),
        ),
      );

      // Disabled: no tap or space changes
      await tester.tap(find.byKey(mA));
      await tester.pump();
      await tester.tap(find.byKey(nA));
      await tester.pump();
      expect(mValue, 'b');
      expect(nValue, 'b');

      mFocusA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      nFocusA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(mValue, 'b');
      expect(nValue, 'b');

      // Enable and verify interactions (space)
      await tester.tap(find.text('Toggle'));
      await tester.pump();

      nFocusA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(nValue, 'a');

      mFocusA.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(mValue, 'a');
    });

    testWidgets('hover cursor parity (enabled vs disabled)', (tester) async {
      const mEnabledKey = Key('m-enabled');
      const mDisabledKey = Key('m-disabled');
      const nEnabledKey = Key('n-enabled');
      const nDisabledKey = Key('n-disabled');

      await tester.pumpMaterialWidget(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                RadioGroup<String>(
                  groupValue: 'a',
                  onChanged: (_) {},
                  child: const Radio<String>(key: mEnabledKey, value: 'a'),
                ),
                RadioGroup<String>(
                  groupValue: 'a',
                  onChanged: (_) {},
                  child: const PureRadio<String>(key: nEnabledKey, value: 'a', child: SizedBox(width: 20, height: 20)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                RadioGroup<String>(
                  groupValue: 'a',
                  onChanged: (_) {},
                  child: const Radio<String>(key: mDisabledKey, value: 'a', enabled: false),
                ),
                RadioGroup<String>(
                  groupValue: 'a',
                  onChanged: (_) {},
                  child: const PureRadio<String>(
                    key: nDisabledKey,
                    value: 'a',
                    enabled: false,
                    child: SizedBox(width: 20, height: 20),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

      await tester.expectActiveCursor(SystemMouseCursors.click, on: nEnabledKey);

      final materialDisabledCursor = await tester.activeCursorFor(mDisabledKey);
      expect(
        materialDisabledCursor == SystemMouseCursors.basic || materialDisabledCursor == MouseCursor.defer,
        isTrue,
        reason: 'Material disabled cursor should be basic or defer',
      );
      await tester.expectActiveCursor(SystemMouseCursors.basic, on: nDisabledKey);
    });
  });
}
