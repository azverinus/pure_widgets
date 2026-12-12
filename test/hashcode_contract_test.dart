import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

typedef _StateFactory = PureState Function(Set<WidgetState> states);

class _ContractCase {
  const _ContractCase({required this.description, required this.orderedStates, required this.create});

  final String description;
  final List<WidgetState> orderedStates;
  final _StateFactory create;
}

PureSliderState _sliderState(Set<WidgetState> states, {int? divisions, List<double>? values}) => PureSliderState(
  states: states,
  values: values ?? [25, 75],
  min: 0,
  max: 100,
  step: 1,
  divisions: divisions,
  minSpacing: 0,
  orientation: Axis.horizontal,
  inverted: false,
  textDirection: TextDirection.ltr,
  isDragging: false,
);

/// Verifies the hashCode/equals contract for every exported state type: equal
/// snapshots built from differently ordered sets have equal hash codes.
///
/// Each widget ticket adds its state type to [cases].
void main() {
  group('hashCode/equals contract verification', () {
    void expectHashCodeContract({required _StateFactory create, required List<WidgetState> orderedStates}) {
      final state1 = create({...orderedStates});
      final state2 = create({...orderedStates.reversed});

      expect(state1 == state2, isTrue);
      expect(state1.hashCode, equals(state2.hashCode));
    }

    final cases = <_ContractCase>[
      const _ContractCase(
        description: 'PureSliderState',
        orderedStates: [WidgetState.pressed, WidgetState.focused],
        create: _sliderState,
      ),
      _ContractCase(
        description: 'PureButtonState',
        orderedStates: [WidgetState.hovered, WidgetState.focused],
        create: (states) => PureButtonState(states: states),
      ),
      _ContractCase(
        description: 'PureCheckboxState',
        orderedStates: [WidgetState.focused, WidgetState.hovered],
        create: (states) => PureCheckboxState(states: states, isChecked: true, tristate: false),
      ),
      _ContractCase(
        description: 'PureRadioState',
        orderedStates: [WidgetState.selected, WidgetState.hovered],
        create: (states) => PureRadioState<String>(states: states, value: 'a'),
      ),
      _ContractCase(
        description: 'PureTextFieldState',
        orderedStates: [WidgetState.focused, WidgetState.error],
        create: (states) => PureTextFieldState(states: states, text: 'seed', hasText: true, isReadOnly: false),
      ),
      _ContractCase(
        description: 'PurePinFieldState',
        orderedStates: [WidgetState.focused, WidgetState.error],
        create: (states) => PurePinFieldState(
          states: states,
          value: '12',
          length: 4,
          filledLength: 2,
          activeIndex: null,
          status: PurePinFieldStatus.error,
          isComplete: false,
          isReadOnly: false,
          obscureValue: false,
          errorAnimationValue: 0.5,
          successAnimationValue: 0,
        ),
      ),
      _ContractCase(
        description: 'PurePinFieldSlotState',
        orderedStates: [WidgetState.focused, WidgetState.hovered],
        create: (states) => PurePinFieldSlotState(
          states: states,
          index: 2,
          character: null,
          isFilled: false,
          isActive: true,
          status: PurePinFieldStatus.idle,
          obscureValue: false,
        ),
      ),
      _ContractCase(
        description: 'PurePopoverState',
        orderedStates: [WidgetState.hovered, WidgetState.pressed],
        create: (states) => PurePopoverState(states: states, isOpen: true),
      ),
      _ContractCase(
        description: 'PureMenuState',
        orderedStates: [WidgetState.hovered, WidgetState.selected],
        create: (states) => PureMenuState(states: states, isOpen: false),
      ),
      _ContractCase(
        description: 'PureMenuItemState',
        orderedStates: [WidgetState.hovered, WidgetState.selected],
        create: (states) => PureMenuItemState<String>(states: states, value: 'item1'),
      ),
      _ContractCase(
        description: 'PureSelectState',
        orderedStates: [WidgetState.focused, WidgetState.hovered],
        create: (states) => PureSelectState<String>(states: states, isOpen: true, value: 'selected'),
      ),
      _ContractCase(
        description: 'PureSelectOptionState',
        orderedStates: [WidgetState.selected, WidgetState.hovered],
        create: (states) => PureSelectOptionState<String>(states: states, value: 'opt1'),
      ),
      _ContractCase(
        description: 'PureAccordionGroupState',
        orderedStates: [WidgetState.focused, WidgetState.hovered],
        create: (states) => PureAccordionGroupState(states: states, expandedCount: 1, minExpanded: 0, maxExpanded: 1),
      ),
      _ContractCase(
        description: 'PureAccordionItemState',
        orderedStates: [WidgetState.focused, WidgetState.pressed],
        create: (states) => PureAccordionItemState<String>(
          states: states,
          value: 'section',
          isExpanded: false,
          canCollapse: false,
          canExpand: true,
        ),
      ),
      _ContractCase(
        description: 'PureDisclosureState',
        orderedStates: [WidgetState.selected, WidgetState.hovered],
        create: (states) => PureDisclosureState(states: states, isExpanded: true),
      ),
    ];

    for (final c in cases) {
      test('${c.description} honors contract', () {
        expectHashCodeContract(create: c.create, orderedStates: c.orderedStates);
      });
    }

    test('accordion snapshots distinguish expansion and constraint data', () {
      PureAccordionGroupState group({int count = 1, int min = 0, int? max = 2}) =>
          PureAccordionGroupState(states: const {}, expandedCount: count, minExpanded: min, maxExpanded: max);
      final groupState = group();
      expect(groupState, isNot(group(count: 2)));
      expect(groupState, isNot(group(min: 1)));
      expect(groupState, isNot(group(max: null)));

      PureAccordionItemState<String> item({
        String value = 'section',
        bool isExpanded = true,
        bool canCollapse = true,
        bool canExpand = false,
      }) => PureAccordionItemState<String>(
        states: const {},
        value: value,
        isExpanded: isExpanded,
        canCollapse: canCollapse,
        canExpand: canExpand,
      );
      final itemState = item();
      expect(itemState, isNot(item(value: 'other')));
      expect(itemState, isNot(item(isExpanded: false)));
      expect(itemState, isNot(item(canCollapse: false)));
      expect(itemState, isNot(item(canExpand: true)));
    });

    test('disclosure snapshots distinguish expansion', () {
      final expanded = PureDisclosureState(states: const {}, isExpanded: true);
      expect(expanded, isNot(PureDisclosureState(states: const {}, isExpanded: false)));
    });

    test('PureSliderState equality distinguishes divisions and thumb values', () {
      final state = _sliderState({}, divisions: 100);
      expect(state, isNot(_sliderState({})));
      expect(state, isNot(_sliderState({}, divisions: 100, values: [25, 76])));
    });

    test('Different states have different equality', () {
      final state1 = PureButtonState(states: const {WidgetState.hovered});
      final state2 = PureButtonState(states: const {WidgetState.focused});

      expect(state1 == state2, isFalse);
    });

    test('PureRadioState equality and props include the radio value', () {
      final selectedA = PureRadioState<String>(states: const {WidgetState.selected}, value: 'a');
      final selectedB = PureRadioState<String>(states: const {WidgetState.selected}, value: 'b');
      expect(selectedA, isNot(selectedB));
      expect(selectedA.props.last, 'a');
    });

    test('PureTextFieldState props distinguish all text-field properties', () {
      PureTextFieldState snapshot({String text = 'seed', bool hasText = true, bool isReadOnly = false}) =>
          PureTextFieldState(states: const {WidgetState.focused}, text: text, hasText: hasText, isReadOnly: isReadOnly);

      final state = snapshot();
      expect(state.props, [
        const {WidgetState.focused},
        'seed',
        true,
        false,
      ]);
      expect(state, isNot(snapshot(text: 'other')));
      expect(state, isNot(snapshot(hasText: false)));
      expect(state, isNot(snapshot(isReadOnly: true)));
    });

    test('PurePopoverState equality includes isOpen', () {
      final open = PurePopoverState(states: const {WidgetState.hovered}, isOpen: true);
      final closed = PurePopoverState(states: const {WidgetState.hovered}, isOpen: false);

      expect(open == closed, isFalse);
      expect(open, PurePopoverState(states: const {WidgetState.hovered}, isOpen: true));
    });

    test('PureMenuState equality includes isOpen, PureMenuItemState its value', () {
      expect(
        PureMenuState(states: const {WidgetState.hovered}, isOpen: true) ==
            PureMenuState(states: const {WidgetState.hovered}, isOpen: false),
        isFalse,
      );
      expect(
        PureMenuItemState<String>(states: const {}, value: 'a') ==
            PureMenuItemState<String>(states: const {}, value: 'b'),
        isFalse,
      );
      expect(
        PureMenuItemState<String>(states: const {}, value: 'a'),
        PureMenuItemState<String>(states: const {}, value: 'a'),
      );
    });
  });
}
