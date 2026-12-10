import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A test binding that mirrors every semantics update the framework sends to
/// the platform and records nodes the platform could not place in its tree.
///
/// Platform accessibility bridges (for example the macOS `AXTree`) reject an
/// update that contains a node which is not reachable from the root through
/// `childrenInTraversalOrder`, and the macOS bridge can crash on a later
/// update. Widget tests never run that bridge, so this binding checks the
/// same invariant on the serialized updates, the way Flutter's own
/// `semantics_update_test.dart` observes them.
///
/// The binding must be the first binding created in the test isolate, so it
/// is installed by this directory's `flutter_test_config.dart`.
class SemanticsUpdateSpyBinding extends AutomatedTestWidgetsFlutterBinding {
  SemanticsUpdateSpyBinding();

  static SemanticsUpdateSpyBinding get instance => TestWidgetsFlutterBinding.instance as SemanticsUpdateSpyBinding;

  final Map<int, SerializedSemanticsNode> _tree = {};
  final List<String> _detachedNodes = [];

  Iterable<SerializedSemanticsNode> get nodes => _tree.values;

  Iterable<SerializedSemanticsNode> get nodesInTraversalOrder => _traverse(0);

  /// Web keeps overlay nodes in paint order in the update and reparents them
  /// for assistive technology through aria-owns. Follow those serialized
  /// ownership links when asserting web accessibility order.
  Iterable<SerializedSemanticsNode> get nodesInAccessibilityOrder =>
      kIsWeb ? _traverse(0, followOwnership: true) : nodesInTraversalOrder;

  Iterable<SerializedSemanticsNode> _traverse(int id, {bool followOwnership = false}) sync* {
    final node = _tree[id];
    if (node == null) {
      return;
    }
    yield node;
    for (final child in node.childrenInTraversalOrder) {
      final owner = _tree[child]?.traversalParent;
      if (!followOwnership || !_tree.containsKey(owner)) {
        yield* _traverse(child, followOwnership: followOwnership);
      }
    }
    if (followOwnership) {
      for (final MapEntry(key: child, value: node) in _tree.entries) {
        if (node.traversalParent == id) {
          yield* _traverse(child, followOwnership: true);
        }
      }
    }
  }

  /// Nodes sent in an update that were not reachable from the root node once
  /// that update was applied, described as `#id "label" in update N`.
  List<String> get detachedNodes => List.unmodifiable(_detachedNodes);

  int _updateCount = 0;

  /// Forgets the mirrored tree and every recorded detached node.
  void resetSemanticsUpdates() {
    _tree.clear();
    _detachedNodes.clear();
    _updateCount = 0;
  }

  void _applyUpdate(Map<int, SerializedSemanticsNode> update) {
    _updateCount += 1;
    _tree.addAll(update);

    final reachable = <int>{};
    final pending = <int>[0];
    while (pending.isNotEmpty) {
      final id = pending.removeLast();
      if (!reachable.add(id)) {
        continue;
      }
      pending.addAll(_tree[id]?.childrenInTraversalOrder ?? const <int>[]);
    }

    for (final MapEntry(:key, :value) in update.entries) {
      if (!reachable.contains(key)) {
        _detachedNodes.add('#$key "${value.label}" in update $_updateCount');
      }
    }
    _tree.removeWhere((id, _) => !reachable.contains(id));
  }

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() => _SemanticsUpdateBuilderSpy(_applyUpdate);
}

class SerializedSemanticsNode {
  const SerializedSemanticsNode({
    required this.label,
    required this.flags,
    required this.actions,
    required this.childrenInTraversalOrder,
    required this.traversalParent,
  });

  final String label;
  final ui.SemanticsFlags flags;
  final int actions;
  final List<int> childrenInTraversalOrder;
  final int traversalParent;

  bool hasAction(ui.SemanticsAction action) => (actions & action.index) != 0;
}

/// Records `updateNode` calls without depending on their full parameter list,
/// which grows between Flutter releases.
class _SemanticsUpdateBuilderSpy extends Fake implements ui.SemanticsUpdateBuilder {
  _SemanticsUpdateBuilderSpy(this._onBuild);

  final void Function(Map<int, SerializedSemanticsNode> update) _onBuild;
  final Map<int, SerializedSemanticsNode> _update = {};

  @override
  ui.SemanticsUpdate build() {
    _onBuild(_update);

    return ui.SemanticsUpdateBuilder().build();
  }

  @override
  Object? noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #updateNode) {
      final arguments = invocation.namedArguments;
      _update[arguments[#id]! as int] = SerializedSemanticsNode(
        label: arguments[#label]! as String,
        flags: arguments[#flags]! as ui.SemanticsFlags,
        actions: arguments[#actions]! as int,
        childrenInTraversalOrder: List.of(arguments[#childrenInTraversalOrder]! as List<int>),
        traversalParent: arguments[#traversalParent]! as int,
      );

      return null;
    }
    if (invocation.memberName == #updateCustomAction) {
      return null;
    }

    return super.noSuchMethod(invocation);
  }
}
