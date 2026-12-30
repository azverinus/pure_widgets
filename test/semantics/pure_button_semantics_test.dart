import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

import 'semantics_test_utils.dart';

void main() {
  Widget buildTestApp(Widget child) => MaterialApp(
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: Scaffold(body: Center(child: child)),
  );

  group('PureButton Semantics', () {
    testWidgets('a styled card keeps its child and releases before its single action', (tester) async {
      const card = Column(mainAxisSize: MainAxisSize.min, children: [Text('Invoice'), Text('April')]);
      final events = <String>[];
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            onPressChanged: (pressed) => events.add('pressed: $pressed'),
            onPressed: () => events.add('open'),
            builder: (context, state, child) {
              expect(child, same(card));
              return Opacity(opacity: state.isPressed ? 0.5 : 1, child: child);
            },
            child: card,
          ),
        ),
      );
      expect(find.byWidget(card), findsOneWidget);
      final root = tester.getSemantics(find.byType(Scaffold));
      final actions = collectSemanticsNodes(root, (node) => node.getSemanticsData().hasAction(SemanticsAction.tap));
      expect(actions.single.getSemanticsData().flagsCollection.isButton, isTrue);
      await tester.tap(find.text('April'));
      await tester.pump();
      expect(events, ['pressed: true', 'pressed: false', 'open']);
    });

    testWidgets('a builder-only icon exposes its label and action without a placeholder child', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            semanticLabel: 'Save invoice',
            onPressed: () => calls++,
            builder: (context, state, child) {
              expect(child, isNull);
              return const Icon(Icons.save);
            },
          ),
        ),
      );
      final button = find.semantics.byLabel('Save invoice');
      expect(button.evaluate().single, isSemantics(isButton: true, hasTapAction: true));
      tester.semantics.tap(button);
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('parity with MaterialButton (enabled)', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(ElevatedButton(onPressed: () {}, child: const Text('Click me'))),
        naked: buildTestApp(PureButton(onPressed: () {}, child: const Text('Click me'))),
        control: ControlType.button,
      );
      handle.dispose();
    });

    testWidgets('parity with MaterialButton when focused', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNodeMaterial = FocusNode();
      final focusNodeNaked = FocusNode();

      // Material focused
      await tester.pumpWidget(
        buildTestApp(ElevatedButton(onPressed: () {}, focusNode: focusNodeMaterial, child: const Text('Click me'))),
      );
      focusNodeMaterial.requestFocus();
      await tester.pump();
      final materialFocused = summarizeMergedButtonFromRoot(tester);

      // Naked focused
      await tester.pumpWidget(
        buildTestApp(PureButton(onPressed: () {}, focusNode: focusNodeNaked, child: const Text('Click me'))),
      );
      focusNodeNaked.requestFocus();
      await tester.pump();
      final nakedFocused = summarizeMergedButtonFromRoot(tester);

      expect(nakedFocused, equals(materialFocused));

      focusNodeMaterial.dispose();
      focusNodeNaked.dispose();
      handle.dispose();
    });

    testWidgets('parity with MaterialButton when hovered', (tester) async {
      final handle = tester.ensureSemantics();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await tester.pump();

      // Material hovered
      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, child: const Text('Hover'))));
      await mouse.moveTo(tester.getCenter(find.byType(ElevatedButton)));
      await tester.pump();
      final materialHovered = summarizeMergedButtonFromRoot(tester);

      // Naked hovered
      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, child: const Text('Hover'))));
      await mouse.moveTo(tester.getCenter(find.byType(PureButton)));
      await tester.pump();
      final nakedHovered = summarizeMergedButtonFromRoot(tester);

      expect(nakedHovered, equals(materialHovered));

      await mouse.removePointer();
      handle.dispose();
    });

    testWidgets('parity with MaterialButton when pressed (pointer down)', (tester) async {
      final handle = tester.ensureSemantics();

      // Material press/release
      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, child: const Text('Press'))));
      final centerMat = tester.getCenter(find.byType(ElevatedButton));
      final gestureMat = await tester.startGesture(centerMat);
      await tester.pump();
      final materialPressed = summarizeMergedButtonFromRoot(tester);
      await gestureMat.up();
      await tester.pump();
      final materialReleased = summarizeMergedButtonFromRoot(tester);

      // Naked press/release
      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, child: const Text('Press'))));
      final centerN = tester.getCenter(find.byType(PureButton));
      final gestureN = await tester.startGesture(centerN);
      await tester.pump();
      final nakedPressed = summarizeMergedButtonFromRoot(tester);
      await gestureN.up();
      await tester.pump();
      final nakedReleased = summarizeMergedButtonFromRoot(tester);

      expect(nakedPressed, equals(materialPressed));
      expect(nakedReleased, equals(materialReleased));
      handle.dispose();
    });

    testWidgets('parity with MaterialButton during keyboard activation (Space/Enter)', (tester) async {
      final handle = tester.ensureSemantics();

      final focusNodeMaterial = FocusNode();
      final focusNodeNaked = FocusNode();

      // Space key
      bool materialActivatedSpace = false;
      await tester.pumpWidget(
        buildTestApp(
          ElevatedButton(
            onPressed: () {
              materialActivatedSpace = true;
            },
            focusNode: focusNodeMaterial,
            child: const Text('Key'),
          ),
        ),
      );
      focusNodeMaterial.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      final materialAfterSpace = summarizeMergedButtonFromRoot(tester);

      bool nakedActivatedSpace = false;
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            onPressed: () {
              nakedActivatedSpace = true;
            },
            focusNode: focusNodeNaked,
            child: const Text('Key'),
          ),
        ),
      );
      focusNodeNaked.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      final nakedAfterSpace = summarizeMergedButtonFromRoot(tester);

      expect(materialActivatedSpace, isTrue);
      expect(nakedActivatedSpace, isTrue);
      expect(nakedAfterSpace, equals(materialAfterSpace));

      // Enter key
      bool materialActivatedEnter = false;
      await tester.pumpWidget(
        buildTestApp(
          ElevatedButton(
            onPressed: () {
              materialActivatedEnter = true;
            },
            focusNode: focusNodeMaterial,
            child: const Text('Key'),
          ),
        ),
      );
      focusNodeMaterial.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final materialAfterEnter = summarizeMergedButtonFromRoot(tester);

      bool nakedActivatedEnter = false;
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            onPressed: () {
              nakedActivatedEnter = true;
            },
            focusNode: focusNodeNaked,
            child: const Text('Key'),
          ),
        ),
      );
      focusNodeNaked.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final nakedAfterEnter = summarizeMergedButtonFromRoot(tester);

      expect(materialActivatedEnter, isTrue);
      expect(nakedActivatedEnter, isTrue);
      expect(nakedAfterEnter, equals(materialAfterEnter));

      focusNodeMaterial.dispose();
      focusNodeNaked.dispose();
      handle.dispose();
    });

    testWidgets('parity includes longPress action when provided', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(ElevatedButton(onPressed: () {}, onLongPress: () {}, child: const Text('Hold'))),
        naked: buildTestApp(PureButton(onPressed: () {}, onLongPress: () {}, child: const Text('Hold'))),
        control: ControlType.button,
      );
      handle.dispose();
    });

    testWidgets('event callbacks: tap and longPress parity', (tester) async {
      final handle = tester.ensureSemantics();

      bool materialTapped = false;
      bool materialLongPressed = false;
      await tester.pumpWidget(
        buildTestApp(
          ElevatedButton(
            onPressed: () {
              materialTapped = true;
            },
            onLongPress: () {
              materialLongPressed = true;
            },
            child: const Text('Evt M'),
          ),
        ),
      );
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(materialTapped, isTrue);
      await tester.longPress(find.byType(ElevatedButton));
      await tester.pump();
      expect(materialLongPressed, isTrue);

      bool nakedTapped = false;
      bool nakedLongPressed = false;
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            onPressed: () {
              nakedTapped = true;
            },
            onLongPress: () {
              nakedLongPressed = true;
            },
            child: const Text('Evt N'),
          ),
        ),
      );
      await tester.tap(find.byType(PureButton));
      await tester.pump();
      expect(nakedTapped, isTrue);
      await tester.longPress(find.byType(PureButton));
      await tester.pump();
      expect(nakedLongPressed, isTrue);

      handle.dispose();
    });

    testWidgets('parity with MaterialButton (disabled)', (tester) async {
      final handle = tester.ensureSemantics();
      await expectSemanticsParity(
        tester: tester,
        material: buildTestApp(const ElevatedButton(onPressed: null, child: Text('Disabled'))),
        naked: buildTestApp(const PureButton(child: Text('Disabled'))),
        control: ControlType.button,
      );
      handle.dispose();
    });

    // Replaced by strict parity tests below

    testWidgets('no duplicate tap semantics', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        buildTestApp(PureButton(onPressed: () {}, semanticLabel: 'Test button', child: const Text('Click'))),
      );

      final node = tester.getSemantics(find.byType(PureButton));
      int tapActionCount = node.getSemanticsData().hasAction(SemanticsAction.tap) ? 1 : 0;
      bool visitor(SemanticsNode n) {
        if (n.getSemanticsData().hasAction(SemanticsAction.tap)) {
          tapActionCount++;
        }
        return true;
      }

      node.visitChildren(visitor);
      expect(tapActionCount, 1);

      handle.dispose();
    });
  });

  group('PureButton Strict Parity (no utils)', () {
    testWidgets('enabled strict parity vs Material', (tester) async {
      final handle = tester.ensureSemantics();

      // Pump Material and capture its exact semantics
      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, child: const Text('Strict'))));
      final materialNode = tester.getSemantics(find.bySemanticsLabel('Strict'));
      final strictMatcher = buildStrictMatcherFromSemanticsData(materialNode.getSemanticsData());

      // Sanity: Material matches its own semantics
      expect(materialNode, strictMatcher);

      // Now pump Naked and ensure it matches the same strict semantics
      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, child: const Text('Strict'))));
      // Find button-like semantics node by traversing from Scaffold
      final SemanticsNode root = tester.getSemantics(find.byType(Scaffold));
      SemanticsNode? nakedNode;
      bool visitor(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.flagsCollection.isButton || d.hasAction(SemanticsAction.tap)) {
          nakedNode = n;
          return true;
        }
        n.visitChildren(visitor);
        return true;
      }

      root.visitChildren(visitor);
      expect(nakedNode, isNotNull);
      expect(nakedNode, strictMatcher);

      handle.dispose();
    });

    testWidgets('focused strict parity vs Material', (tester) async {
      final handle = tester.ensureSemantics();
      final fm = FocusNode();
      final fn = FocusNode();

      await tester.pumpWidget(
        buildTestApp(ElevatedButton(onPressed: () {}, focusNode: fm, child: const Text('Focus'))),
      );
      fm.requestFocus();
      await tester.pump();
      final mNode = tester.getSemantics(find.bySemanticsLabel('Focus'));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());
      expect(mNode, strict);

      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, focusNode: fn, child: const Text('Focus'))));
      fn.requestFocus();
      await tester.pump();

      final SemanticsNode root = tester.getSemantics(find.byType(Scaffold));
      SemanticsNode? nNode;
      bool visit(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.flagsCollection.isButton || d.hasAction(SemanticsAction.tap)) {
          nNode = n;
          return true;
        }
        n.visitChildren(visit);
        return true;
      }

      root.visitChildren(visit);
      expect(nNode, isNotNull);
      expect(nNode, strict);

      fm.dispose();
      fn.dispose();
      handle.dispose();
    });

    testWidgets('hovered strict parity vs Material', (tester) async {
      final handle = tester.ensureSemantics();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await tester.pump();

      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, child: const Text('HoverMe'))));
      await mouse.moveTo(tester.getCenter(find.byType(ElevatedButton)));
      await tester.pump();
      final mNode = tester.getSemantics(find.bySemanticsLabel('HoverMe'));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());
      expect(mNode, strict);

      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, child: const Text('HoverMe'))));
      await mouse.moveTo(tester.getCenter(find.byType(PureButton)));
      await tester.pump();

      final SemanticsNode root = tester.getSemantics(find.byType(Scaffold));
      SemanticsNode? nNode;
      bool visit(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.flagsCollection.isButton || d.hasAction(SemanticsAction.tap)) {
          nNode = n;
          return true;
        }
        n.visitChildren(visit);
        return true;
      }

      root.visitChildren(visit);
      expect(nNode, isNotNull);
      expect(nNode, strict);

      await mouse.removePointer();
      handle.dispose();
    });

    testWidgets('pressed strict parity vs Material', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, child: const Text('PressMe'))));
      final centerM = tester.getCenter(find.byType(ElevatedButton));
      final gM = await tester.startGesture(centerM);
      await tester.pump();
      final mNode = tester.getSemantics(find.bySemanticsLabel('PressMe'));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());
      expect(mNode, strict);
      await gM.up();
      await tester.pump();

      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, child: const Text('PressMe'))));
      final centerN = tester.getCenter(find.byType(PureButton));
      final gN = await tester.startGesture(centerN);
      await tester.pump();
      final SemanticsNode root = tester.getSemantics(find.byType(Scaffold));
      SemanticsNode? nNode;
      bool visit(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.flagsCollection.isButton || d.hasAction(SemanticsAction.tap)) {
          nNode = n;
          return true;
        }
        n.visitChildren(visit);
        return true;
      }

      root.visitChildren(visit);
      expect(nNode, isNotNull);
      expect(nNode, strict);
      await gN.up();
      await tester.pump();

      handle.dispose();
    });

    testWidgets('keyboard activation strict parity (Space/Enter)', (tester) async {
      final handle = tester.ensureSemantics();
      final fm = FocusNode();
      final fn = FocusNode();

      // Space
      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, focusNode: fm, child: const Text('KeyT'))));
      fm.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      final mNode = tester.getSemantics(find.bySemanticsLabel('KeyT'));
      final strict = buildStrictMatcherFromSemanticsData(mNode.getSemanticsData());
      expect(mNode, strict);

      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, focusNode: fn, child: const Text('KeyT'))));
      fn.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();

      final SemanticsNode root = tester.getSemantics(find.byType(Scaffold));
      SemanticsNode? nNode;
      bool visit(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.flagsCollection.isButton || d.hasAction(SemanticsAction.tap)) {
          nNode = n;
          return true;
        }
        n.visitChildren(visit);
        return true;
      }

      root.visitChildren(visit);
      expect(nNode, isNotNull);
      expect(nNode, strict);

      // Enter
      await tester.pumpWidget(buildTestApp(ElevatedButton(onPressed: () {}, focusNode: fm, child: const Text('KeyT'))));
      fm.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final mNode2 = tester.getSemantics(find.bySemanticsLabel('KeyT'));
      final strict2 = buildStrictMatcherFromSemanticsData(mNode2.getSemanticsData());
      expect(mNode2, strict2);

      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, focusNode: fn, child: const Text('KeyT'))));
      fn.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      final SemanticsNode root2 = tester.getSemantics(find.byType(Scaffold));
      SemanticsNode? nNode2;
      bool visit2(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.flagsCollection.isButton || d.hasAction(SemanticsAction.tap)) {
          nNode2 = n;
          return true;
        }
        n.visitChildren(visit2);
        return true;
      }

      root2.visitChildren(visit2);
      expect(nNode2, isNotNull);
      expect(nNode2, strict2);

      fm.dispose();
      fn.dispose();
      handle.dispose();
    });

    testWidgets('semanticHint lives on the same button node', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            onPressed: () {},
            semanticLabel: 'Save',
            semanticHint: 'Saves the current document',
            child: const SizedBox.square(dimension: 24),
          ),
        ),
      );

      final root = tester.getSemantics(find.byType(Scaffold));
      final buttons = collectSemanticsNodes(root, (node) => node.getSemanticsData().flagsCollection.isButton);
      expect(buttons, hasLength(1));

      final data = buttons.single.getSemanticsData();
      expect(data.label, 'Save');
      expect(data.hint, 'Saves the current document');
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      handle.dispose();
    });
  });

  group('PureButton semantics node', () {
    testWidgets('owns button and focus semantics inside another control', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var taps = 0;

      try {
        await tester.pumpWidget(
          buildTestApp(
            Semantics(
              container: true,
              label: 'Search customers',
              textField: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 200, height: 40),
                  PureButton(
                    focusNode: focusNode,
                    semanticLabel: 'Clear search',
                    onPressed: () => taps++,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
          ),
        );

        final field = find.semantics.byLabel('Search customers');
        final button = find.semantics.byLabel('Clear search');
        expect(field, findsOne);
        expect(button, findsOne);
        final fieldNode = field.evaluate().single;
        final buttonNode = button.evaluate().single;
        expect(buttonNode.id, isNot(fieldNode.id));
        expect(
          fieldNode,
          isSemantics(
            label: 'Search customers',
            isTextField: true,
            isButton: false,
            hasTapAction: false,
            hasFocusAction: false,
          ),
        );
        expect(
          buttonNode,
          isSemantics(
            label: 'Clear search',
            isTextField: false,
            isButton: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
        expect(buttonNode.rect.size, tester.getSize(find.byType(PureButton)));

        tester.semantics.tap(button);
        expect(taps, 1);
        tester.semantics.performAction(button, SemanticsAction.focus);
        await tester.pump();
        expect(focusNode.hasPrimaryFocus, isTrue);
        expect(button.evaluate().single.id, buttonNode.id);
        expect(buttonNode.getSemanticsData().flagsCollection.isFocused, Tristate.isTrue);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('semanticLabel replaces visible child text while keeping focus semantics', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        buildTestApp(
          PureButton(onPressed: () {}, focusNode: focusNode, semanticLabel: 'Save document', child: const Text('Save')),
        ),
      );

      final root = tester.getSemantics(find.byType(Scaffold));
      final buttons = collectSemanticsNodes(root, (node) => node.getSemanticsData().flagsCollection.isButton);
      expect(buttons, hasLength(1));

      final data = buttons.single.getSemanticsData();
      expect(data.label, 'Save document');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.focus), isTrue);
      expect(data.flagsCollection.isFocused, Tristate.isFalse);

      focusNode.requestFocus();
      await tester.pump();
      expect(buttons.single.getSemanticsData().flagsCollection.isFocused, Tristate.isTrue);

      handle.dispose();
    });

    testWidgets('without semanticLabel the child text is the label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(buildTestApp(PureButton(onPressed: () {}, child: const Text('Save'))));

      final root = tester.getSemantics(find.byType(Scaffold));
      final buttons = collectSemanticsNodes(root, (node) => node.getSemanticsData().flagsCollection.isButton);
      expect(buttons, hasLength(1));
      expect(buttons.single.getSemanticsData().label, 'Save');

      handle.dispose();
    });

    testWidgets('a disabled button with callbacks offers no actions', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildTestApp(PureButton(enabled: false, onPressed: () {}, onLongPress: () {}, child: const Text('Disabled'))),
      );

      final node = find.semantics.byLabel('Disabled');
      expect(
        node.evaluate().single,
        isSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
          hasLongPressAction: false,
        ),
      );

      handle.dispose();
    });

    testWidgets('tooltip lands on the button node', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        buildTestApp(
          PureButton(
            onPressed: () {},
            tooltip: 'Deletes the file',
            semanticLabel: 'Delete',
            child: const SizedBox.square(dimension: 24),
          ),
        ),
      );

      expect(
        find.semantics.byLabel('Delete').evaluate().single,
        isSemantics(label: 'Delete', tooltip: 'Deletes the file', isButton: true, hasTapAction: true),
      );

      handle.dispose();
    });

    // The seam overlay triggers use: the trigger owns the node, the nested
    // PureButton contributes its role, actions and focus to it.
    Widget trigger({required Widget button, bool mergeEnabled = true}) => Semantics(
      container: true,
      expanded: true,
      child: MergePureButtonSemantics(enabled: mergeEnabled, child: button),
    );

    testWidgets('merges into an enclosing trigger node under MergePureButtonSemantics', (tester) async {
      final handle = tester.ensureSemantics();
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var taps = 0;

      try {
        await tester.pumpWidget(
          buildTestApp(
            trigger(
              button: PureButton(
                focusNode: focusNode,
                semanticLabel: 'Open menu',
                onPressed: () => taps++,
                child: const Text('Menu'),
              ),
            ),
          ),
        );

        final node = find.semantics.byLabel('Open menu');
        expect(node, findsOne);
        expect(
          node.evaluate().single,
          isSemantics(
            label: 'Open menu',
            isButton: true,
            hasExpandedState: true,
            isExpanded: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
        final root = tester.getSemantics(find.byType(Scaffold));
        expect(
          collectSemanticsNodes(root, (n) => n.getSemanticsData().flagsCollection.isButton),
          hasLength(1),
          reason: 'one node carries the trigger state and the button',
        );

        tester.semantics.tap(node);
        expect(taps, 1);
        tester.semantics.performAction(node, SemanticsAction.focus);
        await tester.pump();
        expect(focusNode.hasPrimaryFocus, isTrue);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('a disabled scope makes a nested button its own node again', (tester) async {
      final handle = tester.ensureSemantics();

      try {
        await tester.pumpWidget(
          buildTestApp(
            Semantics(
              container: true,
              label: 'Panel',
              child: MergePureButtonSemantics(
                child: MergePureButtonSemantics(
                  enabled: false,
                  child: PureButton(semanticLabel: 'Item', onPressed: () {}, child: const Text('Item')),
                ),
              ),
            ),
          ),
        );

        final panel = find.semantics.byLabel('Panel');
        final item = find.semantics.byLabel('Item');
        expect(panel, findsOne);
        expect(item, findsOne);
        expect(item.evaluate().single.id, isNot(panel.evaluate().single.id));
        expect(item.evaluate().single, isSemantics(isButton: true, hasTapAction: true, hasFocusAction: true));
        expect(panel.evaluate().single, isSemantics(isButton: false, hasTapAction: false));
      } finally {
        handle.dispose();
      }
    });

    testWidgets('the boundary follows the scope when it changes', (tester) async {
      final handle = tester.ensureSemantics();
      Widget build({required bool merge}) => buildTestApp(
        trigger(
          mergeEnabled: merge,
          button: PureButton(semanticLabel: 'Open', onPressed: () {}, child: const Text('Open')),
        ),
      );

      try {
        await tester.pumpWidget(build(merge: true));
        expect(find.semantics.byLabel('Open').evaluate().single, isSemantics(isButton: true, isExpanded: true));

        await tester.pumpWidget(build(merge: false));
        final button = find.semantics.byLabel('Open').evaluate().single;
        expect(button, isSemantics(isButton: true, hasExpandedState: false));

        final root = tester.getSemantics(find.byType(Scaffold));
        expect(
          collectSemanticsNodes(root, (n) => n.getSemanticsData().flagsCollection.isExpanded != Tristate.none),
          hasLength(1),
        );
      } finally {
        handle.dispose();
      }
    });
  });

  group('PureButton semanticLabel and nested controls', () {
    Widget chip({String? label}) => MaterialApp(
      home: Center(
        child: PureButton(
          // A fresh subtree per label, so no render object keeps an old node.
          key: ValueKey(label),
          onPressed: () {},
          semanticLabel: label,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Chip'),
              PureButton(onPressed: () {}, semanticLabel: 'Remove', child: const SizedBox(width: 20, height: 20)),
            ],
          ),
        ),
      ),
    );

    // Documented on semanticLabel: it replaces every descendant node.
    testWidgets('semanticLabel hides a nested control; without it the control is its own node', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(chip());
      expect(find.bySemanticsLabel('Remove'), findsOneWidget);

      await tester.pumpWidget(chip(label: 'Chip'));
      expect(find.bySemanticsLabel('Remove'), findsNothing);
      handle.dispose();
    });
  });
}
