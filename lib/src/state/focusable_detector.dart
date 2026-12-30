import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerEnterEvent, PointerExitEvent;
import 'package:flutter/widgets.dart';

import 'focus_handoff.dart';
import 'state_mixins.dart';

/// A focus boundary with optional hover detection, mouse cursor, actions and
/// shortcuts.
///
/// Composes [Focus] with a [MouseRegion], [Actions] and [Shortcuts] only when
/// they are needed, and keeps the same tree shape when [enabled] or
/// [mouseCursor] change, so the child keeps its state. Disabling this widget
/// suppresses hover-enter, empties its shortcuts and turns its actions into
/// no-ops that still consume their intents, but keeps the [mouseCursor]. It
/// does not suppress [onFocusChanged] or [onKeyEvent]. In directional
/// navigation mode, focus requests still follow [canRequestFocus], so a
/// disabled control can keep focus; its intents (Enter from an app-level
/// shortcut, say) then stop at it instead of reaching an enclosing control.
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
    this.onFocusChanged,
    this.onHoverChanged,
    this.onEnabledChanged,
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
  ///
  /// Follows the focus node, not the [Focus] widget: a node that already has
  /// focus when this widget mounts is reported after the first frame, and so
  /// is focus lost when [focusNode] is replaced by one that cannot take it.
  final ValueChanged<bool>? onFocusChanged;

  /// Called when the hover state changes.
  ///
  /// While [enabled] is false, entering is not reported but leaving is, so a
  /// host never stays hovered after the pointer left. When [enabled] turns
  /// true under a resting pointer, entering is reported after the frame.
  final ValueChanged<bool>? onHoverChanged;

  /// Called after the frame in which [enabled] changed, so it may call
  /// `setState`. A change undone within the same frame is not reported.
  final ValueChanged<bool>? onEnabledChanged;

  /// The handler for key events received by the focus node.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The externally managed focus node, if provided.
  final FocusNode? focusNode;

  /// Mouse cursor. Applies whenever provided, even without [onHoverChanged]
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
  // The enabled value last reported through onEnabledChanged.
  bool _reportedEnabled = true;
  // Whether a mouse pointer is inside, tracked while disabled too.
  bool _pointerInside = false;

  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  @override
  String get focusNodeDebugLabel => widget.debugLabel ?? 'PureFocusableDetector';

  @override
  ValueChanged<bool>? get onFocusChanged => widget.onFocusChanged;

  @override
  void initState() {
    super.initState();
    _reportedEnabled = widget.enabled;
  }

  @override
  void didUpdateWidget(PureFocusableDetector oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.enabled != oldWidget.enabled) {
      // didUpdateWidget runs during build, where a parent's setState throws.
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleEnabledChange());
    }
  }

  void _handleEnabledChange() {
    if (!mounted) {
      return;
    }
    final enabled = widget.enabled;
    if (enabled && _pointerInside) {
      // MouseRegion does not repeat onEnter for a pointer that stayed inside.
      widget.onHoverChanged?.call(true);
    }
    if (enabled != _reportedEnabled) {
      _reportedEnabled = enabled;
      widget.onEnabledChanged?.call(enabled);
    }
  }

  void _handleEnter(PointerEnterEvent event) {
    _pointerInside = true;
    if (widget.enabled) {
      widget.onHoverChanged?.call(true);
    }
  }

  void _handleExit(PointerExitEvent event) {
    _pointerInside = false;
    widget.onHoverChanged?.call(false);
  }

  // Focus caches focusability until its listener runs. Read the attached
  // node below Focus so actions and enabled state change in the same frame.
  Widget _buildChild(BuildContext context) {
    final node = Focus.of(context, scopeOk: true);
    finishFocusHandoff(node);
    if (!widget.includeSemantics) {
      return widget.child;
    }
    final focusable = node.canRequestFocus;
    return Semantics(
      focusable: focusable,
      focused: focusable ? node.hasPrimaryFocus : null,
      onFocus: focusable && defaultTargetPlatform != TargetPlatform.iOS ? node.requestFocus : null,
      child: widget.child,
    );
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
      onKeyEvent: widget.onKeyEvent,
      canRequestFocus: effectiveCanRequestFocus,
      skipTraversal: widget.skipTraversal,
      descendantsAreFocusable: widget.descendantsAreFocusable,
      descendantsAreTraversable: widget.descendantsAreTraversable,
      includeSemantics: false,
      child: Builder(builder: _buildChild),
    );

    // The tree keeps the same shape when `enabled` or `mouseCursor` change, so
    // the child's state and focus survive. The MouseRegion is always present
    // and inert (transparent, deferring the cursor) unless hover or a cursor
    // is wanted. While disabled it suppresses entering only: an exit still
    // reports, so a pointer that leaves a disabled control does not leave it
    // hovered. It tracks the pointer while disabled, so enabling the control
    // under a resting pointer reports the hover.
    final hoverable = widget.onHoverChanged != null;
    result = MouseRegion(
      onEnter: hoverable ? _handleEnter : null,
      onExit: hoverable ? _handleExit : null,
      cursor: widget.mouseCursor ?? MouseCursor.defer,
      opaque: hoverable || widget.mouseCursor != null,
      child: result,
    );

    // Actions and Shortcuts are present whenever the caller provides them.
    // While disabled the shortcuts are emptied and every action becomes a
    // no-op that still consumes its intent: in directional mode a disabled
    // control keeps focus, and an app-level shortcut must not invoke an
    // enclosing control's action for it.
    final actions = widget.actions;
    if (actions != null && actions.isNotEmpty) {
      result = Actions(
        actions: widget.enabled ? actions : {for (final type in actions.keys) type: DoNothingAction()},
        child: result,
      );
    }

    final shortcuts = widget.shortcuts;
    if (shortcuts != null && shortcuts.isNotEmpty) {
      result = Shortcuts(shortcuts: widget.enabled ? shortcuts : const <ShortcutActivator, Intent>{}, child: result);
    }

    return result;
  }
}
