// Ported from naked_ui; style lints relaxed to keep the upstream diff minimal.
// ignore_for_file: cascade_invocations

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/state_mixins.dart';

class TestWidgetWithFocusMixin extends StatefulWidget {
  const TestWidgetWithFocusMixin({super.key, this.focusNode, this.onFocusChanged, this.debugLabel});

  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChanged;
  final String? debugLabel;

  @override
  State<TestWidgetWithFocusMixin> createState() => _TestWidgetWithFocusMixinState();
}

class _TestWidgetWithFocusMixinState extends State<TestWidgetWithFocusMixin>
    with FocusNodeMixin<TestWidgetWithFocusMixin> {
  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  @override
  ValueChanged<bool>? get onFocusChanged => widget.onFocusChanged;

  @override
  String get focusNodeDebugLabel => widget.debugLabel ?? 'TestWidget (internal)';

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: effectiveFocusNode,
    child: Container(width: 100, height: 100, color: effectiveFocusNode.hasFocus ? Colors.blue : Colors.grey),
  );
}

void main() {
  group('FocusNodeMixin', () {
    group('Internal focus node management', () {
      testWidgets('creates internal focus node when none provided', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithFocusMixin(debugLabel: 'TestWidget')));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        final effectiveNode = state.effectiveFocusNode;

        expect(effectiveNode, isNotNull);
        expect(effectiveNode.debugLabel, contains('TestWidget'));
      });

      testWidgets('uses provided external focus node', (tester) async {
        final externalNode = FocusNode(debugLabel: 'External');

        await tester.pumpWidget(MaterialApp(home: TestWidgetWithFocusMixin(focusNode: externalNode)));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        expect(state.effectiveFocusNode, equals(externalNode));

        externalNode.dispose();
      });

      testWidgets('disposes internal focus node on dispose', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithFocusMixin()));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        final internalNode = state.effectiveFocusNode;

        expect(internalNode.debugLabel, contains('TestWidget'));

        await tester.pumpWidget(const MaterialApp(home: SizedBox()));

        // A disposed ChangeNotifier rejects new listeners in debug mode.
        expect(() => internalNode.addListener(() {}), throwsFlutterError);
      });
    });

    group('Focus node swapping', () {
      testWidgets('an explicit request to the previous sibling wins without a detector', (tester) async {
        final sibling = FocusNode();
        final original = FocusNode();
        final replacement = FocusNode();
        addTearDown(sibling.dispose);
        addTearDown(original.dispose);
        addTearDown(replacement.dispose);
        Widget app(FocusNode node) => MaterialApp(
          home: Column(
            children: [
              Focus(focusNode: sibling, child: const SizedBox()),
              TestWidgetWithFocusMixin(focusNode: node),
            ],
          ),
        );
        await tester.pumpWidget(app(original));
        sibling.requestFocus();
        await tester.pump();
        original.requestFocus();
        await tester.pump();
        expect(original.hasPrimaryFocus, isTrue);
        WidgetsBinding.instance.addPostFrameCallback((_) => sibling.requestFocus());
        await tester.pumpWidget(app(replacement));
        await tester.pump();
        expect(sibling.hasPrimaryFocus, isTrue);
      });

      testWidgets('swaps from internal to external focus node', (tester) async {
        final externalNode = FocusNode(debugLabel: 'External');

        Widget buildWidget(FocusNode? node) => MaterialApp(home: TestWidgetWithFocusMixin(focusNode: node));

        // Start with internal node
        await tester.pumpWidget(buildWidget(null));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        final internalNode = state.effectiveFocusNode;

        internalNode.requestFocus();
        await tester.pump();

        // Swap to external node
        await tester.pumpWidget(buildWidget(externalNode));
        await tester.pump();

        expect(state.effectiveFocusNode, equals(externalNode));
        expect(state.effectiveFocusNode, isNot(equals(internalNode)));
        expect(externalNode.hasFocus, isTrue, reason: 'focus follows the swap');
        expect(() => internalNode.addListener(() {}), throwsFlutterError, reason: 'the internal node is disposed');

        externalNode.dispose();
      });

      testWidgets('swaps between different external focus nodes', (tester) async {
        final firstNode = FocusNode(debugLabel: 'First');
        final secondNode = FocusNode(debugLabel: 'Second');

        Widget buildWidget(FocusNode node) => MaterialApp(home: TestWidgetWithFocusMixin(focusNode: node));

        // Start with first node
        await tester.pumpWidget(buildWidget(firstNode));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        expect(state.effectiveFocusNode, equals(firstNode));

        // Swap to second node
        await tester.pumpWidget(buildWidget(secondNode));

        expect(state.effectiveFocusNode, equals(secondNode));
        expect(state.effectiveFocusNode, isNot(equals(firstNode)));

        firstNode.dispose();
        secondNode.dispose();
      });

      testWidgets('swaps from an external node to an internal node', (tester) async {
        final externalNode = FocusNode(debugLabel: 'External');

        Widget buildWidget(FocusNode? node) => MaterialApp(home: TestWidgetWithFocusMixin(focusNode: node));

        await tester.pumpWidget(buildWidget(externalNode));
        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));

        externalNode.requestFocus();
        await tester.pump();
        expect(externalNode.hasFocus, isTrue);

        await tester.pumpWidget(buildWidget(null));
        await tester.pump();

        expect(state.effectiveFocusNode, isNot(same(externalNode)));
        expect(state.effectiveFocusNode.hasFocus, isTrue);

        externalNode.dispose();
      });

      testWidgets('handles identical node updates without swapping', (tester) async {
        final externalNode = FocusNode(debugLabel: 'External');

        Widget buildWidget(FocusNode node, {String? extra}) =>
            MaterialApp(home: TestWidgetWithFocusMixin(focusNode: node));

        // Start with external node
        await tester.pumpWidget(buildWidget(externalNode));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        final originalNode = state.effectiveFocusNode;

        // Update widget with same node - should not trigger swap
        await tester.pumpWidget(buildWidget(externalNode, extra: 'changed'));

        expect(state.effectiveFocusNode, equals(originalNode));
        expect(state.effectiveFocusNode, equals(externalNode));

        externalNode.dispose();
      });
    });

    group('Focus callbacks', () {
      testWidgets('calls onFocusChanged when focus state changes', (tester) async {
        bool? lastFocusState;
        int callbackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: TestWidgetWithFocusMixin(
              onFocusChanged: (focused) {
                lastFocusState = focused;
                callbackCount++;
              },
            ),
          ),
        );

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));

        // Request focus
        state.requestEffectiveFocus();
        await tester.pump();

        expect(lastFocusState, isTrue);
        expect(callbackCount, equals(1));

        // Unfocus
        state.effectiveFocusNode.unfocus();
        await tester.pump();

        expect(lastFocusState, isFalse);
        expect(callbackCount, equals(2));
      });

      testWidgets('callback works with external focus node', (tester) async {
        final externalNode = FocusNode();
        bool? lastFocusState;

        await tester.pumpWidget(
          MaterialApp(
            home: TestWidgetWithFocusMixin(
              focusNode: externalNode,
              onFocusChanged: (focused) => lastFocusState = focused,
            ),
          ),
        );

        // Focus the external node
        externalNode.requestFocus();
        await tester.pump();

        expect(lastFocusState, isTrue);

        // Unfocus
        externalNode.unfocus();
        await tester.pump();

        expect(lastFocusState, isFalse);

        externalNode.dispose();
      });
    });

    group('Focus callback deduplication', () {
      testWidgets('does not repeat onFocusChanged for notifications without a focus change', (tester) async {
        final log = <bool>[];
        final first = FocusNode(debugLabel: 'first');
        final second = FocusNode(debugLabel: 'second');
        addTearDown(first.dispose);
        addTearDown(second.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: _DescendantsHost(onFocusChanged: log.add, first: first, second: second),
          ),
        );

        first.requestFocus();
        await tester.pump();
        second.requestFocus();
        await tester.pump();
        // A property change notifies the node's listeners without a focus change.
        tester.state<_DescendantsHostState>(find.byType(_DescendantsHost)).effectiveFocusNode.skipTraversal = true;
        await tester.pump();
        first.unfocus();
        second.unfocus();
        await tester.pump();

        expect(log, [true, false]);
      });
    });

    group('requestEffectiveFocus', () {
      testWidgets('requests focus on internal node', (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithFocusMixin()));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        expect(state.effectiveFocusNode.hasFocus, isFalse);

        state.requestEffectiveFocus();
        await tester.pump();

        expect(state.effectiveFocusNode.hasFocus, isTrue);
      });

      testWidgets('requests focus on external node', (tester) async {
        final externalNode = FocusNode();

        await tester.pumpWidget(MaterialApp(home: TestWidgetWithFocusMixin(focusNode: externalNode)));

        final state = tester.state<_TestWidgetWithFocusMixinState>(find.byType(TestWidgetWithFocusMixin));
        expect(externalNode.hasFocus, isFalse);

        state.requestEffectiveFocus();
        await tester.pump();

        expect(externalNode.hasFocus, isTrue);

        externalNode.dispose();
      });

      testWidgets('mounted check during focus preservation', (tester) async {
        final externalNode = FocusNode();

        await tester.pumpWidget(MaterialApp(home: TestWidgetWithFocusMixin(focusNode: externalNode)));

        // Request focus first
        externalNode.requestFocus();
        await tester.pump();

        // Swap to an internal node and unmount in the same frame, so the
        // post-frame refocus finds the state unmounted.
        await tester.pumpWidget(const MaterialApp(home: TestWidgetWithFocusMixin()), phase: EnginePhase.build);
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        await tester.pump();

        expect(tester.takeException(), isNull);

        externalNode.dispose();
      });
    });
  });
}

class _DescendantsHost extends StatefulWidget {
  const _DescendantsHost({required this.onFocusChanged, required this.first, required this.second});

  final ValueChanged<bool> onFocusChanged;
  final FocusNode first;
  final FocusNode second;

  @override
  State<_DescendantsHost> createState() => _DescendantsHostState();
}

class _DescendantsHostState extends State<_DescendantsHost> with FocusNodeMixin<_DescendantsHost> {
  @override
  FocusNode? get widgetProvidedNode => null;

  @override
  ValueChanged<bool>? get onFocusChanged => widget.onFocusChanged;

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: effectiveFocusNode,
    child: Column(
      children: [
        Focus(focusNode: widget.first, child: const SizedBox(width: 10, height: 10)),
        Focus(focusNode: widget.second, child: const SizedBox(width: 10, height: 10)),
      ],
    ),
  );
}
