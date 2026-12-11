import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../../test_helpers.dart';

void main() {
  group('Material Parity - Dialog', () {
    testWidgets('Barrier label and content visibility parity', (tester) async {
      const materialOpenKey = Key('materialOpen');
      const pureOpenKey = Key('pureOpen');
      const barrierLabel = 'Parity Barrier';
      final barrier = find.semantics.byLabel(barrierLabel);

      await tester.pumpMaterialWidget(
        Row(
          children: [
            Builder(
              builder: (ctx) => ElevatedButton(
                key: materialOpenKey,
                onPressed: () {
                  showDialog<void>(
                    context: ctx,
                    barrierLabel: barrierLabel,
                    builder: (_) => const AlertDialog(content: Text('Material Dialog Content')),
                  );
                },
                child: const Text('Open Material Dialog'),
              ),
            ),
            const SizedBox(width: 24),
            Builder(
              builder: (ctx) => ElevatedButton(
                key: pureOpenKey,
                onPressed: () {
                  PureDialog.show<void>(
                    context: ctx,
                    barrierColor: Colors.black54,
                    barrierLabel: barrierLabel,
                    builder: (_) => const Center(
                      child: Material(
                        child: Padding(padding: EdgeInsets.all(8), child: Text('Pure Dialog Content')),
                      ),
                    ),
                  );
                },
                child: const Text('Open Pure Dialog'),
              ),
            ),
          ],
        ),
      );

      // Open Material dialog
      await tester.tap(find.byKey(materialOpenKey));
      await tester.pumpAndSettle();
      expect(find.text('Material Dialog Content'), findsOneWidget);
      expect(barrier, findsOne);

      // Close by tapping barrier
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Material Dialog Content'), findsNothing);

      // Open Pure dialog
      await tester.tap(find.byKey(pureOpenKey));
      await tester.pumpAndSettle();
      expect(find.text('Pure Dialog Content'), findsOneWidget);
      expect(barrier, findsOne);

      // Close by tapping barrier
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Pure Dialog Content'), findsNothing);
    });
  });
}
