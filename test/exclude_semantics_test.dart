import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

void main() {
  group('excludeSemantics', () {
    testWidgets('PureButton respects excludeSemantics', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      Future<void> pumpButton({bool excludeSemantics = false}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PureButton(
              onPressed: () {},
              semanticLabel: 'Test Button',
              excludeSemantics: excludeSemantics,
              child: const Text('Button'),
            ),
          ),
        ),
      );

      try {
        await pumpButton();
        final button = find.semantics.byLabel(RegExp('Test Button'));
        expect(button, findsOne);
        expect(
          button.evaluate().single,
          isSemantics(label: 'Test Button', isButton: true, hasTapAction: true, hasFocusAction: true),
        );

        await pumpButton(excludeSemantics: true);
        expect(button, findsNothing);
        expect(find.semantics.byLabel('Button'), findsNothing);
        expect(
          tester.semantics.simulatedAccessibilityTraversal().map((node) => node.getSemanticsData()),
          isNot(
            contains(
              predicate<SemanticsData>(
                (data) =>
                    data.flagsCollection.isButton ||
                    data.hasAction(SemanticsAction.tap) ||
                    data.hasAction(SemanticsAction.focus),
                'a button role, tap action, or focus action',
              ),
            ),
          ),
        );
      } finally {
        semanticsHandle.dispose();
      }
    });
  });
}
