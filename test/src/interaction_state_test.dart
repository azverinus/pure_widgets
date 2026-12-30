import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

class _Id {
  _Id(this.key);
  final int key;

  @override
  bool operator ==(Object other) => other is _Id && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

void main() {
  final snapshots = <String, PureState Function(Object)>{
    'Select': (id) => PureSelectState(states: const {}, isOpen: false, value: id),
    'Select option': (id) => PureSelectOptionState(states: const {}, value: id),
    'Menu item': (id) => PureMenuItemState(states: const {}, value: id),
    'Radio': (id) => PureRadioState(states: const {}, value: id),
    'Toggle option': (id) => PureToggleOptionState(states: const {}, value: id),
    'Accordion item': (id) =>
        PureAccordionItemState(states: const {}, value: id, isExpanded: false, canCollapse: false, canExpand: true),
  };
  for (final MapEntry(key: name, value: snapshot) in snapshots.entries) {
    test('$name uses ID equality and stable hashes, not collection contents', () {
      final list = [1];
      final retained = snapshot(list);
      final hash = retained.hashCode;
      expect(retained, isNot(snapshot([1])));
      list.add(2);
      expect(retained.hashCode, hash);
      expect(retained, snapshot(list));
      final first = snapshot(_Id(1));
      final equal = snapshot(_Id(1));
      expect(first, equal);
      expect(first.hashCode, equal.hashCode);
      expect(first, isNot(snapshot(_Id(2))));
    });
  }

  testWidgets('a nested flag reader rebinds when moved and detaches on unmount', (tester) async {
    final seen = <Set<WidgetState>>[];
    final icon = Builder(
      key: GlobalKey(),
      builder: (context) => ValueListenableBuilder(
        valueListenable: PureButtonState.flagsOf(context),
        builder: (_, flags, _) {
          seen.add(flags);
          return const SizedBox();
        },
      ),
    );
    Widget tree(int index, Set<WidgetState> left, Set<WidgetState> right) => Column(
      children: [
        for (final (i, states) in [left, right].indexed)
          PureStateScope(
            value: PureButtonState(states: states),
            child: i == index ? icon : const SizedBox(),
          ),
      ],
    );
    await tester.pumpWidget(tree(0, {}, {WidgetState.disabled}));
    expect(seen.last, isEmpty);
    await tester.pumpWidget(tree(1, {}, {WidgetState.disabled}));
    expect(seen.last, {WidgetState.disabled});
    final count = seen.length;
    await tester.pumpWidget(tree(1, {WidgetState.hovered}, {WidgetState.disabled}));
    expect(seen, hasLength(count));
    await tester.pumpWidget(tree(1, {}, {}));
    expect(seen.last, isEmpty);
    await tester.pumpWidget(tree(-1, {}, {}));
    final detached = seen.length;
    await tester.pumpWidget(tree(-1, {}, {WidgetState.pressed}));
    expect(seen, hasLength(detached));
  });

  testWidgets('a snapshot reader moves between options that rebuild independently', (tester) async {
    final selected = ValueNotifier(0);
    addTearDown(selected.dispose);
    final seen = <int>[];
    final indicator = Builder(
      key: GlobalKey(),
      builder: (context) {
        final state = PureToggleOptionState.of<int>(context);
        expect(state.isSelected, isTrue);
        seen.add(state.value);
        return const SizedBox.square(dimension: 8);
      },
    );
    final options = Column(
      children: [
        for (var value = 0; value < 4; value++)
          PureToggleOption<int>(
            value: value,
            builder: (_, state, _) => state.isSelected ? indicator : const SizedBox.square(dimension: 8),
          ),
      ],
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder(
          valueListenable: selected,
          builder: (_, value, _) => PureToggleGroup<int>(selectedValue: value, onChanged: (_) {}, child: options),
        ),
      ),
    );
    // Dependents rebuild in no fixed order, so cover moves in both directions.
    for (final value in [3, 1, 2, 0, 2, 1, 3, 0]) {
      selected.value = value;
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(seen.last, value);
    }
  });

  testWidgets('Select matches options by Dart equality and proposes the exact tapped ID', (tester) async {
    final first = [1];
    final second = [1];
    final ids = <Object>[first, second, _Id(1)];
    final selected = <Object, bool>{};
    Object? proposal;
    Widget select(Object id) => WidgetsApp(
      color: const Color(0xff000000),
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      home: Center(
        child: PureSelect<Object>(
          value: id,
          onChanged: (value) => proposal = value,
          closeOnSelect: false,
          overlayBuilder: (_, info) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final option in ids)
                  PureSelectOption<Object>(
                    value: option,
                    builder: (_, state, _) {
                      selected[option] = state.isSelected;
                      return SizedBox.square(
                        key: ValueKey(option),
                        dimension: 40,
                        child: const ColoredBox(color: Color(0xff000000)),
                      );
                    },
                  ),
              ],
            ),
          ),
          child: const SizedBox.square(
            key: Key('trigger'),
            dimension: 40,
            child: ColoredBox(color: Color(0xff000000)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(select(first));
    await tester.tap(find.byKey(const Key('trigger')));
    await tester.pumpAndSettle();
    expect(selected[first], isTrue);
    expect(selected[second], isFalse);
    await tester.tap(find.byKey(ValueKey<Object>(second)));
    await tester.pumpAndSettle();
    expect(proposal, same(second));
    await tester.pumpWidget(select(_Id(1)));
    await tester.pumpAndSettle();
    expect(selected[first], isFalse);
    expect(selected[_Id(1)], isTrue);
  });

  testWidgets('Select rebuilds a dependent for a new ID, not an equal ID', (tester) async {
    final seen = <Object?>[];
    final reader = Builder(
      builder: (context) {
        seen.add(PureSelectState.of<Object>(context).value);
        return const SizedBox.square(dimension: 40);
      },
    );
    Widget select(Object id) => WidgetsApp(
      color: const Color(0xff000000),
      home: PureSelect<Object>(
        value: id,
        onChanged: (_) {},
        child: reader,
        overlayBuilder: (_, info) => const SizedBox(),
      ),
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    );
    final first = [1];
    final second = [1];
    await tester.pumpWidget(select(first));
    expect(seen.last, same(first));
    await tester.pumpWidget(select(second));
    expect(seen.last, same(second));
    await tester.pumpWidget(select(_Id(1)));
    final builds = seen.length;
    await tester.pumpWidget(select(_Id(1)));
    expect(seen, hasLength(builds));
  });

  testWidgets('a renderer cannot enable a disabled button through its flags', (tester) async {
    late ValueListenable<Set<WidgetState>> flags;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PureButton(
          enabled: false,
          onPressed: () => fail('disabled'),
          builder: (context, state, child) {
            flags = PureButtonState.flagsOf(context);
            expect(PureButtonState.of(context), same(state));
            return const SizedBox.square(dimension: 40);
          },
        ),
      ),
    );
    expect(flags, isNot(isA<ChangeNotifier>()));
    expect(() => flags.value.remove(WidgetState.disabled), throwsUnsupportedError);
    expect(flags.value, contains(WidgetState.disabled));
  });
}
