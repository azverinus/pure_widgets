import 'package:flutter/widgets.dart';

/// Lets an enclosing trigger own the semantics of nested buttons and triggers.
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
