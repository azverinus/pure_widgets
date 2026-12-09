// Ported from naked_ui (NakedEquatable is a test-local mixin over the same
// helpers here). Instances stay non-const on purpose: canonicalised
// const instances are identical, which would hide the equality under test.
// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/state/pure_state.dart';
import 'package:pure_widgets/src/utils/equality.dart';

/// The value-equality shape `PureState` uses, for plain test classes.
mixin _Equatable {
  List<Object?> get props;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _Equatable && runtimeType == other.runtimeType && propsEquals(props, other.props);

  @override
  int get hashCode => propsHash(runtimeType, props);
}

class _Point with _Equatable {
  const _Point(this.x, this.y);

  final int x;
  final int y;

  @override
  List<Object?> get props => [x, y];
}

class _OtherPoint with _Equatable {
  const _OtherPoint(this.x, this.y);

  final int x;
  final int y;

  @override
  List<Object?> get props => [x, y];
}

class _Collections with _Equatable {
  const _Collections(this.list, this.set, this.map);

  final List<int> list;
  final Set<String> set;
  final Map<String, int> map;

  @override
  List<Object?> get props => [list, set, map];
}

class _NestedCollection with _Equatable {
  const _NestedCollection(this.value);

  final Object? value;

  @override
  List<Object?> get props => [value];
}

class _TestState extends PureState {
  _TestState({required super.states, required this.label});

  final String label;

  @override
  List<Object?> get props => [...super.props, label];
}

void main() {
  group('props equality', () {
    test('compares by props', () {
      expect(const _Point(1, 2), const _Point(1, 2));
      expect(const _Point(1, 2).hashCode, const _Point(1, 2).hashCode);
      expect(const _Point(1, 2), isNot(const _Point(2, 1)));
    });

    test('different runtime types are never equal', () {
      expect(const _Point(1, 2), isNot(const _OtherPoint(1, 2)));
    });

    test('compares collections deeply', () {
      final a = _Collections(const [1, 2], const {'a'}, const {'k': 1});

      expect(a, _Collections(const [1, 2], const {'a'}, const {'k': 1}));
      expect(a.hashCode, _Collections(const [1, 2], const {'a'}, const {'k': 1}).hashCode);
      expect(a, isNot(_Collections(const [2, 1], const {'a'}, const {'k': 1})));
      expect(a, isNot(_Collections(const [1, 2], const {'b'}, const {'k': 1})));
      expect(a, isNot(_Collections(const [1, 2], const {'a'}, const {'k': 2})));
    });

    test('sets compare without regard to order', () {
      final a = _Collections(const [], {'a', 'b'}, const {});
      final b = _Collections(const [], {'b', 'a'}, const {});

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('nested maps hash equal regardless of entry order', () {
      final a = _NestedCollection({
        'list': [
          1,
          {
            'value': [2, 3],
          },
        ],
        'other': {'a': 4},
      });
      final b = _NestedCollection({
        'other': {'a': 4},
        'list': [
          1,
          {
            'value': [2, 3],
          },
        ],
      });

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect({a}.contains(b), isTrue);
    });

    test('nested sets compare and hash without regard to order', () {
      final a = _NestedCollection({
        <int>[1, 2],
        <int>[3, 4],
      });
      final b = _NestedCollection({
        <int>[3, 4],
        <int>[1, 2],
      });

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect({a}.contains(b), isTrue);
    });

    test('ordered lists use order-sensitive hashes', () {
      final a = _NestedCollection([1, 2]);
      final b = _NestedCollection([2, 1]);

      expect(a, isNot(b));
      expect(a.hashCode, isNot(b.hashCode));
    });
  });

  group('PureState', () {
    test('derives equality from states plus subclass props', () {
      final a = _TestState(states: {WidgetState.hovered, WidgetState.focused}, label: 'a');
      final b = _TestState(states: {WidgetState.focused, WidgetState.hovered}, label: 'a');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(_TestState(states: {WidgetState.hovered}, label: 'a')));
      expect(a, isNot(_TestState(states: {WidgetState.hovered, WidgetState.focused}, label: 'b')));
    });
  });
}
