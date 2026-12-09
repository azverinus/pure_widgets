import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/utils/reduced_motion.dart';

import '../helpers/reduced_motion.dart';

final _probeKey = GlobalKey(debugLabel: 'probe');

Future<bool> _read(WidgetTester tester) async {
  // The platform reduceMotion flag does not notify MediaQuery dependents, so
  // force a rebuild before reading.
  tester.element(find.byKey(_probeKey)).markNeedsBuild();
  await tester.pump();

  return reducedMotionOf(tester.element(find.byKey(_probeKey)));
}

void main() {
  group('reducedMotionOf', () {
    testWidgets('is false when nothing asks for reduced motion', (tester) async {
      final motion = ReducedMotionSwitch(tester);
      await tester.pumpWidget(
        MediaQuery.fromView(
          view: tester.view,
          child: motion.wrap(SizedBox(key: _probeKey)),
        ),
      );

      expect(await _read(tester), isFalse);
    });

    for (final request in ReducedMotionRequest.values) {
      testWidgets('follows ${request.label}', (tester) async {
        final motion = ReducedMotionSwitch(tester);
        await tester.pumpWidget(
          MediaQuery.fromView(
            view: tester.view,
            child: motion.wrap(SizedBox(key: _probeKey)),
          ),
        );

        motion.set(request, on: true);
        expect(await _read(tester), isTrue);

        motion.set(request, on: false);
        expect(await _read(tester), isFalse);
      });
    }

    testWidgets('is false without a MediaQuery when the platform does not ask', (tester) async {
      await tester.pumpWidget(SizedBox(key: _probeKey));

      expect(await _read(tester), isFalse);
    });
  });
}
