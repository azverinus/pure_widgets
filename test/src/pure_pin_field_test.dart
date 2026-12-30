import 'dart:ui' show PointerDeviceKind, SemanticsAction, Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

import '../helpers/reduced_motion.dart';

const _shotKey = ValueKey('shot');
const _white = Color(0xFFFFFFFF);

/// A selection menu with no Material in it. It still goes through the
/// selection overlay's follower, which is what the paste path turns on.
Widget _menu(BuildContext context, EditableTextState state) => GestureDetector(
  onTap: () => state.pasteText(SelectionChangedCause.toolbar),
  child: const ColoredBox(
    color: Color(0xFF333333),
    child: SizedBox(width: 80, height: 30, child: Center(child: Text('Paste'))),
  ),
);

/// Every distinct colour the subtree actually painted.
Future<Set<int>> _paintedColors(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  final bytes = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    // rawRgba is the default, and what the scan below assumes.
    final data = await image.toByteData();
    image.dispose();

    return data!.buffer.asUint8List();
  }))!;

  final seen = <int>{};
  for (var i = 0; i < bytes.length; i += 4) {
    seen.add((bytes[i + 3] << 24) | (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2]);
  }

  return seen;
}

void main() {
  // EditableText needs an Overlay ancestor; build one directly without
  // pulling in Material.
  Widget host(Widget child, {TextDirection textDirection = TextDirection.ltr}) => Directionality(
    textDirection: textDirection,
    child: Builder(
      builder: (context) => MediaQuery.fromView(
        view: View.of(context),
        child: Overlay(
          initialEntries: [OverlayEntry(builder: (context) => Center(child: child))],
        ),
      ),
    ),
  );

  // Whether [field] builds a secret PIN instead of a one-time code.
  var secret = false;

  /// Runs mode-independent behaviour against both constructors.
  void groupInBothModes(String description, void Function() body) {
    for (final isSecret in [false, true]) {
      group('$description (${isSecret ? 'secret' : 'otp'})', () {
        setUp(() => secret = isSecret);
        tearDown(() => secret = false);
        body();
      });
    }
  }

  Widget field({
    int length = 4,
    TextEditingController? controller,
    FocusNode? focusNode,
    bool enabled = true,
    bool autofocus = true,
    bool showSystemKeyboard = true,
    bool unfocusOnComplete = true,
    PurePinFieldStatus status = PurePinFieldStatus.idle,
    RegExp? allowedCharacters,
    EditableTextContextMenuBuilder? contextMenuBuilder,
    Duration? errorDisplayDuration,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onCompleted,
    VoidCallback? onErrorCycleComplete,
    VoidCallback? onTap,
    String? semanticLabel,
    String? semanticHint,
    void Function(PurePinFieldState state)? onFieldState,
    void Function(PurePinFieldSlotState state)? onSlotState,
  }) {
    Widget builder(BuildContext context, PurePinFieldState state, List<Widget> slots) {
      onFieldState?.call(state);

      return Row(mainAxisSize: MainAxisSize.min, children: slots);
    }

    Widget slotBuilder(BuildContext context, PurePinFieldSlotState state) {
      onSlotState?.call(state);

      return SizedBox(width: 40, height: 48, child: Text(state.isFilled ? (state.character ?? '•') : '_'));
    }

    final createField = secret ? PurePinField.new : PurePinField.otp;
    return createField(
      length: length,
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      autofocus: autofocus,
      showSystemKeyboard: showSystemKeyboard,
      unfocusOnComplete: unfocusOnComplete,
      status: status,
      allowedCharacters: allowedCharacters,
      contextMenuBuilder: contextMenuBuilder,
      errorDisplayDuration: errorDisplayDuration,
      onChanged: onChanged,
      onCompleted: onCompleted,
      onErrorCycleComplete: onErrorCycleComplete,
      onTap: onTap,
      semanticLabel: semanticLabel,
      semanticHint: semanticHint,
      builder: builder,
      slotBuilder: slotBuilder,
    );
  }

  Future<void> type(WidgetTester tester, String text) async {
    // WidgetTester.enterText looks for the exact SDK type and misses
    // password editors that specialize EditableText.
    tester.state<EditableTextState>(find.bySubtype<EditableText>()).requestKeyboard();
    await tester.pump();
    tester.testTextInput.enterText(text);
    await tester.pump();
  }

  group('PurePinField input', () {
    testWidgets('typing fills slots in order and reports onChanged', (tester) async {
      final changes = <String>[];
      PurePinFieldState? last;
      await tester.pumpWidget(host(field(onChanged: changes.add, onFieldState: (s) => last = s)));
      await tester.pump();

      await type(tester, '12');
      await tester.pump(); // onChanged is post-frame

      expect(last!.value, '12');
      expect(last!.filledLength, 2);
      expect(last!.activeIndex, 2);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('_'), findsNWidgets(2));
      expect(changes, ['12']);
    });

    testWidgets('backspace empties the last slot', (tester) async {
      await tester.pumpWidget(host(field()));
      await tester.pump();

      await type(tester, '123');
      await type(tester, '12');

      expect(find.text('3'), findsNothing);
      expect(find.text('_'), findsNWidgets(2));
    });

    testWidgets('paste of an oversized value truncates to length', (tester) async {
      PurePinFieldState? last;
      await tester.pumpWidget(host(field(onFieldState: (s) => last = s)));
      await tester.pump();

      await type(tester, '1234567');
      expect(last!.value, '1234');
      expect(last!.isComplete, isTrue);
    });

    testWidgets('non-matching characters are stripped (digits default)', (tester) async {
      PurePinFieldState? last;
      await tester.pumpWidget(host(field(onFieldState: (s) => last = s)));
      await tester.pump();

      // Formatters block letters from typing; normalization also guards
      // programmatic writes through the controller.
      await type(tester, '1a2b');
      expect(last!.value, '12');
    });

    testWidgets('normalizes a seeded controller silently and reports normalized edits in order', (tester) async {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: '1a2',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 3),
        ),
      );
      addTearDown(controller.dispose);
      final callbacks = <String>[];
      PurePinFieldState? snapshot;
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            onFieldState: (state) => snapshot = state,
            onChanged: (value) => callbacks.add('changed:$value'),
            onCompleted: (value) => callbacks.add('completed:$value'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.value, const TextEditingValue(text: '12', selection: TextSelection.collapsed(offset: 2)));
      expect(snapshot!.value, '12');
      expect(snapshot!.filledLength, 2);
      expect(callbacks, isEmpty);

      controller.value = const TextEditingValue(
        text: '9-b8a765',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 1, end: 3),
      );
      await tester.pumpAndSettle();
      expect(controller.value, const TextEditingValue(text: '9876', selection: TextSelection.collapsed(offset: 4)));
      expect(snapshot!.value, '9876');
      expect(snapshot!.filledLength, 4);
      expect(snapshot!.isComplete, isTrue);
      expect(callbacks, ['changed:9876', 'completed:9876']);

      controller.text = '98!76-'; // Same normalized value: do not replay callbacks.
      await tester.pumpAndSettle();
      expect(controller.text, '9876');
      expect(callbacks, ['changed:9876', 'completed:9876']);
    });

    testWidgets('reconfiguration normalizes the live controller and detaches its predecessor', (tester) async {
      final first = TextEditingController(text: 'a9b8');
      final replacement = TextEditingController(text: '4_3210');
      addTearDown(first.dispose);
      addTearDown(replacement.dispose);
      var controller = first;
      final callbacks = <String>[];
      var length = 4;
      RegExp? allowed = RegExp('[a-z0-9]');
      late StateSetter reconfigure;
      PurePinFieldState? snapshot;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              reconfigure = setState;
              return field(
                controller: controller,
                length: length,
                allowedCharacters: allowed,
                onFieldState: (value) => snapshot = value,
                onChanged: callbacks.add,
                onCompleted: (value) => callbacks.add('completed:$value'),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(snapshot!.value, 'a9b8');

      reconfigure(() => allowed = null);
      await tester.pumpAndSettle();
      expect(first.text, '98');
      expect(snapshot!.value, '98');

      reconfigure(() {
        controller = replacement;
        length = 3;
      });
      await tester.pumpAndSettle();
      first.text = 'not attached';
      await tester.pump();
      expect(first.text, 'not attached');
      expect(controller.text, '432');
      expect(snapshot!.value, '432');
      expect(snapshot!.isComplete, isTrue);
      expect(callbacks, isEmpty);
    });

    testWidgets('notifies an ancestor controller listener only after build', (tester) async {
      final controller = TextEditingController(text: 'a1b2');
      addTearDown(controller.dispose);
      final observed = <String>[];
      final snapshots = <String>[];
      late StateSetter rebuild;
      var length = 2;
      final callbacks = <String>[];
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, child) {
                  observed.add(value.text);
                  return field(
                    controller: controller,
                    autofocus: false,
                    length: length,
                    onFieldState: (state) => snapshots.add(state.value!),
                    onChanged: callbacks.add,
                    onCompleted: callbacks.add,
                  );
                },
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.text, '12');
      expect(observed.last, '12');
      expect(snapshots.first, '12');

      rebuild(() => length = 1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.text, '1');
      expect(observed.last, '1');
      expect(snapshots.last, '1');
      expect(callbacks, isEmpty);
    });

    testWidgets('counts allowed supplementary characters as one slot each', (tester) async {
      final controller = TextEditingController(text: '😀');
      addTearDown(controller.dispose);
      final completed = <String>[];
      PurePinFieldState? last;
      await tester.pumpWidget(
        host(
          field(
            length: 2,
            controller: controller,
            allowedCharacters: RegExp('[😀🚀]', unicode: true),
            onFieldState: (state) => last = state,
            onCompleted: completed.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(last!.filledLength, 1);
      expect(last!.activeIndex, 1);
      expect(find.byWidgetPredicate((widget) => widget is Text && widget.data == '😀'), findsOneWidget);

      await type(tester, '😀🚀😀');
      await tester.pumpAndSettle();
      expect(controller.text, '😀🚀');
      expect(last!.isComplete, isTrue);
      expect(find.text('🚀'), findsOneWidget);
      expect(completed, ['😀🚀']);
    });

    testWidgets('custom charset accepts letters and rejects others', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      PurePinFieldState? last;
      await tester.pumpWidget(
        host(field(controller: controller, allowedCharacters: RegExp('[a-z0-9]'), onFieldState: (s) => last = s)),
      );
      await tester.pump();

      controller.text = 'a1-B2';
      await tester.pump();
      expect(last!.value, 'a12');
    });
  });

  groupInBothModes('PurePinField focus and keyboard', () {
    testWidgets('tapping shows and reopens the keyboard with one callback per tap', (tester) async {
      final focusNode = FocusNode();
      final controller = TextEditingController();
      addTearDown(focusNode.dispose);
      addTearDown(controller.dispose);
      final taps = <bool>[];
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            focusNode: focusNode,
            autofocus: false,
            onTap: () => taps.add(focusNode.hasFocus),
          ),
        ),
      );
      await tester.tap(find.byType(PurePinField));
      await tester.pumpAndSettle();
      expect(taps, [false]);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      tester.testTextInput.enterText('12');
      await tester.pump();
      tester.testTextInput.hide();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(focusNode.hasPrimaryFocus, isTrue);

      await tester.tap(find.byType(PurePinField));
      await tester.pumpAndSettle();
      expect(taps, [false, true]);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('123');
      await tester.pump();
      expect(controller.text, '123');
    });

    // Flutter does not simulate the browser's native editing key behavior.
    testWidgets('holding the mouse down on a slot keeps input focus', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(TapRegionSurface(child: host(field(focusNode: node))));
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PurePinField)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('hands focus between the internal node and a caller node', (tester) async {
      final supplied = FocusNode();
      addTearDown(supplied.dispose);
      final external = ValueNotifier<FocusNode?>(null);
      addTearDown(external.dispose);
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<FocusNode?>(
            valueListenable: external,
            builder: (context, node, child) => field(focusNode: node, autofocus: false),
          ),
        ),
      );
      await tester.tap(find.byType(PurePinField));
      await tester.pumpAndSettle();
      FocusNode editorNode() => tester.widget<EditableText>(find.bySubtype<EditableText>()).focusNode;
      expect(editorNode().hasPrimaryFocus, isTrue);

      external.value = supplied;
      await tester.pumpAndSettle();
      expect(editorNode(), same(supplied));
      expect(supplied.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      external.value = null;
      await tester.pumpAndSettle();
      expect(editorNode(), isNot(same(supplied)));
      expect(editorNode().hasPrimaryFocus, isTrue);
      expect(supplied.canRequestFocus, isTrue);
    });

    testWidgets('Backspace deletes through the focused editor', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        DefaultTextEditingShortcuts(
          child: host(field(controller: controller, onChanged: changes.add)),
        ),
      );
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('123');
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(controller.text, '12');
      expect(changes, ['123', '12']);
      expect(find.text('_'), findsNWidgets(2));
    }, skip: kIsWeb);

    testWidgets('disabling an active field removes editing and does not dispose the supplied node', (tester) async {
      final controller = TextEditingController(text: '12');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      final enabled = ValueNotifier(true);
      addTearDown(enabled.dispose);
      var taps = 0;
      var menuBuilds = 0;
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (context, value, child) => field(
              controller: controller,
              focusNode: focusNode,
              enabled: value,
              contextMenuBuilder: (context, state) {
                menuBuilds++;
                return _menu(context, state);
              },
              onTap: () => taps++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      enabled.value = false;
      await tester.pumpAndSettle();
      final pin = find.byType(PurePinField);
      await tester.tapAt(tester.getCenter(pin));
      await tester.longPressAt(tester.getCenter(pin));
      focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(taps, 0);
      expect(menuBuilds, 0);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(focusNode.hasFocus, isFalse);
      expect(controller.text, '12');
      final editor = find.semantics.byPredicate(
        (node) => !node.isMergedIntoParent && node.getSemanticsData().flagsCollection.isTextField,
      );
      final data = editor.evaluate().single.getSemanticsData();
      expect(data.value, secret ? '••' : '12');
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.flagsCollection.isFocused, Tristate.none);
      for (final action in [
        SemanticsAction.tap,
        SemanticsAction.focus,
        SemanticsAction.setText,
        SemanticsAction.setSelection,
      ]) {
        expect(data.hasAction(action), isFalse, reason: '$action is not available on a disabled PIN field');
      }

      await tester.pumpWidget(const SizedBox.shrink());
      expect(focusNode.canRequestFocus, isTrue);
      controller.text = 'still caller owned';
      expect(controller.text, 'still caller owned');
    });
  });

  groupInBothModes('PurePinField completion', () {
    testWidgets('switching to internal editing preserves selection and composing without callbacks', (tester) async {
      const seed = TextEditingValue(
        text: '1234',
        selection: TextSelection(baseOffset: 1, extentOffset: 3),
        composing: TextRange(start: 1, end: 3),
      );
      final controller = TextEditingController.fromValue(seed);
      addTearDown(controller.dispose);
      final callbacks = <String>[];
      final external = ValueNotifier(true);
      addTearDown(external.dispose);
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<bool>(
            valueListenable: external,
            builder: (context, useExternal, child) => field(
              autofocus: false,
              controller: useExternal ? controller : null,
              onChanged: callbacks.add,
              onCompleted: callbacks.add,
            ),
          ),
        ),
      );
      external.value = false;
      await tester.pumpAndSettle();
      controller.text = 'still caller owned';
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(find.bySubtype<EditableText>()).controller.value, seed);
      expect(controller.text, 'still caller owned');
      expect(callbacks, isEmpty);
    });

    testWidgets('editor, autofill and controller edits complete only new full values', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final events = <String>[];
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            unfocusOnComplete: false,
            onChanged: (value) => events.add('changed:$value'),
            onCompleted: (value) => events.add('completed:$value'),
          ),
        ),
      );
      await type(tester, '1234');
      await tester.pumpAndSettle();
      (tester.state(find.byType(PureTextField)) as AutofillClient).autofill(
        const TextEditingValue(text: '5678', selection: TextSelection.collapsed(offset: 4)),
      );
      await tester.pumpAndSettle();
      controller.selection = const TextSelection.collapsed(offset: 2);
      await tester.pumpAndSettle();
      controller.text = '5678';
      await tester.pumpAndSettle();
      controller.text = '567';
      await tester.pumpAndSettle();
      controller.text = '5678';
      await tester.pumpAndSettle();
      expect(events, [
        'changed:1234',
        'completed:1234',
        'changed:5678',
        'completed:5678',
        'changed:567',
        'changed:5678',
        'completed:5678',
      ]);
    });

    testWidgets('a controller listener can replace the code during normalization', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final events = <String>[];
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            onChanged: (value) => events.add('changed:$value'),
            onCompleted: (value) => events.add('completed:$value'),
          ),
        ),
      );
      controller
        ..addListener(() {
          if (controller.text == '1234') {
            controller.text = '5678';
          }
        })
        ..text = '1234x';
      await tester.pumpAndSettle();
      expect(controller.text, '5678');
      expect(events, ['changed:1234', 'changed:5678', 'completed:5678']);
    });

    for (final listenFirst in [true, false]) {
      testWidgets('a conflicting formatter cannot recurse (listens first: $listenFirst)', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        void format() {
          final digits = controller.text.replaceAll(' ', '');
          final formatted = digits.length > 2 ? '${digits.substring(0, 2)} ${digits.substring(2)}' : digits;
          if (controller.text != formatted) {
            controller.text = formatted;
          }
        }

        if (listenFirst) {
          controller.addListener(format);
        }
        final events = <String>[];
        await tester.pumpWidget(
          host(
            field(
              controller: controller,
              onChanged: (value) => events.add('changed:$value'),
              onCompleted: (value) => events.add('completed:$value'),
            ),
          ),
        );
        if (!listenFirst) {
          controller.addListener(format);
        }
        controller.text = '1234';
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(events, ['changed:1234', 'completed:1234']);

        controller.text = '5678';
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(events, ['changed:1234', 'completed:1234', 'changed:5678', 'completed:5678']);
      });
    }

    testWidgets('an exception in onChanged does not cancel completion', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final completed = <String>[];
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            onChanged: (_) => throw StateError('caller failed'),
            onCompleted: completed.add,
          ),
        ),
      );
      controller.text = '1234';
      await tester.pump();
      expect(tester.takeException(), isStateError);
      expect(completed, isEmpty);
      await tester.pumpAndSettle();
      expect(completed, ['1234']);
    });

    testWidgets('only the replacement completes when onChanged rewrites the code', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final events = <String>[];
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            onChanged: (value) {
              events.add('changed:$value');
              if (value == '1234') {
                controller.text = '5678';
              }
            },
            onCompleted: (value) => events.add('completed:$value'),
          ),
        ),
      );
      await type(tester, '1234');
      await tester.pumpAndSettle();
      expect(events, ['changed:1234', 'changed:5678', 'completed:5678']);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.text = 'still caller owned';
      expect(controller.text, 'still caller owned');
    });

    testWidgets('a replacement controller never receives callbacks for the previous code', (tester) async {
      final first = TextEditingController();
      final second = TextEditingController(text: '5678');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final active = ValueNotifier(first);
      addTearDown(active.dispose);
      final events = <String>[];
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<TextEditingController>(
            valueListenable: active,
            builder: (context, controller, child) => field(
              controller: controller,
              onChanged: controller == second ? events.add : null,
              onCompleted: events.add,
            ),
          ),
        ),
      );
      first.text = '1234';
      active.value = second;
      await tester.pumpAndSettle();
      expect(events, isEmpty);
    });

    testWidgets('onChanged can remove the field before completion', (tester) async {
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      final completed = <String>[];
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (context, show, child) => show
                ? field(onChanged: (_) => visible.value = false, onCompleted: completed.add)
                : const SizedBox.shrink(),
          ),
        ),
      );
      await type(tester, '1234');
      await tester.pumpAndSettle();
      expect(find.byType(PurePinField), findsNothing);
      expect(completed, isEmpty);
    });

    testWidgets('rapid edits report only the surviving completion once', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final completed = <String>[];
      final changes = <String>[];
      await tester.pumpWidget(host(field(controller: controller, onChanged: changes.add, onCompleted: completed.add)));
      await tester.pumpAndSettle();

      controller
        ..text = '1234'
        ..text = '123'
        ..text = '1234';
      await tester.pumpAndSettle();

      expect(changes, ['1234', '123', '1234']);
      expect(completed, ['1234']);
    });

    testWidgets('a pending completion cannot unfocus a field that is no longer full', (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      final length = ValueNotifier(4);
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      addTearDown(length.dispose);
      final completed = <String>[];
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<int>(
            valueListenable: length,
            builder: (context, value, child) =>
                field(controller: controller, focusNode: focusNode, length: value, onCompleted: completed.add),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focusNode.hasPrimaryFocus, isTrue);

      controller.text = '1234';
      length.value = 5;
      await tester.pumpAndSettle();
      expect(completed, isEmpty);
      expect(focusNode.hasPrimaryFocus, isTrue);

      controller.text = '12345';
      await tester.pumpAndSettle();
      expect(completed, ['12345']);
      expect(focusNode.hasPrimaryFocus, isFalse);
    });

    testWidgets('onCompleted fires once and unfocuses by default', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final completed = <String>[];
      await tester.pumpWidget(host(field(focusNode: focusNode, onCompleted: completed.add)));
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await type(tester, '1234');
      await tester.pump();

      expect(completed, ['1234']);
      expect(focusNode.hasFocus, isFalse);
    });

    testWidgets('unfocusOnComplete: false keeps focus', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final completed = <String>[];
      await tester.pumpWidget(host(field(focusNode: focusNode, unfocusOnComplete: false, onCompleted: completed.add)));
      await tester.pump();

      await type(tester, '1234');
      await tester.pump();

      expect(completed, ['1234']);
      expect(focusNode.hasFocus, isTrue);
    });
  });

  groupInBothModes('PurePinField error cycle', () {
    testWidgets('clearing an error does not take focus after Tab leaves the PIN', (tester) async {
      final controller = TextEditingController(text: '12');
      final pin = FocusNode();
      final next = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(pin.dispose);
      addTearDown(next.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: _white,
          home: Column(
            children: [
              field(
                controller: controller,
                focusNode: pin,
                status: PurePinFieldStatus.error,
                errorDisplayDuration: const Duration(seconds: 2),
              ),
              Focus(focusNode: next, child: const SizedBox(width: 10, height: 10)),
            ],
          ),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, animation, secondaryAnimation) => builder(context),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(pin.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(next.hasPrimaryFocus, isTrue);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(controller.text, isEmpty);
      expect(next.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(pin.hasPrimaryFocus, isTrue);
    });

    for (final status in [PurePinFieldStatus.idle, PurePinFieldStatus.success]) {
      testWidgets('switching from error to ${status.name} cancels the pending clear', (tester) async {
        final controller = TextEditingController(text: '12');
        addTearDown(controller.dispose);
        final currentStatus = ValueNotifier(PurePinFieldStatus.error);
        addTearDown(currentStatus.dispose);
        final events = <String>[];
        await tester.pumpWidget(
          host(
            ValueListenableBuilder<PurePinFieldStatus>(
              valueListenable: currentStatus,
              builder: (context, value, child) => field(
                controller: controller,
                status: value,
                errorDisplayDuration: const Duration(milliseconds: 300),
                onChanged: events.add,
                onErrorCycleComplete: () => events.add('complete'),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        currentStatus.value = status;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(controller.text, '12');
        expect(events, isEmpty);
      });
    }

    testWidgets('starts an initial error cycle without waiting for a focus change', (tester) async {
      final controller = TextEditingController(text: '12');
      addTearDown(controller.dispose);
      var completed = 0;
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            autofocus: false,
            status: PurePinFieldStatus.error,
            errorDisplayDuration: const Duration(milliseconds: 50),
            onErrorCycleComplete: () => completed++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(controller.text, isEmpty);
      expect(completed, 1);
    });

    testWidgets('unmount cancels an active error cycle without touching caller resources', (tester) async {
      final controller = TextEditingController(text: '12');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      var completed = 0;
      PurePinFieldState? snapshot;
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            focusNode: focusNode,
            status: PurePinFieldStatus.error,
            errorDisplayDuration: const Duration(seconds: 10),
            onErrorCycleComplete: () => completed++,
            onFieldState: (state) => snapshot = state,
          ),
        ),
      );
      await tester.pump();
      expect(snapshot!.isError, isTrue);
      expect(focusNode.hasPrimaryFocus, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(controller.text, '12');
      controller.text = 'can still edit';
      expect(controller.text, 'can still edit');
      expect(focusNode.canRequestFocus, isTrue);
      expect(completed, 0);
      // Do not advance time to the old deadline. The binding checks for a
      // pending timer at the end of the test.
    });

    testWidgets('error clears input and fires onErrorCycleComplete', (tester) async {
      var cycleComplete = 0;
      PurePinFieldState? last;
      final controller = TextEditingController(text: '1234');
      addTearDown(controller.dispose);

      // Status changes must flow through the SAME element tree: the host's
      // OverlayEntry is captured on first mount, so re-pumping a new host
      // would never reach didUpdateWidget. Drive status via StatefulBuilder.
      late StateSetter setStatus;
      var status = PurePinFieldStatus.idle;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              setStatus = setState;

              return field(
                controller: controller,
                status: status,
                errorDisplayDuration: const Duration(milliseconds: 100),
                onErrorCycleComplete: () => cycleComplete++,
                onFieldState: (s) => last = s,
              );
            },
          ),
        ),
      );
      await tester.pump();
      expect(last!.value, secret ? isNull : '1234');

      setStatus(() => status = PurePinFieldStatus.error);
      await tester.pump();
      await tester.pump(); // post-frame schedules the cycle
      await tester.pump(const Duration(milliseconds: 20));
      expect(last!.isError, isTrue);
      expect(last!.errorAnimationValue, greaterThan(0));

      // Let the display duration elapse: input clears, callback fires.
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(cycleComplete, 1);
      expect(last!.isError, isFalse);
    });
  });

  groupInBothModes('PurePinField reduced motion', () {
    for (final request in ReducedMotionRequest.values) {
      testWidgets('skips both animations with ${request.label} but keeps the error delay', (tester) async {
        final motion = ReducedMotionSwitch(tester);
        final status = ValueNotifier(PurePinFieldStatus.success);
        final controller = TextEditingController(text: '12');
        addTearDown(status.dispose);
        addTearDown(controller.dispose);
        final callbacks = <String>[];
        PurePinFieldState? snapshot;
        await tester.pumpWidget(
          host(
            motion.wrap(
              ValueListenableBuilder<PurePinFieldStatus>(
                valueListenable: status,
                builder: (context, value, child) => field(
                  controller: controller,
                  status: value,
                  errorDisplayDuration: const Duration(milliseconds: 300),
                  onFieldState: (state) => snapshot = state,
                  onChanged: (value) => callbacks.add('changed:$value'),
                  onErrorCycleComplete: () => callbacks.add('error cycle complete'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(snapshot!.successAnimationValue, allOf(greaterThan(0), lessThan(1)));

        motion.set(request, on: true);
        await tester.pump();
        expect(snapshot!.successAnimationValue, 1.0);
        status.value = PurePinFieldStatus.error;
        await tester.pump();
        await tester.pump();
        expect(snapshot!.errorAnimationValue, 1.0);
        expect(snapshot!.isError, isTrue);
        expect(controller.text, '12');
        expect(callbacks, isEmpty);

        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(snapshot!.isError, isFalse);
        expect(controller.text, isEmpty);
        expect(callbacks, ['changed:', 'error cycle complete']);
      });
    }
  });

  groupInBothModes('PurePinField state surface', () {
    testWidgets('the visual slots follow hover and press on the editor', (tester) async {
      PurePinFieldSlotState? first;
      await tester.pumpWidget(
        host(
          field(
            onSlotState: (slot) {
              if (slot.index == 0) {
                first = slot;
              }
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      final center = tester.getCenter(find.byType(PurePinField));
      await mouse.addPointer(location: center);
      await tester.pumpAndSettle();
      expect(first!.isHovered, isTrue);
      await mouse.down(center);
      await tester.pump(const Duration(milliseconds: 150));
      expect(first!.isPressed, isTrue);
      await mouse.up();
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(first!.isHovered, isFalse);
      expect(first!.isPressed, isFalse);
    });

    testWidgets('only the active slot carries focused state', (tester) async {
      final byIndex = <int, PurePinFieldSlotState>{};
      await tester.pumpWidget(host(field(onSlotState: (s) => byIndex[s.index] = s)));
      await tester.pump();

      await type(tester, '12');

      expect(byIndex[2]!.isActive, isTrue);
      expect(byIndex[2]!.isFocused, isTrue);
      expect(byIndex[0]!.isActive, isFalse);
      expect(byIndex[0]!.isFocused, isFalse);
    });

    testWidgets('success status freezes the active slot', (tester) async {
      PurePinFieldState? last;
      final controller = TextEditingController(text: '12');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(field(controller: controller, status: PurePinFieldStatus.success, onFieldState: (s) => last = s)),
      );
      await tester.pumpAndSettle();

      expect(last!.activeIndex, isNull);
      expect(last!.isSelected, isTrue);
      expect(last!.successAnimationValue, 1.0);
    });
  });

  group('PurePinField semantics', () {
    final editor = find.semantics.byPredicate(
      (node) => !node.isMergedIntoParent && node.getSemanticsData().flagsCollection.isTextField,
    );

    testWidgets('exposes one editable node, not the visual slots, in RTL', (tester) async {
      final controller = TextEditingController(text: '12');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      final callbacks = <String>[];
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            focusNode: focusNode,
            autofocus: false,
            semanticLabel: 'PIN',
            semanticHint: 'Enter the code',
            onTap: () => callbacks.add('tap:${focusNode.hasFocus}'),
            onChanged: (v) => callbacks.add('changed:$v'),
            onCompleted: (v) => callbacks.add('completed:$v'),
          ),
          textDirection: TextDirection.rtl,
        ),
      );

      final data = editor.evaluate().single.getSemanticsData();
      expect(data.label, 'PIN');
      expect(data.hint, 'Enter the code');
      expect(data.value, '12');
      expect(data.textDirection, TextDirection.rtl);
      expect(data.flagsCollection.isFocused, Tristate.isFalse);
      expect(find.semantics.byLabel(RegExp(r'[12_]')), findsNothing);
      expect(
        find.semantics.byPredicate(
          (node) => !node.isMergedIntoParent && node.getSemanticsData().hasAction(SemanticsAction.tap),
        ),
        findsOne,
      );

      tester.semantics.performAction(editor, SemanticsAction.focus);
      await tester.pump();
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(callbacks, isEmpty);
      focusNode.unfocus();
      await tester.pump();

      tester.semantics.tap(editor);
      await tester.pumpAndSettle();
      expect(callbacks, ['tap:false']);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      tester.semantics.performAction(editor, SemanticsAction.setSelection, args: {'base': 0, 'extent': 2});
      await tester.pump();
      expect(controller.selection, const TextSelection(baseOffset: 0, extentOffset: 2));

      tester.semantics.performAction(editor, SemanticsAction.setText, args: '3a4567');
      await tester.pump();
      expect(controller.text, '3456');
      expect(editor.evaluate().single.getSemanticsData().value, '3456');
      expect(find.text('6'), findsOneWidget);
      expect(callbacks, ['tap:false', 'changed:3456']);
      await tester.pump();
      expect(callbacks, ['tap:false', 'changed:3456', 'completed:3456']);
      await tester.pump();
      expect(focusNode.hasPrimaryFocus, isFalse);
    });
  });

  testWidgets('semantic tap activates a custom keypad without opening the system keyboard', (tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    var taps = 0;
    await tester.pumpWidget(
      host(
        field(
          focusNode: focusNode,
          autofocus: false,
          showSystemKeyboard: false,
          semanticLabel: 'Custom PIN',
          onTap: () => taps++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editors = find.semantics.byPredicate(
      (node) => !node.isMergedIntoParent && node.getSemanticsData().flagsCollection.isTextField,
    );
    final editor = editors.evaluate().single;
    expect(editor.getSemanticsData().label, 'Custom PIN');
    expect(editor.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(editor.getSemanticsData().hasAction(SemanticsAction.setText), isFalse);
    tester.semantics.performAction(editors, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(focusNode.hasPrimaryFocus, isTrue);
    if (kIsWeb) {
      // The browser keeps a text client for accessibility even in read-only
      // mode. Its input configuration must suppress the virtual keyboard.
      expect(tester.testTextInput.setClientArgs?['inputType'], TextInputType.none.toJson());
    } else {
      expect(tester.testTextInput.isVisible, isFalse);
    }
  });

  testWidgets('excludeSemantics hides the editor and builder without interrupting input', (tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final changes = <String>[];
    final excluded = ValueNotifier(false);
    addTearDown(excluded.dispose);
    const label = 'PIN';
    const decoration = 'Decorative code field';
    await tester.pumpWidget(
      host(
        ValueListenableBuilder<bool>(
          valueListenable: excluded,
          builder: (context, value, child) => PurePinField.otp(
            length: 4,
            focusNode: focusNode,
            autofocus: true,
            excludeSemantics: value,
            semanticLabel: label,
            onChanged: changes.add,
            builder: (context, state, slots) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(decoration),
                Row(mainAxisSize: MainAxisSize.min, children: slots),
              ],
            ),
            slotBuilder: (context, state) => const SizedBox(width: 40, height: 48),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editor = find.semantics.byLabel(label);
    expect(editor, findsOne);

    excluded.value = true;
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(find.semantics.byLabel(decoration), findsNothing);
    final leaked = tester.semantics.simulatedAccessibilityTraversal().where((node) {
      final data = node.getSemanticsData();
      return data.flagsCollection.isTextField ||
          data.hasAction(SemanticsAction.focus) ||
          data.hasAction(SemanticsAction.tap) ||
          data.hasAction(SemanticsAction.setText);
    });
    expect(leaked, isEmpty);
    expect(focusNode.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('123');
    await tester.pump();
    expect(changes, ['123']);

    excluded.value = false;
    await tester.pumpAndSettle();
    expect(focusNode.hasPrimaryFocus, isTrue);
    expect(editor.evaluate().single.getSemanticsData().value, '123');
  });

  groupInBothModes('PurePinField selection menu', () {
    List<String> mockClipboard(WidgetTester tester, String initialText) {
      var text = initialText;
      final writes = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          text = (call.arguments as Map)['text'] as String;
          writes.add(text);
        }
        if (call.method == 'Clipboard.hasStrings') {
          return {'value': text.isNotEmpty};
        }
        if (call.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': text};
        }

        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      return writes;
    }

    Future<void> enableFlutterMenu(WidgetTester tester) async {
      if (kIsWeb) {
        // Let Flutter show the caller's real toolbar instead of the browser's.
        final setMockHandler = tester.binding.defaultBinaryMessenger.setMockMethodCallHandler;
        setMockHandler(SystemChannels.contextMenu, (call) async => null);
        addTearDown(() async {
          await BrowserContextMenu.enableContextMenu();
          setMockHandler(SystemChannels.contextMenu, null);
        });
        await BrowserContextMenu.disableContextMenu();
      }
    }

    Future<void> longPressField(WidgetTester tester) async {
      await tester.longPress(find.byType(PurePinField));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }

    testWidgets('a long-press drag does not magnify the invisible editor', (tester) async {
      final controller = TextEditingController(text: '12');
      addTearDown(controller.dispose);
      await tester.pumpWidget(host(field(controller: controller)));
      await tester.pump();

      final gesture = await tester.startGesture(tester.getCenter(find.byType(PurePinField)));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('copy and cut protect secrets through the menu, intents and semantics', (tester) async {
      await enableFlutterMenu(tester);
      final writes = mockClipboard(tester, 'untouched');
      final controller = TextEditingController(text: '7391');
      addTearDown(controller.dispose);
      late EditableTextState menu;
      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            contextMenuBuilder: (context, state) {
              menu = state;
              return _menu(context, state);
            },
          ),
        ),
      );
      await longPressField(tester);
      controller.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
      await tester.pump();
      final actions = menu.contextMenuButtonItems.map((item) => item.kind);
      expect(actions.contains(ContextMenuButtonKind.copy), !secret);
      expect(actions.contains(ContextMenuButtonKind.cut), !secret);
      final data = find.semantics
          .byPredicate((node) => !node.isMergedIntoParent && node.getSemanticsData().flagsCollection.isTextField)
          .evaluate()
          .single
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.copy), !secret);
      expect(data.hasAction(SemanticsAction.cut), !secret);

      final focus = menu.widget.focusNode.context!;
      Actions.invoke(focus, CopySelectionTextIntent.copy);
      Actions.invoke(focus, const CopySelectionTextIntent.cut(SelectionChangedCause.keyboard));
      await tester.pump();
      expect(writes, secret ? isEmpty : ['7391', '7391']);
      expect(controller.text, secret ? '7391' : '');
      if (secret) {
        menu
          ..copySelection(SelectionChangedCause.toolbar)
          ..cutSelection(SelectionChangedCause.toolbar);
        await tester.pump();
        expect(writes, isEmpty);
        expect(controller.text, '7391');
      }
    });

    testWidgets('Ctrl+C and Ctrl+X cannot export a secret selection', (tester) async {
      final writes = mockClipboard(tester, 'untouched');
      final controller = TextEditingController(text: '7391');
      addTearDown(controller.dispose);
      final child = field(controller: controller);
      // Flutter delegates the default web bindings to the browser. Exercise
      // app-provided Flutter bindings there, with OTP as a positive control.
      await tester.pumpWidget(
        host(
          kIsWeb
              ? Shortcuts(
                  shortcuts: const {
                    SingleActivator(LogicalKeyboardKey.keyC, control: true): CopySelectionTextIntent.copy,
                    SingleActivator(LogicalKeyboardKey.keyX, control: true): CopySelectionTextIntent.cut(
                      SelectionChangedCause.keyboard,
                    ),
                  },
                  child: child,
                )
              : DefaultTextEditingShortcuts(child: child),
        ),
      );
      await tester.pumpAndSettle();
      controller.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(writes, secret ? isEmpty : ['7391', '7391']);
      expect(controller.text, secret ? '7391' : '');
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));

    testWidgets('draws no menu without a builder', (tester) async {
      await enableFlutterMenu(tester);
      await tester.pumpWidget(host(field()));
      await longPressField(tester);

      // An EditableText given no contextMenuBuilder draws nothing at all, so a
      // long press moves the caret and stops there. A menu is UI, and this
      // package draws none.
      expect(find.text('Paste'), findsNothing);
    });

    testWidgets('opens the menu a builder supplies', (tester) async {
      await enableFlutterMenu(tester);
      await tester.pumpWidget(host(field(contextMenuBuilder: _menu)));
      await longPressField(tester);

      expect(find.text('Paste'), findsOneWidget);
    });

    testWidgets('pastes from the caller menu into the slots', (tester) async {
      await enableFlutterMenu(tester);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      mockClipboard(tester, '1357');
      final callbacks = <String>[];

      await tester.pumpWidget(
        host(
          field(
            controller: controller,
            contextMenuBuilder: _menu,
            onChanged: (value) => callbacks.add('changed:$value'),
            onCompleted: (value) => callbacks.add('completed:$value'),
          ),
        ),
      );
      await longPressField(tester);

      // The menu is placed by a CompositedTransformFollower linked to the
      // hidden field. Hide that field with Opacity(0) and it never paints, so
      // the link has no leader — the menu then lands somewhere the pointer
      // cannot reach it and this tap misses.
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();

      expect(controller.text, '1357');
      expect(find.text(secret ? '•' : '7'), findsNWidgets(secret ? 4 : 1));
      expect(callbacks, ['changed:1357', 'completed:1357']);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('filters and truncates what it is handed', (tester) async {
      await enableFlutterMenu(tester);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      mockClipboard(tester, 'a1b2c3d4e5');

      await tester.pumpWidget(host(field(controller: controller, contextMenuBuilder: _menu)));
      await longPressField(tester);
      await tester.tap(find.text('Paste'));
      await tester.pump();
      await tester.pump();

      expect(controller.text, '1234');
    });

    testWidgets('keeps the hidden field invisible, selected or not', (tester) async {
      final controller = TextEditingController(text: '1234');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        host(
          RepaintBoundary(
            key: _shotKey,
            child: ColoredBox(
              color: _white,
              // Slots that draw nothing, so anything painted is a leak from
              // the field underneath them.
              child: PurePinField(
                length: 4,
                controller: controller,
                autofocus: true,
                contextMenuBuilder: _menu,
                builder: (context, state, slots) => Row(mainAxisSize: MainAxisSize.min, children: slots),
                slotBuilder: (context, state) => const SizedBox(width: 40, height: 48),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(await _paintedColors(tester), {_white.toARGB32()});

      controller.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
      await tester.pump();
      expect(controller.selection.isCollapsed, isFalse);

      // A real selection must not paint the editor's highlight over the slots.
      expect(await _paintedColors(tester), {_white.toARGB32()});
    });
  });
}
