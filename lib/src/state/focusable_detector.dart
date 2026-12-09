import 'package:flutter/widgets.dart';

import 'state_mixins.dart';

/// A focus boundary with optional hover detection, mouse cursor, actions and
/// shortcuts.
///
/// Composes [Focus] with a [MouseRegion], [Actions] and [Shortcuts] only when
/// they are needed, and keeps the same tree shape when [enabled] or
/// [mouseCursor] change, so the child keeps its state. Disabling this widget
/// suppresses hover-enter and empties its actions and shortcuts, but keeps the
/// [mouseCursor]. It does not
/// suppress [onFocusChange] or [onKeyEvent]. In directional navigation mode,
/// focus requests still follow [canRequestFocus].
class PureFocusableDetector extends StatefulWidget {
  /// Creates an interaction detector around [child].
  const PureFocusableDetector({
    required this.child,
    super.key,
    this.enabled = true,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.descendantsAreFocusable = true,
    this.descendantsAreTraversable = true,
    this.skipTraversal = false,
    this.includeSemantics = true,
    this.onFocusChange,
    this.onHoverChange,
    this.onEnableChange,
    this.onKeyEvent,
    this.focusNode,
    this.mouseCursor,
    this.shortcuts,
    this.actions,
    this.debugLabel,
  });

  /// The widget to wrap with interaction detection.
  final Widget child;

  /// Whether this widget is enabled for interaction.
  final bool enabled;

  /// Whether to autofocus when first built.
  final bool autofocus;

  /// Whether this node can request focus.
  final bool canRequestFocus;

  /// Whether descendants can receive focus.
  final bool descendantsAreFocusable;

  /// Whether descendants participate in focus traversal.
  final bool descendantsAreTraversable;

  /// Whether focus traversal skips this widget's focus node.
  final bool skipTraversal;

  /// Whether to include focus semantics.
  final bool includeSemantics;

  /// Called when the focus state changes.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the hover state changes.
  ///
  /// While [enabled] is false, entering is not reported but leaving is, so a
  /// host never stays hovered after the pointer left.
  final ValueChanged<bool>? onHoverChange;

  /// Called when the enabled state changes.
  final ValueChanged<bool>? onEnableChange;

  /// The handler for key events received by the focus node.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The externally managed focus node, if provided.
  final FocusNode? focusNode;

  /// Mouse cursor. Applies whenever provided, even without [onHoverChange]
  /// and while [enabled] is false.
  final MouseCursor? mouseCursor;

  /// The keyboard shortcuts available while [enabled] is true.
  ///
  /// Switching between null and a map rebuilds the subtree; toggle [enabled]
  /// instead.
  final Map<ShortcutActivator, Intent>? shortcuts;

  /// The intent actions available while [enabled] is true.
  final Map<Type, Action<Intent>>? actions;

  /// The debug label for the internally managed focus node.
  final String? debugLabel;

  @override
  State<PureFocusableDetector> createState() => _PureFocusableDetectorState();
}

class _PureFocusableDetectorState extends State<PureFocusableDetector> with FocusNodeMixin<PureFocusableDetector> {
  bool _wasEnabled = true;

  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  @override
  String get focusNodeDebugLabel => widget.debugLabel ?? 'PureFocusableDetector';

  @override
  void initState() {
    super.initState();
    _wasEnabled = widget.enabled;
  }

  void _handleEnabledChange() {
    if (widget.onEnableChange != null && widget.enabled != _wasEnabled) {
      widget.onEnableChange!(widget.enabled);
    }
    _wasEnabled = widget.enabled;
  }

  @override
  void didUpdateWidget(PureFocusableDetector oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.enabled != oldWidget.enabled) {
      _handleEnabledChange();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Check navigation mode to determine focus behavior.
    final navigationMode = MediaQuery.maybeNavigationModeOf(context) ?? NavigationMode.traditional;
    final effectiveCanRequestFocus = navigationMode == NavigationMode.directional
        // Directional: disabled widgets stay traversable.
        ? widget.canRequestFocus
        // Traditional: disabled = unfocusable.
        : widget.enabled && widget.canRequestFocus;

    // Start with Focus wrapping the child
    Widget result = Focus(
      focusNode: effectiveFocusNode,
      autofocus: widget.autofocus,
      onFocusChange: widget.onFocusChange,
      onKeyEvent: widget.onKeyEvent,
      canRequestFocus: effectiveCanRequestFocus,
      skipTraversal: widget.skipTraversal,
      descendantsAreFocusable: widget.descendantsAreFocusable,
      descendantsAreTraversable: widget.descendantsAreTraversable,
      includeSemantics: widget.includeSemantics,
      child: widget.child,
    );

    // The tree keeps the same shape when `enabled` or `mouseCursor` change, so
    // the child's state and focus survive. The MouseRegion is always present
    // and inert (transparent, deferring the cursor) unless hover or a cursor
    // is wanted. While disabled it suppresses entering only: an exit still
    // reports, so a pointer that leaves a disabled control does not leave it
    // hovered.
    final onHoverChange = widget.onHoverChange;
    result = MouseRegion(
      onEnter: widget.enabled && onHoverChange != null ? (_) => onHoverChange(true) : null,
      onExit: onHoverChange != null ? (_) => onHoverChange(false) : null,
      cursor: widget.mouseCursor ?? MouseCursor.defer,
      opaque: onHoverChange != null || widget.mouseCursor != null,
      child: result,
    );

    // Actions and Shortcuts are present whenever the caller provides them and
    // are emptied, not removed, while disabled.
    final actions = widget.actions;
    if (actions != null && actions.isNotEmpty) {
      result = Actions(actions: widget.enabled ? actions : const <Type, Action<Intent>>{}, child: result);
    }

    final shortcuts = widget.shortcuts;
    if (shortcuts != null && shortcuts.isNotEmpty) {
      result = Shortcuts(shortcuts: widget.enabled ? shortcuts : const <ShortcutActivator, Intent>{}, child: result);
    }

    return result;
  }
}
