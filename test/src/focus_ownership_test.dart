import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

class _ObservedNode extends FocusNode {
  bool get isListenedTo => hasListeners;
}

void main() {
  testWidgets('replacing a button node leaves the caret in its editor', (tester) async {
    final editor = FocusNode();
    final replacement = FocusNode();
    final changes = <bool>[];
    addTearDown(editor.dispose);
    addTearDown(replacement.dispose);
    Widget app(FocusNode? node) => MaterialApp(
      home: Material(
        child: PureButton(
          focusNode: node,
          onPressed: () {},
          onFocusChanged: changes.add,
          child: TextField(focusNode: editor),
        ),
      ),
    );
    await tester.pumpWidget(app(null));
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    expect(editor.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(app(replacement));
    await tester.pump();
    expect(editor.hasPrimaryFocus, isTrue);
    expect(replacement.hasFocus, isTrue);
    expect(changes, [true]);
  });

  testWidgets('a newer request wins over a pending button focus transfer', (tester) async {
    final old = FocusNode();
    final replacement = FocusNode(canRequestFocus: false);
    final other = FocusNode();
    addTearDown(old.dispose);
    addTearDown(replacement.dispose);
    addTearDown(other.dispose);
    Widget app(FocusNode node) => MaterialApp(
      home: Column(
        children: [
          PureButton(focusNode: node, onPressed: () {}, child: const Text('Button')),
          Focus(focusNode: other, child: const Text('Other')),
        ],
      ),
    );
    await tester.pumpWidget(app(old));
    other.requestFocus();
    await tester.pump();
    old.requestFocus();
    await tester.pump();
    expect(old.hasPrimaryFocus, isTrue);
    WidgetsBinding.instance.addPostFrameCallback((_) => other.requestFocus());
    await tester.pumpWidget(app(replacement));
    await tester.pump();
    expect(other.hasPrimaryFocus, isTrue);
  });

  testWidgets('focus follows the button instead of reverting to the previous sibling', (tester) async {
    final sibling = FocusNode();
    final original = FocusNode();
    final replacement = FocusNode(canRequestFocus: false);
    addTearDown(sibling.dispose);
    addTearDown(original.dispose);
    addTearDown(replacement.dispose);
    Widget app(FocusNode node) => MaterialApp(
      home: Column(
        children: [
          Focus(focusNode: sibling, child: const Text('Previous')),
          PureButton(focusNode: node, onPressed: () {}, child: const Text('Button')),
        ],
      ),
    );
    await tester.pumpWidget(app(original));
    sibling.requestFocus();
    await tester.pump();
    original.requestFocus();
    await tester.pump();
    await tester.pumpWidget(app(replacement));
    expect(replacement.hasPrimaryFocus, isTrue);
  });

  testWidgets('moving the editing subtree out of a replaced button keeps its focus', (tester) async {
    final key = GlobalKey();
    final editor = FocusNode();
    final replacement = FocusNode();
    final changes = <bool>[];
    addTearDown(editor.dispose);
    addTearDown(replacement.dispose);
    Widget app({required bool moved}) {
      final field = TextField(key: key, focusNode: editor);
      return MaterialApp(
        home: Material(
          child: Column(
            children: [
              PureButton(
                focusNode: moved ? replacement : null,
                onPressed: () {},
                onFocusChanged: changes.add,
                child: moved ? const Text('Button') : field,
              ),
              if (moved) field,
            ],
          ),
        ),
      );
    }

    await tester.pumpWidget(app(moved: false));
    await tester.enterText(find.byKey(key), 'abc');
    await tester.pump();
    await tester.pumpWidget(app(moved: true));
    await tester.pump();
    expect(editor.hasPrimaryFocus, isTrue);
    expect(replacement.hasFocus, isFalse);
    expect(changes, [true, false]);
  });

  testWidgets('a reused node follows its new enabled host after being disabled', (tester) async {
    final original = _ObservedNode();
    final replacement = _ObservedNode();
    final changes = <bool>[];
    addTearDown(original.dispose);
    addTearDown(replacement.dispose);
    Widget app(FocusNode node, {bool enabled = true}) => MaterialApp(
      home: PureButton(
        focusNode: node,
        enabled: enabled,
        onFocusChanged: changes.add,
        onPressed: () {},
        child: const Text('Save'),
      ),
    );
    await tester.pumpWidget(app(replacement, enabled: false));
    await tester.pumpWidget(app(original));
    expect(replacement.isListenedTo, isFalse);
    original.requestFocus();
    await tester.pump();
    await tester.pumpWidget(app(replacement));
    await tester.pump();
    expect(replacement.hasPrimaryFocus, isTrue);
    expect(changes, [true]);
    expect(original.isListenedTo, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(replacement.isListenedTo, isFalse);
  });

  testWidgets('a node moving from a removed sibling takes the button focus', (tester) async {
    final original = FocusNode();
    final replacement = FocusNode();
    addTearDown(original.dispose);
    addTearDown(replacement.dispose);
    Widget app({required bool swapped}) => MaterialApp(
      home: Column(
        children: [
          PureButton(focusNode: swapped ? replacement : original, onPressed: () {}, child: const Text('Save')),
          if (!swapped) Focus(focusNode: replacement, child: const Text('Other')),
        ],
      ),
    );
    await tester.pumpWidget(app(swapped: false));
    original.requestFocus();
    await tester.pump();
    await tester.pumpWidget(app(swapped: true));
    await tester.pump();
    expect(replacement.hasPrimaryFocus, isTrue);
  });

  testWidgets('removal before frame end does not leave a focus request on a borrowed node', (tester) async {
    final original = FocusNode();
    final replacement = _ObservedNode();
    addTearDown(original.dispose);
    addTearDown(replacement.dispose);
    Widget app(FocusNode node) => Directionality(
      textDirection: TextDirection.ltr,
      child: PureButton(focusNode: node, onPressed: () {}, child: const Text('Save')),
    );
    await tester.pumpWidget(app(original));
    original.requestFocus();
    await tester.pump();
    // Build the swap without running post-frame callbacks, then remove it.
    final binding = tester.binding;
    binding.attachRootWidget(binding.wrapWithDefaultView(app(replacement)));
    binding.buildOwner!.buildScope(binding.rootElement!);
    expect(replacement.isListenedTo, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(replacement.isListenedTo, isFalse);
    await tester.pumpWidget(Focus(focusNode: replacement, child: const SizedBox()));
    await tester.pump();
    expect(replacement.hasPrimaryFocus, isFalse);
  });

  testWidgets('merged button actions track enabled on the first frame', (tester) async {
    for (final enabled in [true, false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: PureButton(enabled: enabled, onPressed: () {}, child: const Text('Save')),
        ),
      );
      final data = tester.getSemantics(find.text('Save')).getSemanticsData();
      expect(data.flagsCollection.isEnabled, enabled ? Tristate.isTrue : Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), enabled);
      expect(data.flagsCollection.isFocused != Tristate.none, enabled);
      expect(data.hasAction(SemanticsAction.focus), enabled && defaultTargetPlatform != TargetPlatform.iOS);
    }
  }, variant: const TargetPlatformVariant(<TargetPlatform>{TargetPlatform.android, TargetPlatform.iOS}));

  for (final (name, control) in <(String, Widget Function(FocusNode))>[
    ('text field', (node) => PureTextField(focusNode: node, builder: (_, _, child) => child)),
    ('radio', (node) => PureRadio<int>(value: 1, focusNode: node, child: const SizedBox.square(dimension: 20))),
    ('button', (node) => PureButton(focusNode: node, onPressed: () {}, child: const Text('Save'))),
  ]) {
    Widget app(List<FocusNode> nodes) => MaterialApp(
      home: Material(
        child: RadioGroup<int>(
          groupValue: 0,
          onChanged: (_) {},
          child: Column(children: [for (final node in nodes) control(node)]),
        ),
      ),
    );

    // Each case focuses node 0 and then rebuilds the unkeyed controls with
    // these nodes. Focus must stay with the control in the focused position.
    for (final (change, before, after, expected) in [
      ('exchange nodes, first focused', [0, 1], [1, 0], 1),
      ('exchange nodes, second focused', [1, 0], [0, 1], 1),
      ('drop the focused node and its last control', [0, 1], [1], 1),
      ('shift nodes', [0, 1], [1, 2], 1),
    ]) {
      testWidgets('$name controls keep focus when they $change', (tester) async {
        final nodes = List.generate(3, (_) => FocusNode());
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(app([for (final i in before) nodes[i]]));
        nodes[0].requestFocus();
        await tester.pump();
        expect(nodes[0].hasPrimaryFocus, isTrue);
        await tester.pumpWidget(app([for (final i in after) nodes[i]]));
        await tester.pump();
        expect(nodes[expected].hasPrimaryFocus, isTrue);
      });
    }
  }

  testWidgets('radio actions track enabled on the first frame', (tester) async {
    final contentKey = GlobalKey();
    Element? content;
    for (final (enabled, groupEnabled) in [(true, true), (false, true), (true, true), (true, false), (true, true)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: PureRadioGroup<int>(
            groupValue: 0,
            enabled: groupEnabled,
            onChanged: (_) {},
            child: PureRadio<int>(
              value: 1,
              enabled: enabled,
              child: Text('Option', key: contentKey),
            ),
          ),
        ),
      );
      final active = enabled && groupEnabled;
      final data = tester.getSemantics(find.text('Option')).getSemanticsData();
      expect(data.flagsCollection.isEnabled, active ? Tristate.isTrue : Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), active);
      expect(data.flagsCollection.isFocused != Tristate.none, active);
      expect(data.hasAction(SemanticsAction.focus), active && defaultTargetPlatform != TargetPlatform.iOS);
      expect(contentKey.currentContext, same(content ??= contentKey.currentContext! as Element));
    }
  }, variant: const TargetPlatformVariant(<TargetPlatform>{TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('disabling a focused radio restores the previous focus once', (tester) async {
    final previous = FocusNode();
    final node = FocusNode();
    final changes = <bool>[];
    addTearDown(previous.dispose);
    addTearDown(node.dispose);
    Widget app({required bool enabled}) => MaterialApp(
      home: PureRadioGroup<int>(
        groupValue: 0,
        onChanged: (_) {},
        child: Column(
          children: [
            Focus(focusNode: previous, child: const Text('Previous')),
            PureRadio<int>(
              value: 1,
              enabled: enabled,
              focusNode: node,
              onFocusChanged: changes.add,
              child: const Text('Option'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app(enabled: true));
    previous.requestFocus();
    await tester.pump();
    node.requestFocus();
    await tester.pump();
    await tester.pumpWidget(app(enabled: false));
    await tester.pump();
    expect(previous.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(app(enabled: true));
    await tester.pump();
    expect(previous.hasPrimaryFocus, isTrue);
    expect(changes, [true, false]);
  });

  testWidgets('a disabled radio keeps focus in directional navigation', (tester) async {
    final node = FocusNode();
    final changes = <bool>[];
    addTearDown(node.dispose);
    Widget app({required bool enabled}) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(navigationMode: NavigationMode.directional),
        child: PureRadioGroup<int>(
          groupValue: 0,
          onChanged: (_) {},
          child: PureRadio<int>(
            value: 1,
            enabled: enabled,
            focusNode: node,
            onFocusChanged: changes.add,
            child: const Text('Option'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(enabled: true));
    node.requestFocus();
    await tester.pump();
    for (final enabled in [false, true]) {
      await tester.pumpWidget(app(enabled: enabled));
      expect(node.hasPrimaryFocus, isTrue);
    }
    expect(changes, [true]);
  });

  testWidgets('autofocus follows a radio through disabling and re-enabling', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget app({required bool enabled}) => MaterialApp(
      home: PureRadioGroup<int>(
        groupValue: 0,
        onChanged: (_) {},
        child: PureRadio<int>(
          value: 1,
          enabled: enabled,
          autofocus: true,
          focusNode: node,
          child: const Text('Option'),
        ),
      ),
    );
    await tester.pumpWidget(app(enabled: false));
    await tester.pump();
    expect(node.hasFocus, isFalse);
    await tester.pumpWidget(app(enabled: true));
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    for (final enabled in [false, true]) {
      await tester.pumpWidget(app(enabled: enabled));
      await tester.pump();
      expect(node.hasPrimaryFocus, enabled);
    }
  });
}
