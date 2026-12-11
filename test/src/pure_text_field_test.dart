import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoDynamicColor, CupertinoTextMagnifier, CupertinoTheme, CupertinoThemeData;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  required Widget child,
  String restorationScopeId = 'app',
  Size surfaceSize = const Size(900, 700),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      restorationScopeId: restorationScopeId,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  // Ensure a full build/first frame before tests grab widgets.
  await tester.pumpAndSettle();
}

Widget _headlessApp(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
  ),
  home: Center(child: SizedBox(width: 300, child: child)),
);

Future<TestGesture> _startLongPressDrag(WidgetTester tester) async {
  final gesture = await tester.startGesture(tester.getCenter(find.byType(EditableText)));
  await tester.pump(const Duration(milliseconds: 600));
  await gesture.moveBy(const Offset(20, 0));
  await tester.pumpAndSettle();
  return gesture;
}

PureTextFieldBuilder _builder({EdgeInsets padding = EdgeInsets.zero}) =>
    (context, state, editable) => Padding(
      padding: padding,
      child: DecoratedBox(decoration: const BoxDecoration(), child: editable),
    );

EditableText _getEditableText(WidgetTester tester) {
  final iterable = tester.widgetList<EditableText>(find.byType(EditableText));
  expect(iterable.length, 1, reason: 'Expected exactly one EditableText');
  return iterable.single;
}

class _VisibleSelectionControls extends TextSelectionControls with TextSelectionHandleControls {
  static const handleKey = Key('visible selection handle');

  @override
  Size getHandleSize(double textLineHeight) => const Size(24, 24);

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) => Offset.zero;

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) => const SizedBox(key: handleKey, width: 24, height: 24);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Render & builder basics', () {
    testWidgets('renders EditableText and builder receives a subtree with it', (tester) async {
      Widget? built;

      await _pumpApp(
        tester,
        child: PureTextField(
          builder: (context, state, editable) {
            built = editable;
            return editable;
          },
        ),
      );

      expect(find.byType(EditableText), findsOneWidget);
      // Assert that the widget handed to builder contains an EditableText below it.
      expect(find.descendant(of: find.byWidget(built!), matching: find.byType(EditableText)), findsOneWidget);
    });

    testWidgets('derives from DefaultTextStyle when style is null', (tester) async {
      await _pumpApp(
        tester,
        child: DefaultTextStyle(
          style: const TextStyle(fontSize: 19),
          child: PureTextField(builder: _builder()),
        ),
      );

      final et = _getEditableText(tester);
      expect(et.style.fontSize, 19);
    });

    testWidgets('enabled=false sets readOnly on EditableText', (tester) async {
      await _pumpApp(tester, child: PureTextField(enabled: false, builder: _builder()));

      final et = _getEditableText(tester);
      expect(et.readOnly, isTrue);
    });

    testWidgets('disabled state updates when enabled property changes', (tester) async {
      PureTextFieldState? capturedState;

      // Start with enabled=true (default)
      await _pumpApp(
        tester,
        child: PureTextField(
          builder: (context, state, editable) {
            capturedState = state;
            return editable;
          },
        ),
      );

      expect(capturedState, isNotNull);
      expect(capturedState!.isEnabled, isTrue);
      expect(capturedState!.states.contains(WidgetState.disabled), isFalse);

      // Update to enabled=false
      await _pumpApp(
        tester,
        child: PureTextField(
          enabled: false,
          builder: (context, state, editable) {
            capturedState = state;
            return editable;
          },
        ),
      );

      expect(capturedState!.isEnabled, isFalse);
      expect(capturedState!.states.contains(WidgetState.disabled), isTrue);

      // Update back to enabled=true
      await _pumpApp(
        tester,
        child: PureTextField(
          builder: (context, state, editable) {
            capturedState = state;
            return editable;
          },
        ),
      );

      expect(capturedState!.isEnabled, isTrue);
      expect(capturedState!.states.contains(WidgetState.disabled), isFalse);
    });

    testWidgets('error state tracks error prop', (tester) async {
      PureTextFieldState? capturedState;

      // Start with error=false (default)
      await _pumpApp(
        tester,
        child: PureTextField(
          builder: (context, state, editable) {
            capturedState = state;
            return editable;
          },
        ),
      );

      expect(capturedState, isNotNull);
      expect(capturedState!.states.contains(WidgetState.error), isFalse);

      // Update to error=true
      await _pumpApp(
        tester,
        child: PureTextField(
          error: true,
          builder: (context, state, editable) {
            capturedState = state;
            return editable;
          },
        ),
      );

      expect(capturedState!.states.contains(WidgetState.error), isTrue);

      // Update back to error=false
      await _pumpApp(
        tester,
        child: PureTextField(
          builder: (context, state, editable) {
            capturedState = state;
            return editable;
          },
        ),
      );

      expect(capturedState!.states.contains(WidgetState.error), isFalse);
    });
  });

  group('Editing & callbacks', () {
    testWidgets('typing updates controller and onChanged', (tester) async {
      final ctl = TextEditingController();
      String? last;

      await _pumpApp(
        tester,
        child: PureTextField(controller: ctl, onChanged: (s) => last = s, builder: _builder()),
      );

      await tester.showKeyboard(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'Alpha');
      await tester.pump();

      expect(ctl.text, 'Alpha');
      expect(last, 'Alpha');
    });

    testWidgets('onSubmitted and onEditingComplete fire on IME action', (tester) async {
      final ctl = TextEditingController();
      String? submitted;
      var completeCount = 0;

      await _pumpApp(
        tester,
        child: PureTextField(
          controller: ctl,
          textInputAction: TextInputAction.done,
          onEditingComplete: () => completeCount++,
          onSubmitted: (s) => submitted = s,
          builder: _builder(),
        ),
      );

      await tester.showKeyboard(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'Beta');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submitted, 'Beta');
      expect(completeCount, 1);
    });

    testWidgets('maxLength enforcement truncates input when enforced', (tester) async {
      final ctl = TextEditingController();

      await _pumpApp(
        tester,
        child: PureTextField(
          controller: ctl,
          maxLength: 5,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          builder: _builder(),
        ),
      );

      await tester.showKeyboard(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), '123456789');
      await tester.pump();

      expect(ctl.text, '12345');
    });

    testWidgets('readOnly prevents editing', (tester) async {
      final ctl = TextEditingController(text: 'seed');

      await _pumpApp(
        tester,
        child: PureTextField(controller: ctl, readOnly: true, builder: _builder()),
      );

      await tester.showKeyboard(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'attempt');
      await tester.pump();

      expect(ctl.text, 'seed');
      final et = _getEditableText(tester);
      expect(et.readOnly, isTrue);
    });
  });

  group('Focus, hover, and outside taps', () {
    testWidgets('onFocusChange notifies focus gain/loss', (tester) async {
      final ctl = TextEditingController();
      final node = FocusNode();
      final events = <bool>[];

      await _pumpApp(
        tester,
        child: PureTextField(controller: ctl, focusNode: node, onFocusChange: events.add, builder: _builder()),
      );

      // Focus
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      expect(node.hasFocus, isTrue);

      // Deterministic blur (more reliable than outside tapping in tests)
      final context = tester.element(find.byType(EditableText));
      FocusScope.of(context).unfocus();
      await tester.pump();

      expect(events, containsAllInOrder([true, false]));
    });

    testWidgets('canRequestFocus=false prevents focusing', (tester) async {
      final node = FocusNode();

      await _pumpApp(
        tester,
        child: PureTextField(canRequestFocus: false, focusNode: node, builder: _builder()),
      );

      await tester.tap(find.byType(EditableText));
      await tester.pump();
      expect(node.hasFocus, isFalse);
    });

    testWidgets('canRequestFocus=false is honored in directional navigation mode', (tester) async {
      final node = FocusNode();

      await _pumpApp(
        tester,
        child: MediaQuery(
          data: const MediaQueryData(navigationMode: NavigationMode.directional),
          child: PureTextField(canRequestFocus: false, focusNode: node, builder: _builder()),
        ),
      );

      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isFalse);
    });

    testWidgets('restores canRequestFocus on a borrowed node when unmounted', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);

      await _pumpApp(
        tester,
        child: PureTextField(enabled: false, focusNode: node, builder: _builder()),
      );
      expect(node.canRequestFocus, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(node.canRequestFocus, isTrue);
    });

    testWidgets('a node swap restores the old node’s focus policy without changing skipTraversal', (tester) async {
      final first = FocusNode(skipTraversal: true);
      final second = FocusNode(canRequestFocus: false);
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      await _pumpApp(
        tester,
        child: PureTextField(focusNode: first, canRequestFocus: false, builder: _builder()),
      );
      expect(first.canRequestFocus, isFalse);
      expect(first.skipTraversal, isTrue);

      await _pumpApp(
        tester,
        child: PureTextField(focusNode: second, builder: _builder()),
      );
      expect(first.canRequestFocus, isTrue);
      expect(first.skipTraversal, isTrue);
      expect(second.canRequestFocus, isTrue);
      expect(second.skipTraversal, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(second.canRequestFocus, isFalse);
      expect(second.skipTraversal, isFalse);
    });

    testWidgets('focus survives swapping from external to internal node', (tester) async {
      final externalNode = FocusNode();
      addTearDown(externalNode.dispose);
      final events = <bool>[];
      late StateSetter rebuild;
      FocusNode? node = externalNode;

      await _pumpApp(
        tester,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return PureTextField(focusNode: node, onFocusChange: events.add, builder: _builder());
          },
        ),
      );

      externalNode.requestFocus();
      await tester.pump();
      expect(externalNode.hasFocus, isTrue);

      rebuild(() => node = null);
      await tester.pump();
      await tester.pump();

      final editable = _getEditableText(tester);
      expect(editable.focusNode, isNot(same(externalNode)));
      expect(editable.focusNode.hasFocus, isTrue);

      expect(events, [true]);
      editable.focusNode.unfocus();
      await tester.pump();
      editable.focusNode.requestFocus();
      await tester.pump();
      expect(events, [true, false, true]);
    });

    testWidgets('Tab and Shift+Tab move focus into and out of the field', (tester) async {
      final before = FocusNode();
      final field = FocusNode();
      final after = FocusNode();
      addTearDown(before.dispose);
      addTearDown(field.dispose);
      addTearDown(after.dispose);
      final events = <bool>[];
      await _pumpApp(
        tester,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Focus(focusNode: before, child: const Text('Before')),
            PureTextField(focusNode: field, onFocusChange: events.add, builder: _builder()),
            Focus(focusNode: after, child: const Text('After')),
          ],
        ),
      );

      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(field.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(after.hasPrimaryFocus, isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(field.hasPrimaryFocus, isTrue);
      expect(events, [true, false, true]);
    });

    testWidgets('ignorePointers passes taps through the field without blocking keyboard editing', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var fieldTaps = 0;
      var behindTaps = 0;
      final pressChanges = <bool>[];
      final textChanges = <String>[];
      await _pumpApp(
        tester,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => behindTaps++),
            ),
            SizedBox(
              width: 200,
              child: PureTextField(
                focusNode: focusNode,
                ignorePointers: true,
                onTap: () => fieldTaps++,
                onPressChange: pressChanges.add,
                onChanged: textChanges.add,
                builder: _builder(),
              ),
            ),
          ],
        ),
      );

      await tester.tapAt(tester.getCenter(find.byType(EditableText)));
      await tester.pump();
      expect(fieldTaps, 0);
      expect(pressChanges, isEmpty);
      expect(focusNode.hasFocus, isFalse);
      expect(behindTaps, 1);

      focusNode.requestFocus();
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'keyboard');
      expect(textChanges, ['keyboard']);
    });

    testWidgets('tapping another field is outside only when the tap groups differ', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      const second = Key('second editor');
      final outside = <PointerDownEvent>[];
      final outsideUp = <PointerUpEvent>[];
      Future<void> pump(Object secondGroup) => _pumpApp(
        tester,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PureTextField(
              focusNode: focusNode,
              onTapOutside: outside.add,
              onTapUpOutside: outsideUp.add,
              builder: _builder(),
            ),
            PureTextField(key: second, groupId: secondGroup, builder: _builder()),
          ],
        ),
      );

      await pump(EditableText);
      focusNode.requestFocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(second));
      expect(outside, isEmpty);
      expect(outsideUp, isEmpty);

      await pump('second group');
      focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(focusNode.hasPrimaryFocus, isTrue);
      await tester.tap(find.byKey(second));
      expect(outside, hasLength(1));
      expect(outsideUp, hasLength(1));
    });

    testWidgets('onTap & onTapAlwaysCalled true triggers', (tester) async {
      int taps = 0;

      await _pumpApp(
        tester,
        child: PureTextField(onTap: () => taps++, onTapAlwaysCalled: true, builder: _builder()),
      );

      await tester.tap(find.byType(EditableText));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('re-enabling under a stationary mouse in the same frame does not repeat hover', (tester) async {
      final hover = <bool>[];
      var enabled = true;
      late StateSetter updateHost;
      late PureTextFieldState snapshot;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                updateHost = setState;
                return PureTextField(
                  enabled: enabled,
                  onHoverChange: (hovered) => updateHost(() => hover.add(hovered)),
                  builder: (context, state, editable) {
                    snapshot = state;
                    return editable;
                  },
                );
              },
            ),
          ),
        ),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.byType(EditableText)));
      await tester.pump();
      expect(snapshot.isHovered, isTrue);
      expect(hover, [true]);

      final host = tester.element(find.byType(StatefulBuilder));
      final owner = host.owner!;
      updateHost(() => enabled = false);
      owner.buildScope(host);
      expect(snapshot.isHovered, isFalse);
      updateHost(() => enabled = true);
      owner.buildScope(host);
      expect(snapshot.isHovered, isTrue);
      expect(hover, [true]);
      await tester.pump();
      expect(hover, [true]);

      await mouse.moveTo(const Offset(5, 5));
      await tester.pump();
      expect(snapshot.isHovered, isFalse);
      expect(hover, [true, false]);
      await mouse.removePointer();
    });

    testWidgets('disabling a hovered field clears hover and notifies outside build', (tester) async {
      var enabled = true;
      var releaseRebuilds = 0;
      final hover = <bool>[];
      late PureTextFieldState snapshot;
      late StateSetter updateHost;
      await _pumpApp(
        tester,
        child: StatefulBuilder(
          builder: (context, setState) {
            updateHost = setState;
            return PureTextField(
              enabled: enabled,
              onHoverChange: (hovered) {
                hover.add(hovered);
                if (!hovered) {
                  updateHost(() => releaseRebuilds++);
                }
              },
              builder: (context, state, editable) {
                snapshot = state;
                return editable;
              },
            );
          },
        ),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.byType(EditableText)));
      await tester.pump();
      expect(snapshot.isHovered, isTrue);
      expect(hover, [true]);

      updateHost(() => enabled = false);
      await tester.pump();
      expect(snapshot.isHovered, isFalse);
      expect(hover, [true, false]);
      expect(releaseRebuilds, 1);
      expect(tester.takeException(), isNull);

      await mouse.moveTo(const Offset(5, 5));
      await tester.pump();
      updateHost(() => enabled = true);
      await tester.pump();
      expect(snapshot.isHovered, isFalse);
      expect(hover, [true, false]);
      await mouse.removePointer();
    });

    testWidgets('onHoverChange toggles with mouse enter/exit', (tester) async {
      bool? hover;
      await _pumpApp(
        tester,
        child: PureTextField(
          onHoverChange: (v) => hover = v,
          builder: _builder(padding: const EdgeInsets.all(12)),
        ),
      );

      final box = tester.renderObject<RenderBox>(find.byType(EditableText));
      final center = box.localToGlobal(box.size.center(Offset.zero));

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);

      await gesture.addPointer();
      await gesture.moveTo(center);
      await tester.pump();
      expect(hover, isTrue);

      await gesture.moveTo(const Offset(5, 5));
      await tester.pump();
      expect(hover, isFalse);
    });
  });

  group('Selection colors', () {
    testWidgets('passes an explicit dynamic cursor color through unresolved', (tester) async {
      const cursor = CupertinoDynamicColor.withBrightness(color: Color(0xFF1565C0), darkColor: Color(0xFF90CAF9));
      await _pumpApp(
        tester,
        child: DefaultSelectionStyle(
          cursorColor: const Color(0xFF9E9E9E),
          child: PureTextField(cursorColor: cursor, builder: _builder()),
        ),
      );

      expect(_getEditableText(tester).cursorColor, same(cursor));
    });

    testWidgets('selectionColor is gated by focus', (tester) async {
      final ctl = TextEditingController(text: 'abc');

      await _pumpApp(
        tester,
        child: PureTextField(controller: ctl, builder: _builder()),
      );

      var et = _getEditableText(tester);
      expect(et.selectionColor, isNull);

      await tester.tap(find.byType(EditableText));
      await tester.pump();

      et = _getEditableText(tester);
      expect(et.selectionColor, isNotNull);
    });

    testWidgets('ambient DefaultSelectionStyle selection color reaches '
        'EditableText', (tester) async {
      final ctl = TextEditingController(text: 'abc');

      await _pumpApp(
        tester,
        child: DefaultSelectionStyle(
          selectionColor: const Color(0xFF9E9E9E),
          child: PureTextField(controller: ctl, builder: _builder()),
        ),
      );

      await tester.tap(find.byType(EditableText));
      await tester.pump();

      final et = _getEditableText(tester);
      expect(et.selectionColor, const Color(0xFF9E9E9E));
    });

    testWidgets('passes ambient dynamic colors through unresolved in dark mode', (tester) async {
      const cursor = CupertinoDynamicColor.withBrightness(color: Color(0xFF1565C0), darkColor: Color(0xFF90CAF9));
      const selection = CupertinoDynamicColor.withBrightness(color: Color(0x661565C0), darkColor: Color(0x6690CAF9));

      await _pumpApp(
        tester,
        child: CupertinoTheme(
          data: const CupertinoThemeData(brightness: Brightness.dark),
          child: DefaultSelectionStyle(
            cursorColor: cursor,
            selectionColor: selection,
            child: PureTextField(builder: _builder()),
          ),
        ),
      );

      await tester.tap(find.byType(EditableText));
      await tester.pump();

      final editable = _getEditableText(tester);
      expect(editable.cursorColor, same(cursor));
      expect(editable.selectionColor, same(selection));
    });
  });

  group('Scrolling & bring-into-view', () {
    testWidgets('multi-line input scrolls with long content', (tester) async {
      final ctl = TextEditingController();
      final scrollCtl = ScrollController();
      final big = List<String>.generate(120, (i) => 'Line $i').join('\n');

      await _pumpApp(
        tester,
        child: SizedBox(
          height: 160,
          child: PureTextField(
            controller: ctl,
            scrollController: scrollCtl,
            maxLines: null,
            minLines: 1,
            builder: _builder(padding: const EdgeInsets.all(8)),
          ),
        ),
      );

      await tester.showKeyboard(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), big);
      await tester.pumpAndSettle();

      expect(scrollCtl.hasClients, isTrue);
      expect(scrollCtl.offset, greaterThan(0));
    });
  });

  group('Undo/redo', () {
    testWidgets('UndoHistoryController with proper undo groups', (tester) async {
      final ctl = TextEditingController();
      final undo = UndoHistoryController();

      await _pumpApp(
        tester,
        child: PureTextField(controller: ctl, undoController: undo, builder: _builder()),
      );

      await tester.tap(find.byType(EditableText));
      await tester.pump();

      await tester.enterText(find.byType(EditableText), 'first');
      await tester.pump(const Duration(milliseconds: 700)); // new undo group

      await tester.enterText(find.byType(EditableText), 'second');
      await tester.pump(const Duration(milliseconds: 700)); // new undo group

      expect(ctl.text, 'second');

      // Try direct undo/redo
      undo.undo();
      await tester.pump();
      expect(ctl.text, 'first');

      undo.redo();
      await tester.pump();
      expect(ctl.text, 'second');
    });
  });

  group('Restoration & ownership', () {
    testWidgets('internal RestorableTextEditingController restores text', (tester) async {
      await _pumpApp(
        tester,
        restorationScopeId: 'resto',
        child: PureTextField(restorationId: 'field', builder: _builder()),
      );

      await tester.showKeyboard(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'persist me');
      await tester.pump();

      await tester.restartAndRestore();
      await tester.pumpAndSettle();

      final et = _getEditableText(tester);
      expect(et.controller.text, 'persist me');
    });

    testWidgets('controller swaps preserve the editing value and only listen to the current controller', (
      tester,
    ) async {
      const initial = TextEditingValue(text: 'ext1', selection: TextSelection(baseOffset: 1, extentOffset: 3));
      final external1 = TextEditingController.fromValue(initial);
      final external2 = TextEditingController(text: 'ext2');
      addTearDown(external1.dispose);
      addTearDown(external2.dispose);
      late PureTextFieldState snapshot;
      var builds = 0;
      Widget builder(BuildContext context, PureTextFieldState state, Widget editable) {
        snapshot = state;
        builds++;
        return editable;
      }

      await _pumpApp(
        tester,
        child: PureTextField(controller: external1, builder: builder),
      );
      expect(snapshot.text, 'ext1');

      await _pumpApp(tester, child: PureTextField(builder: builder));
      final internal = _getEditableText(tester).controller;
      expect(internal.value, initial);
      expect(internal, isNot(same(external1)));
      final buildsBeforeOldUpdate = builds;
      external1.text = 'no longer attached';
      await tester.pump();
      expect(builds, buildsBeforeOldUpdate);
      expect(snapshot.text, 'ext1');

      internal.clear();
      await tester.pump();
      expect(snapshot.isEmpty, isTrue);

      await _pumpApp(
        tester,
        child: PureTextField(controller: external2, builder: builder),
      );
      expect(snapshot.text, 'ext2');
      external2.text = 'current';
      await tester.pump();
      expect(snapshot.text, 'current');
      expect(snapshot.hasText, isTrue);
    });

    testWidgets('EditableText.restorationId is derived from widget id', (tester) async {
      await _pumpApp(
        tester,
        child: PureTextField(restorationId: 'myfield', builder: _builder()),
      );

      final et = _getEditableText(tester);
      expect(et.restorationId, 'myfield.editable');
    });
  });

  group('Platform-adaptive defaults', () {
    testWidgets('iOS cursor/offset defaults', (tester) async {
      await _pumpApp(tester, child: PureTextField(builder: _builder()));

      final et = _getEditableText(tester);
      expect(et.paintCursorAboveText, isTrue);
      expect(et.cursorOpacityAnimates, isTrue);
      expect(et.cursorOffset, isNotNull);
      expect(et.cursorOffset!.dx, lessThan(0)); // iOS nudge is negative
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('Android cursor/offset defaults', (tester) async {
      await _pumpApp(tester, child: PureTextField(builder: _builder()));

      final et = _getEditableText(tester);
      expect(et.paintCursorAboveText, isFalse);
      expect(et.cursorOpacityAnimates, isFalse);
      expect(et.cursorOffset, isNull);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));
  });

  group('API passthrough sanity', () {
    testWidgets('cursor overrides propagate', (tester) async {
      await _pumpApp(
        tester,
        child: PureTextField(
          cursorWidth: 3,
          cursorHeight: 15,
          cursorRadius: const Radius.circular(4),
          cursorOpacityAnimates: false,
          cursorColor: const Color(0xFF123456),
          builder: _builder(),
        ),
      );

      final et = _getEditableText(tester);
      expect(et.cursorWidth, 3);
      expect(et.cursorHeight, 15);
      expect(et.cursorRadius, const Radius.circular(4));
      expect(et.cursorOpacityAnimates, isFalse);
      expect(et.cursorColor, const Color(0xFF123456));
    });

    testWidgets('keyboardAppearance/drag/scrollPadding/clip propagate', (tester) async {
      await _pumpApp(
        tester,
        child: PureTextField(
          keyboardAppearance: Brightness.dark,
          dragStartBehavior: DragStartBehavior.down,
          scrollPadding: const EdgeInsets.all(42),
          clipBehavior: Clip.antiAlias,
          builder: _builder(),
        ),
      );

      final et = _getEditableText(tester);
      expect(et.keyboardAppearance, Brightness.dark);
      expect(et.dragStartBehavior, DragStartBehavior.down);
      expect(et.scrollPadding, const EdgeInsets.all(42));
      expect(et.clipBehavior, Clip.antiAlias);
    });

    testWidgets('text direction & alignment propagate', (tester) async {
      await _pumpApp(
        tester,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: PureTextField(textDirection: TextDirection.rtl, textAlign: TextAlign.center, builder: _builder()),
        ),
      );

      final et = _getEditableText(tester);
      expect(et.textDirection, TextDirection.rtl);
      expect(et.textAlign, TextAlign.center);
    });

    testWidgets('spellcheck configuration propagates', (tester) async {
      const config = SpellCheckConfiguration.disabled();
      await _pumpApp(
        tester,
        child: PureTextField(spellCheckConfiguration: config, builder: _builder()),
      );

      expect(_getEditableText(tester).spellCheckConfiguration, same(config));
    });

    testWidgets('onAppPrivateCommand hook is invoked', (tester) async {
      String? action;
      Map<String, dynamic>? data;
      final ctl = TextEditingController();

      await _pumpApp(
        tester,
        child: PureTextField(
          controller: ctl,
          onAppPrivateCommand: (a, d) {
            action = a;
            data = d;
          },
          builder: _builder(),
        ),
      );

      // Grab the EditableText's State, which implements TextInputClient,
      // and simulate the platform sending a private command.
      tester.state<EditableTextState>(find.byType(EditableText)).performPrivateCommand(
        'com.example.PRIVATE',
        <String, dynamic>{'foo': 'bar'},
      );

      // Give the microtask queue a chance, then assert the callback fired.
      await tester.pump();

      expect(action, 'com.example.PRIVATE');
      expect(data, isNotNull);
      expect(data!['foo'], 'bar');
    });
  });

  testWidgets('the builder’s scope exposes the live snapshot and states controller', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _pumpApp(
      tester,
      child: PureTextField(
        controller: controller,
        readOnly: true,
        error: true,
        builder: (context, state, editable) {
          expect(PureTextFieldState.of(context), same(state));
          expect(PureTextFieldState.maybeOf(context), same(state));
          expect(PureTextFieldState.controllerOf(context).value, state.states);
          expect(PureTextFieldState.maybeControllerOf(context), same(PureTextFieldState.controllerOf(context)));
          expect(state.isReadOnly, isTrue);
          expect(state.isError, isTrue);
          return Column(mainAxisSize: MainAxisSize.min, children: [Text('State: ${state.text}'), editable]);
        },
      ),
    );

    expect(find.text('State: '), findsOneWidget);
    controller.text = 'seed';
    await tester.pump();
    expect(find.text('State: seed'), findsOneWidget);
  });

  Widget host(Widget child, {Brightness platformBrightness = Brightness.light}) => MediaQuery(
    data: MediaQueryData(platformBrightness: platformBrightness),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(width: 200, child: child)),
    ),
  );

  group('Adaptive keyboard appearance', () {
    testWidgets('keyboardAppearance follows platform brightness by default', (tester) async {
      await tester.pumpWidget(
        host(PureTextField(builder: (context, value, child) => child), platformBrightness: Brightness.dark),
      );

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.keyboardAppearance, Brightness.dark);
    });

    testWidgets('explicit keyboardAppearance wins', (tester) async {
      await tester.pumpWidget(
        host(
          PureTextField(keyboardAppearance: Brightness.light, builder: (context, value, child) => child),
          platformBrightness: Brightness.dark,
        ),
      );

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.keyboardAppearance, Brightness.light);
    });
  });

  group('Magnification', () {
    const mobile = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

    testWidgets('long-press drag shows the platform lens without a Material theme', (tester) async {
      final controller = TextEditingController(text: 'hello world hello');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_headlessApp(PureTextField(controller: controller, builder: _builder())));

      final gesture = await _startLongPressDrag(tester);
      final lens = find.byType(defaultTargetPlatform == TargetPlatform.iOS ? CupertinoTextMagnifier : TextMagnifier);
      expect(lens, findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(lens, findsNothing);

      final nextGesture = await _startLongPressDrag(tester);
      expect(lens, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await nextGesture.up();
      await tester.pumpAndSettle();
      expect(lens, findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: mobile);

    testWidgets('ignoring pointers ends the iOS long-press floating cursor without interrupting editing', (
      tester,
    ) async {
      final controller = TextEditingController(text: 'hello world hello');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      const adornment = Key('stateful adornment');
      var ignoring = false;
      var taps = 0;
      late StateSetter updateHost;
      await tester.pumpWidget(
        _headlessApp(
          StatefulBuilder(
            builder: (context, setState) {
              updateHost = setState;
              return PureTextField(
                controller: controller,
                focusNode: focusNode,
                ignorePointers: ignoring,
                onTap: () => taps++,
                builder: (context, state, editable) =>
                    StatefulBuilder(key: adornment, builder: (context, setState) => editable),
              );
            },
          ),
        ),
      );
      final editor = find.byType(EditableText);
      await tester.showKeyboard(editor);
      await tester.pumpAndSettle();
      final editable = tester.state<EditableTextState>(editor);
      final adornmentState = tester.state(find.byKey(adornment));
      tester.testTextInput.log.clear();

      final gesture = await _startLongPressDrag(tester);
      expect(editable.renderEditable.floatingCursorOn, isTrue);
      final editingValue = controller.value;
      updateHost(() => ignoring = true);
      await tester.pumpAndSettle();
      expect(editable.renderEditable.floatingCursorOn, isFalse);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(editable.renderEditable.floatingCursorOn, isFalse);
      expect(controller.value, editingValue);
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(tester.state(find.byKey(adornment)), same(adornmentState));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        tester.testTextInput.log.where(
          (call) => ['TextInput.clearClient', 'TextInput.setClient'].contains(call.method),
        ),
        isEmpty,
      );
      expect(taps, 0);

      updateHost(() => ignoring = false);
      await tester.pumpAndSettle();
      final nextGesture = await _startLongPressDrag(tester);
      expect(editable.renderEditable.floatingCursorOn, isTrue);
      await nextGesture.up();
      await tester.pumpAndSettle();
      expect(editable.renderEditable.floatingCursorOn, isFalse);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: 'still editing', selection: TextSelection.collapsed(offset: 13)),
      );
      await tester.pump();
      expect(controller.text, 'still editing');
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('ignoring pointers leaves an IME floating cursor alone', (tester) async {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(text: 'hello world', selection: TextSelection.collapsed(offset: 3)),
      );
      addTearDown(controller.dispose);
      var ignoring = false;
      late StateSetter updateHost;
      await tester.pumpWidget(
        _headlessApp(
          StatefulBuilder(
            builder: (context, setState) {
              updateHost = setState;
              return PureTextField(controller: controller, ignorePointers: ignoring, builder: _builder());
            },
          ),
        ),
      );
      final editor = find.byType(EditableText);
      await tester.showKeyboard(editor);
      await tester.pumpAndSettle();
      final editable = tester.state<EditableTextState>(editor);

      // An IME cursor enters through the text input client's public method,
      // with an offset but no long-press start location.
      final updateCursor = editable.updateFloatingCursor;
      updateCursor(RawFloatingCursorPoint(state: FloatingCursorDragState.Start, offset: Offset.zero));
      expect(editable.renderEditable.floatingCursorOn, isTrue);
      updateHost(() => ignoring = true);
      await tester.pumpAndSettle();
      expect(editable.renderEditable.floatingCursorOn, isTrue);

      updateCursor(RawFloatingCursorPoint(state: FloatingCursorDragState.End));
      await tester.pumpAndSettle();
      expect(editable.renderEditable.floatingCursorOn, isFalse);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('there is no default lens on desktop', (tester) async {
      final controller = TextEditingController(text: 'hello world hello');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_headlessApp(PureTextField(controller: controller, builder: _builder())));

      final gesture = await _startLongPressDrag(tester);
      expect(find.byType(RawMagnifier), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('explicitly disabled magnification suppresses the platform lens', (tester) async {
      final controller = TextEditingController(text: 'hello world hello');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _headlessApp(
          PureTextField(
            controller: controller,
            magnifierConfiguration: TextMagnifierConfiguration.disabled,
            builder: _builder(),
          ),
        ),
      );

      final gesture = await _startLongPressDrag(tester);
      expect(find.byType(RawMagnifier), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    }, variant: mobile);

    testWidgets('long-press drag shows the caller’s magnifier', (tester) async {
      final controller = TextEditingController(text: 'hello world hello');
      addTearDown(controller.dispose);
      const lensKey = Key('custom magnifier');
      final config = TextMagnifierConfiguration(
        magnifierBuilder: (context, controller, info) => const SizedBox(key: lensKey),
      );
      await _pumpApp(
        tester,
        child: SizedBox(
          width: 300,
          child: PureTextField(controller: controller, magnifierConfiguration: config, builder: _builder()),
        ),
      );
      expect(_getEditableText(tester).magnifierConfiguration, same(config));

      final gesture = await tester.startGesture(tester.getCenter(find.byType(EditableText)));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(find.byKey(lensKey), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(lensKey), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  });

  group('Selection handles', () {
    testWidgets('shows a caller menu without drawing default handles or needing a Material theme', (tester) async {
      if (kIsWeb) {
        // Stub the browser channel; the widget still uses Flutter's real menu.
        final setMockHandler = tester.binding.defaultBinaryMessenger.setMockMethodCallHandler;
        setMockHandler(SystemChannels.contextMenu, (call) => Future<void>.value());
        addTearDown(() async {
          await BrowserContextMenu.enableContextMenu();
          setMockHandler(SystemChannels.contextMenu, null);
        });
        await BrowserContextMenu.disableContextMenu();
      }
      final controller = TextEditingController(text: 'hello world');
      addTearDown(controller.dispose);
      const menuKey = Key('selection menu');
      await tester.pumpWidget(
        _headlessApp(
          PureTextField(
            controller: controller,
            contextMenuBuilder: (context, editableText) => const SizedBox(key: menuKey),
            builder: _builder(),
          ),
        ),
      );

      expect(_getEditableText(tester).selectionControls?.getHandleSize(20), Size.zero);
      await tester.longPressAt(tester.getTopLeft(find.byType(EditableText)) + const Offset(24, 8));
      await tester.pumpAndSettle();

      expect(controller.selection.isCollapsed, isFalse);
      expect(find.byKey(menuKey), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('touch long press shows caller-supplied handles', (tester) async {
      final controller = TextEditingController(text: 'hello world');
      addTearDown(controller.dispose);
      await _pumpApp(
        tester,
        child: SizedBox(
          width: 300,
          child: PureTextField(
            controller: controller,
            selectionControls: materialTextSelectionHandleControls,
            builder: _builder(),
          ),
        ),
      );

      await tester.longPressAt(tester.getTopLeft(find.byType(EditableText)) + const Offset(24, 8));
      await tester.pumpAndSettle();

      final field = _getEditableText(tester);
      expect(field.selectionControls, same(materialTextSelectionHandleControls));
      expect(field.showSelectionHandles, isTrue);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('mouse secondary click hides handles already shown by touch', (tester) async {
      final controller = TextEditingController(text: 'hello world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _headlessApp(
          PureTextField(
            controller: controller,
            selectionControls: _VisibleSelectionControls(),
            magnifierConfiguration: TextMagnifierConfiguration.disabled,
            builder: _builder(),
          ),
        ),
      );

      final position = tester.getTopLeft(find.byType(EditableText)) + const Offset(24, 8);
      await tester.longPressAt(position);
      await tester.pumpAndSettle();
      expect(controller.selection.isCollapsed, isFalse);
      expect(find.byKey(_VisibleSelectionControls.handleKey), findsNWidgets(2));
      final editor = tester.state<EditableTextState>(find.byType(EditableText));
      expect(editor.selectionOverlay!.handlesAreVisible, isTrue);
      final selection = controller.selection;

      final rightClick = await tester.startGesture(
        position,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await rightClick.up();
      await tester.pumpAndSettle();

      expect(controller.selection, selection);
      // The SDK retains faded handle widgets; assert overlay visibility, not
      // removal of those widgets from the tree.
      expect(editor.selectionOverlay!.handlesAreVisible, isFalse);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets('mouse secondary click does not show touch handles', (tester) async {
      final controller = TextEditingController(text: 'hello world');
      addTearDown(controller.dispose);
      await _pumpApp(
        tester,
        child: SizedBox(
          width: 300,
          child: PureTextField(
            controller: controller,
            selectionControls: materialTextSelectionHandleControls,
            builder: _builder(),
          ),
        ),
      );

      final rightClick = await tester.startGesture(
        tester.getTopLeft(find.byType(EditableText)) + const Offset(24, 8),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await rightClick.up();
      await tester.pumpAndSettle();

      final field = _getEditableText(tester);
      expect(field.focusNode.hasFocus, isTrue);
      expect(field.showSelectionHandles, isFalse);
    }, variant: TargetPlatformVariant.desktop());
  });
}
