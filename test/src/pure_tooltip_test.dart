// Ported from naked_ui and adapted to the SDK-backed PureTooltip.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../test_helpers.dart';

List<String> _recordTooltipAnnouncements() {
  final announcements = <String>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockDecodedMessageHandler(SystemChannels.accessibility, (message) async {
    if (message case {'type': 'tooltip', 'data': {'message': final String text}} when text.isNotEmpty) {
      announcements.add(text);
    }
    return null;
  });
  addTearDown(() => messenger.setMockDecodedMessageHandler(SystemChannels.accessibility, null));
  return announcements;
}

void main() {
  group('PureTooltip', () {
    group('Basic Functionality', () {
      testWidgets('renders child widget', (tester) async {
        await tester.pumpMaterialWidget(
          PureTooltip(overlayBuilder: (context, animation) => const Text('Tooltip'), child: const Text('Hover me')),
        );

        expect(find.text('Hover me'), findsOneWidget);
      });

      testWidgets('does not show tooltip initially', (tester) async {
        await tester.pumpMaterialWidget(
          PureTooltip(overlayBuilder: (context, animation) => const Text('Tooltip'), child: const Text('Hover me')),
        );

        expect(find.text('Tooltip'), findsNothing);
      });
      testWidgets('an empty semantic label does not suppress visual content', (tester) async {
        final tooltipKey = GlobalKey<RawTooltipState>();
        await tester.pumpMaterialWidget(
          PureTooltip(
            tooltipKey: tooltipKey,
            semanticLabel: '',
            triggerMode: TooltipTriggerMode.manual,
            animationStyle: AnimationStyle.noAnimation,
            overlayBuilder: (context, animation) => const Text('Visual'),
            child: const Text('Trigger'),
          ),
        );

        expect(tooltipKey.currentState?.ensureTooltipVisible(), isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Visual'), findsOneWidget);
      });
    });

    group('Timer-based Show/Hide Behavior', () {
      testWidgets('shows tooltip after hoverDelay on mouse enter', (tester) async {
        const testKey = Key('test');
        await tester.pumpMaterialWidget(
          PureTooltip(
            hoverDelay: const Duration(milliseconds: 100),
            dismissDelay: const Duration(seconds: 2),
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const SizedBox(key: testKey, width: 100, height: 100),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));
        await gesture.moveTo(center);
        await tester.pump();

        expect(find.text('Tooltip'), findsNothing);

        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();

        expect(find.text('Tooltip'), findsOneWidget);

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pumpAndSettle();
        await gesture.removePointer();
      });

      testWidgets('hides tooltip after dismissDelay on mouse exit', (tester) async {
        const testKey = Key('test');
        await tester.pumpMaterialWidget(
          PureTooltip(
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const SizedBox(key: testKey, width: 100, height: 100),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));
        await gesture.moveTo(center);
        await tester.pumpAndSettle();

        expect(find.text('Tooltip'), findsOneWidget);

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pump();

        expect(find.text('Tooltip'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();

        expect(find.text('Tooltip'), findsNothing);
        await gesture.removePointer();
      });
    });

    group('Rapid Mouse Enter/Exit', () {
      testWidgets('cancels pending show on rapid mouse exit', (tester) async {
        const testKey = Key('test');

        await tester.pumpMaterialWidget(
          PureTooltip(
            hoverDelay: const Duration(milliseconds: 100),
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const SizedBox(key: testKey, width: 100, height: 100),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));

        await gesture.moveTo(center);
        await tester.pump(const Duration(milliseconds: 50));

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        expect(find.text('Tooltip'), findsNothing);
        await gesture.removePointer();
      });

      testWidgets('cancels pending hide on mouse re-enter', (tester) async {
        const testKey = Key('test');

        await tester.pumpMaterialWidget(
          PureTooltip(
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const SizedBox(key: testKey, width: 100, height: 100),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));

        await gesture.moveTo(center);
        await tester.pumpAndSettle();
        expect(find.text('Tooltip'), findsOneWidget);

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pump(const Duration(milliseconds: 50));

        await gesture.moveTo(center);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        expect(find.text('Tooltip'), findsOneWidget);

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pumpAndSettle();
        await gesture.removePointer();
      });
    });

    group('Widget Disposal', () {
      testWidgets('cleans up when widget is removed', (tester) async {
        const testKey = Key('test');

        await tester.pumpMaterialWidget(
          PureTooltip(
            hoverDelay: const Duration(milliseconds: 100),
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const SizedBox(key: testKey, width: 100, height: 100),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));
        await gesture.moveTo(center);
        await tester.pump(const Duration(milliseconds: 50));

        await tester.pumpMaterialWidget(const SizedBox.shrink());

        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        expect(find.text('Tooltip'), findsNothing);
        await gesture.removePointer();
      });
    });

    group('Semantics', () {
      testWidgets('includes semantics label when provided', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpMaterialWidget(
          PureTooltip(
            semanticLabel: 'Help text',
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const Text('Hover me'),
          ),
        );

        final semantics = tester.getSemantics(find.text('Hover me'));
        expect(semantics.tooltip, 'Help text');
        handle.dispose();
      });

      testWidgets('excludeSemantics hides tooltip from accessibility', (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpMaterialWidget(
          PureTooltip(
            semanticLabel: 'Help text',
            excludeSemantics: true,
            overlayBuilder: (context, animation) => const Text('Tooltip'),
            child: const Text('Hover me'),
          ),
        );

        final semantics = tester.getSemantics(find.text('Hover me'));
        expect(semantics.tooltip, anyOf(isNull, isEmpty));
        handle.dispose();
      });
    });

    group('Positioning', () {
      testWidgets('uses provided positioning config', (tester) async {
        const testKey = Key('test');

        await tester.pumpMaterialWidget(
          Center(
            child: PureTooltip(
              positioning: const OverlayPositionConfig(alignment: OverlayAlignment.center, sideOffset: 8),
              overlayBuilder: (context, animation) =>
                  Container(key: const Key('tooltip'), color: Colors.black, child: const Text('Tooltip')),
              child: const SizedBox(key: testKey, width: 100, height: 50),
            ),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));
        await gesture.moveTo(center);
        await tester.pumpAndSettle();

        final childBox = tester.getRect(find.byKey(testKey));
        final tooltipBox = tester.getRect(find.byKey(const Key('tooltip')));

        expect(tooltipBox.top, greaterThanOrEqualTo(childBox.bottom));

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pumpAndSettle();
        await gesture.removePointer();
      });
    });

    group('Animation', () {
      testWidgets('provides animation to overlayBuilder', (tester) async {
        const testKey = Key('test');
        Animation<double>? receivedAnimation;

        await tester.pumpMaterialWidget(
          PureTooltip(
            overlayBuilder: (context, animation) {
              receivedAnimation = animation;
              return const Text('Tooltip');
            },
            child: const SizedBox(key: testKey, width: 100, height: 100),
          ),
        );

        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer();

        final center = tester.getCenter(find.byKey(testKey));
        await gesture.moveTo(center);
        await tester.pumpAndSettle();

        expect(receivedAnimation, isNotNull);
        expect(receivedAnimation!.value, 1.0);

        await gesture.moveTo(const Offset(-1000, -1000));
        await tester.pumpAndSettle();
        await gesture.removePointer();
      });
    });

    testWidgets('reports animation visibility and supports command show', (tester) async {
      final tooltipKey = GlobalKey<RawTooltipState>();
      final changes = <bool>[];
      await tester.pumpMaterialWidget(
        PureTooltip(
          tooltipKey: tooltipKey,
          onOpenChanged: changes.add,
          triggerMode: TooltipTriggerMode.manual,
          animationStyle: AnimationStyle.noAnimation,
          overlayBuilder: (context, animation) => const Text('Commanded'),
          child: const SizedBox(width: 100, height: 40),
        ),
      );

      expect(tooltipKey.currentState?.ensureTooltipVisible(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Commanded'), findsOneWidget);
      expect(changes, [true]);

      expect(RawTooltip.dismissAllToolTips(), isTrue);
      await tester.pumpAndSettle();
      expect(changes, [true, false]);

      tooltipKey.currentState!.ensureTooltipVisible();
      await tester.pumpAndSettle();
      expect(changes, [true, false, true]);
      RawTooltip.dismissAllToolTips();
      await tester.pumpAndSettle();
      expect(changes, [true, false, true, false]);
    });

    testWidgets('reports a reopen within the same frame without animation', (tester) async {
      final tooltipKey = GlobalKey<RawTooltipState>();
      final changes = <bool>[];
      await tester.pumpMaterialWidget(
        PureTooltip(
          tooltipKey: tooltipKey,
          onOpenChanged: changes.add,
          triggerMode: TooltipTriggerMode.manual,
          animationStyle: AnimationStyle.noAnimation,
          overlayBuilder: (context, animation) => const Text('Reopened'),
          child: const SizedBox(width: 100, height: 40),
        ),
      );
      tooltipKey.currentState!.ensureTooltipVisible();
      await tester.pumpAndSettle();

      // The overlay stays mounted, so its animation jumps from dismissed
      // straight to completed without a forward status.
      RawTooltip.dismissAllToolTips();
      tooltipKey.currentState!.ensureTooltipVisible();
      await tester.pumpAndSettle();

      expect(find.text('Reopened'), findsOneWidget);
      expect(changes, [true, false, true]);
    });

    testWidgets('defers visibility notifications until after build', (tester) async {
      final tooltipKey = GlobalKey<RawTooltipState>();
      var rebuilds = 0;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => PureTooltip(
            tooltipKey: tooltipKey,
            triggerMode: TooltipTriggerMode.manual,
            animationStyle: AnimationStyle.noAnimation,
            onOpenChanged: (_) => setState(() => rebuilds++),
            overlayBuilder: (context, animation) => const Text('Deferred'),
            child: const SizedBox(width: 100, height: 40),
          ),
        ),
      );

      expect(tooltipKey.currentState?.ensureTooltipVisible(), isTrue);
      await tester.pumpAndSettle();

      expect(find.text('Deferred'), findsOneWidget);
      expect(rebuilds, 1);
      expect(tester.takeException(), isNull);

      RawTooltip.dismissAllToolTips();
      await tester.pumpAndSettle();
      expect(rebuilds, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not deliver pending notifications after removal', (tester) async {
      final tooltipKey = GlobalKey<RawTooltipState>();
      final changes = <bool>[];
      await tester.pumpMaterialWidget(
        PureTooltip(
          tooltipKey: tooltipKey,
          onOpenChanged: changes.add,
          triggerMode: TooltipTriggerMode.manual,
          animationStyle: AnimationStyle.noAnimation,
          overlayBuilder: (context, animation) => const Text('Removed'),
          child: const SizedBox(width: 100, height: 40),
        ),
      );
      tooltipKey.currentState!.ensureTooltipVisible();
      await tester.pumpAndSettle();
      expect(changes, [true]);

      RawTooltip.dismissAllToolTips();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(changes, [true]);
    });

    testWidgets('reports closure and reopening when tooltipKey changes', (tester) async {
      var tooltipKey = GlobalKey<RawTooltipState>();
      final changes = <bool>[];
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureTooltip(
              tooltipKey: tooltipKey,
              onOpenChanged: changes.add,
              triggerMode: TooltipTriggerMode.manual,
              animationStyle: AnimationStyle.noAnimation,
              overlayBuilder: (context, animation) => const Text('Replaced'),
              child: const SizedBox(width: 100, height: 40),
            );
          },
        ),
      );
      tooltipKey.currentState!.ensureTooltipVisible();
      await tester.pumpAndSettle();
      expect(changes, [true]);

      rebuild(() => tooltipKey = GlobalKey<RawTooltipState>());
      await tester.pumpAndSettle();
      expect(find.text('Replaced'), findsNothing);
      expect(changes, [true, false]);

      tooltipKey.currentState!.ensureTooltipVisible();
      await tester.pumpAndSettle();
      expect(find.text('Replaced'), findsOneWidget);
      expect(changes, [true, false, true]);
      RawTooltip.dismissAllToolTips();
      await tester.pumpAndSettle();
    });

    group('Controlled visibility', () {
      testWidgets('a repeated long press renews its touch hold until released or canceled', (tester) async {
        const touchDelay = Duration(seconds: 1);
        var open = false;
        final requests = <bool>[];
        await tester.pumpMaterialWidget(
          Center(
            child: StatefulBuilder(
              builder: (context, setState) => PureTooltip(
                open: open,
                onOpenChanged: (next) {
                  requests.add(next);
                  setState(() => open = next);
                },
                touchDelay: touchDelay,
                animationStyle: AnimationStyle.noAnimation,
                overlayBuilder: (context, animation) => const Text('Long press tooltip'),
                child: const Text('Press here'),
              ),
            ),
          ),
        );
        final target = find.text('Press here');
        await tester.longPress(target);
        await tester.pump();
        await tester.pump();
        expect(find.text('Long press tooltip'), findsOneWidget);

        final second = await tester.startGesture(tester.getCenter(target));
        await tester.pump(kLongPressTimeout);
        await tester.pump(touchDelay);
        expect(find.text('Long press tooltip'), findsOneWidget);
        expect(requests, [true]);

        await second.cancel();
        await tester.pump(touchDelay);
        await tester.pumpAndSettle();
        expect(find.text('Long press tooltip'), findsNothing);
        expect(requests, [true, false]);
      });

      for (final nextOpen in [false, null]) {
        testWidgets('an owned tooltip can ${nextOpen == null ? 'take the uncontrolled slot' : 'close locally'}', (
          tester,
        ) async {
          final neighbor = GlobalKey<RawTooltipState>();
          final owner = ValueNotifier<bool?>(true);
          final announcements = _recordTooltipAnnouncements();
          final changes = <bool>[];
          addTearDown(owner.dispose);
          await tester.pumpMaterialWidget(
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<bool?>(
                    valueListenable: owner,
                    builder: (context, open, child) => PureTooltip(
                      open: open,
                      semanticLabel: 'Owned description',
                      onOpenChanged: changes.add,
                      animationStyle: AnimationStyle.noAnimation,
                      overlayBuilder: (context, animation) => const Text('Owned tooltip'),
                      child: child!,
                    ),
                    child: const SizedBox.square(dimension: 40),
                  ),
                  PureTooltip(
                    tooltipKey: neighbor,
                    animationStyle: AnimationStyle.noAnimation,
                    overlayBuilder: (context, animation) => const Text('Neighbor tooltip'),
                    child: const SizedBox.square(dimension: 40),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(neighbor.currentState!.ensureTooltipVisible(), isTrue);
          await tester.pumpAndSettle();
          expect(find.text('Owned tooltip'), findsOneWidget);
          expect(find.text('Neighbor tooltip'), findsOneWidget);

          owner.value = nextOpen;
          await tester.pumpAndSettle();
          expect(find.text('Owned tooltip'), nextOpen == null ? findsOneWidget : findsNothing);
          expect(find.text('Neighbor tooltip'), nextOpen == null ? findsNothing : findsOneWidget);
          expect(changes, isEmpty);
          expect(announcements, ['Owned description']);
        });
      }

      for (final startsControlled in [false, true]) {
        testWidgets('a tap held across a change of input owner or mode is canceled ($startsControlled)', (
          tester,
        ) async {
          bool? open = startsControlled ? false : null;
          var triggerMode = TooltipTriggerMode.tap;
          final events = <Object>[];
          late StateSetter setHostState;
          await tester.pumpMaterialWidget(
            Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return PureTooltip(
                    open: open,
                    triggerMode: triggerMode,
                    onTriggered: () => events.add('triggered'),
                    onOpenChanged: events.add,
                    animationStyle: AnimationStyle.noAnimation,
                    overlayBuilder: (context, animation) => const Text('Touch tooltip'),
                    child: const Text('Touch trigger'),
                  );
                },
              ),
            ),
          );
          final gesture = await tester.startGesture(tester.getCenter(find.text('Touch trigger')));
          setHostState(() {
            open = false;
            if (startsControlled) triggerMode = TooltipTriggerMode.manual;
          });
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
          expect(events, isEmpty);
          expect(find.text('Touch tooltip'), findsNothing);
        });
      }

      for (final mode in [TooltipTriggerMode.tap, TooltipTriggerMode.longPress]) {
        testWidgets('$mode requests open, then requests close after touchDelay from release', (tester) async {
          var open = false;
          final events = <Object>[];
          await tester.pumpMaterialWidget(
            Center(
              child: StatefulBuilder(
                builder: (context, setState) => PureTooltip(
                  open: open,
                  triggerMode: mode,
                  onTriggered: () => events.add('triggered'),
                  onOpenChanged: (next) {
                    events.add(next);
                    setState(() => open = next);
                  },
                  touchDelay: const Duration(milliseconds: 200),
                  animationStyle: AnimationStyle.noAnimation,
                  overlayBuilder: (context, animation) => const Text('Touch tooltip'),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          );
          final gesture = await tester.startGesture(tester.getCenter(find.text('Trigger')));
          if (mode == TooltipTriggerMode.longPress) {
            await tester.pump(kLongPressTimeout);
            await tester.pumpAndSettle();
            expect(events, ['triggered', true]);
            await tester.pump(const Duration(milliseconds: 250));
            expect(find.text('Touch tooltip'), findsOneWidget);
          } else {
            expect(events, isEmpty);
          }
          await gesture.up();
          await tester.pump();
          await tester.pump();
          expect(events, ['triggered', true]);
          expect(find.text('Touch tooltip'), findsOneWidget);

          await tester.pump(const Duration(milliseconds: 125));
          expect(find.text('Touch tooltip'), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 75));
          await tester.pumpAndSettle();
          expect(events, ['triggered', true, false]);
          expect(find.text('Touch tooltip'), findsNothing);
        });
      }

      testWidgets('hover cannot open a controlled trigger after visiting an open neighbor', (tester) async {
        final requests = <bool>[];
        const closedTrigger = Key('closed-trigger');
        await tester.pumpMaterialWidget(
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PureTooltip(
                  animationStyle: AnimationStyle.noAnimation,
                  overlayBuilder: (context, animation) => const Text('First tooltip'),
                  child: const SizedBox.square(dimension: 40, child: Text('First')),
                ),
                PureTooltip(
                  open: false,
                  onOpenChanged: requests.add,
                  animationStyle: AnimationStyle.noAnimation,
                  overlayBuilder: (context, animation) => const Text('Controlled tooltip'),
                  child: const SizedBox.square(key: closedTrigger, dimension: 40),
                ),
              ],
            ),
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: tester.getCenter(find.text('First')));
        await tester.pumpAndSettle();
        expect(find.text('First tooltip'), findsOneWidget);

        await mouse.moveTo(tester.getCenter(find.byKey(closedTrigger)));
        await tester.pumpAndSettle();
        expect(requests, [true]);
        expect(find.text('Controlled tooltip'), findsNothing);
      });

      testWidgets('Escape bubbles while closed and only requests a close while open', (tester) async {
        bool open = false;
        var dismissals = 0;
        final requests = <bool>[];
        const description = 'Tooltip description';
        final announcements = _recordTooltipAnnouncements();
        final focus = FocusNode();
        addTearDown(focus.dispose);
        late StateSetter setHostState;
        await tester.pumpMaterialWidget(
          CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => dismissals++},
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return PureTooltip(
                  open: open,
                  onOpenChanged: requests.add,
                  semanticLabel: description,
                  animationStyle: AnimationStyle.noAnimation,
                  overlayBuilder: (context, animation) => const Text('Owned tooltip'),
                  child: Focus(focusNode: focus, child: const SizedBox.square(dimension: 40)),
                );
              },
            ),
          ),
        );
        focus.requestFocus();
        await tester.pumpAndSettle();
        expect(requests, [true]);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(dismissals, 1);
        expect(requests, [true]);

        setHostState(() => open = true);
        await tester.pumpAndSettle();
        expect(announcements, [description]);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(dismissals, 1);
        expect(requests, [true, false]);
        expect(focus.hasFocus, isTrue);
        expect(find.text('Owned tooltip'), findsOneWidget);
        expect(announcements, [description]);
      });

      testWidgets('hover only requests open when the owner rejects it', (tester) async {
        const triggerKey = Key('controlled-trigger');
        final requests = <bool>[];
        await tester.pumpMaterialWidget(
          PureTooltip(
            open: false,
            onOpenChanged: requests.add,
            overlayBuilder: (context, animation) => const Text('Controlled'),
            child: const SizedBox(key: triggerKey, width: 100, height: 40),
          ),
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        await mouse.moveTo(tester.getCenter(find.byKey(triggerKey)));
        await tester.pumpAndSettle();

        expect(requests, [true]);
        expect(find.text('Controlled'), findsNothing);
        await mouse.removePointer();
      });

      testWidgets('owner changes are the controlled source of truth', (tester) async {
        var open = false;
        late StateSetter setOwnerState;
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setOwnerState = setState;

              return PureTooltip(
                open: open,
                onOpenChanged: (next) => setState(() => open = next),
                animationStyle: AnimationStyle.noAnimation,
                overlayBuilder: (context, animation) => const Text('Owned'),
                child: const SizedBox(width: 100, height: 40),
              );
            },
          ),
        );

        setOwnerState(() => open = true);
        await tester.pumpAndSettle();
        expect(find.text('Owned'), findsOneWidget);

        setOwnerState(() => open = false);
        await tester.pumpAndSettle();
        expect(find.text('Owned'), findsNothing);
      });

      testWidgets('a rejected close request leaves the tooltip open', (tester) async {
        const triggerKey = Key('reject-close-trigger');
        final requests = <bool>[];
        await tester.pumpMaterialWidget(
          PureTooltip(
            open: true,
            onOpenChanged: requests.add,
            dismissDelay: Duration.zero,
            animationStyle: AnimationStyle.noAnimation,
            overlayBuilder: (context, animation) => const Text('Still open'),
            child: const SizedBox(key: triggerKey, width: 100, height: 40),
          ),
        );
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        await mouse.moveTo(tester.getCenter(find.byKey(triggerKey)));
        await tester.pump();
        await mouse.moveTo(const Offset(-1000, -1000));
        await tester.pumpAndSettle();

        expect(requests, [false]);
        expect(find.text('Still open'), findsOneWidget);
        await mouse.removePointer();
      });

      testWidgets('switching to uncontrolled preserves the accepted state', (tester) async {
        bool? controlledOpen = true;
        final focus = FocusNode();
        addTearDown(focus.dispose);
        late StateSetter setOwnerState;
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setOwnerState = setState;

              return PureTooltip(
                open: controlledOpen,
                animationStyle: AnimationStyle.noAnimation,
                overlayBuilder: (context, animation) => const Text('Preserved'),
                child: Focus(focusNode: focus, child: const SizedBox(width: 100, height: 40)),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Preserved'), findsOneWidget);
        focus.requestFocus();
        await tester.pump();

        setOwnerState(() => controlledOpen = null);
        await tester.pumpAndSettle();
        expect(find.text('Preserved'), findsOneWidget);
        expect(focus.hasPrimaryFocus, isTrue);

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Preserved'), findsNothing);
      });

      testWidgets('Escape dismisses even when tap dismissal is disabled', (tester) async {
        var open = true;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) => PureTooltip(
              open: open,
              onOpenChanged: (next) => setState(() => open = next),
              enableTapToDismiss: false,
              animationStyle: AnimationStyle.noAnimation,
              overlayBuilder: (context, animation) => const Text('Escape me'),
              child: Focus(focusNode: focusNode, child: const SizedBox(width: 100, height: 40)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        focusNode.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(open, isFalse);
        expect(find.text('Escape me'), findsNothing);
      });
    });

    group('Hoverable content', () {
      testWidgets('moving into the overlay cancels pending dismissal', (tester) async {
        const triggerKey = Key('hoverable-trigger');
        const overlayKey = Key('hoverable-overlay');
        await tester.pumpMaterialWidget(
          PureTooltip(
            animationStyle: AnimationStyle.noAnimation,
            positioning: const OverlayPositionConfig(alignment: OverlayAlignment.center),
            overlayBuilder: (context, animation) =>
                const SizedBox(key: overlayKey, width: 120, height: 40, child: Text('Hoverable')),
            child: const SizedBox(key: triggerKey, width: 100, height: 40),
          ),
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        await mouse.moveTo(tester.getCenter(find.byKey(triggerKey)));
        await tester.pumpAndSettle();
        await mouse.moveTo(tester.getCenter(find.byKey(overlayKey)));
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.text('Hoverable'), findsOneWidget);

        await mouse.moveTo(const Offset(-1000, -1000));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(find.text('Hoverable'), findsNothing);
        await mouse.removePointer();
      });
    });

    group('Resolved placement', () {
      testWidgets('flips above when the preferred bottom side does not fit', (tester) async {
        const triggerKey = Key('flip-trigger');
        const overlayKey = Key('flip-overlay');
        await tester.pumpMaterialWidget(
          Align(
            alignment: Alignment.bottomCenter,
            child: PureTooltip(
              open: true,
              animationStyle: AnimationStyle.noAnimation,
              positioning: const OverlayPositionConfig(
                alignment: OverlayAlignment.center,
                collisionPadding: EdgeInsets.all(8),
              ),
              overlayBuilder: (context, animation) => const SizedBox(key: overlayKey, width: 160, height: 100),
              child: const SizedBox(key: triggerKey, width: 100, height: 40),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No room below the bottom-aligned trigger: the tooltip flips above.
        final overlayRect = tester.getRect(find.byKey(overlayKey));
        final triggerRect = tester.getRect(find.byKey(triggerKey));
        expect(overlayRect.bottom, lessThanOrEqualTo(triggerRect.top));
      });
    });
    group('isFocusVisible', () {
      const trigger = Key('trigger');

      Future<FocusNode> pumpTooltip(WidgetTester tester, {required ValueGetter<bool> isFocusVisible}) async {
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        await tester.pumpMaterialWidget(
          Center(
            child: PureTooltip(
              isFocusVisible: isFocusVisible,
              overlayBuilder: (context, animation) => const Text('Tooltip'),
              child: Focus(
                focusNode: focusNode,
                child: const SizedBox(key: trigger, width: 80, height: 40),
              ),
            ),
          ),
        );
        return focusNode;
      }

      testWidgets('focus that is not visible does not show the tooltip', (tester) async {
        final focusNode = await pumpTooltip(tester, isFocusVisible: () => false);

        focusNode.requestFocus();
        await tester.pumpAndSettle();
        expect(focusNode.hasFocus, isTrue);
        expect(find.text('Tooltip'), findsNothing);
      });

      testWidgets('hover still shows it while focus is not visible', (tester) async {
        final focusNode = await pumpTooltip(tester, isFocusVisible: () => false);
        focusNode.requestFocus();
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byKey(trigger)));
        await tester.pumpAndSettle();
        expect(find.text('Tooltip'), findsOneWidget);

        // Leaving the trigger closes it: invisible focus does not hold it.
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(find.text('Tooltip'), findsNothing);
      });

      testWidgets('visible focus shows the tooltip', (tester) async {
        final focusNode = await pumpTooltip(tester, isFocusVisible: () => true);

        focusNode.requestFocus();
        await tester.pumpAndSettle();
        expect(find.text('Tooltip'), findsOneWidget);
      });
    });
  });
}
