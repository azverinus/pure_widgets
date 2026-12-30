import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/focusable_detector.dart';

import '../test_helpers.dart';

void main() {
  group('PureFocusableDetector mouseCursor without onHoverChanged', () {
    // Regression for the upstream naked_ui defect where the MouseRegion was
    // gated on onHoverChanged alone, so a custom cursor without a hover
    // callback was silently dropped.
    testWidgets('applies custom cursor when only mouseCursor is provided', (tester) async {
      const key = Key('detector');
      await tester.pumpMaterialWidget(
        const PureFocusableDetector(
          key: key,
          mouseCursor: SystemMouseCursors.click,
          child: SizedBox(width: 40, height: 40),
        ),
      );

      tester.expectCursor(SystemMouseCursors.click, on: key);
      await tester.expectActiveCursor(SystemMouseCursors.click, on: key);
    });

    testWidgets('keeps cursor applied while disabled', (tester) async {
      const key = Key('detector');
      var hovered = false;
      await tester.pumpMaterialWidget(
        PureFocusableDetector(
          key: key,
          enabled: false,
          mouseCursor: SystemMouseCursors.forbidden,
          onHoverChanged: (value) => hovered = value,
          child: const SizedBox(width: 40, height: 40),
        ),
      );

      tester.expectCursor(SystemMouseCursors.forbidden, on: key);

      // Callbacks are suppressed while disabled.
      await tester.simulateHover(key);
      expect(hovered, isFalse);
    });

    testWidgets('an inert MouseRegion without hover callback and cursor', (tester) async {
      const key = Key('detector');
      await tester.pumpMaterialWidget(const PureFocusableDetector(key: key, child: SizedBox(width: 40, height: 40)));

      final region = tester.widget<MouseRegion>(
        find.descendant(of: find.byKey(key), matching: find.byType(MouseRegion)),
      );
      expect(region.opaque, isFalse);
      expect(region.cursor, MouseCursor.defer);
      expect(await tester.activeCursorFor(key), SystemMouseCursors.basic);
    });
  });
}
