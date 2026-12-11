import 'dart:ui' show SemanticsRole, Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show materialTextSelectionHandleControls;
import 'package:pure_widgets/pure_widgets.dart';

import '../semantics/semantics_test_utils.dart';

const _scrim = Color(0x80000000);

PageRouteBuilder<void> _page(WidgetBuilder builder) => PageRouteBuilder<void>(
  pageBuilder: (context, _, _) => builder(context),
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
);

Future<BuildContext> _pumpHost(WidgetTester tester, {Widget child = const SizedBox.shrink()}) async {
  late BuildContext host;
  await tester.pumpWidget(
    WidgetsApp(
      color: _scrim,
      // No app-level Escape binding: the dialog must handle it itself.
      shortcuts: const <ShortcutActivator, Intent>{},
      onGenerateRoute: (_) => _page((context) {
        host = context;
        return child;
      }),
    ),
  );
  return host;
}

FocusNode _focusNode() {
  final node = FocusNode();
  addTearDown(node.dispose);
  return node;
}

EditableText _editor(FocusNode focusNode) {
  final controller = TextEditingController.fromValue(
    const TextEditingValue(text: 'Editable content', selection: TextSelection(baseOffset: 0, extentOffset: 8)),
  );
  addTearDown(controller.dispose);
  return EditableText(
    controller: controller,
    focusNode: focusNode,
    autofocus: true,
    style: const TextStyle(color: Color(0xFF000000)),
    cursorColor: const Color(0xFF000000),
    backgroundCursorColor: const Color(0xFF000000),
    selectionControls: materialTextSelectionHandleControls,
    contextMenuBuilder: (_, _) => const Text('Editing toolbar'),
  );
}

void main() {
  testWidgets('Escape dismisses an empty dialog on its first visible frame', (tester) async {
    final host = await _pumpHost(tester);
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => const Text('Empty dialog'),
    );
    await tester.pump();
    expect(find.text('Empty dialog'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Empty dialog'), findsNothing);
    await result;
  });

  testWidgets('Escape dismisses the dialog after its only focused child is removed', (tester) async {
    final host = await _pumpHost(tester);
    final field = _focusNode();
    final showField = ValueNotifier(true);
    addTearDown(showField.dispose);
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => ValueListenableBuilder(
        valueListenable: showField,
        builder: (_, visible, _) => visible
            ? Focus(autofocus: true, focusNode: field, child: const Text('Focused child'))
            : const Text('Empty dialog'),
      ),
    );
    await tester.pumpAndSettle();
    expect(field.hasPrimaryFocus, isTrue);

    showField.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Focused child'), findsNothing);
    expect(find.text('Empty dialog'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Empty dialog'), findsNothing);
    await result;
  });

  for (final lowerIsAlert in [false, true]) {
    testWidgets('only the top alert takes focus when pushed with a lower ${lowerIsAlert ? 'alert' : 'dialog'}', (
      tester,
    ) async {
      final host = await _pumpHost(tester);
      final lowerTarget = _focusNode();
      final upperTarget = _focusNode();
      final lower = lowerIsAlert
          ? PureDialog.showAlert<void>(
              context: host,
              barrierColor: _scrim,
              semanticLabel: 'Lower alert',
              transitionDuration: Duration.zero,
              builder: (_) => Focus(focusNode: lowerTarget, child: const Text('Lower content')),
            )
          : PureDialog.show<void>(
              context: host,
              barrierColor: _scrim,
              barrierDismissible: false,
              transitionDuration: Duration.zero,
              builder: (_) => const Text('Lower content'),
            );
      final upper = PureDialog.showAlert<void>(
        context: host,
        barrierColor: _scrim,
        semanticLabel: 'Upper alert',
        transitionDuration: Duration.zero,
        initialFocusNode: lowerIsAlert ? null : upperTarget,
        builder: (_) => Focus(autofocus: lowerIsAlert, focusNode: upperTarget, child: const Text('Upper content')),
      );
      await tester.pumpAndSettle();
      expect(upperTarget.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Upper content'), findsNothing);
      expect(find.text('Lower content'), findsOneWidget);
      if (lowerIsAlert) {
        expect(lowerTarget.hasPrimaryFocus, isTrue);
      }
      await upper;

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Lower content'), findsNothing);
      await lower;
    });
  }

  testWidgets('an empty dialog owns the first frame when pushed above an autofocus alert', (tester) async {
    final host = await _pumpHost(tester);
    final lowerButton = _focusNode();
    var activations = 0;
    final lower = PureDialog.showAlert<void>(
      context: host,
      barrierColor: _scrim,
      semanticLabel: 'Lower alert',
      transitionDuration: Duration.zero,
      builder: (_) => PureButton(
        autofocus: true,
        focusNode: lowerButton,
        onPressed: () => activations++,
        child: const Text('Lower action'),
      ),
    );
    final upper = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => const Text('Upper dialog'),
    );
    await tester.pump();
    expect(find.text('Upper dialog'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(activations, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Upper dialog'), findsNothing);
    await upper;
    expect(lowerButton.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(activations, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await lower;
  });

  testWidgets('an alert covered before its first frame waits to request its explicit focus', (tester) async {
    final outside = _focusNode();
    final host = await _pumpHost(
      tester,
      child: Focus(autofocus: true, focusNode: outside, child: const Text('Host')),
    );
    expect(outside.hasPrimaryFocus, isTrue);
    final lowerFirst = _focusNode();
    final lowerTarget = _focusNode();
    final lower = PureDialog.showAlert<void>(
      context: host,
      barrierColor: _scrim,
      semanticLabel: 'Lower alert',
      transitionDuration: Duration.zero,
      initialFocusNode: lowerTarget,
      builder: (_) => Column(
        children: [
          Focus(focusNode: lowerFirst, child: const Text('First choice')),
          Focus(focusNode: lowerTarget, child: const Text('Safe choice')),
        ],
      ),
    );
    final upper = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      requestFocus: false,
      builder: (_) => const Text('Upper dialog'),
    );
    await tester.pumpAndSettle();
    expect(outside.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Upper dialog'), findsOneWidget);

    Navigator.of(host).pop();
    await tester.pumpAndSettle();
    expect(find.text('Upper dialog'), findsNothing);
    expect(lowerTarget.hasPrimaryFocus, isTrue);
    await upper;

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Safe choice'), findsNothing);
    await lower;
  });

  testWidgets('Escape from an ordinary text field dismisses the dialog', (tester) async {
    final host = await _pumpHost(tester);
    final editorFocus = _focusNode();
    final editor = _editor(editorFocus);
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => editor,
    );
    await tester.pumpAndSettle();
    expect(editorFocus.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    await result;
  });

  testWidgets('a nested editor can forward Escape after its toolbar closes and still honor PopScope', (tester) async {
    if (kIsWeb) {
      // Exercise the Flutter toolbar rather than Chrome's native menu.
      final setHandler = tester.binding.defaultBinaryMessenger.setMockMethodCallHandler;
      setHandler(SystemChannels.contextMenu, (_) => Future<void>.value());
      addTearDown(() async {
        await BrowserContextMenu.enableContextMenu();
        setHandler(SystemChannels.contextMenu, null);
      });
      await BrowserContextMenu.disableContextMenu();
    }
    final host = await _pumpHost(tester);
    final editorFocus = _focusNode();
    final editor = _editor(editorFocus);
    final forwardDismiss = ValueNotifier(false);
    final canPop = ValueNotifier(false);
    addTearDown(forwardDismiss.dispose);
    addTearDown(canPop.dispose);
    final pops = <bool>[];
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (dialogContext) => ValueListenableBuilder(
        valueListenable: canPop,
        builder: (_, value, child) =>
            PopScope<void>(canPop: value, onPopInvokedWithResult: (didPop, _) => pops.add(didPop), child: child!),
        child: Navigator(
          onGenerateRoute: (_) => _page(
            (_) => ValueListenableBuilder(
              valueListenable: forwardDismiss,
              builder: (_, forward, child) => Actions(
                actions: {
                  if (forward)
                    DismissIntent: CallbackAction<DismissIntent>(
                      onInvoke: (intent) => Actions.maybeInvoke(dialogContext, intent),
                    ),
                },
                child: child!,
              ),
              child: editor,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(editorFocus.hasPrimaryFocus, isTrue);
    final field = find.byType(EditableText);

    // The editor consumes Escape even when the nested route's action is disabled.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(pops, isEmpty);

    forwardDismiss.value = true;
    await tester.pump();
    tester.state<EditableTextState>(field).toggleToolbar();
    await tester.pumpAndSettle();
    expect(find.text('Editing toolbar'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Editing toolbar'), findsNothing);
    expect(field, findsOneWidget);
    expect(pops, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(pops, [false]);

    canPop.value = true;
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(pops, [false, true]);
    await result;
  });

  testWidgets('Escape from a nested Navigator plain page dismisses the dialog', (tester) async {
    final host = await _pumpHost(tester);
    final innerFocus = _focusNode();
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => Navigator(
        onGenerateRoute: (_) =>
            _page((_) => Focus(autofocus: true, focusNode: innerFocus, child: const Text('Nested page'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(innerFocus.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Nested page'), findsNothing);
    await result;
  });

  testWidgets('inner Escape handlers and PopScope take precedence over nested-page dismissal', (tester) async {
    final host = await _pumpHost(tester);
    final innerFocus = _focusNode();
    final useInnerAction = ValueNotifier(true);
    final canPop = ValueNotifier(false);
    addTearDown(useInnerAction.dispose);
    addTearDown(canPop.dispose);
    var innerDismissals = 0;
    var suppressKey = false;
    final pops = <bool>[];
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => ValueListenableBuilder(
        valueListenable: canPop,
        builder: (_, value, child) =>
            PopScope<void>(canPop: value, onPopInvokedWithResult: (didPop, _) => pops.add(didPop), child: child!),
        child: Navigator(
          onGenerateRoute: (_) => _page(
            (_) => ValueListenableBuilder(
              valueListenable: useInnerAction,
              builder: (_, enabled, child) => Actions(
                actions: {
                  if (enabled) DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => innerDismissals++),
                },
                child: child!,
              ),
              child: Focus(
                autofocus: true,
                focusNode: innerFocus,
                onKeyEvent: (_, _) => suppressKey ? KeyEventResult.skipRemainingHandlers : KeyEventResult.ignored,
                child: const Text('Nested page'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(innerFocus.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(innerDismissals, 1);
    expect(pops, isEmpty);

    useInnerAction.value = false;
    suppressKey = true;
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(pops, isEmpty);

    suppressKey = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(pops, [false]);
    expect(find.text('Nested page'), findsOneWidget);

    canPop.value = true;
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(pops, [false, true]);
    expect(find.text('Nested page'), findsNothing);
    await result;
  });

  testWidgets('Escape dismisses an empty dialog in a nested Navigator before its outer dialog', (tester) async {
    final host = await _pumpHost(tester);
    late BuildContext innerContext;
    final outer = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => Navigator(
        onGenerateRoute: (_) => _page((context) {
          innerContext = context;
          return const Text('Nested page');
        }),
      ),
    );
    await tester.pumpAndSettle();
    final inner = PureDialog.show<void>(
      context: innerContext,
      useRootNavigator: false,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => const Text('Inner dialog'),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Inner dialog'), findsNothing);
    expect(find.text('Nested page'), findsOneWidget);
    await inner;

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Nested page'), findsNothing);
    await outer;
  });

  testWidgets('unhandled Escape in an independent Navigator does not dismiss a current dialog', (tester) async {
    final siblingFocus = _focusNode();
    final dialogFocus = _focusNode();
    late BuildContext leftContext;
    await _pumpHost(
      tester,
      child: Row(
        children: [
          Expanded(
            child: Navigator(
              onGenerateRoute: (_) => _page((context) {
                leftContext = context;
                return const Text('Left navigator');
              }),
            ),
          ),
          Expanded(
            child: Navigator(
              onGenerateRoute: (_) =>
                  _page((_) => Focus(focusNode: siblingFocus, child: const Text('Right navigator'))),
            ),
          ),
        ],
      ),
    );
    final result = PureDialog.show<void>(
      context: leftContext,
      useRootNavigator: false,
      barrierColor: _scrim,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      builder: (_) => Focus(focusNode: dialogFocus, child: const Text('Left dialog')),
    );
    // A sibling can request focus on the very frame the dialog opens.
    tester.binding.addPostFrameCallback((_) => siblingFocus.requestFocus());
    await tester.pump();
    expect(siblingFocus.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Left dialog'), findsOneWidget);
    expect(siblingFocus.hasPrimaryFocus, isTrue);

    dialogFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Left dialog'), findsNothing);
    await result;
  });

  testWidgets('an empty dialog exposes its role and barrier without an unnamed focusable node', (tester) async {
    final host = await _pumpHost(tester, child: const Text('Background'));
    final result = PureDialog.show<void>(
      context: host,
      barrierColor: _scrim,
      barrierLabel: 'Dismiss dialog',
      transitionDuration: Duration.zero,
      builder: (_) => const Center(
        child: PureDialog(semanticLabel: 'Confirmation', child: SizedBox.square(dimension: 200)),
      ),
    );
    await tester.pumpAndSettle();

    final barrier = find.semantics.byLabel('Dismiss dialog');
    expect(barrier, findsOne);
    expect(find.semantics.byLabel('Background'), findsNothing);
    final root = tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!;
    final dialogs = collectSemanticsNodes(root, (node) => node.getSemanticsData().role == SemanticsRole.dialog);
    expect(dialogs, hasLength(1));
    expect(dialogs.single.getSemanticsData().label, 'Confirmation');
    expect(
      countSemanticsNodes(root, (node) {
        final data = node.getSemanticsData();
        return data.label.isEmpty && data.flagsCollection.isFocused != Tristate.none;
      }),
      0,
    );

    tester.semantics.tap(barrier);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Background'), findsOne);
    await result;
  });
}
