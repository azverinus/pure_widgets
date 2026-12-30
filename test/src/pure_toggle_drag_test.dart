import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

void main() {
  const key = Key('toggle');

  Widget buildToggle({
    required ValueChanged<bool>? onChanged,
    bool value = false,
    bool draggable = true,
    double? dragExtent,
    ValueChanged<bool>? onDragChanged,
    ValueChanged<bool>? onPressChanged,
    bool enableFeedback = true,
    TextDirection textDirection = TextDirection.ltr,
    PureToggleState Function(PureToggleState)? onState,
  }) => Directionality(
    textDirection: textDirection,
    child: Center(
      child: PureToggle(
        key: key,
        value: value,
        onChanged: onChanged,
        draggable: draggable,
        dragExtent: dragExtent,
        onDragChanged: onDragChanged,
        onPressChanged: onPressChanged,
        enableFeedback: enableFeedback,
        asSwitch: true,
        builder: (context, state, child) {
          onState?.call(state);

          return const SizedBox(width: 100, height: 40);
        },
      ),
    ),
  );

  group('PureToggle drag', () {
    testWidgets('uses the toggle local coordinates under a scale transform', (tester) async {
      PureToggleState? last;
      final changes = <bool>[];
      await tester.pumpWidget(
        Transform.scale(
          scale: 2,
          child: buildToggle(onChanged: changes.add, onState: (s) => last = s),
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(last!.position, closeTo(0.25, 0.01));
      await gesture.up();
      expect(changes, isEmpty);
    });

    testWidgets('uses the initial drag extent until the gesture ends', (tester) async {
      PureToggleState? last;
      final changes = <bool>[];
      Widget build(double extent) => buildToggle(onChanged: changes.add, dragExtent: extent, onState: (s) => last = s);
      await tester.pumpWidget(build(100));
      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(last!.position, closeTo(0.40, 0.01));

      await tester.pumpWidget(build(60));
      await gesture.moveBy(const Offset(-1, 0));
      await tester.pump();
      expect(last!.position, closeTo(0.39, 0.01));
      await gesture.up();
      expect(changes, isEmpty);
    });

    testWidgets('canceling a secondary mouse button does not interrupt a touch drag', (tester) async {
      PureToggleState? last;
      final changes = <bool>[];
      await tester.pumpWidget(buildToggle(onChanged: changes.add, onState: (s) => last = s));
      final center = tester.getCenter(find.byKey(key));
      final drag = await tester.startGesture(center);
      await drag.moveBy(const Offset(20, 0));
      await drag.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(last!.position, greaterThan(0.5));

      final unrelated = await tester.startGesture(center, kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
      await unrelated.cancel();
      await tester.pump();
      expect(last!.isDragging, isTrue);
      await drag.up();
      expect(changes, [true]);
    });
    testWidgets('position follows the pointer during drag', (tester) async {
      PureToggleState? last;
      await tester.pumpWidget(buildToggle(onChanged: (_) {}, onState: (s) => last = s));

      final center = tester.getCenter(find.byKey(key));
      final gesture = await tester.startGesture(center);
      // First move only wins the arena (touch slop); the drag start point is
      // recorded at the acceptance position and updates arrive on later moves.
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(last!.isDragging, isTrue);

      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
      // 10px past the acceptance point over a 100px extent from position 0.
      expect(last!.position, moreOrLessEquals(0.1, epsilon: 0.02));

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(last!.position, moreOrLessEquals(0.5, epsilon: 0.02));

      await gesture.up();
      await tester.pump();
      expect(last!.isDragging, isFalse);
    });

    testWidgets('snaps by midpoint on release and fires onChanged once', (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(buildToggle(onChanged: changes.add));

      final center = tester.getCenter(find.byKey(key));

      // Below midpoint: no value change.
      var gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.up();
      await tester.pump();
      expect(changes, isEmpty);

      // Past midpoint: flips to true, exactly one callback.
      gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(60, 0));
      await gesture.up();
      await tester.pump();
      expect(changes, [true]);
    });

    testWidgets('RTL inverts the drag direction', (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(buildToggle(onChanged: changes.add, textDirection: TextDirection.rtl));

      final center = tester.getCenter(find.byKey(key));

      // Rightward drag in RTL moves position toward 0 — no change from false.
      var gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(60, 0));
      await gesture.up();
      await tester.pump();
      expect(changes, isEmpty);

      // Leftward drag crosses the midpoint.
      gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-60, 0));
      await gesture.up();
      await tester.pump();
      expect(changes, [true]);
    });

    testWidgets('dragExtent scales the travel distance', (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(buildToggle(onChanged: changes.add, dragExtent: 40));

      // 25px past the acceptance point over a 40px extent — past midpoint.
      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(25, 0));
      await gesture.up();
      await tester.pump();
      expect(changes, [true]);
    });

    testWidgets('onDragChanged reports start and end', (tester) async {
      final dragChanges = <bool>[];
      await tester.pumpWidget(buildToggle(onChanged: (_) {}, onDragChanged: dragChanges.add));

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(dragChanges, [true]);

      await gesture.up();
      await tester.pump();
      expect(dragChanges, [true, false]);
    });

    testWidgets('draggable: false ignores horizontal drags', (tester) async {
      PureToggleState? last;
      final changes = <bool>[];
      await tester.pumpWidget(buildToggle(onChanged: changes.add, draggable: false, onState: (s) => last = s));

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(80, 0));
      await tester.pump();
      expect(last!.isDragging, isFalse);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
    });

    testWidgets('mid-drag disable abandons the drag without committing', (tester) async {
      final changes = <bool>[];
      final dragChanges = <bool>[];

      await tester.pumpWidget(buildToggle(onChanged: changes.add, onDragChanged: dragChanges.add));

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(80, 0));
      await tester.pump();
      expect(dragChanges, [true]);

      // Disable mid-drag: onChanged becomes null.
      await tester.pumpWidget(buildToggle(onChanged: null, onDragChanged: dragChanges.add));
      expect(dragChanges, [true, false]);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
    });

    testWidgets('position snaps to value when not dragging', (tester) async {
      PureToggleState? last;
      await tester.pumpWidget(buildToggle(onChanged: (_) {}, value: true, onState: (s) => last = s));
      await tester.pump();
      expect(last!.position, 1.0);
      expect(last!.isDragging, isFalse);
    });

    testWidgets('a cancelled drag past the midpoint releases without committing', (tester) async {
      final changes = <bool>[];
      PureToggleState? last;
      await tester.pumpWidget(buildToggle(onChanged: changes.add, onState: (state) => last = state));

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(last!.position, greaterThan(0.5));
      await gesture.cancel();
      await tester.pump();

      expect(changes, isEmpty);
      expect(last!.isDragging, isFalse);
      expect(last!.isPressed, isFalse);
      expect(last!.position, 0.0);
    });

    for (final disable in [true, false]) {
      testWidgets('safely abandons a drag when ${disable ? 'disabled' : 'draggable becomes false'}', (tester) async {
        final changes = <bool>[];
        final releases = <String>[];
        late StateSetter rebuild;
        var allowDrag = true;
        PureToggleState? last;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return buildToggle(
                onChanged: disable && !allowDrag ? null : changes.add,
                draggable: disable || allowDrag,
                onState: (state) => last = state,
                onDragChanged: (active) => setState(() => releases.add('drag: $active')),
                onPressChanged: (active) => setState(() => releases.add('press: $active')),
              );
            },
          ),
        );

        final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
        await gesture.moveBy(const Offset(20, 0));
        await gesture.moveBy(const Offset(60, 0));
        await tester.pump();
        expect(last!.position, greaterThan(0.5));
        expect(last!.isPressed, isTrue);
        releases.clear();

        rebuild(() => allowDrag = false);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(last!.isDragging, isFalse);
        expect(last!.isPressed, isFalse);
        expect(last!.position, 0.0);
        expect(releases, ['drag: false', 'press: false']);
        await gesture.up();
        await tester.pump();
        expect(changes, isEmpty);
        expect(releases, ['drag: false', 'press: false']);
      });
    }

    testWidgets('removing a dragging toggle safely releases both states', (tester) async {
      final changes = <bool>[];
      final releases = <String>[];
      late StateSetter rebuild;
      var showToggle = true;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return showToggle
                ? buildToggle(
                    onChanged: changes.add,
                    onDragChanged: (active) => setState(() => releases.add('drag: $active')),
                    onPressChanged: (active) => setState(() => releases.add('press: $active')),
                  )
                : const SizedBox.shrink();
          },
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      releases.clear();

      rebuild(() => showToggle = false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(releases, ['drag: false', 'press: false']);
      await gesture.up();
      expect(changes, isEmpty);
    });

    for (final enableFeedback in [true, false]) {
      testWidgets('committed drag uses tap feedback when enabled: $enableFeedback', (tester) async {
        final platformCalls = <String>[];
        final messenger = tester.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            platformCalls.add(call.method);
            return null;
          });
        addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
        final changes = <bool>[];
        PureToggleState? last;
        await tester.pumpWidget(
          buildToggle(onChanged: changes.add, enableFeedback: enableFeedback, onState: (state) => last = state),
        );

        final center = tester.getCenter(find.byKey(key));
        var gesture = await tester.startGesture(center);
        await gesture.moveBy(const Offset(20, 0));
        await gesture.moveBy(const Offset(20, 0));
        await gesture.up();
        expect(platformCalls, isNot(contains('SystemSound.play')));
        expect(changes, isEmpty);

        gesture = await tester.startGesture(center);
        await gesture.moveBy(const Offset(20, 0));
        await gesture.moveBy(const Offset(60, 0));
        await gesture.up();
        await tester.pump();

        expect(changes, [true]);
        expect(last!.isToggled, isFalse);
        expect(last!.position, 0.0);
        expect(platformCalls.where((method) => method == 'SystemSound.play'), hasLength(enableFeedback ? 1 : 0));
        expect(platformCalls, isNot(contains('HapticFeedback.vibrate')));
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }
  });
}
