import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/utils/merge_pure_button_semantics.dart';

void main() {
  group('MergePureButtonSemantics', () {
    Future<List<bool>> pumpProbe(WidgetTester tester, Widget Function(Widget probe) wrap) async {
      final seen = <bool>[];
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              seen.add(MergePureButtonSemantics.isRequested(context));

              return const SizedBox();
            },
          ),
        ),
      );

      return seen;
    }

    testWidgets('is not requested without an enclosing scope', (tester) async {
      expect(await pumpProbe(tester, (probe) => probe), [false]);
    });

    testWidgets('is requested under an enclosing scope', (tester) async {
      expect(await pumpProbe(tester, (probe) => MergePureButtonSemantics(child: probe)), [true]);
    });

    testWidgets('a disabled inner scope resets the request', (tester) async {
      expect(
        await pumpProbe(
          tester,
          (probe) => MergePureButtonSemantics(child: MergePureButtonSemantics(enabled: false, child: probe)),
        ),
        [false],
      );
    });

    testWidgets('dependents rebuild when enabled changes', (tester) async {
      final seen = <bool>[];
      Widget build({required bool enabled}) => MergePureButtonSemantics(
        enabled: enabled,
        child: Builder(
          builder: (context) {
            seen.add(MergePureButtonSemantics.isRequested(context));

            return const SizedBox();
          },
        ),
      );

      await tester.pumpWidget(build(enabled: true));
      await tester.pumpWidget(build(enabled: false));

      expect(seen, [true, false]);
    });
  });
}
