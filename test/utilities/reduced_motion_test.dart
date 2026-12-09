import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/utils/reduced_motion.dart';

import '../helpers/reduced_motion.dart';

final _probeKey = GlobalKey(debugLabel: 'probe');

Future<bool> _read(WidgetTester tester) async {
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

  testWidgets('honours MediaQueryData.reduceMotion set by an ancestor', (tester) async {
    late bool reduced;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(reduceMotion: true),
        child: Builder(
          builder: (context) {
            reduced = reducedMotionOf(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(reduced, isTrue);
  });

  testWidgets('dependents rebuild when the platform reduceMotion flag flips', (tester) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var builds = 0;
    late bool reduced;
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Builder(
          builder: (context) {
            builds++;
            reduced = reducedMotionOf(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(reduced, isFalse);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(reduceMotion: true);
    await tester.pump();
    expect(builds, 2);
    expect(reduced, isTrue);
  });
}
