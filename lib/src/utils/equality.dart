import 'package:flutter/foundation.dart';

/// Recursive structural equality and hashing for collections.
///
/// Maps and sets compare without regard to order; lists compare in order.
/// Any other [Iterable] is equal only to itself. Used by `PureState` so a
/// props list can hold collections directly.
@immutable
class DeepCollectionEquality {
  /// Creates a deep collection equality.
  const DeepCollectionEquality();

  bool _mapsEqual(Map<Object?, Object?> map1, Map<Object?, Object?> map2) {
    if (map1.length != map2.length) {
      return false;
    }
    for (final key in map1.keys) {
      if (!map2.containsKey(key) || !equals(map1[key], map2[key])) {
        return false;
      }
    }

    return true;
  }

  bool _listsEqual(List<Object?> list1, List<Object?> list2) {
    if (list1.length != list2.length) {
      return false;
    }
    for (var i = 0; i < list1.length; i++) {
      if (!equals(list1[i], list2[i])) {
        return false;
      }
    }

    return true;
  }

  bool _setsEqual(Set<Object?> set1, Set<Object?> set2) {
    if (set1.length != set2.length) {
      return false;
    }
    final unmatched = set2.toList();
    for (final value in set1) {
      final match = unmatched.indexWhere((candidate) => equals(value, candidate));
      if (match == -1) {
        return false;
      }
      unmatched.removeAt(match);
    }

    return true;
  }

  /// Whether [obj1] and [obj2] are deeply equal.
  bool equals(Object? obj1, Object? obj2) {
    if (identical(obj1, obj2)) {
      return true;
    }
    if (obj1 == null || obj2 == null) {
      return false;
    }

    return switch (obj1) {
      Map<Object?, Object?>() => obj2 is Map<Object?, Object?> && _mapsEqual(obj1, obj2),
      Set<Object?>() => obj2 is Set<Object?> && _setsEqual(obj1, obj2),
      List<Object?>() => obj2 is List<Object?> && _listsEqual(obj1, obj2),
      // Other iterables have no defined order or identity semantics here.
      Iterable<Object?>() => false,
      _ => obj1 == obj2,
    };
  }

  /// A hash for [obj] consistent with [equals].
  int hash(Object? obj) => switch (obj) {
    Map<Object?, Object?>() => Object.hashAllUnordered(
      obj.entries.map((entry) => Object.hash(entry.key, hash(entry.value))),
    ),
    Set<Object?>() => Object.hashAllUnordered(obj.map(hash)),
    List<Object?>() => Object.hashAll(obj.map(hash)),
    _ => obj.hashCode,
  };
}

const _equality = DeepCollectionEquality();

/// Deep equality between two props lists.
bool propsEquals(List<Object?> a, List<Object?> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (!_equality.equals(a[i], b[i])) {
      return false;
    }
  }

  return true;
}

/// Deep hash of [props], combined with [runtimeType]. Paired with
/// [propsEquals] so `==` and `hashCode` stay consistent.
int propsHash(Type runtimeType, List<Object?> props) {
  var hash = runtimeType.hashCode;
  for (final prop in props) {
    hash = Object.hash(hash, _equality.hash(prop));
  }

  return hash;
}
