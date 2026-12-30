import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

void main() {
  testWidgets('pointer cancellation does not swallow a new down before the next frame', (tester) async {
    final edges = <bool>[];
    final ends = <double>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: PureSlider(
            values: const [50],
            onChanged: (_) {},
            onDragChanged: edges.add,
            onChangeEnd: (v) => ends.add(v.single),
            child: const SizedBox(width: 200, height: 48),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(PureSlider));
    final first = await tester.startGesture(center);
    await first.cancel();
    final second = await tester.startGesture(center + const Offset(-50, 0));
    await tester.pump();
    expect(edges, [true, false, true]);
    await second.up();
    await tester.pump();
    expect(edges, [true, false, true, false]);
    expect(ends, [50, 25]);
  });

  testWidgets('flipping horizontal text direction ends a relative drag without reinterpreting movement', (
    tester,
  ) async {
    final ends = <double>[];
    final requests = <double>[];
    Future<void> pump(TextDirection direction) => tester.pumpWidget(
      Directionality(
        textDirection: direction,
        child: Center(
          child: PureSlider(
            values: const [50],
            dragBehavior: PureSliderDragBehavior.relative,
            onChanged: (values) => requests.add(values.single),
            onChangeEnd: (values) => ends.add(values.single),
            child: const SizedBox(width: 200, height: 48),
          ),
        ),
      ),
    );
    await pump(TextDirection.ltr);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(PureSlider)));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(requests.last, 70);
    await pump(TextDirection.rtl);
    expect(ends, [70]);
    await gesture.moveBy(const Offset(20, 0));
    await gesture.up();
    await tester.pump();
    expect(requests.last, 70);
    expect(ends, [70]);
  });

  test('rejects a span too large to represent even if both limits are finite', () {
    expect(
      () => PureSlider(values: const [0], min: -double.maxFinite, max: double.maxFinite, child: const SizedBox()),
      throwsAssertionError,
    );
  });

  testWidgets('removing a slider ends the original pointer session outside the locked tree', (tester) async {
    var visible = true;
    final events = <Object>[];
    late StateSetter rebuild;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            if (!visible) {
              return const SizedBox.shrink();
            }
            return Center(
              child: PureSlider(
                values: const [20],
                onChanged: (_) {},
                onDragChanged: events.add,
                onChangeEnd: (values) => setState(() => events.add(values.single)),
                child: const SizedBox(width: 200, height: 48),
              ),
            );
          },
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.byType(PureSlider)));
    await tester.pump();
    expect(events, [true]);
    rebuild(() => visible = false);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(events, [true, false, 50]);
  });
}
