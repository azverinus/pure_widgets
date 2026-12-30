// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: always_put_control_body_on_new_line, cascade_invocations

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../helpers/reduced_motion.dart';
import '../test_helpers.dart';

void main() {
  group('state ownership', () {
    testWidgets('starts collapsed or from defaultExpanded', (tester) async {
      await tester.pumpMaterialWidget(
        const Column(
          children: [
            PureDisclosure(panel: Text('Hidden'), child: Text('Closed')),
            PureDisclosure(defaultExpanded: true, panel: Text('Visible'), child: Text('Open')),
          ],
        ),
      );

      expect(find.text('Hidden'), findsNothing);
      expect(find.text('Visible'), findsOneWidget);
    });

    testWidgets('ignores later defaultExpanded changes', (tester) async {
      var defaultExpanded = false;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              defaultExpanded: defaultExpanded,
              panel: const Text('Panel'),
              child: const Text('Trigger'),
            );
          },
        ),
      );

      rebuild(() => defaultExpanded = true);
      await tester.pump();
      expect(find.text('Panel'), findsNothing);
    });

    testWidgets('reentrant uncontrolled activation sees the already toggled value', (tester) async {
      final requested = <bool>[];
      late BuildContext triggerContext;
      await tester.pumpMaterialWidget(
        PureDisclosure(
          onExpandedChanged: (value) {
            requested.add(value);
            if (requested.length == 1) {
              Actions.invoke(triggerContext, const ActivateIntent());
            }
          },
          builder: (_, _, _) => Builder(
            builder: (context) {
              triggerContext = context;
              return const Text('Trigger');
            },
          ),
          panel: const Text('Panel'),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(requested, [true, false]);
      expect(find.text('Panel'), findsNothing);
    });

    testWidgets('switching to controlled uses the owner value and waits for it on subsequent requests', (tester) async {
      bool? expanded;
      final requested = <bool>[];
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              expanded: expanded,
              onExpandedChanged: requested.add,
              panel: const Text('Panel'),
              child: const Text('Trigger'),
            );
          },
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(requested, [true]);
      expect(find.text('Panel'), findsOneWidget);
      rebuild(() => expanded = false);
      await tester.pump();
      expect(find.text('Panel'), findsNothing);
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(requested, [true, true]);
      expect(find.text('Panel'), findsNothing);
      rebuild(() => expanded = true);
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      expect(requested, [true, true]);
    });

    testWidgets('uncontrolled disclosure toggles without callback', (tester) async {
      await tester.pumpMaterialWidget(const PureDisclosure(panel: Text('Panel'), child: Text('Trigger')));

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsNothing);
    });

    testWidgets('controlled requests can be rejected or accepted by owner', (tester) async {
      var expanded = false;
      final requests = <bool>[];
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              expanded: expanded,
              onExpandedChanged: requests.add,
              panel: const Text('Panel'),
              child: const Text('Trigger'),
            );
          },
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(requests, [true]);
      expect(find.text('Panel'), findsNothing);

      rebuild(() => expanded = true);
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
    });

    testWidgets('controlled to uncontrolled preserves last accepted value', (tester) async {
      bool? expanded = true;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              expanded: expanded,
              onExpandedChanged: (_) {},
              panel: const Text('Panel'),
              child: const Text('Trigger'),
            );
          },
        ),
      );

      rebuild(() => expanded = null);
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsNothing);
    });

    testWidgets('controlled disclosure without callback is read-only', (tester) async {
      late PureDisclosureState state;
      await tester.pumpMaterialWidget(
        PureDisclosure(
          expanded: true,
          builder: (_, value, _) {
            state = value;
            return const Text('Trigger');
          },
          panel: const Text('Panel'),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(state.isDisabled, isTrue);
      expect(state.isExpanded, isTrue);
      expect(find.text('Panel'), findsOneWidget);
    });
  });

  group('interaction and shared state', () {
    testWidgets('activates with pointer, Enter, Space, and numpad Enter', (tester) async {
      var expanded = false;
      final requested = <bool>[];
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              autofocus: true,
              expanded: expanded,
              onExpandedChanged: (value) {
                requested.add(value);
                rebuild(() => expanded = value);
              },
              panel: const Text('Panel'),
              child: const Text('Trigger'),
            );
          },
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pump();
      expect(requested, [true, false, true, false]);
    });

    testWidgets('semantic activation toggles and keyboard focus is retained', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final semantics = tester.ensureSemantics();
      await tester.pumpMaterialWidget(
        PureDisclosure(focusNode: focusNode, panel: const Text('Panel'), child: const Text('Trigger')),
      );

      focusNode.requestFocus();
      await tester.pump();
      final triggerSemantics = tester.getSemantics(find.text('Trigger'));
      triggerSemantics.owner!.performAction(triggerSemantics.id, SemanticsAction.tap);
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      expect(focusNode.hasFocus, isTrue);
      semantics.dispose();
    });

    testWidgets('semantics refresh preserves stateful trigger identity', (tester) async {
      var initialized = 0;
      var disposed = 0;
      await tester.pumpMaterialWidget(
        PureDisclosure(
          panel: const Text('Panel'),
          child: _TriggerLifecycleProbe(onInitialized: () => initialized += 1, onDisposed: () => disposed += 1),
        ),
      );

      tester.state<_TriggerLifecycleProbeState>(find.byType(_TriggerLifecycleProbe)).increment();
      await tester.pump();
      expect(find.text('Trigger 1'), findsOneWidget);

      await tester.tap(find.text('Trigger 1'));
      await tester.pump();
      await tester.tap(find.text('Trigger 1'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Trigger 1'), findsOneWidget);
      expect(initialized, 1);
      expect(disposed, 0);
    });

    testWidgets('keyboard press feedback lasts 100ms', (tester) async {
      late PureDisclosureState state;
      final changes = <bool>[];
      await tester.pumpMaterialWidget(
        PureDisclosure(
          autofocus: true,
          onPressChanged: changes.add,
          builder: (_, value, _) {
            state = value;
            return const Text('Trigger');
          },
          panel: const Text('Panel'),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(state.isPressed, isTrue);
      await tester.pump(const Duration(milliseconds: 99));
      expect(state.isPressed, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      expect(state.isPressed, isFalse);
      expect(changes, [true, false]);
    });

    for (final keyboardFirst in [false, true]) {
      testWidgets('a pointer press owns feedback ${keyboardFirst ? 'after' : 'before'} keyboard activation', (
        tester,
      ) async {
        final presses = <bool>[];
        final requests = <bool>[];
        late PureDisclosureState state;
        await tester.pumpMaterialWidget(
          PureDisclosure(
            autofocus: true,
            onPressChanged: presses.add,
            onExpandedChanged: requests.add,
            builder: (_, value, _) {
              state = value;
              return const Text('Trigger');
            },
            panel: const Text('Panel'),
          ),
        );

        if (keyboardFirst) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
        final pointer = await tester.startGesture(tester.getCenter(find.text('Trigger')));
        await tester.pump();
        expect(state.isPressed, isTrue);
        if (!keyboardFirst) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
        await tester.pump(const Duration(milliseconds: 100));
        expect(requests, [true]);
        expect(state.isPressed, isTrue);
        expect(presses, [true]);
        await pointer.up();
        await tester.pump();
        expect(requests, [true, false]);
        expect(state.isPressed, isFalse);
        expect(presses, [true, false]);
      });
    }

    testWidgets('keyboard activation that removes the disclosure still reports one release', (tester) async {
      final presses = <bool>[];
      var show = true;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) => show
              ? PureDisclosure(
                  autofocus: true,
                  onExpandedChanged: (_) => setState(() => show = false),
                  onPressChanged: (pressed) => setState(() => presses.add(pressed)),
                  panel: const Text('Panel'),
                  child: const Text('Trigger'),
                )
              : const SizedBox.shrink(),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(presses, [true]);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Trigger'), findsNothing);
      expect(presses, [true, false]);
      await tester.pump(const Duration(milliseconds: 150));
      expect(presses, [true, false]);
    });

    for (final removeCallback in [false, true]) {
      final change = removeCallback ? 'removing the controlled callback' : 'disabling';
      testWidgets('$change during a pointer press releases it without activation', (tester) async {
        var interactive = true;
        final requests = <bool>[];
        final presses = <bool>[];
        late StateSetter rebuild;
        late PureDisclosureState state;
        await tester.pumpMaterialWidget(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PureDisclosure(
                enabled: removeCallback || interactive,
                expanded: false,
                onExpandedChanged: !removeCallback || interactive ? requests.add : null,
                onPressChanged: (pressed) => setState(() => presses.add(pressed)),
                builder: (_, value, _) {
                  state = value;
                  return const Text('Trigger');
                },
                panel: const Text('Panel'),
              );
            },
          ),
        );

        final pointer = await tester.startGesture(tester.getCenter(find.text('Trigger')));
        await tester.pump();
        expect(state.isPressed, isTrue);
        expect(presses, [true]);

        rebuild(() => interactive = false);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(state.isPressed, isFalse);
        expect(state.isDisabled, isTrue);
        expect(presses, [true, false]);

        await pointer.up();
        await tester.pumpAndSettle();
        expect(presses, [true, false]);
        expect(requests, isEmpty);
      });
    }

    testWidgets('becoming read-only clears an active keyboard press', (tester) async {
      ValueChanged<bool>? callback = (_) {};
      final presses = <bool>[];
      late StateSetter rebuild;
      late PureDisclosureState state;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              autofocus: true,
              expanded: false,
              onExpandedChanged: callback,
              onPressChanged: (pressed) => setState(() => presses.add(pressed)),
              builder: (_, value, _) {
                state = value;
                return const Text('Trigger');
              },
              panel: const Text('Panel'),
            );
          },
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(state.isPressed, isTrue);
      expect(presses, [true]);
      rebuild(() => callback = null);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(state.isPressed, isFalse);
      expect(state.isDisabled, isTrue);
      expect(presses, [true, false]);
      await tester.pump(const Duration(milliseconds: 150));
      expect(presses, [true, false]);
    });

    testWidgets('replaces focus nodes while preserving focus', (tester) async {
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var node = first;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(focusNode: node, panel: const Text('Panel'), child: const Text('Trigger'));
          },
        ),
      );

      first.requestFocus();
      await tester.pump();
      rebuild(() => node = second);
      await tester.pump();
      await tester.pump();
      expect(second.hasFocus, isTrue);
    });

    testWidgets('shares state and flags through every builder', (tester) async {
      final states = <PureDisclosureState>[];
      final controllers = <ValueListenable<Set<WidgetState>>>[];
      await tester.pumpMaterialWidget(
        PureDisclosure(
          defaultExpanded: true,
          builder: (context, state, child) {
            states.add(state);
            controllers.add(PureDisclosureState.flagsOf(context));
            return child!;
          },
          panel: Builder(
            builder: (context) {
              states.add(PureDisclosureState.of(context));
              controllers.add(PureDisclosureState.flagsOf(context));
              return const Text('Panel');
            },
          ),
          transitionBuilder: (context, animation, child) {
            states.add(PureDisclosureState.of(context));
            controllers.add(PureDisclosureState.flagsOf(context));
            return child;
          },
          itemBuilder: (context, state, child) {
            states.add(state);
            controllers.add(PureDisclosureState.flagsOf(context));
            return child!;
          },
          child: const Text('Static'),
        ),
      );

      expect(states, hasLength(4));
      expect(states.every((state) => identical(state, states.first)), isTrue);
      expect(controllers.every((controller) => identical(controller, controllers.first)), isTrue);
      expect(states.first.isSelected, isTrue);
    });

    testWidgets('semantic exclusion preserves panel and flags identity', (tester) async {
      var excludeSemantics = false;
      var initializations = 0;
      var disposals = 0;
      ValueListenable<Set<WidgetState>>? controller;
      late ValueListenable<Set<WidgetState>> latestController;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              defaultExpanded: true,
              excludeSemantics: excludeSemantics,
              builder: (context, state, child) {
                latestController = PureDisclosureState.flagsOf(context);
                controller ??= latestController;
                return child!;
              },
              panel: _PanelLifecycleProbe(onInitialized: () => initializations++, onDisposed: () => disposals++),
              child: const Text('Trigger'),
            );
          },
        ),
      );

      await tester.tap(find.text('Panel 0'));
      await tester.pump();
      expect(find.text('Panel 1'), findsOneWidget);

      rebuild(() => excludeSemantics = true);
      await tester.pump();
      expect(find.text('Panel 1'), findsOneWidget);
      expect(identical(latestController, controller), isTrue);
      expect(initializations, 1);
      expect(disposals, 0);

      rebuild(() => excludeSemantics = false);
      await tester.pump();
      expect(find.text('Panel 1'), findsOneWidget);
      expect(identical(latestController, controller), isTrue);
      expect(initializations, 1);
      expect(disposals, 0);
    });

    testWidgets('reports hover, focus, press, selected, and disabled states', (tester) async {
      const key = Key('disclosure');
      late PureDisclosureState state;
      var enabled = true;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              key: key,
              enabled: enabled,
              builder: (_, value, _) {
                state = value;
                return const SizedBox(width: 100, height: 40);
              },
              panel: const Text('Panel'),
            );
          },
        ),
      );

      await tester.simulateHover(key, onHover: () => expect(state.isHovered, isTrue));
      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await tester.pump();
      expect(state.isPressed, isTrue);
      await gesture.up();
      await tester.pump();
      expect(state.isSelected, isTrue);

      rebuild(() => enabled = false);
      await tester.pump();
      expect(state.isDisabled, isTrue);
    });

    testWidgets('panel controls activate independently by pointer and keyboard', (tester) async {
      final actionFocus = FocusNode();
      addTearDown(actionFocus.dispose);
      var panelPresses = 0;
      final requests = <bool>[];
      await tester.pumpMaterialWidget(
        PureDisclosure(
          defaultExpanded: true,
          onExpandedChanged: requests.add,
          panel: PureButton(focusNode: actionFocus, onPressed: () => panelPresses++, child: const Text('Panel action')),
          child: const Text('Trigger'),
        ),
      );

      await tester.tap(find.text('Panel action'));
      await tester.pump();
      actionFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(panelPresses, 2);
      expect(requests, isEmpty);
      expect(find.text('Panel action'), findsOneWidget);
    });

    for (final redirectFocus in [false, true]) {
      testWidgets(
        redirectFocus
            ? 'can move focus to a sibling scope after the collapsing frame'
            : 'restores panel focus to a trigger re-enabled on the collapsing frame',
        (tester) async {
          final triggerFocus = FocusNode();
          final panelFocus = FocusNode();
          final afterFocus = FocusNode();
          addTearDown(triggerFocus.dispose);
          addTearDown(panelFocus.dispose);
          addTearDown(afterFocus.dispose);
          var expanded = true;
          late StateSetter rebuild;
          await tester.pumpMaterialWidget(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return Column(
                  children: [
                    FocusScope(
                      child: PureDisclosure(
                        enabled: !expanded,
                        expanded: expanded,
                        onExpandedChanged: (_) {},
                        focusNode: triggerFocus,
                        panel: PureButton(focusNode: panelFocus, onPressed: () {}, child: const Text('Panel action')),
                        child: const Text('Trigger'),
                      ),
                    ),
                    FocusScope(
                      child: PureButton(focusNode: afterFocus, onPressed: () {}, child: const Text('After')),
                    ),
                  ],
                );
              },
            ),
          );
          expect(triggerFocus.canRequestFocus, isFalse);
          panelFocus.requestFocus();
          await tester.pump();
          expect(panelFocus.hasPrimaryFocus, isTrue);

          rebuild(() => expanded = false);
          if (redirectFocus) {
            WidgetsBinding.instance.addPostFrameCallback((_) => afterFocus.requestFocus());
          }
          await tester.pumpAndSettle();
          expect(find.text('Panel action'), findsNothing);
          expect(triggerFocus.canRequestFocus, isTrue);
          expect(triggerFocus.hasPrimaryFocus, !redirectFocus);
          expect(afterFocus.hasPrimaryFocus, redirectFocus);
        },
      );
    }

    testWidgets('expanded panel participates in traversal and closing excludes it', (tester) async {
      final triggerFocus = FocusNode();
      final firstPanelFocus = FocusNode();
      final secondPanelFocus = FocusNode();
      final afterFocus = FocusNode();
      addTearDown(triggerFocus.dispose);
      addTearDown(firstPanelFocus.dispose);
      addTearDown(secondPanelFocus.dispose);
      addTearDown(afterFocus.dispose);
      var expanded = true;
      var panelPresses = 0;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Column(
              children: [
                PureDisclosure(
                  expanded: expanded,
                  onExpandedChanged: (_) {},
                  focusNode: triggerFocus,
                  panel: Column(
                    children: [
                      TextButton(
                        focusNode: firstPanelFocus,
                        onPressed: () => panelPresses++,
                        child: const Text('Panel action 1'),
                      ),
                      TextButton(
                        focusNode: secondPanelFocus,
                        onPressed: () => panelPresses++,
                        child: const Text('Panel action 2'),
                      ),
                    ],
                  ),
                  transitionBuilder: (context, animation, child) => FadeTransition(opacity: animation, child: child),
                  child: const Text('Trigger'),
                ),
                TextButton(focusNode: afterFocus, onPressed: () {}, child: const Text('After')),
              ],
            );
          },
        ),
      );

      triggerFocus.requestFocus();
      await tester.pump();
      triggerFocus.nextFocus();
      await tester.pump();
      expect(firstPanelFocus.hasFocus, isTrue);

      firstPanelFocus.nextFocus();
      await tester.pump();
      expect(secondPanelFocus.hasFocus, isTrue);

      secondPanelFocus.nextFocus();
      await tester.pump();
      expect(afterFocus.hasFocus, isTrue);

      secondPanelFocus.requestFocus();
      await tester.pump();
      rebuild(() => expanded = false);
      await tester.pump();
      expect(secondPanelFocus.hasFocus, isFalse);
      expect(triggerFocus.hasFocus, isTrue);
      expect(find.text('Panel action 1'), findsOneWidget);
      await tester.tap(find.text('Panel action 1'), warnIfMissed: false);
      await tester.pump();
      expect(panelPresses, 0);
    });
  });

  group('panel lifecycle', () {
    testWidgets('mounts and unmounts immediately without transition', (tester) async {
      await tester.pumpMaterialWidget(const PureDisclosure(panel: Text('Panel'), child: Text('Trigger')));
      expect(find.text('Panel'), findsNothing);
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsNothing);
    });

    testWidgets('retains exit content, excludes it, then removes it', (tester) async {
      final semantics = tester.ensureSemantics();
      bool panelIsAccessible() =>
          tester.semantics.simulatedAccessibilityTraversal().any((node) => node.getSemanticsData().label == 'Panel');
      late Animation<double> animation;
      await tester.pumpMaterialWidget(
        PureDisclosure(
          defaultExpanded: true,
          panel: const Text('Panel'),
          transitionBuilder: (context, value, child) {
            animation = value;
            return FadeTransition(opacity: value, child: child);
          },
          child: const Text('Trigger'),
        ),
      );
      expect(animation.value, 1);
      expect(panelIsAccessible(), isTrue);

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      expect(panelIsAccessible(), isFalse);
      expect(animation.value, 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(animation.value, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.text('Panel'), findsNothing);
      semantics.dispose();
    });

    testWidgets('mounts before forwarding and supports rapid reversal', (tester) async {
      late Animation<double> animation;
      await tester.pumpMaterialWidget(
        PureDisclosure(
          panel: const Text('Panel'),
          transitionBuilder: (context, value, child) {
            animation = value;
            return FadeTransition(opacity: value, child: child);
          },
          child: const Text('Trigger'),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.text('Panel'), findsOneWidget);
      expect(animation.value, 0);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.text('Trigger'));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Panel'), findsOneWidget);
      expect(animation.value, 1);
    });

    testWidgets('retains stateful panel identity through close and reversal', (tester) async {
      var initializations = 0;
      var disposals = 0;
      await tester.pumpMaterialWidget(
        PureDisclosure(
          defaultExpanded: true,
          panel: _PanelLifecycleProbe(onInitialized: () => initializations++, onDisposed: () => disposals++),
          transitionBuilder: (context, animation, child) => FadeTransition(opacity: animation, child: child),
          child: const Text('Trigger'),
        ),
      );

      expect(initializations, 1);
      await tester.tap(find.text('Panel 0'));
      await tester.pump();
      expect(find.text('Panel 1'), findsOneWidget);

      await tester.tap(find.text('Trigger'));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.text('Panel 1'), findsOneWidget);
      expect(initializations, 1);
      expect(disposals, 0);

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Panel 1'), findsNothing);
      expect(disposals, 1);
    });

    testWidgets('updates animation timing while open', (tester) async {
      var style = const AnimationStyle(
        curve: Curves.linear,
        duration: Duration(milliseconds: 400),
        reverseDuration: Duration(milliseconds: 400),
      );
      late Animation<double> animation;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureDisclosure(
              panel: const Text('Panel'),
              animationStyle: style,
              transitionBuilder: (context, value, child) {
                animation = value;
                return FadeTransition(opacity: value, child: child);
              },
              child: const Text('Trigger'),
            );
          },
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(animation.value, closeTo(0.25, 0.05));
      rebuild(
        () => style = const AnimationStyle(
          curve: Curves.linear,
          duration: Duration(milliseconds: 100),
          reverseDuration: Duration(milliseconds: 100),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(animation.value, 1);
    });

    testWidgets('noAnimation and reduced motion snap panel lifecycle', (tester) async {
      await tester.pumpMaterialWidget(
        PureDisclosure(
          animationStyle: AnimationStyle.noAnimation,
          panel: const Text('First panel'),
          transitionBuilder: (context, animation, child) => child,
          child: const Text('No animation'),
        ),
      );
      await tester.tap(find.text('No animation'));
      await tester.pump();
      expect(find.text('First panel'), findsOneWidget);
      await tester.tap(find.text('No animation'));
      await tester.pump();
      expect(find.text('First panel'), findsNothing);

      await tester.pumpMaterialWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: PureDisclosure(
            panel: const Text('Second panel'),
            transitionBuilder: (context, animation, child) => child,
            child: const Text('Reduced motion'),
          ),
        ),
      );
      await tester.tap(find.text('Reduced motion'));
      await tester.pump();
      expect(find.text('Second panel'), findsOneWidget);
      await tester.tap(find.text('Reduced motion'));
      await tester.pump();
      expect(find.text('Second panel'), findsNothing);
    });

    testWidgets('can dispose during an active transition', (tester) async {
      var show = true;
      late StateSetter rebuild;
      await tester.pumpMaterialWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return show
                ? PureDisclosure(
                    panel: const Text('Panel'),
                    transitionBuilder: (context, animation, child) => FadeTransition(opacity: animation, child: child),
                    child: const Text('Trigger'),
                  )
                : const SizedBox();
          },
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump(const Duration(milliseconds: 50));
      rebuild(() => show = false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('reduced motion', () {
    const panelFade = Key('panel-fade');
    const slow = AnimationStyle(
      curve: Curves.linear,
      duration: Duration(milliseconds: 400),
      reverseDuration: Duration(milliseconds: 400),
    );

    Widget disclosure() => PureDisclosure(
      animationStyle: slow,
      transitionBuilder: (context, animation, child) =>
          FadeTransition(key: panelFade, opacity: animation, child: child),
      panel: const Text('Panel'),
      child: const Text('Trigger'),
    );

    double fade(WidgetTester tester) => tester.widget<FadeTransition>(find.byKey(panelFade)).opacity.value;

    Future<ReducedMotionSwitch> pumpDisclosure(WidgetTester tester) async {
      final reducedMotion = ReducedMotionSwitch(tester);
      await tester.pumpMaterialWidget(reducedMotion.wrap(Center(child: disclosure())));
      return reducedMotion;
    }

    testWidgets('expands and collapses over the given durations by default', (tester) async {
      await pumpDisclosure(tester);

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(fade(tester), closeTo(0.5, 0.01));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Panel'), findsOneWidget);
      expect(fade(tester), closeTo(0.5, 0.01));
      await tester.pumpAndSettle();
      expect(find.text('Panel'), findsNothing);
    });

    for (final request in ReducedMotionRequest.values) {
      group('with ${request.label}', () {
        testWidgets('expands and collapses at once', (tester) async {
          final reducedMotion = await pumpDisclosure(tester);
          reducedMotion.set(request, on: true);
          await tester.pump();

          await tester.tap(find.text('Trigger'));
          await tester.pump();
          expect(fade(tester), 1);

          await tester.tap(find.text('Trigger'));
          await tester.pump();
          expect(find.text('Panel'), findsNothing);
        });

        testWidgets('completes a running collapse when requested', (tester) async {
          final reducedMotion = await pumpDisclosure(tester);
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Trigger'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('Panel'), findsOneWidget);

          reducedMotion.set(request, on: true);
          await tester.pump();
          expect(find.text('Panel'), findsNothing);
        });

        testWidgets('completes a running expansion when requested', (tester) async {
          final reducedMotion = await pumpDisclosure(tester);
          await tester.tap(find.text('Trigger'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(fade(tester), inExclusiveRange(0, 1));

          reducedMotion.set(request, on: true);
          await tester.pump();
          expect(fade(tester), 1);
        });

        testWidgets('animates again once withdrawn', (tester) async {
          final reducedMotion = await pumpDisclosure(tester);
          reducedMotion.set(request, on: true);
          await tester.pump();
          reducedMotion.set(request, on: false);
          await tester.pump();

          await tester.tap(find.text('Trigger'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(fade(tester), closeTo(0.5, 0.01));
        });
      });
    }

    testWidgets('explicit local reduceMotion false overrides the platform preference', (tester) async {
      final motion = ReducedMotionSwitch(tester)..set(ReducedMotionRequest.platformReduceMotion, on: true);
      await tester.pumpMaterialWidget(
        motion.wrap(
          Builder(
            builder: (context) {
              final data = MediaQuery.of(context);
              expect(data.reduceMotion, isTrue);
              return MediaQuery(data: data.copyWith(reduceMotion: false), child: disclosure());
            },
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(fade(tester), closeTo(0.5, 0.01));
      await tester.pumpAndSettle();
    });

    testWidgets('rebuilds once for the platform flag, never for others', (tester) async {
      final reducedMotion = await pumpDisclosure(tester);
      var rebuilds = 0;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        if (element.widget is PureDisclosure) {
          rebuilds++;
        }
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);

      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(boldText: true);
      await tester.pump();
      expect(rebuilds, 0);

      reducedMotion.set(ReducedMotionRequest.platformReduceMotion, on: true);
      await tester.pump();
      expect(rebuilds, 1);
    });

    testWidgets('ignores platform changes once removed', (tester) async {
      final reducedMotion = await pumpDisclosure(tester);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(find.byKey(panelFade), findsOneWidget);
      await tester.pumpMaterialWidget(const SizedBox.shrink());

      reducedMotion.set(ReducedMotionRequest.platformReduceMotion, on: true);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}

class _PanelLifecycleProbe extends StatefulWidget {
  const _PanelLifecycleProbe({required this.onInitialized, required this.onDisposed});

  final VoidCallback onInitialized;
  final VoidCallback onDisposed;

  @override
  State<_PanelLifecycleProbe> createState() => _PanelLifecycleProbeState();
}

class _PanelLifecycleProbeState extends State<_PanelLifecycleProbe> {
  var _value = 0;

  @override
  void initState() {
    super.initState();
    widget.onInitialized();
  }

  @override
  void dispose() {
    widget.onDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: () => setState(() => _value++), child: Text('Panel $_value'));
}

class _TriggerLifecycleProbe extends StatefulWidget {
  const _TriggerLifecycleProbe({required this.onInitialized, required this.onDisposed});

  final VoidCallback onInitialized;
  final VoidCallback onDisposed;

  @override
  State<_TriggerLifecycleProbe> createState() => _TriggerLifecycleProbeState();
}

class _TriggerLifecycleProbeState extends State<_TriggerLifecycleProbe> {
  var _value = 0;

  void increment() => setState(() => _value += 1);

  @override
  void initState() {
    super.initState();
    widget.onInitialized();
  }

  @override
  void dispose() {
    widget.onDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text('Trigger $_value');
}
