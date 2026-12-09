import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';
import 'package:pure_widgets/src/overlay/overlay_base.dart';

import '../helpers/focus_request_counter.dart';

class _Host extends StatefulWidget {
  const _Host({required this.trigger, required this.attachPanel});

  final FocusNode trigger;
  final bool attachPanel;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with OverlayStateMixin<_Host> {
  void close() => handleClose(triggerFocusNode: widget.trigger);

  void closeWithoutTrigger() => handleClose();

  void reopen() => handleOpen(null);

  @override
  Widget build(BuildContext context) =>
      widget.attachPanel ? KeyedSubtree(key: overlayContentKey, child: const SizedBox()) : const SizedBox();
}

/// A minimal overlay owner: a trigger, a [RawMenuAnchor] and a panel keyed by
/// [OverlayStateMixin.overlayContentKey], as tickets 13–15 build them.
class _Overlay extends StatefulWidget {
  const _Overlay({required this.controller, required this.trigger, this.onClose, this.onCanceled, this.onSelect});

  final MenuController controller;
  final FocusNode trigger;
  final VoidCallback? onClose;
  final VoidCallback? onCanceled;
  final VoidCallback? onSelect;

  @override
  State<_Overlay> createState() => _OverlayState();
}

class _OverlayState extends State<_Overlay> with OverlayStateMixin<_Overlay> {
  @override
  Widget build(BuildContext context) => RawMenuAnchor(
    controller: widget.controller,
    childFocusNode: widget.trigger,
    onOpen: () => handleOpen(null),
    onClose: () =>
        handleClose(onClose: widget.onClose, onCanceled: widget.onCanceled, triggerFocusNode: widget.trigger),
    overlayBuilder: (context, info) => AnchoredOverlay(
      info: info,
      child: KeyedSubtree(
        key: overlayContentKey,
        child: PureButton(
          onPressed: () {
            markSelectionMade();
            widget.onSelect?.call();
            widget.controller.close();
          },
          child: const Text('Option'),
        ),
      ),
    ),
    child: PureButton(focusNode: widget.trigger, onPressed: widget.controller.open, child: const Text('Trigger')),
  );
}

void main() {
  group('OverlayStateMixin.handleClose', () {
    testWidgets('does not restore focus after the host is unmounted', (tester) async {
      final trigger = FocusRequestCounter(debugLabel: 'trigger');
      addTearDown(trigger.dispose);
      await tester.pumpWidget(_Host(trigger: trigger, attachPanel: false));
      final state = tester.state<_HostState>(find.byType(_Host));
      await tester.pumpWidget(const SizedBox());

      state.close();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(trigger.requestCount, 0);
    });

    testWidgets('does not restore when the panel is already gone and focus sits elsewhere', (tester) async {
      final trigger = FocusRequestCounter(debugLabel: 'trigger');
      final field = FocusNode(debugLabel: 'field');
      addTearDown(trigger.dispose);
      addTearDown(field.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: field),
                _Host(trigger: trigger, attachPanel: false),
              ],
            ),
          ),
        ),
      );
      field.requestFocus();
      await tester.pump();

      tester.state<_HostState>(find.byType(_Host)).close();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(trigger.requestCount, 0);
      expect(field.hasPrimaryFocus, isTrue);
    });

    Future<(MenuController, FocusNode, FocusNode)> pumpOverlay(
      WidgetTester tester, {
      VoidCallback? onClose,
      VoidCallback? onCanceled,
      VoidCallback? onSelect,
    }) async {
      final controller = MenuController();
      final trigger = FocusNode(debugLabel: 'trigger');
      final field = FocusNode(debugLabel: 'field');
      addTearDown(trigger.dispose);
      addTearDown(field.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: field),
                _Overlay(
                  controller: controller,
                  trigger: trigger,
                  onClose: onClose,
                  onCanceled: onCanceled,
                  onSelect: onSelect,
                ),
              ],
            ),
          ),
        ),
      );

      return (controller, trigger, field);
    }

    testWidgets('Escape returns focus to the trigger', (tester) async {
      final (controller, trigger, _) = await pumpOverlay(tester);
      controller.open();
      await tester.pumpAndSettle();
      expect(trigger.hasPrimaryFocus, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(trigger.hasPrimaryFocus, isTrue);
    });

    testWidgets('a selection returns focus to the trigger and is not a cancel', (tester) async {
      var canceled = 0;
      var closed = 0;
      final (controller, trigger, _) = await pumpOverlay(tester, onCanceled: () => canceled++, onClose: () => closed++);
      controller.open();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Option'));
      await tester.pumpAndSettle();
      expect(trigger.hasPrimaryFocus, isTrue);
      expect((canceled, closed), (0, 1));

      controller.open();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect((canceled, closed), (1, 2), reason: 'Each open starts a new selection session.');
    });

    testWidgets('a callback that moves focus on select keeps it there', (tester) async {
      late FocusNode field;
      final (controller, trigger, f) = await pumpOverlay(tester, onSelect: () => field.requestFocus());
      field = f;
      controller.open();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Option'));
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue);
      expect(trigger.hasPrimaryFocus, isFalse);
    });

    testWidgets('clicking a text field outside keeps focus on the field', (tester) async {
      final (controller, trigger, field) = await pumpOverlay(tester);
      controller.open();
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(field.hasPrimaryFocus, isTrue);
      expect(trigger.hasPrimaryFocus, isFalse);
    });

    testWidgets('with no focus anywhere, focus returns to the trigger', (tester) async {
      final trigger = FocusRequestCounter(debugLabel: 'trigger');
      addTearDown(trigger.dispose);
      await tester.pumpWidget(_Host(trigger: trigger, attachPanel: false));

      tester.state<_HostState>(find.byType(_Host)).close();
      await tester.pump();
      expect(trigger.requestCount, 1);
    });

    testWidgets('reopening before the restore runs cancels it', (tester) async {
      final trigger = FocusRequestCounter(debugLabel: 'trigger');
      addTearDown(trigger.dispose);
      await tester.pumpWidget(_Host(trigger: trigger, attachPanel: false));
      tester.state<_HostState>(find.byType(_Host))
        ..close()
        ..reopen();
      await tester.pump();
      expect(trigger.requestCount, 0);
    });

    testWidgets('without a trigger node nothing is restored', (tester) async {
      final trigger = FocusRequestCounter(debugLabel: 'trigger');
      addTearDown(trigger.dispose);
      await tester.pumpWidget(_Host(trigger: trigger, attachPanel: true));
      tester.state<_HostState>(find.byType(_Host)).closeWithoutTrigger();
      await tester.pump();
      expect(trigger.requestCount, 0);
    });
  });

  group('handleCloseRequested', () {
    testWidgets('an open anchor forwards to onCloseRequested', (tester) async {
      final controller = MenuController();
      await tester.pumpWidget(
        MaterialApp(
          home: RawMenuAnchor(
            controller: controller,
            overlayBuilder: (context, info) => const SizedBox(),
            child: const SizedBox(),
          ),
        ),
      );
      controller.open();
      await tester.pump();

      var hidden = 0;
      VoidCallback? received;
      handleCloseRequested(
        controller: controller,
        onCloseRequested: (hide) => received = hide,
        hideOverlay: () => hidden++,
      );
      expect(hidden, 0);
      received!();
      expect(hidden, 1);
    });

    testWidgets('a closed anchor hides at once without asking the caller', (tester) async {
      final controller = MenuController();
      await tester.pumpWidget(
        MaterialApp(
          home: RawMenuAnchor(
            controller: controller,
            overlayBuilder: (context, info) => const SizedBox(),
            child: const SizedBox(),
          ),
        ),
      );

      var hidden = 0;
      var asked = 0;
      handleCloseRequested(controller: controller, onCloseRequested: (hide) => asked++, hideOverlay: () => hidden++);
      expect((asked, hidden), (0, 1));
    });

    testWidgets('without a callback it hides at once', (tester) async {
      final controller = MenuController();
      await tester.pumpWidget(
        MaterialApp(
          home: RawMenuAnchor(
            controller: controller,
            overlayBuilder: (context, info) => const SizedBox(),
            child: const SizedBox(),
          ),
        ),
      );
      controller.open();
      await tester.pump();

      var hidden = 0;
      handleCloseRequested(controller: controller, onCloseRequested: null, hideOverlay: () => hidden++);
      expect(hidden, 1);
    });
  });

  group('OverlayTriggerScope', () {
    testWidgets('asks to reopen only for the anchor it wraps, while exiting', (tester) async {
      var exiting = true;
      const anchor = SizedBox(key: Key('anchor'));
      late BuildContext inside;
      late BuildContext unscoped;
      await tester.pumpWidget(
        Column(
          children: [
            OverlayTriggerScope(
              isExiting: () => exiting,
              child: Builder(
                builder: (context) {
                  inside = context;

                  return anchor;
                },
              ),
            ),
            Builder(
              builder: (context) {
                unscoped = context;

                return const SizedBox();
              },
            ),
          ],
        ),
      );
      final wrapped = tester.widget<OverlayTriggerScope>(find.byType(OverlayTriggerScope)).child;

      expect(OverlayTriggerScope.shouldReopen(inside, wrapped), isTrue);
      expect(OverlayTriggerScope.shouldReopen(inside, anchor), isFalse, reason: 'Not the wrapped widget.');
      expect(OverlayTriggerScope.shouldReopen(unscoped, wrapped), isFalse);
      exiting = false;
      expect(OverlayTriggerScope.shouldReopen(inside, wrapped), isFalse);
    });
  });
}
