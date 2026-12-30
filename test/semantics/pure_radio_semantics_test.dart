import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

class _FakeRegistry<T> extends RadioGroupRegistry<T> {
  _FakeRegistry(this._groupValue);
  final T? _groupValue;
  @override
  T? get groupValue => _groupValue;
  @override
  ValueChanged<T?> get onChanged => (_) {};
  @override
  void registerClient(RadioClient<T> radio) {}
  @override
  void unregisterClient(RadioClient<T> radio) {}
}

SemanticsNode _findRadioNode(WidgetTester tester) {
  final SemanticsNode root = tester.getSemantics(find.byType(Scaffold));
  SemanticsNode? found;
  bool dfs(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.flagsCollection.isInMutuallyExclusiveGroup) {
      found = n;
      return true;
    }
    n.visitChildren(dfs);
    return true;
  }

  root.visitChildren(dfs);
  if (found == null) {
    throw StateError('No radio node found');
  }
  return found!;
}

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  group('PureRadio Semantics', () {
    testWidgets('parity with Material Radio - selected', (tester) async {
      final handle = tester.ensureSemantics();

      final reg = _FakeRegistry<String>('a');
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(Radio<String>(value: 'a', groupRegistry: reg)),
        naked: buildTestApp(
          PureRadio<String>(value: 'a', groupRegistry: reg, child: const SizedBox(width: 20, height: 20)),
        ),
        control: ControlType.radio,
      );
      handle.dispose();
    });

    testWidgets('parity with Material Radio - unselected', (tester) async {
      final handle = tester.ensureSemantics();
      final reg = _FakeRegistry<String>('b');
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(Radio<String>(value: 'a', groupRegistry: reg)),
        naked: buildTestApp(
          PureRadio<String>(value: 'a', groupRegistry: reg, child: const SizedBox(width: 20, height: 20)),
        ),
        control: ControlType.radio,
      );
      handle.dispose();
    });

    testWidgets('focus parity', (tester) async {
      final handle = tester.ensureSemantics();
      final fm = FocusNode();
      final fn = FocusNode();

      final reg = _FakeRegistry<String>('a');
      await tester.pumpWidget(buildTestApp(Radio<String>(value: 'a', focusNode: fm, groupRegistry: reg)));
      fm.requestFocus();
      await tester.pump();
      final materialFocused = summarizeMergedFromRoot(tester, control: ControlType.radio);

      await tester.pumpWidget(
        buildTestApp(
          PureRadio<String>(
            value: 'a',
            groupRegistry: reg,
            focusNode: fn,
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      );
      fn.requestFocus();
      await tester.pump();
      final pureFocused = summarizeMergedFromRoot(tester, control: ControlType.radio);

      expect(pureFocused, equals(materialFocused));

      fm.dispose();
      fn.dispose();
      handle.dispose();
    });

    testWidgets('hover parity', (tester) async {
      final handle = tester.ensureSemantics();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await tester.pump();

      final reg = _FakeRegistry<String>('a');
      await tester.pumpWidget(buildTestApp(Radio<String>(value: 'a', groupRegistry: reg)));
      await mouse.moveTo(tester.getCenter(find.byType(Radio<String>)));
      await tester.pump();
      final materialHovered = summarizeMergedFromRoot(tester, control: ControlType.radio);

      await tester.pumpWidget(
        buildTestApp(PureRadio<String>(value: 'a', groupRegistry: reg, child: const SizedBox(width: 20, height: 20))),
      );
      await mouse.moveTo(tester.getCenter(find.byType(PureRadio<String>)));
      await tester.pump();
      final nakedHovered = summarizeMergedFromRoot(tester, control: ControlType.radio);

      expect(nakedHovered, equals(materialHovered));
      await mouse.removePointer();
      handle.dispose();
    });

    testWidgets('disabled strict parity', (tester) async {
      final handle = tester.ensureSemantics();

      final reg = _FakeRegistry<String>('a');
      await tester.pumpWidget(buildTestApp(Radio<String>(value: 'a', enabled: false, groupRegistry: reg)));
      final mNode = tester.getSemantics(find.byType(Radio<String>));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());

      final reg2 = _FakeRegistry<String>('a');
      await tester.pumpWidget(
        buildTestApp(
          PureRadio<String>(
            value: 'a',
            groupRegistry: reg2,
            enabled: false,
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      );
      expect(_findRadioNode(tester), strict);

      handle.dispose();
    });

    testWidgets('semanticLabel overrides visible child label and preserves radio semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final reg = _FakeRegistry<String>('a');

      await tester.pumpWidget(
        buildTestApp(
          PureRadio<String>(value: 'a', groupRegistry: reg, semanticLabel: 'Option A', child: const Text('Visible A')),
        ),
      );

      final node = _findRadioNode(tester);
      expect(
        node,
        matchesSemantics(
          label: 'Option A',
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(node.getSemanticsData().label, isNot(contains('Visible A')));

      handle.dispose();
    });

    testWidgets('one merged option node handles selection, deselection and disable', (tester) async {
      final semantics = tester.ensureSemantics();
      final requests = <String?>[];
      String? selected = 'b';
      var enabled = true;
      late StateSetter rebuild;
      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PureRadioGroup<String>(
                groupValue: selected,
                onChanged: (value) => setState(() {
                  requests.add(value);
                  selected = value;
                }),
                enabled: enabled,
                child: PureRadio<String>(
                  value: 'a',
                  toggleable: true,
                  child: Semantics(container: true, child: const Text('Option A')),
                ),
              );
            },
          ),
        ),
      );

      SemanticsNode expectOption({required bool checked, required bool interactive}) {
        final root = tester.getSemantics(find.byType(Scaffold));
        final options = collectSemanticsNodes(
          root,
          (node) => node.getSemanticsData().flagsCollection.isInMutuallyExclusiveGroup,
        );
        final taps = collectSemanticsNodes(root, (node) => node.getSemanticsData().hasAction(SemanticsAction.tap));
        expect(options, hasLength(1));
        expect(options.single.getSemanticsData().role, isNot(SemanticsRole.radioGroup));
        expect(taps, interactive ? options : isEmpty);
        expect(
          options.single,
          matchesSemantics(
            label: 'Option A',
            hasCheckedState: true,
            isChecked: checked,
            hasEnabledState: true,
            isEnabled: interactive,
            isFocusable: interactive,
            hasFocusAction: interactive,
            hasTapAction: interactive,
            isInMutuallyExclusiveGroup: true,
          ),
        );
        return options.single;
      }

      final unselected = expectOption(checked: false, interactive: true);
      tester.semantics.tap(find.semantics.byPredicate((node) => node.id == unselected.id));
      await tester.pumpAndSettle();
      expect(requests, ['a']);
      final checked = expectOption(checked: true, interactive: true);
      tester.semantics.tap(find.semantics.byPredicate((node) => node.id == checked.id));
      await tester.pumpAndSettle();
      expect(requests, ['a', null]);
      rebuild(() {
        selected = 'a';
        enabled = false;
      });
      await tester.pumpAndSettle();
      expectOption(checked: true, interactive: false);
      semantics.dispose();
    });

    testWidgets('visible child labels radio when semanticLabel is omitted', (tester) async {
      final handle = tester.ensureSemantics();
      final reg = _FakeRegistry<String>('a');

      await tester.pumpWidget(
        buildTestApp(PureRadio<String>(value: 'a', groupRegistry: reg, child: const Text('Visible A'))),
      );

      expect(_findRadioNode(tester).getSemanticsData().label, 'Visible A');

      handle.dispose();
    });
  });

  group('PureRadioGroup', () {
    Widget buildGroup({
      required String? groupValue,
      ValueChanged<String?>? onChanged,
      bool enabled = true,
      String? semanticLabel,
    }) => buildTestApp(
      PureRadioGroup<String>(
        groupValue: groupValue,
        onChanged: onChanged,
        enabled: enabled,
        semanticLabel: semanticLabel,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PureRadio<String>(value: 'a', child: SizedBox.square(dimension: 20)),
            PureRadio<String>(value: 'b', child: SizedBox.square(dimension: 20)),
          ],
        ),
      ),
    );

    testWidgets('tap selects through the group onChanged', (tester) async {
      String? selected = 'a';
      await tester.pumpWidget(buildGroup(groupValue: selected, onChanged: (v) => selected = v));

      await tester.tap(find.byType(PureRadio<String>).last);
      await tester.pump();

      expect(selected, 'b');
    });

    testWidgets('null onChanged disables the whole group', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildGroup(groupValue: 'a'));

      await tester.tap(find.byType(PureRadio<String>).last, warnIfMissed: false);
      await tester.pump();

      final radios = collectSemanticsNodes(
        tester.getSemantics(find.byType(Scaffold)),
        (n) => n.getSemanticsData().flagsCollection.isInMutuallyExclusiveGroup,
      );
      expect(radios, hasLength(2));
      for (final node in radios) {
        expect(node.getSemanticsData().flagsCollection.isEnabled, Tristate.isFalse);
      }

      handle.dispose();
    });

    testWidgets('enabled: false disables radios that are enabled themselves', (tester) async {
      String? selected = 'a';
      await tester.pumpWidget(buildGroup(groupValue: selected, onChanged: (v) => selected = v, enabled: false));

      await tester.tap(find.byType(PureRadio<String>).last, warnIfMissed: false);
      await tester.pump();

      expect(selected, 'a');
    });

    testWidgets('semanticLabel labels the group without a second role node', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildGroup(groupValue: 'a', onChanged: (_) {}, semanticLabel: 'Shipping speed'));

      final root = tester.getSemantics(find.byType(Scaffold));
      // Flutter's RadioGroup publishes the single radioGroup role node.
      // The label must not add a second one.
      final roleNodes = collectSemanticsNodes(root, (n) => n.getSemanticsData().role == SemanticsRole.radioGroup);
      expect(roleNodes, hasLength(1));

      final labeled = collectSemanticsNodes(root, (n) => n.getSemanticsData().label == 'Shipping speed');
      expect(labeled, hasLength(1));

      // Pin the deliberate structure: the label is a plain container
      // (no role) with Flutter's role node inside it — not a second
      // role node and not an unrelated sibling.
      final labeledNode = labeled.single;
      expect(labeledNode.getSemanticsData().role, isNot(SemanticsRole.radioGroup));
      SemanticsNode? ancestor = roleNodes.single.parent;
      while (ancestor != null && ancestor != labeledNode) {
        ancestor = ancestor.parent;
      }
      expect(ancestor, same(labeledNode), reason: "Flutter's role node must sit inside the labeled container");

      handle.dispose();
    });

    testWidgets('giving the group and its option labels preserves a focused option', (tester) async {
      final semantics = tester.ensureSemantics();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final focusChanges = <bool>[];
      String? groupLabel;
      String? optionLabel;
      late StateSetter rebuild;
      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return PureRadioGroup<String>(
                groupValue: 'a',
                onChanged: (_) {},
                semanticLabel: groupLabel,
                child: PureRadio<String>(
                  value: 'a',
                  focusNode: focusNode,
                  onFocusChanged: focusChanges.add,
                  semanticLabel: optionLabel,
                  child: const Text('Visible A'),
                ),
              );
            },
          ),
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
      expect(focusChanges, [true]);

      rebuild(() => optionLabel = 'Option A');
      await tester.pumpAndSettle();
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(_findRadioNode(tester).getSemanticsData().label, 'Option A');

      rebuild(() => groupLabel = 'Shipping speed');
      await tester.pumpAndSettle();
      expect(focusNode.hasPrimaryFocus, isTrue);
      expect(focusChanges, [true]);
      expect(find.semantics.byLabel('Shipping speed'), findsOne);
      expect(_findRadioNode(tester).getSemanticsData().label, 'Option A');
      semantics.dispose();
    });

    testWidgets('excluding an option leaves no empty semantics node in the group', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          buildTestApp(
            PureRadioGroup<String>(
              groupValue: 'a',
              onChanged: (_) {},
              child: const PureRadio<String>(value: 'a', excludeSemantics: true, child: Text('Visible A')),
            ),
          ),
        );

        final group = collectSemanticsNodes(
          tester.getSemantics(find.byType(Scaffold)),
          (node) => node.getSemanticsData().role == SemanticsRole.radioGroup,
        ).single;
        expect(group.childrenCount, 0);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('without semanticLabel only Flutter\'s role node exists', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildGroup(groupValue: 'a', onChanged: (_) {}));

      final groups = collectSemanticsNodes(
        tester.getSemantics(find.byType(Scaffold)),
        (n) => n.getSemanticsData().role == SemanticsRole.radioGroup,
      );
      expect(groups, hasLength(1));
      expect(groups.single.getSemanticsData().label, isEmpty);

      handle.dispose();
    });

    testWidgets('nested groups of different types keep enabled state aligned', (tester) async {
      int? selectedInner = 1;
      await tester.pumpWidget(
        buildTestApp(
          PureRadioGroup<String>(
            groupValue: 'a',
            child: PureRadioGroup<int>(
              groupValue: selectedInner,
              onChanged: (v) => selectedInner = v,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PureRadio<int>(value: 1, child: SizedBox.square(dimension: 20)),
                  PureRadio<int>(value: 2, child: SizedBox.square(dimension: 20)),
                ],
              ),
            ),
          ),
        ),
      );

      // The int radios belong to the enabled inner group; the disabled
      // outer String group must not leak its state onto them.
      await tester.tap(find.byType(PureRadio<int>).last);
      await tester.pump();

      expect(selectedInner, 2);
    });

    testWidgets('radio skips a mismatched-type group to read its own group enabled '
        'state', (tester) async {
      int? selectedOuter = 1;
      await tester.pumpWidget(
        buildTestApp(
          PureRadioGroup<int>(
            groupValue: selectedOuter,
            enabled: false, // the radio's real group is disabled
            onChanged: (v) => selectedOuter = v,
            child: PureRadioGroup<String>(
              groupValue: 'a',
              onChanged: (_) {}, // enabled, but the wrong value type
              child: const PureRadio<int>(value: 2, child: SizedBox.square(dimension: 20)),
            ),
          ),
        ),
      );

      // An untyped nearest-scope lookup would read the nearer, enabled
      // String group and let the tap through; the typed lookup must
      // bind to the outer, disabled int group instead.
      await tester.tap(find.byType(PureRadio<int>), warnIfMissed: false);
      await tester.pump();

      expect(selectedOuter, 1);
    });
  });
}
