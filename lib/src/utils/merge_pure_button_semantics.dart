import 'package:flutter/widgets.dart';

/// Lets an enclosing trigger own the semantics of nested buttons and triggers.
///
/// A `PureButton` is its own semantics node. Under this scope it merges into
/// the nearest enclosing node instead, so a trigger can add state such as
/// `expanded` to the button's node: one node then carries the role, label,
/// actions, focus and that state. Wrap the scope in a [Semantics] that owns
/// the node, with `container: !MergePureButtonSemantics.isRequested(context)`
/// so a trigger nested in another trigger merges further up:
///
/// ```dart
/// Semantics(
///   container: !MergePureButtonSemantics.isRequested(context),
///   expanded: isOpen,
///   child: MergePureButtonSemantics(
///     child: PureButton(onPressed: toggle, child: const Text('Filters')),
///   ),
/// )
/// ```
///
/// Overlay panels reset the request with `enabled: false`, so buttons inside a
/// panel opened from a trigger keep their own nodes.
class MergePureButtonSemantics extends InheritedWidget {
  /// Creates a merge scope for the trigger subtree.
  const MergePureButtonSemantics({required super.child, super.key, this.enabled = true});

  /// Whether descendants defer their boundary to the enclosing trigger.
  final bool enabled;

  /// Whether the nearest trigger scope requests merging.
  static bool isRequested(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MergePureButtonSemantics>()?.enabled ?? false;

  @override
  bool updateShouldNotify(MergePureButtonSemantics oldWidget) => enabled != oldWidget.enabled;
}
