// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../test_helpers.dart';
import 'helpers/builder_state_scope.dart';

Widget builder(bool isExpanded, {required String text}) => isExpanded ? Text(text) : const SizedBox.shrink();

void main() {
  group('Basic Functionality', () {
    Widget buildAccordion({List<String> initialExpandedValues = const []}) => PureAccordionGroup<String>(
      controller: PureAccordionController(),
      initialExpandedValues: initialExpandedValues,
      child: Column(
        children: [
          PureAccordion<String>(
            value: 'item1',
            builder: (_, itemState) => const Text('Trigger 1'),
            child: const Text('Content 1'),
          ),
          PureAccordion<String>(
            value: 'item2',
            builder: (_, itemState) => const Text('Trigger 2'),
            child: const Text('Content 2'),
          ),
        ],
      ),
    );

    testWidgets('renders triggers correctly when closed', (tester) async {
      await tester.pumpMaterialWidget(buildAccordion());

      expect(find.text('Trigger 1'), findsOneWidget);
      expect(find.text('Trigger 2'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Content 2'), findsNothing);
    });

    testWidgets('initially expands items based on initialExpandedValues', (tester) async {
      await tester.pumpMaterialWidget(buildAccordion(initialExpandedValues: const ['item1']));

      await tester.pumpAndSettle();

      expect(find.text('Trigger 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Trigger 2'), findsOneWidget);
      expect(find.text('Content 2'), findsNothing);
    });

    testWidgets('mount and controller swap render the seed before notifying the owner', (tester) async {
      final first = PureAccordionController<String>();
      final second = PureAccordionController<String>();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var controller = first;
      final events = <String>[];
      late StateSetter rebuild;
      first.addListener(() => rebuild(() => events.add('first: ${first.values.join()}')));
      second.addListener(() => rebuild(() => events.add('second: ${second.values.join()}')));

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureAccordionGroup<String>(
              controller: controller,
              initialExpandedValues: const ['item'],
              child: PureAccordion<String>(
                value: 'item',
                builder: (_, state) {
                  events.add(state.isExpanded ? 'expanded' : 'collapsed');
                  return const Text('Trigger');
                },
                child: const Text('Panel'),
              ),
            );
          },
        ),
      );

      expect(tester.takeException(), isNull);
      expect(events, ['expanded', 'first: item']);
      expect(find.text('Panel'), findsOneWidget);
      await tester.pumpAndSettle();
      events.clear();

      rebuild(() => controller = second);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(events, ['expanded', 'second: item']);
      expect(find.text('Panel'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(events.where((event) => event.contains(':')), ['second: item']);
    });

    testWidgets('an earlier post-frame write supersedes the pending seed notification', (tester) async {
      final controller = PureAccordionController<String>(max: 2);
      addTearDown(controller.dispose);
      final notifications = <List<String>>[];
      controller.addListener(() => notifications.add(controller.values.toList()));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        expect(controller.values, ['first', 'second']);
        expect(notifications, isEmpty);
        controller.open('third');
        expect(notifications, [
          ['second', 'third'],
        ]); // Public writes remain synchronous.
      });

      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: controller,
          initialExpandedValues: const ['first', 'first', 'second', 'ignored'],
          child: const SizedBox.shrink(),
        ),
      );
      await tester.pumpAndSettle();
      expect(notifications, [
        ['second', 'third'],
      ]);
    });

    testWidgets('a disposed controller ignores a pending seed notification', (tester) async {
      final controller = PureAccordionController<String>();
      var notifications = 0;
      controller.addListener(() => notifications++);
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());

      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: controller,
          initialExpandedValues: const ['item'],
          child: const SizedBox.shrink(),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(notifications, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testStateScopeBuilder<PureAccordionItemState<String>>('builder\'s context contains PureStateScope', (builder) {
      final controller = PureAccordionController<String>();

      addTearDown(() {
        controller.dispose();
      });

      // Use PureAccordionGroup which provides the scope internally.
      return PureAccordionGroup<String>(
        controller: controller,
        child: PureAccordion<String>(
          value: 'item1',
          builder: (context, itemState) => builder(context, itemState, const SizedBox()),
          child: const SizedBox(),
        ),
      );
    });

    testWidgets('can get PureAccordionItemState from PureAccordion.child', (tester) async {
      PureAccordionItemState<String>? capturedState;
      final controller = PureAccordionController<String>();
      addTearDown(() {
        controller.dispose();
      });

      // Expand the item so the child is built
      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: controller,
          child: Column(
            children: [
              PureAccordion<String>(
                value: 'item1',
                builder: (_, _) => const Text('Trigger 1'),
                child: Builder(
                  builder: (context) {
                    capturedState = PureAccordionItemState.of(context);
                    return const Text('Content 1');
                  },
                ),
              ),
            ],
          ),
        ),
      );
      controller.open('item1');
      await tester.pump();

      // Now the child should be built and capturedState should be set
      expect(capturedState, isNotNull);
      expect(capturedState!.isExpanded, isTrue);
    });
  });

  group('Item Builder', () {
    testWidgets('wraps the complete item in one authoritative state scope', (tester) async {
      final controller = PureAccordionController<String>();
      addTearDown(controller.dispose);
      ValueListenable<Set<WidgetState>>? triggerStates;
      ValueListenable<Set<WidgetState>>? panelStates;
      ValueListenable<Set<WidgetState>>? itemStates;

      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: controller,
          initialExpandedValues: const ['item'],
          child: PureAccordion<String>(
            value: 'item',
            builder: (context, state) {
              triggerStates = PureAccordionItemState.flagsOf<String>(context);
              return const Text('Trigger');
            },
            itemBuilder: (context, state, child) {
              itemStates = PureAccordionItemState.flagsOf<String>(context);
              return KeyedSubtree(key: const Key('item'), child: child!);
            },
            child: Builder(
              builder: (context) {
                panelStates = PureAccordionItemState.flagsOf<String>(context);
                return const Text('Panel');
              },
            ),
          ),
        ),
      );

      final item = find.byKey(const Key('item'));
      expect(find.descendant(of: item, matching: find.text('Trigger')), findsOneWidget);
      expect(find.descendant(of: item, matching: find.text('Panel')), findsOneWidget);
      expect(triggerStates, same(itemStates));
      expect(panelStates, same(itemStates));
    });

    testWidgets('keeps authoritative hover state when disabled in place', (tester) async {
      var enabled = true;
      late StateSetter rebuild;
      PureAccordionItemState<String>? latestState;
      ValueListenable<Set<WidgetState>>? itemStates;
      ValueListenable<Set<WidgetState>>? observedController;
      var controllerNotifications = 0;
      final resolvedControllers = <ValueListenable<Set<WidgetState>>>{};
      final controller = PureAccordionController<String>();
      addTearDown(controller.dispose);

      void countControllerNotification() => controllerNotifications++;

      addTearDown(() {
        observedController?.removeListener(countControllerNotification);
      });

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureAccordionGroup<String>(
              controller: controller,
              child: PureAccordion<String>(
                enabled: enabled,
                value: 'item',
                builder: (_, _) => const SizedBox(key: Key('trigger'), width: 100, height: 40, child: Text('Trigger')),
                itemBuilder: (context, state, child) {
                  latestState = state;
                  final scopedController = PureAccordionItemState.flagsOf<String>(context);
                  itemStates = scopedController;
                  resolvedControllers.add(scopedController);
                  if (observedController == null) {
                    observedController = scopedController;
                    scopedController.addListener(countControllerNotification);
                  }
                  return child!;
                },
                child: const Text('Panel'),
              ),
            );
          },
        ),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('trigger'))));
      await tester.pump();
      expect(latestState!.isHovered, isTrue);
      expect(controllerNotifications, greaterThan(0));
      expect(resolvedControllers, hasLength(1));

      final notificationsBeforeDisable = controllerNotifications;
      rebuild(() => enabled = false);
      await tester.pump();
      expect(latestState!.isHovered, isTrue);
      expect(latestState!.isDisabled, isTrue);
      expect(itemStates!.value, containsAll(<WidgetState>{WidgetState.hovered, WidgetState.disabled}));
      expect(controllerNotifications, greaterThan(notificationsBeforeDisable));
      expect(resolvedControllers, hasLength(1));

      final notificationsBeforeEnable = controllerNotifications;
      rebuild(() => enabled = true);
      await tester.pump();
      expect(latestState!.isHovered, isTrue);
      expect(latestState!.isDisabled, isFalse);
      expect(itemStates!.value, contains(WidgetState.hovered));
      expect(itemStates!.value, isNot(contains(WidgetState.disabled)));
      expect(controllerNotifications, greaterThan(notificationsBeforeEnable));
      expect(resolvedControllers, hasLength(1));
    });

    testWidgets('reports pressed state without requiring a callback', (tester) async {
      var enabled = true;
      late StateSetter rebuild;
      PureAccordionItemState<String>? latestState;
      final controller = PureAccordionController<String>();
      addTearDown(controller.dispose);

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureAccordionGroup<String>(
              controller: controller,
              child: PureAccordion<String>(
                enabled: enabled,
                value: 'item',
                builder: (_, _) => const Text('Trigger'),
                itemBuilder: (_, state, child) {
                  latestState = state;
                  return child!;
                },
                child: const Text('Panel'),
              ),
            );
          },
        ),
      );

      final press = await tester.startGesture(tester.getCenter(find.text('Trigger')));
      await tester.pump();
      expect(latestState!.isPressed, isTrue);

      rebuild(() => enabled = false);
      await tester.pump();
      expect(latestState!.isPressed, isFalse);
      expect(latestState!.isDisabled, isTrue);

      await press.up();
      await tester.pump();
    });

    testWidgets('inherited snapshots distinguish separate collection identifiers', (tester) async {
      final controller = PureAccordionController<List<int>>();
      addTearDown(controller.dispose);
      final first = [1];
      final second = [1];
      var identifier = first;
      late StateSetter rebuild;
      final observed = <List<int>>[];
      final inheritedTrigger = Builder(
        builder: (context) {
          observed.add(PureAccordionItemState.of<List<int>>(context).value);
          return const Text('Trigger');
        },
      );

      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureAccordionGroup<List<int>>(
              controller: controller,
              child: PureAccordion<List<int>>(
                value: identifier,
                builder: (_, _) => inheritedTrigger,
                child: const Text('Panel'),
              ),
            );
          },
        ),
      );
      expect(observed.single, same(first));
      rebuild(() => identifier = second);
      await tester.pump();
      expect(observed.last, same(second));
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(controller.values.single, same(second));
      expect(controller.contains(first), isFalse);
    });

    testWidgets('preserves panel transitions and keyboard activation', (tester) async {
      final controller = PureAccordionController<String>();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      PureAccordionItemState<String>? latestState;

      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: controller,
          child: PureAccordion<String>(
            value: 'item',
            focusNode: focusNode,
            builder: (_, _) => const Text('Trigger'),
            transitionBuilder: (panel) => KeyedSubtree(key: const Key('transition'), child: panel),
            itemBuilder: (_, state, child) {
              latestState = state;
              return KeyedSubtree(key: const Key('item'), child: child!);
            },
            child: const Text('Panel'),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      expect(latestState!.isFocused, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(latestState!.isExpanded, isTrue);
      expect(find.text('Panel'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('item')), matching: find.byKey(const Key('transition'))),
        findsOneWidget,
      );
    });
  });

  group('collapsing a focused panel', () {
    for (final animate in [false, true]) {
      testWidgets('returns focus to its header ${animate ? 'during exit' : 'without a transition'}', (tester) async {
        final controller = PureAccordionController<String>()..open('item');
        final headerFocus = FocusNode();
        final panelFocus = FocusNode();
        final afterFocus = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(headerFocus.dispose);
        addTearDown(panelFocus.dispose);
        addTearDown(afterFocus.dispose);
        final semantics = tester.ensureSemantics();
        var activations = 0;
        final panel = PureButton(
          key: const ValueKey('panel'),
          focusNode: panelFocus,
          onPressed: () => activations++,
          child: const Text('Panel action'),
        );

        await tester.pumpMaterialWidget(
          PureAccordionGroup<String>(
            controller: controller,
            child: Column(
              children: [
                PureAccordion<String>(
                  value: 'item',
                  focusNode: headerFocus,
                  builder: (_, _) => const Text('Header'),
                  transitionBuilder: animate
                      ? (child) {
                          if (child.key == panel.key) {
                            expect(child, same(panel));
                          } else {
                            expect(child, isA<SizedBox>());
                          }
                          return AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: child);
                        }
                      : null,
                  child: panel,
                ),
                PureButton(focusNode: afterFocus, onPressed: () {}, child: const Text('After')),
              ],
            ),
          ),
        );
        afterFocus.requestFocus();
        await tester.pump();
        panelFocus.requestFocus();
        await tester.pump();
        expect(panelFocus.hasPrimaryFocus, isTrue);
        final panelSemantics = find.semantics.byLabel('Panel action');
        expect(panelSemantics, findsOne);

        controller.close('item');
        await tester.pump();
        expect(headerFocus.hasPrimaryFocus, isTrue);
        expect(panelSemantics, findsNothing);
        final panelText = find.text('Panel action');
        if (animate) {
          expect(panelText, findsOneWidget); // Still visible, never interactive.
          expect(panelFocus.canRequestFocus, isFalse);
          panelFocus.requestFocus();
          await tester.pump();
          expect(headerFocus.hasPrimaryFocus, isTrue);
          await tester.tap(panelText, warnIfMissed: false);
          await tester.pump();
          expect(activations, 0);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(afterFocus.hasPrimaryFocus, isTrue);
        await tester.pumpAndSettle();
        expect(panelText, findsNothing);
        semantics.dispose();
      });
    }

    testWidgets('FIFO eviction leaves a pending focus request on the newly opened header', (tester) async {
      final controller = PureAccordionController<String>(max: 2)..openAll(['first', 'second']);
      final oldHeader = FocusNode();
      final oldPanel = FocusNode();
      final newHeader = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(oldHeader.dispose);
      addTearDown(oldPanel.dispose);
      addTearDown(newHeader.dispose);
      late StateSetter rebuild;
      var moveFocus = false;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            if (moveFocus) {
              newHeader.requestFocus();
            }
            return PureAccordionGroup<String>(
              controller: controller,
              child: Column(
                children: [
                  PureAccordion<String>(
                    value: 'first',
                    focusNode: oldHeader,
                    builder: (_, _) => const Text('First header'),
                    child: PureButton(focusNode: oldPanel, onPressed: () {}, child: const Text('First panel')),
                  ),
                  PureAccordion<String>(
                    value: 'second',
                    builder: (_, _) => const Text('Second header'),
                    child: const Text('Second panel'),
                  ),
                  PureAccordion<String>(
                    value: 'third',
                    focusNode: newHeader,
                    builder: (_, _) => const Text('Third header'),
                    child: const Text('Third panel'),
                  ),
                ],
              ),
            );
          },
        ),
      );
      oldPanel.requestFocus();
      await tester.pump();
      expect(oldPanel.hasPrimaryFocus, isTrue);

      controller.open('third');
      rebuild(() => moveFocus = true);
      await tester.pumpAndSettle();
      expect(newHeader.hasPrimaryFocus, isTrue);
      expect(oldHeader.hasFocus, isFalse);
      expect(controller.values, ['second', 'third']);
      expect(find.text('First panel'), findsNothing);
      expect(find.text('Second panel'), findsOneWidget);
      expect(find.text('Third panel'), findsOneWidget);
    });
  });

  testWidgets('disabling a pressed PureAccordion clears pressed state', (tester) async {
    final controller = PureAccordionController<String>();
    addTearDown(controller.dispose);
    var enabled = true;
    late StateSetter rebuild;
    late PureAccordionItemState<String> state;
    final pressChanges = <bool>[];

    await tester.pumpMaterialWidget(
      PureAccordionGroup<String>(
        controller: controller,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureAccordion<String>(
              value: 'item',
              enabled: enabled,
              onPressChanged: (pressed) {
                setState(() => pressChanges.add(pressed));
              },
              builder: (_, value) {
                state = value;
                return const Text('Trigger');
              },
              child: const Text('Content'),
            );
          },
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('Trigger')));
    await tester.pump();
    expect(state.isPressed, isTrue);
    expect(pressChanges, [true]);

    rebuild(() => enabled = false);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(state.isPressed, isFalse);
    expect(state.isDisabled, isTrue);
    expect(pressChanges, [true, false]);

    await gesture.up();
    await tester.pump();
    expect(controller.values, isEmpty);
    expect(pressChanges, [true, false]);
  });

  group('Focus State', () {
    late bool focusState;

    Widget buildFocusableAccordion({required FocusNode focusNode, required bool autofocus}) =>
        PureAccordionGroup<String>(
          controller: PureAccordionController<String>(),
          child: Column(
            children: [
              PureAccordion<String>(
                value: 'item1',
                builder: (_, itemState) => const Text('Trigger 1'),
                onFocusChanged: (focused) => focusState = focused,
                autofocus: autofocus,
                focusNode: focusNode,
                child: const Text('Content 1'),
              ),
            ],
          ),
        );

    setUp(() {
      focusState = false;
    });

    testWidgets('onFocusChanged callback is triggered when focused', (tester) async {
      final focusNode = FocusNode();
      await tester.pumpMaterialWidget(buildFocusableAccordion(focusNode: focusNode, autofocus: false));

      // Focus the accordion item
      focusNode.requestFocus();
      await tester.pump();
      expect(focusState, true);

      focusNode.unfocus();
      await tester.pump();
      expect(focusState, false);
    });

    testWidgets('autofocus works correctly', (tester) async {
      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: PureAccordionController<String>(),
          child: Column(
            children: [
              PureAccordion<String>(
                value: 'item1',
                builder: (_, itemState) => const Text('Trigger 1'),
                onFocusChanged: (focused) => focusState = focused,
                autofocus: true,
                child: const Text('Content 1'),
              ),
            ],
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(focusState, true);
    });
  });

  for (final direction in TextDirection.values) {
    testWidgets('keyboard activation and panel traversal under $direction without Material', (tester) async {
      final controller = PureAccordionController<String>();
      final header = FocusNode();
      final panelButton = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(header.dispose);
      addTearDown(panelButton.dispose);
      var panelInvocations = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Directionality(
            textDirection: direction,
            child: PureAccordionGroup<String>(
              controller: controller,
              child: PureAccordion<String>(
                value: 'section',
                focusNode: header,
                autofocus: true,
                builder: (_, _) => const Text('Header'),
                child: PureButton(
                  focusNode: panelButton,
                  onPressed: () => panelInvocations++,
                  child: const Text('Panel action'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(header.hasPrimaryFocus, isTrue);
      for (final arrow in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight]) {
        await tester.sendKeyEvent(arrow);
        await tester.pump();
        expect(controller.values, isEmpty);
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.values, ['section']);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(panelButton.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(panelInvocations, 1);
      expect(controller.values, ['section']);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(header.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pump();
      expect(controller.values, isEmpty);
    });
  }

  group('Controlled Expansion', () {
    late PureAccordionController<String> controller;

    setUp(() {
      controller = PureAccordionController<String>();
    });

    Widget buildControlledAccordion() => PureAccordionGroup<String>(
      controller: controller,
      child: Column(
        children: [
          PureAccordion<String>(
            value: 'item1',
            builder: (context, itemState) =>
                GestureDetector(onTap: () {}, child: Text(itemState.isExpanded ? 'Close 1' : 'Open 1')),
            child: const Text('Content 1'),
          ),
          PureAccordion<String>(
            value: 'item2',
            builder: (context, itemState) =>
                GestureDetector(onTap: () {}, child: Text(itemState.isExpanded ? 'Close 2' : 'Open 2')),
            child: const Text('Content 2'),
          ),
        ],
      ),
    );

    testWidgets('controller.open() expands an item', (tester) async {
      await tester.pumpMaterialWidget(buildControlledAccordion());

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Content 2'), findsNothing);

      controller.open('item1');
      await tester.pump();

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Content 2'), findsNothing);
    });

    testWidgets('controller.close() collapses an item', (tester) async {
      controller.open('item1');
      await tester.pumpMaterialWidget(buildControlledAccordion());

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);

      controller.close('item1');
      await tester.pump();

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
    });

    testWidgets('controller.toggle() toggles item expansion', (tester) async {
      await tester.pumpMaterialWidget(buildControlledAccordion());

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);

      controller.toggle('item1');
      await tester.pump();

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);

      controller.toggle('item1');
      await tester.pump();

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
    });

    testWidgets('controller respects min expanded items', (tester) async {
      controller = PureAccordionController<String>(min: 1);
      controller.open('item1');

      await tester.pumpMaterialWidget(buildControlledAccordion());

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);

      controller.close('item1');
      await tester.pump();

      // Should not close because min=1
      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
    });

    testWidgets('controller respects max expanded items', (tester) async {
      controller = PureAccordionController<String>(max: 1);

      await tester.pumpMaterialWidget(buildControlledAccordion());

      controller.open('item1');
      await tester.pump();

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 2'), findsNothing);

      controller.open('item2');
      await tester.pump();

      // item1 should close when item2 opens because max=1
      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Close 2'), findsOneWidget);
      expect(find.text('Content 2'), findsOneWidget);
    });

    testWidgets('controller respects both min and max constraints', (tester) async {
      controller = PureAccordionController<String>(min: 1, max: 1);

      await tester.pumpMaterialWidget(buildControlledAccordion());

      // Open first item
      controller.open('item1');
      await tester.pump();

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 2'), findsNothing);

      // Open second item - both should remain open since max=2
      controller.open('item2');
      await tester.pump();

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Close 2'), findsOneWidget);
      expect(find.text('Content 2'), findsOneWidget);

      // Try to close item1 - should fail since min=1 and item2 would be only one open
      controller.close('item2');
      await tester.pump();

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Close 2'), findsOneWidget);
      expect(find.text('Content 2'), findsOneWidget);
    });

    testWidgets('controller.clear() collapses all items', (tester) async {
      controller.open('item1');
      controller.open('item2');

      await tester.pumpMaterialWidget(buildControlledAccordion());

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Close 2'), findsOneWidget);
      expect(find.text('Content 2'), findsOneWidget);

      controller.clear();
      await tester.pump();

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 2'), findsNothing);
    });

    testWidgets('controller.openAll() expands multiple items', (tester) async {
      await tester.pumpMaterialWidget(buildControlledAccordion());

      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 2'), findsNothing);

      controller.openAll(['item1', 'item2']);
      await tester.pump();

      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Close 2'), findsOneWidget);
      expect(find.text('Content 2'), findsOneWidget);
    });
  });

  group('Maintain state behavior', () {
    late PureAccordionController<String> controller;

    Widget buildTriggeredAccordion() => PureAccordionGroup<String>(
      controller: controller,
      child: Column(
        children: [
          PureAccordion<String>(
            value: 'item1',
            builder: (context, itemState) => Text(itemState.isExpanded ? 'Close 1' : 'Open 1'),
            child: const Text('Content 1'),
          ),
          PureAccordion<String>(
            value: 'item2',
            builder: (context, itemState) => Text(itemState.isExpanded ? 'Close 2' : 'Open 2'),
            child: const Text('Content 2'),
          ),
        ],
      ),
    );

    testWidgets('non-exclusive: both panels can remain open (max unspecified)', (tester) async {
      controller = PureAccordionController<String>(); // no max => non-exclusive
      addTearDown(controller.dispose);

      await tester.pumpMaterialWidget(buildTriggeredAccordion());

      // Initially both closed
      expect(find.text('Open 1'), findsOneWidget);
      expect(find.text('Open 2'), findsOneWidget);
      expect(find.text('Content 1'), findsNothing);
      expect(find.text('Content 2'), findsNothing);

      // Open first
      await tester.tap(find.text('Open 1'));
      await tester.pump();
      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);

      // Open second — first should remain open
      await tester.tap(find.text('Open 2'));
      await tester.pump();
      expect(find.text('Close 1'), findsOneWidget);
      expect(find.text('Close 2'), findsOneWidget);
      expect(find.text('Content 1'), findsOneWidget);
      expect(find.text('Content 2'), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 20)));

    testWidgets('an exclusive accordion still offers expansion from another header', (tester) async {
      controller = PureAccordionController<String>(min: 1, max: 1);
      addTearDown(controller.dispose);
      late PureAccordionItemState<String> first;
      late PureAccordionItemState<String> second;
      late PureAccordionGroupState group;
      await tester.pumpMaterialWidget(
        PureAccordionGroup<String>(
          controller: controller,
          initialExpandedValues: const ['first'],
          child: Column(
            children: [
              PureAccordion<String>(
                value: 'first',
                builder: (_, state) {
                  first = state;
                  return const Text('First header');
                },
                child: const Text('First panel'),
              ),
              PureAccordion<String>(
                value: 'second',
                builder: (context, state) {
                  group = PureAccordionGroupState.of(context);
                  second = state;
                  return const Text('Second header');
                },
                child: const Text('Second panel'),
              ),
            ],
          ),
        ),
      );
      expect(group.expandedCount, 1);
      expect(group.canExpandMore, isTrue);
      expect(group.canCollapseMore, isFalse);
      expect(first.canCollapse, isFalse);
      expect(second.canExpand, isTrue);
      expect(second.isDisabled, isFalse);

      await tester.tap(find.text('Second header'));
      await tester.pumpAndSettle();
      expect(controller.values, ['second']);
      expect(find.text('First panel'), findsNothing);
      expect(find.text('Second panel'), findsOneWidget);
      expect(first.canExpand, isTrue);
      expect(second.canCollapse, isFalse);
    });
  });
}
