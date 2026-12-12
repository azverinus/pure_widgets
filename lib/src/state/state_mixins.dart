import 'package:flutter/widgets.dart';

/// Widget states management mixin.
///
/// Purpose:
/// - Manage widget interaction states internally using a `Set<WidgetState>`
/// - Provide updateState method to change states and trigger rebuilds
/// - Emit individual state change callbacks when states actually change
/// - Offer convenient helper methods for common state updates
/// - Provide readable getter properties for state checking
///
/// How to use:
/// - mixin on a State class: `with WidgetStatesMixin<YourWidget>`
/// - use helper methods like [updateHoverState], [updateFocusState], [updatePressState]
/// - use getter properties like [isFocused], [isHovered], [isPressed] for state checking
/// - override [initializeWidgetStates] to derive states from widget
///   properties; the mixin runs it in [State.initState] and again in
///   [State.didUpdateWidget]
///
/// A state change while the host is out of the tree (after
/// [State.deactivate]) reports its callback after the frame: a gesture that
/// is cancelled while a removed control unmounts must not reach a consumer
/// while its tree is locked.
///
/// Example:
/// ```dart
/// class _MyWidgetState extends State<MyWidget>
///     with WidgetStatesMixin<MyWidget> {
///
///   @override
///   void initializeWidgetStates() {
///     updateDisabledState(!widget.enabled);
///   }
///
///   Widget build(BuildContext context) {
///     return PureFocusableDetector(
///       enabled: widget.enabled,
///       onHoverChange: (hovered) =>
///           updateHoverState(hovered, widget.onHoverChange),
///       onFocusChange: (focused) =>
///           updateFocusState(focused, widget.onFocusChange),
///       child: MyChild(isPressed: isPressed),
///     );
///   }
/// }
/// ```
mixin WidgetStatesMixin<T extends StatefulWidget> on State<T> {
  final Set<WidgetState> _widgetStates = <WidgetState>{};

  /// Current widget states (copy) for use in builders and semantics.
  Set<WidgetState> get widgetStates => {..._widgetStates};

  /// Whether the widget currently has keyboard focus.
  bool get isFocused => _widgetStates.contains(WidgetState.focused);

  /// Whether the widget is currently being hovered over by a mouse cursor.
  bool get isHovered => _widgetStates.contains(WidgetState.hovered);

  /// Whether the widget is currently being pressed.
  bool get isPressed => _widgetStates.contains(WidgetState.pressed);

  /// Whether the widget is currently being dragged.
  bool get isDragged => _widgetStates.contains(WidgetState.dragged);

  /// Whether the widget is disabled and cannot be interacted with.
  bool get isDisabled => _widgetStates.contains(WidgetState.disabled);

  /// Whether the widget is currently selected.
  bool get isSelected => _widgetStates.contains(WidgetState.selected);

  /// Whether the widget is in an error state.
  bool get isError => _widgetStates.contains(WidgetState.error);

  /// Whether the widget is enabled (not disabled).
  bool get isEnabled => !isDisabled;

  // False between deactivate and activate: the host is out of the tree, which
  // may be locked, so state callbacks wait for the end of the frame.
  bool _active = true;

  /// Hook for widgets to derive states from widget properties.
  ///
  /// Called from [initState] and from [didUpdateWidget], before the host's
  /// own [didUpdateWidget] body runs.
  @protected
  void initializeWidgetStates() {}

  @override
  @mustCallSuper
  void initState() {
    super.initState();
    initializeWidgetStates();
  }

  @override
  @mustCallSuper
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    initializeWidgetStates();
  }

  @override
  @mustCallSuper
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  @mustCallSuper
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  void _report(ValueChanged<bool>? callback, bool value) {
    if (callback == null) {
      return;
    }
    if (_active) {
      callback(value);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => callback(value));
    }
  }

  /// Change-detecting state update. Returns true if the value actually changed.
  @protected
  bool updateState(WidgetState state, bool value) {
    final before = _widgetStates.contains(state);
    if (before == value) {
      return false;
    }

    if (value) {
      _widgetStates.add(state);
    } else {
      _widgetStates.remove(state);
    }

    // An inactive element rebuilds automatically if reinserted.
    if (mounted && _active) {
      setState(() {});
    }

    return true;
  }

  /// Update hover state and fire callback only if the state actually changed.
  @protected
  bool updateHoverState(bool value, ValueChanged<bool>? onHoverChange) {
    if (updateState(WidgetState.hovered, value)) {
      _report(onHoverChange, value);

      return true;
    }

    return false;
  }

  /// Update focus state and fire callback only if the state actually changed.
  @protected
  bool updateFocusState(bool value, ValueChanged<bool>? onFocusChange) {
    if (updateState(WidgetState.focused, value)) {
      _report(onFocusChange, value);

      return true;
    }

    return false;
  }

  /// Update press state and fire callback only if the state actually changed.
  @protected
  bool updatePressState(bool value, ValueChanged<bool>? onPressChange) {
    if (updateState(WidgetState.pressed, value)) {
      _report(onPressChange, value);

      return true;
    }

    return false;
  }

  /// Clears a press that [disabled] still reports, then notifies
  /// [onPressChange] on the next frame.
  ///
  /// A control disabled mid-press loses its gesture handlers, so the release
  /// never arrives on its own. Call this from [State.didUpdateWidget] or
  /// [State.didChangeDependencies]: the pressed state clears in the same
  /// build, while the notification waits for the end of the frame, because a
  /// parent that calls `setState` from [onPressChange] cannot do so during
  /// build. The notification is skipped when the control unmounts or is
  /// pressed again before then; it still runs when the control is enabled
  /// again, because the press was already cleared and the consumer was last
  /// told `true`.
  @protected
  void releasePressWhenDisabled({required bool Function() disabled, required ValueChanged<bool>? onPressChange}) {
    if (!disabled() || !updatePressState(false, null)) {
      return;
    }
    if (onPressChange == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !isPressed) {
        onPressChange(false);
      }
    });
  }

  /// Update drag state and fire callback only if the state actually changed.
  @protected
  bool updateDragState(bool value, ValueChanged<bool>? onDragChange) {
    if (updateState(WidgetState.dragged, value)) {
      _report(onDragChange, value);

      return true;
    }

    return false;
  }

  /// Update disabled state. Returns true if the state actually changed.
  @protected
  bool updateDisabledState(bool value) => updateState(WidgetState.disabled, value);

  /// Update error state. Returns true if the state actually changed.
  @protected
  bool updateErrorState(bool value) => updateState(WidgetState.error, value);

  /// Update selected state and fire callback only if the state actually changed.
  @protected
  bool updateSelectedState(bool value, ValueChanged<bool>? onSelectedChange) {
    if (updateState(WidgetState.selected, value)) {
      _report(onSelectedChange, value);

      return true;
    }

    return false;
  }
}

/// Reusable focus lifecycle for headless widgets.
///
/// Responsibilities:
/// - Provide an internal FocusNode when the widget doesn't supply one
/// - Swap safely between external and internal nodes at runtime
/// - Preserve focus across swaps (post-frame handoff)
/// - Expose the single source of truth: [effectiveFocusNode]
///
/// Host requirements:
/// - The host State must implement [widgetProvidedNode] to surface any
///   user-provided FocusNode (typically `widget.focusNode`).
///
/// Mixin order:
/// - Place this mixin to the RIGHT of other mixins so its overrides participate
///   correctly in `super.*` chaining, e.g.
///   `class _State extends State`, `with SomeMixin, FocusNodeMixin { ... }`
mixin FocusNodeMixin<T extends StatefulWidget> on State<T> {
  /// The focus node supplied by the host widget, if any.
  @protected
  FocusNode? get widgetProvidedNode;

  /// Optional hook for subclasses to react to focus changes.
  ///
  /// Reports each change of [FocusNode.hasFocus] on [effectiveFocusNode] once,
  /// including focus the node already had when this state mounted (after the
  /// first frame) and focus lost across a node swap.
  @protected
  ValueChanged<bool>? get onFocusChange => null;

  /// Debug label used when creating an internal focus node.
  @protected
  String get focusNodeDebugLabel => '${widget.runtimeType} (internal)';

  FocusNode? _internalFocusNode;
  FocusNode? _lastExternalNode;

  // Cached on every transition rather than derived from the live widget:
  // on an external -> internal swap the widget's node is already null while
  // the internal node is not yet recreated, so a live derivation such as
  // `widgetProvidedNode ?? _internalFocusNode!` would null-deref mid-swap.
  FocusNode? _effectiveFocusNode;

  /// The caller-provided or internally owned focus node currently in use.
  FocusNode get effectiveFocusNode => _effectiveFocusNode!;

  // The last focus value reported, so property-only notifications from the
  // node (for example a `skipTraversal` change) do not repeat it.
  bool _lastReportedFocus = false;

  void _notifyFocusChanged() {
    final focused = effectiveFocusNode.hasFocus;
    if (focused == _lastReportedFocus) {
      return;
    }
    _lastReportedFocus = focused;
    onFocusChange?.call(focused);
  }

  @override
  @mustCallSuper
  void initState() {
    super.initState();
    _lastExternalNode = widgetProvidedNode;
    if (_lastExternalNode == null) {
      _internalFocusNode = FocusNode(debugLabel: focusNodeDebugLabel);
    }
    _effectiveFocusNode = _lastExternalNode ?? _internalFocusNode;
    effectiveFocusNode.addListener(_notifyFocusChanged);
    // A node that already has focus (moved here from another widget) sends no
    // notification. Report it after the frame, when the host may rebuild.
    if (effectiveFocusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _notifyFocusChanged();
        }
      });
    }
  }

  /// Requests focus for [effectiveFocusNode].
  void requestEffectiveFocus() {
    effectiveFocusNode.requestFocus();
  }

  @override
  @mustCallSuper
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);

    // BEFORE: snapshot and (later) detach listener safely
    final FocusNode? newExternal = widgetProvidedNode;

    // Nothing changed wrt external node identity → no swap needed
    if (identical(newExternal, _lastExternalNode)) {
      return;
    }

    final oldEffective = _effectiveFocusNode!;
    final bool hadFocus = oldEffective.hasFocus;

    // Detach BEFORE we might dispose the old node
    oldEffective.removeListener(_notifyFocusChanged);

    // Transition handling
    if (_lastExternalNode == null && newExternal != null) {
      // internal -> external
      _internalFocusNode?.dispose();
      _internalFocusNode = null;
    } else if (_lastExternalNode != null && newExternal == null) {
      // external -> internal
      _internalFocusNode = FocusNode(debugLabel: focusNodeDebugLabel);
    }
    _lastExternalNode = newExternal;

    // AFTER: recompute from the updated fields using a different initializer
    final newEffective = _lastExternalNode ?? _internalFocusNode!;
    _effectiveFocusNode = newEffective;

    // Reattach listener to the current effective node
    newEffective.addListener(_notifyFocusChanged);

    // Preserve focus across the swap, then report what the new node really
    // has. The old node's listener is gone, so when the new node cannot take
    // focus nothing else would report the loss. The identical() guard skips
    // a stale callback when a second swap happened in the same frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_effectiveFocusNode, newEffective)) {
        return;
      }
      if (hadFocus) {
        newEffective.requestFocus();
      }
      FocusManager.instance.applyFocusChangesIfNeeded();
      if (mounted) {
        _notifyFocusChanged();
      }
    });
  }

  @override
  @mustCallSuper
  void dispose() {
    _effectiveFocusNode?.removeListener(_notifyFocusChanged);
    _internalFocusNode?.dispose();
    _internalFocusNode = null;
    _lastExternalNode = null;
    _effectiveFocusNode = null;
    super.dispose();
  }
}
