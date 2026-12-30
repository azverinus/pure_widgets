import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Colors, MaterialApp;
import 'package:pure_widgets/pure_widgets.dart';

import '../test_helpers.dart';

void main() {
  const sliderKey = Key('slider');

  Widget harness({
    required List<double> values,
    ValueChanged<List<double>>? onChanged,
    ValueChanged<List<double>>? onChangeStart,
    ValueChanged<List<double>>? onChangeEnd,
    ValueChanged<bool>? onDragChanged,
    ValueChanged<bool>? onHoverChanged,
    ValueChanged<bool>? onFocusChanged,
    double min = 0,
    double max = 100,
    double step = 1,
    int? divisions,
    double minSpacing = 0,
    Axis orientation = Axis.horizontal,
    bool inverted = false,
    bool enabled = true,
    bool acceptChanges = true,
    TextDirection textDirection = TextDirection.ltr,
    List<FocusNode?>? focusNodes,
    int? autofocusThumbIndex,
    Size size = const Size(200, 48),
    ValueChanged<PureSliderState>? onBuild,
  }) {
    var currentValues = List<double>.of(values);

    return MaterialApp(
      home: Directionality(
        textDirection: textDirection,
        child: Center(
          child: SizedBox.fromSize(
            size: size,
            child: StatefulBuilder(
              builder: (context, setState) => PureSlider(
                key: sliderKey,
                values: currentValues,
                min: min,
                max: max,
                step: step,
                divisions: divisions,
                minSpacing: minSpacing,
                orientation: orientation,
                inverted: inverted,
                enabled: enabled,
                focusNodes: focusNodes,
                autofocusThumbIndex: autofocusThumbIndex,
                onChanged: onChanged == null
                    ? null
                    : (next) {
                        onChanged(next);
                        if (acceptChanges) {
                          setState(() => currentValues = List<double>.of(next));
                        }
                      },
                onChangeStart: onChangeStart,
                onChangeEnd: onChangeEnd,
                onDragChanged: onDragChanged,
                onHoverChanged: onHoverChanged,
                onFocusChanged: onFocusChanged,
                builder: (context, state, child) {
                  onBuild?.call(state);

                  return const ColoredBox(color: Colors.blue);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Offset pointAt(WidgetTester tester, double percentage) {
    final rect = tester.getRect(find.byKey(sliderKey));

    return Offset(rect.left + rect.width * percentage, rect.center.dy);
  }

  Offset verticalPointAt(WidgetTester tester, double percentageFromTop) {
    final rect = tester.getRect(find.byKey(sliderKey));

    return Offset(rect.center.dx, rect.top + rect.height * percentageFromTop);
  }

  group('contract', () {
    test('defaults match the Radix-shaped contract', () {
      final slider = PureSlider(values: const [25], onChanged: (_) {}, child: const SizedBox());

      expect(slider.min, 0);
      expect(slider.max, 100);
      expect(slider.step, 1);
      expect(slider.minSpacing, 0);
      expect(slider.orientation, Axis.horizontal);
      expect(slider.inverted, isFalse);
    });

    test('rejects empty value lists', () {
      expect(() => PureSlider(values: const [], child: const SizedBox()), throwsAssertionError);
    });

    // Value-order validation lives in initState (createState must stay
    // logic-free), so invalid lists surface as a mount-time assertion.
    testWidgets('rejects invalid value lists on mount', (tester) async {
      Future<void> expectMountAssert(PureSlider slider) async {
        await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: slider));
        expect(tester.takeException(), isAssertionError);
        await tester.pumpWidget(const SizedBox());
      }

      await expectMountAssert(PureSlider(values: const [60, 40], child: const SizedBox()));
      await expectMountAssert(PureSlider(values: const [20, 25], minSpacing: 10, child: const SizedBox()));
      await expectMountAssert(PureSlider(values: const [-1], child: const SizedBox()));
    });

    test('rejects per-thumb lists with mismatched lengths', () {
      expect(
        () => PureSlider(values: const [25, 75], focusNodes: const [null], child: const SizedBox()),
        throwsAssertionError,
      );
      expect(
        () => PureSlider(values: const [25, 75], semanticLabels: const ['Minimum'], child: const SizedBox()),
        throwsAssertionError,
      );
    });
  });

  group('state', () {
    testWidgets('builder receives an immutable arbitrary-thumb snapshot', (tester) async {
      PureSliderState? state;
      await tester.pumpWidget(
        harness(values: const [10, 40, 90], onChanged: (_) {}, onBuild: (value) => state = value),
      );

      expect(state!.values, [10, 40, 90]);
      expect(state!.percentages, [0.1, 0.4, 0.9]);
      expect(state!.visualPercentageAt(1), 0.4);
      expect(() => state!.values[0] = 0, throwsUnsupportedError);
    });

    testWidgets('builder context contains the slider state scope', (tester) async {
      PureSliderState? scoped;
      await tester.pumpWidget(
        MaterialApp(
          home: PureSlider(
            values: const [25, 75],
            onChanged: (_) {},
            builder: (context, state, child) {
              scoped = PureSliderState.of(context);

              return const SizedBox(width: 200, height: 48);
            },
          ),
        ),
      );

      expect(scoped!.values, [25, 75]);
    });

    test('equality and hash code include list and interaction state', () {
      PureSliderState create(List<double> values) => PureSliderState(
        states: const {WidgetState.focused, WidgetState.hovered},
        values: values,
        min: 0,
        max: 100,
        step: 1,
        minSpacing: 0,
        orientation: Axis.horizontal,
        inverted: false,
        textDirection: TextDirection.ltr,
        isDragging: false,
      );

      final first = create([25, 75]);
      final equal = create([25, 75]);
      final different = create([25, 80]);
      expect(first, equal);
      expect(first.hashCode, equal.hashCode);
      expect(first, isNot(different));
    });

    test('visualPercentageOf flips for direction, orientation, and inversion', () {
      PureSliderState create({
        Axis orientation = Axis.horizontal,
        TextDirection textDirection = TextDirection.ltr,
        bool inverted = false,
      }) => PureSliderState(
        states: const <WidgetState>{},
        values: const [50],
        min: 0,
        max: 100,
        step: 1,
        minSpacing: 0,
        orientation: orientation,
        inverted: inverted,
        textDirection: textDirection,
        isDragging: false,
      );

      // Left-to-right horizontal maps the logical fraction straight through.
      expect(create().visualPercentageOf(0), 0);
      expect(create().visualPercentageOf(0.25), 0.25);
      expect(create().visualPercentageOf(1), 1);

      // Each of RTL, vertical, and inversion mirrors the fraction once.
      expect(create(textDirection: TextDirection.rtl).visualPercentageOf(0.25), 0.75);
      expect(create(orientation: Axis.vertical).visualPercentageOf(0.25), 0.75);
      expect(create(inverted: true).visualPercentageOf(0.25), 0.75);

      // Two mirrors cancel out (RTL combined with inversion).
      expect(create(textDirection: TextDirection.rtl, inverted: true).visualPercentageOf(0.25), 0.25);

      // visualPercentageAt stays consistent with the delegated helper.
      final state = create(inverted: true);
      expect(state.visualPercentageAt(0), state.visualPercentageOf(state.percentageAt(0)));
    });
  });

  group('pointer behavior', () {
    testWidgets('a single drag move updates the active thumb', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [50], onChanged: changes.add));

      final gesture = await tester.startGesture(pointAt(tester, 0.5));
      await gesture.moveTo(pointAt(tester, 0.8));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(changes.last, [80]);
    });

    testWidgets('tap selects and changes the nearest thumb', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [20, 80], onChanged: changes.add));

      await tester.tapAt(pointAt(tester, 0.3));
      await tester.pump();
      expect(changes.last, [30, 80]);

      await tester.tapAt(pointAt(tester, 0.7));
      await tester.pump();
      expect(changes.last, [30, 70]);
    });

    testWidgets('supports three or more thumbs', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [10, 50, 90], onChanged: changes.add));

      await tester.tapAt(pointAt(tester, 0.6));
      await tester.pump();

      expect(changes.last, [10, 60, 90]);
    });

    testWidgets('thumbs do not cross and honor minimum spacing', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [20, 80], minSpacing: 10, onChanged: changes.add));

      final gesture = await tester.startGesture(pointAt(tester, 0.2));
      await gesture.moveTo(pointAt(tester, 0.3));
      await tester.pump();
      await gesture.moveTo(pointAt(tester, 0.9));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(changes.last, [70, 80]);
    });

    testWidgets('pointer values snap to step', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [0], step: 10, onChanged: changes.add));

      await tester.tapAt(pointAt(tester, 0.56));
      await tester.pump();

      expect(changes.last, [60]);
    });

    testWidgets('controlled rejection does not mutate visible state', (tester) async {
      final states = <PureSliderState>[];
      await tester.pumpWidget(
        harness(values: const [20, 80], onChanged: (_) {}, acceptChanges: false, onBuild: states.add),
      );

      await tester.tapAt(pointAt(tester, 0.3));
      await tester.pump();

      expect(states.last.values, [20, 80]);
    });

    testWidgets('drag lifecycle returns complete start and end lists', (tester) async {
      final starts = <List<double>>[];
      final ends = <List<double>>[];
      final dragStates = <bool>[];
      await tester.pumpWidget(
        harness(
          values: const [20, 80],
          onChanged: (_) {},
          onChangeStart: starts.add,
          onChangeEnd: ends.add,
          onDragChanged: dragStates.add,
        ),
      );

      final gesture = await tester.startGesture(pointAt(tester, 0.2));
      await gesture.moveTo(pointAt(tester, 0.3));
      await tester.pump();
      await gesture.moveTo(pointAt(tester, 0.4));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(starts, [
        [20, 80],
      ]);
      expect(ends, [
        [40, 80],
      ]);
      expect(dragStates, [true, false]);
    });

    testWidgets('cancel ends an active interaction', (tester) async {
      final ends = <List<double>>[];
      final dragStates = <bool>[];
      await tester.pumpWidget(
        harness(values: const [20, 80], onChanged: (_) {}, onChangeEnd: ends.add, onDragChanged: dragStates.add),
      );

      final gesture = await tester.startGesture(pointAt(tester, 0.2));
      await gesture.moveTo(pointAt(tester, 0.3));
      await tester.pump();
      await gesture.moveTo(pointAt(tester, 0.4));
      await tester.pump();
      await gesture.cancel();
      await tester.pump();

      expect(ends.single, [40, 80]);
      expect(dragStates, [true, false]);
    });

    testWidgets('RTL reverses horizontal value direction', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [50], textDirection: TextDirection.rtl, onChanged: changes.add));

      await tester.tapAt(pointAt(tester, 0.25));
      await tester.pump();

      expect(changes.last, [75]);
    });

    testWidgets('inversion reverses horizontal value direction', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(harness(values: const [50], inverted: true, onChanged: changes.add));

      await tester.tapAt(pointAt(tester, 0.25));
      await tester.pump();

      expect(changes.last, [75]);
    });

    testWidgets('vertical values increase from bottom to top', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        harness(values: const [50], orientation: Axis.vertical, size: const Size(48, 200), onChanged: changes.add),
      );

      await tester.tapAt(verticalPointAt(tester, 0.25));
      await tester.pump();
      expect(changes.last, [75]);
    });

    testWidgets('vertical inversion increases from top to bottom', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        harness(
          values: const [50],
          orientation: Axis.vertical,
          inverted: true,
          size: const Size(48, 200),
          onChanged: changes.add,
        ),
      );

      await tester.tapAt(verticalPointAt(tester, 0.25));
      await tester.pump();
      expect(changes.last, [25]);
    });
  });

  group('keyboard and focus', () {
    for (final offset in [0.0, 1e6, -1e6]) {
      for (final (lower, upper, spacing) in [(.2, .3, .1), (.1, .3, .2), (.4, .7, .3)]) {
        for (final index in [0, 1]) {
          testWidgets('spacing $spacing at offset $offset blocks inward thumb $index without rounding drift', (
            tester,
          ) async {
            final focus = FocusNode();
            addTearDown(focus.dispose);
            final values = [offset + lower, offset + upper];
            final changes = <List<double>>[];
            await tester.pumpWidget(
              harness(
                values: values,
                min: offset,
                max: offset + 1,
                step: .01,
                minSpacing: spacing,
                focusNodes: [if (index == 0) focus else null, if (index == 1) focus else null],
                onChanged: changes.add,
              ),
            );
            focus.requestFocus();
            await tester.pump();

            // Both a small request and an endpoint request must stay put.
            for (final key in [
              if (index == 0) LogicalKeyboardKey.arrowRight else LogicalKeyboardKey.arrowLeft,
              if (index == 0) LogicalKeyboardKey.end else LogicalKeyboardKey.home,
            ]) {
              await tester.sendKeyEvent(key);
              await tester.pump();
              expect(changes, isEmpty);
              expect(tester.widget<PureSlider>(find.byKey(sliderKey)).values, values);
            }

            // Rounding must not freeze movement away from the neighbor.
            await tester.sendKeyEvent(index == 0 ? LogicalKeyboardKey.home : LogicalKeyboardKey.end);
            await tester.pump();
            expect(changes, [
              if (index == 0) [offset, values[1]] else [values[0], offset + 1],
            ]);
          });
        }
      }
    }

    testWidgets('rejects a parent-supplied genuine decimal spacing violation', (tester) async {
      await tester.pumpWidget(harness(values: const [.1, .15], max: 1, minSpacing: .2));
      expect(tester.takeException(), isAssertionError);
    });

    for (final minimum in [0.0, -1.0]) {
      for (final index in [0, 1]) {
        for (final key in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight]) {
          testWidgets('invalid spacing at min $minimum constrains thumb $index on ${key.keyLabel}', (tester) async {
            final focus = FocusNode();
            addTearDown(focus.dispose);
            final changes = <List<double>>[];
            await tester.pumpWidget(
              harness(
                values: const [.1, .3],
                min: minimum,
                max: 1,
                step: .01,
                minSpacing: .2,
                focusNodes: [if (index == 0) focus else null, if (index == 1) focus else null],
                onChanged: changes.add,
                acceptChanges: false,
              ),
            );
            // Invalid parent values are rejected in debug mode. Mutate the
            // supplied list after mounting to exercise the defensive release
            // behavior without bypassing or changing the validation code.
            tester.widget<PureSlider>(find.byKey(sliderKey)).values[1] = .15;
            focus.requestFocus();
            await tester.pump();
            await tester.sendKeyEvent(key);
            await tester.pump();

            if (index == 0 && minimum == 0) {
              // No in-domain value can restore spacing: both keys are blocked.
              expect(changes, isEmpty);
            } else {
              // Either key restores the full gap, even if that requires a
              // larger move or a move opposite to the requested direction.
              expect(changes, [
                if (index == 0) [.15 - .2, .15] else [.1, .1 + .2],
              ]);
              expect(changes.single[1] - changes.single[0], greaterThanOrEqualTo(.2));
            }
          });
        }
      }
    }

    for (final index in [0, 1]) {
      testWidgets('division snapping preserves a blocked off-grid thumb $index', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final changes = <List<double>>[];
        const divisions = 4;
        await tester.pumpWidget(
          harness(
            values: const [.1, .3],
            max: 1,
            divisions: divisions,
            step: .13,
            minSpacing: .2,
            focusNodes: [if (index == 0) focus else null, if (index == 1) focus else null],
            onChanged: changes.add,
          ),
        );
        focus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(index == 0 ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(changes, isEmpty);

        await tester.sendKeyEvent(index == 0 ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(changes, [
          if (index == 0) [0.0, .3] else [.1, .5],
        ]);
      });

      testWidgets('division snapping clamps thumb $index back to an off-grid spacing bound', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final changes = <List<double>>[];
        const divisions = 4;
        await tester.pumpWidget(
          harness(
            values: const [.1, .9],
            max: 1,
            divisions: divisions,
            step: .13,
            minSpacing: .2,
            focusNodes: [if (index == 0) focus else null, if (index == 1) focus else null],
            onChanged: changes.add,
          ),
        );
        focus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(index == 0 ? LogicalKeyboardKey.end : LogicalKeyboardKey.home);
        await tester.pump();
        expect(changes, [
          if (index == 0) [.9 - .2, .9] else [.1, .1 + .2],
        ]);
      });
    }

    testWidgets('each thumb has independent focus and keyboard control', (tester) async {
      final first = FocusNode();
      final second = FocusNode();
      final changes = <List<double>>[];
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(harness(values: const [20, 80], focusNodes: [first, second], onChanged: changes.add));

      second.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(first.hasFocus, isFalse);
      expect(second.hasFocus, isTrue);
      expect(changes.last, [20, 79]);
    });

    testWidgets('keyboard changes cannot cross adjacent thumbs', (tester) async {
      final first = FocusNode();
      final changes = <List<double>>[];
      addTearDown(first.dispose);
      await tester.pumpWidget(
        harness(values: const [20, 30], minSpacing: 10, focusNodes: [first, null], onChanged: changes.add),
      );

      first.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(changes, isEmpty);
    });

    testWidgets('Home and End reach exact endpoints without crossing neighbor bounds', (tester) async {
      final lower = FocusNode();
      final upper = FocusNode();
      addTearDown(lower.dispose);
      addTearDown(upper.dispose);
      final changes = <List<double>>[];
      await tester.pumpWidget(
        harness(values: const [24, 76], step: 30, minSpacing: 10, focusNodes: [lower, upper], onChanged: changes.add),
      );
      lower.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      upper.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(changes, [
        [0, 76],
        [60, 76],
        [60, 100],
        [60, 70],
      ]);
    });

    testWidgets('Home and End honor neighboring-thumb constraints', (tester) async {
      final second = FocusNode();
      final changes = <List<double>>[];
      addTearDown(second.dispose);
      await tester.pumpWidget(
        harness(values: const [20, 60, 90], minSpacing: 10, focusNodes: [null, second, null], onChanged: changes.add),
      );

      second.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(changes.last, [20, 30, 90]);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(changes.last, [20, 80, 90]);
    });

    testWidgets('RTL and inversion affect horizontal arrow direction', (tester) async {
      final focus = FocusNode();
      final changes = <List<double>>[];
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        harness(
          values: const [50],
          textDirection: TextDirection.rtl,
          inverted: true,
          focusNodes: [focus],
          onChanged: changes.add,
        ),
      );

      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(changes.last, [51]);
    });

    testWidgets('focus callback reflects aggregate thumb focus', (tester) async {
      final first = FocusNode();
      final second = FocusNode();
      final focusStates = <bool>[];
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(
        harness(
          values: const [20, 80],
          focusNodes: [first, second],
          onChanged: (_) {},
          onFocusChanged: focusStates.add,
        ),
      );

      first.requestFocus();
      await tester.pump();
      second.requestFocus();
      await tester.pump();
      second.unfocus();
      await tester.pump();

      expect(focusStates, [true, false]);
    });

    testWidgets('disabled slider cannot be focused or changed', (tester) async {
      final focus = FocusNode();
      final changes = <List<double>>[];
      addTearDown(focus.dispose);
      await tester.pumpWidget(harness(values: const [50], enabled: false, focusNodes: [focus], onChanged: changes.add));

      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.tapAt(pointAt(tester, 0.75));
      await tester.pump();

      expect(focus.hasFocus, isFalse);
      expect(changes, isEmpty);
    });
  });

  group('interaction states', () {
    testWidgets('hover callback reflects enabled state', (tester) async {
      final hovers = <bool>[];
      await tester.pumpWidget(harness(values: const [50], onChanged: (_) {}, onHoverChanged: hovers.add));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.byKey(sliderKey)));
      await tester.pump();
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await mouse.removePointer();

      expect(hovers, [true, false]);
    });

    testWidgets('builder identifies active and focused thumbs', (tester) async {
      final states = <PureSliderState>[];
      await tester.pumpWidget(harness(values: const [20, 80], onChanged: (_) {}, onBuild: states.add));

      final gesture = await tester.startGesture(pointAt(tester, 0.8));
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();

      expect(states.last.isDragging, isTrue);
      expect(states.last.activeThumbIndex, 1);
      expect(states.last.focusedThumbIndex, 1);

      await gesture.up();
    });
  });

  const key = Key('slider');

  Widget host(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: SizedBox(width: 200, height: 48, child: child)),
  );

  group('PureSlider divisions', () {
    testWidgets('pointer values snap to the division interval', (tester) async {
      List<double>? last;
      await tester.pumpWidget(
        host(
          PureSlider(
            key: key,
            values: const [0],
            divisions: 4, // interval of 25 over 0..100
            step: 7, // must be ignored
            onChanged: (v) => last = v,
            child: const SizedBox.expand(),
          ),
        ),
      );

      // Tap at 60% of the width → raw value 60 → snaps to 50.
      final topLeft = tester.getTopLeft(find.byKey(key));
      await tester.tapAt(topLeft + const Offset(120, 24));
      await tester.pump();
      expect(last, [50]);
    });

    testWidgets('keyboard steps by the division interval', (tester) async {
      List<double>? last;
      await tester.pumpWidget(
        host(
          PureSlider(
            key: key,
            values: const [50],
            divisions: 4,
            autofocusThumbIndex: 0,
            onChanged: (v) => last = v,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(last, [75]);
    });

    testWidgets('state exposes divisions and the effective step', (tester) async {
      PureSliderState? state;
      await tester.pumpWidget(
        host(
          PureSlider(
            values: const [0],
            divisions: 5,
            onChanged: (_) {},
            builder: (context, s, child) {
              state = s;

              return const SizedBox.expand();
            },
          ),
        ),
      );

      expect(state!.divisions, 5);
      expect(state!.step, 20);
    });
  });

  group('PureSlider relative drag', () {
    testWidgets('thumb moves by delta instead of jumping to the pointer', (tester) async {
      final emitted = <List<double>>[];
      await tester.pumpWidget(
        host(
          PureSlider(
            key: key,
            values: const [20],
            dragBehavior: PureSliderDragBehavior.relative,
            onChanged: emitted.add,
            child: const SizedBox.expand(),
          ),
        ),
      );

      // Touch down far from the thumb (at 80% = value 80): no jump.
      final topLeft = tester.getTopLeft(find.byKey(key));
      final gesture = await tester.startGesture(topLeft + const Offset(160, 24));
      await tester.pump();
      expect(emitted, isEmpty);

      // Drag 20px right = 10% of 200px = +10 value from the ORIGINAL 20.
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(emitted.single, [30]);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('taps still seek in relative mode', (tester) async {
      List<double>? last;
      await tester.pumpWidget(
        host(
          PureSlider(
            key: key,
            values: const [20],
            dragBehavior: PureSliderDragBehavior.relative,
            onChanged: (v) => last = v,
            child: const SizedBox.expand(),
          ),
        ),
      );

      final topLeft = tester.getTopLeft(find.byKey(key));
      await tester.tapAt(topLeft + const Offset(160, 24));
      await tester.pump();
      expect(last, [80]);
    });
  });

  group('PureSlider feedback discipline', () {
    late List<MethodCall> hapticCalls;

    setUp(() {
      hapticCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            hapticCalls.add(call);
          }

          return null;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    testWidgets('no haptics during a pointer drag', (tester) async {
      var values = <double>[0.0];
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => PureSlider(
              key: key,
              values: values,
              onChanged: (v) => setState(() => values = v),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      final topLeft = tester.getTopLeft(find.byKey(key));
      final gesture = await tester.startGesture(topLeft + const Offset(20, 24));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();

      expect(values.single, greaterThan(0));
      expect(hapticCalls, isEmpty);
    });

    testWidgets('one haptic per keyboard change', (tester) async {
      var values = <double>[50.0];
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => PureSlider(
              key: key,
              values: values,
              autofocusThumbIndex: 0,
              onChanged: (v) => setState(() => values = v),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(hapticCalls, hasLength(1));
    });
  });

  group('PureRangeSlider facade', () {
    testWidgets('maps two-thumb changes to PureRangeValues', (tester) async {
      PureRangeValues? last;
      await tester.pumpWidget(
        host(
          PureRangeSlider(
            key: key,
            values: const PureRangeValues(20, 80),
            onChanged: (v) => last = v,
            child: const SizedBox.expand(),
          ),
        ),
      );

      // Tap near the start thumb's side.
      final topLeft = tester.getTopLeft(find.byKey(key));
      await tester.tapAt(topLeft + const Offset(20, 24)); // value 10
      await tester.pump();
      expect(last, const PureRangeValues(10, 80));
    });

    testWidgets('each thumb has its own focus node and semantics node', (tester) async {
      final startNode = FocusNode();
      final endNode = FocusNode();
      addTearDown(startNode.dispose);
      addTearDown(endNode.dispose);
      final handle = tester.ensureSemantics();

      PureRangeValues values = const PureRangeValues(20, 80);
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => PureRangeSlider(
              key: key,
              values: values,
              startFocusNode: startNode,
              endFocusNode: endNode,
              startSemanticLabel: 'Start',
              endSemanticLabel: 'End',
              onChanged: (v) => setState(() => values = v),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Start'), findsOneWidget);
      expect(find.bySemanticsLabel('End'), findsOneWidget);

      // Keyboard on the END thumb only moves the end value.
      endNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(values, const PureRangeValues(20, 79));

      // start <= end stays enforced: Home on the end thumb clamps to start.
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(values.end, greaterThanOrEqualTo(values.start));

      handle.dispose();
    });

    testWidgets('minSpacing keeps the thumbs apart', (tester) async {
      PureRangeValues values = const PureRangeValues(40, 60);
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => PureRangeSlider(
              key: key,
              values: values,
              minSpacing: 10,
              onChanged: (v) => setState(() => values = v),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      // Try to push start past end.
      final topLeft = tester.getTopLeft(find.byKey(key));
      final gesture = await tester.startGesture(topLeft + const Offset(80, 24));
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(values.end - values.start, greaterThanOrEqualTo(10));
    });
  });

  group('PureSlider tap lifecycle', () {
    testWidgets('a plain tap runs exactly one change lifecycle', (tester) async {
      final starts = <List<double>>[];
      final changes = <List<double>>[];
      final ends = <List<double>>[];
      await tester.pumpMaterialWidget(
        Center(
          child: SizedBox(
            width: 200,
            height: 40,
            child: PureSlider(
              values: const [0],
              onChanged: changes.add,
              onChangeStart: starts.add,
              onChangeEnd: ends.add,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(PureSlider));
      await tester.pumpAndSettle();

      expect(starts, hasLength(1));
      expect(ends, hasLength(1));
      expect(changes, hasLength(1));
      expect(changes.single.single, 50); // seek to center
    });

    testWidgets('relative drag behavior still seeks on tap', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpMaterialWidget(
        Center(
          child: SizedBox(
            width: 200,
            height: 40,
            child: PureSlider(
              values: const [0],
              dragBehavior: PureSliderDragBehavior.relative,
              onChanged: changes.add,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(PureSlider));
      await tester.pumpAndSettle();

      expect(changes, hasLength(1));
      expect(changes.single.single, 50);
    });

    testWidgets('a real drag still runs one lifecycle', (tester) async {
      final starts = <List<double>>[];
      final ends = <List<double>>[];
      await tester.pumpMaterialWidget(
        Center(
          child: SizedBox(
            width: 200,
            height: 40,
            child: PureSlider(
              values: const [0],
              onChanged: (_) {},
              onChangeStart: starts.add,
              onChangeEnd: ends.add,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(PureSlider), const Offset(60, 0));
      await tester.pumpAndSettle();

      expect(starts, hasLength(1));
      expect(ends, hasLength(1));
    });
  });

  group('PureSlider deferred cancel session pinning', () {
    testWidgets('a second gesture before the next frame is not ended by the '
        'first gesture\'s deferred cancel', (tester) async {
      final starts = <List<double>>[];
      final ends = <List<double>>[];
      await tester.pumpMaterialWidget(
        Center(
          child: SizedBox(
            width: 200,
            height: 40,
            child: PureSlider(
              values: const [0],
              onChanged: (_) {},
              onChangeStart: starts.add,
              onChangeEnd: ends.add,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(PureSlider));
      // Tap: down + up in one frame — schedules the deferred cancel finish.
      final first = await tester.startGesture(center);
      await first.up();
      // Second gesture begins BEFORE the next frame is pumped.
      final second = await tester.startGesture(center);
      await tester.pump(); // deferred finish fires here
      expect(starts, hasLength(2));
      expect(ends, hasLength(1)); // only the tap's end — session 2 still open

      await second.moveBy(const Offset(40, 0));
      await tester.pump();
      await second.up();
      await tester.pumpAndSettle();

      expect(ends, hasLength(2)); // session 2 ends exactly once, on its up
    });
  });
}
