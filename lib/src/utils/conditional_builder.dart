import 'package:flutter/widgets.dart';

/// A widget that conditionally applies a builder function to its child.
///
/// This widget is useful for conditionally wrapping a child widget with
/// another widget or applying some transformation based on a condition.
///
/// The child is wrapped in a [KeyedSubtree] with a [GlobalKey] owned by this
/// widget's state, so the child's element (and any state) survives the wrapper
/// appearing or disappearing. A [GlobalKey] is required here: the wrap/unwrap
/// reparents the child, and ordinary keys only preserve identity among
/// siblings of the same parent.
class ConditionalBuilder extends StatefulWidget {
  /// Creates a [ConditionalBuilder].
  const ConditionalBuilder({required this.condition, required this.child, required this.builder, super.key});

  /// Whether to apply the builder function.
  final bool condition;

  /// The child widget to be conditionally wrapped.
  final Widget child;

  /// A function that builds a widget wrapping the child when the condition is true.
  final Widget Function(Widget child) builder;

  @override
  State<ConditionalBuilder> createState() => _ConditionalBuilderState();
}

class _ConditionalBuilderState extends State<ConditionalBuilder> {
  final GlobalKey _childKey = GlobalKey(debugLabel: 'ConditionalBuilder child');

  @override
  Widget build(BuildContext context) {
    final keyedChild = KeyedSubtree(key: _childKey, child: widget.child);

    return widget.condition ? widget.builder(keyedChild) : keyedChild;
  }
}
