import 'package:flutter/widgets.dart';

/// Keeps a collapsed panel inert, even while its transition still paints it.
///
/// Place this after the trigger so its focusability has already updated by
/// the time the panel relinquishes focus.
class CollapsiblePanel extends StatefulWidget {
  /// Creates the interaction boundary around the panel or its exit transition.
  const CollapsiblePanel({required this.expanded, required this.triggerFocusNode, required this.child, super.key});

  /// Whether the panel may receive input and appear in the semantics tree.
  final bool expanded;

  /// The trigger that can take focus back, if the trigger is interactive.
  final FocusNode? triggerFocusNode;

  /// The panel, its transition, or an empty widget while collapsed.
  final Widget child;

  @override
  State<CollapsiblePanel> createState() => _CollapsiblePanelState();
}

class _CollapsiblePanelState extends State<CollapsiblePanel> {
  final _focusNode = FocusNode(debugLabel: 'Collapsible panel');

  @override
  void didUpdateWidget(CollapsiblePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final trigger = widget.triggerFocusNode;
    // Skip our trigger fallback if another control has already requested
    // focus. Flutter's own unfocus on exclusion or detach can still supersede
    // requests across scopes while the panel has primary focus.
    if (oldWidget.expanded &&
        !widget.expanded &&
        trigger != null &&
        trigger.parent != null &&
        trigger.canRequestFocus &&
        _focusNode.hasFocus &&
        _focusStillBelongsToPanel()) {
      trigger.requestFocus();
    }
  }

  bool _focusStillBelongsToPanel() {
    final focused = _focusNode.enclosingScope?.focusedChild;
    if (focused == null || (focused != _focusNode && !focused.ancestors.contains(_focusNode))) {
      return false;
    }
    // A request in another scope also changes the chain of focused children.
    FocusNode? child = _focusNode.enclosingScope;
    while (child != null) {
      final scope = child.enclosingScope;
      if (scope != null && scope.focusedChild != child) {
        return false;
      }
      child = scope;
    }

    return true;
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: !widget.expanded,
    child: IgnorePointer(
      ignoring: !widget.expanded,
      child: Focus(
        focusNode: _focusNode,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        descendantsAreFocusable: widget.expanded,
        descendantsAreTraversable: widget.expanded,
        child: widget.child,
      ),
    ),
  );
}
