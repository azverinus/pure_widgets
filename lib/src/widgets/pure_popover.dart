import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../overlay/anchored_overlay.dart';
import '../overlay/overlay_base.dart';
import '../overlay/positioning.dart';
import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/intents.dart';
import '../utils/merge_pure_button_semantics.dart';
import 'pure_button.dart';

/// Immutable view passed to [PurePopover.builder].
class PurePopoverState extends PureState {
  /// Creates an immutable snapshot of popover interaction state.
  PurePopoverState({required super.states, required this.isOpen});

  /// Whether the overlay is currently open.
  final bool isOpen;

  @override
  List<Object?> get props => [...super.props, isOpen];

  /// Returns the nearest [PurePopoverState] provided by [PureStateScope].
  static PurePopoverState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PurePopoverState] if available.
  static PurePopoverState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) =>
      PureState.flagsOf<PurePopoverState>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PurePopoverState>(context);
}

/// A headless popover without visuals.
///
/// Opens a panel built by [popoverBuilder] next to its trigger. The trigger
/// toggles it on tap, Enter, and Space; Escape, a tap outside, ancestor scroll
/// and view resize close it, each through [onCloseRequested]. When the panel
/// closes while focus is still inside it, focus returns to the trigger.
///
/// The open panel is a focus scope: Tab and Shift+Tab cycle through its
/// content, and Escape leaves it. A popover opened inside another popover's
/// panel shares its outside-tap region, so a tap elsewhere in the outer panel
/// leaves the inner one open; a tap outside both closes both.
///
/// ```dart
/// // Static trigger
/// PurePopover(
///   popoverBuilder: (context, info) => const Text('Popover content'),
///   child: const Text('Click me'),
/// )
///
/// // Trigger that follows the interaction state
/// PurePopover(
///   popoverBuilder: (context, info) => const Text('Popover content'),
///   builder: (context, state, child) => ColoredBox(
///     color: state.isOpen ? const Color(0xFF1565C0) : const Color(0xFF9E9E9E),
///     child: const Text('Click me'),
///   ),
/// )
/// ```
///
/// ### Using your own control as the trigger
/// By default the popover makes [child] or [builder] interactive. Set
/// [openOnTap] to false to use a control you already have instead, such as a
/// button from your design system. The popover then adds no activation, no
/// focus stop and no semantics, so the control opens and closes it through
/// [controller], carries [triggerFocusNode], which receives focus when the
/// popover closes, and states its expanded state. A [PureButton] control
/// merges that state into its own node through [MergePureButtonSemantics].
///
/// Keep the controller and focus node in a [State] and dispose the node:
/// ```dart
/// class _FiltersPopoverState extends State<FiltersPopover> {
///   final _controller = MenuController();
///   final _triggerFocus = FocusNode();
///
///   @override
///   void dispose() {
///     _triggerFocus.dispose();
///     super.dispose();
///   }
///
///   @override
///   Widget build(BuildContext context) {
///     return PurePopover(
///       controller: _controller,
///       openOnTap: false,
///       triggerFocusNode: _triggerFocus,
///       popoverBuilder: (context, info) => const Text('Popover content'),
///       builder: (context, state, child) => Semantics(
///         container: true,
///         expanded: state.isOpen,
///         child: MergePureButtonSemantics(
///           child: PureButton(
///             focusNode: _triggerFocus,
///             onPressed: () => _controller.isOpen ? _controller.close() : _controller.open(),
///             child: const Text('Open'),
///           ),
///         ),
///       ),
///     );
///   }
/// }
/// ```
///
/// See also:
/// - [AnchoredOverlay], the panel half this widget builds on.
class PurePopover extends StatefulWidget {
  /// Creates a headless popover with a custom overlay builder.
  const PurePopover({
    required this.popoverBuilder,
    super.key,
    this.child,
    this.builder,
    this.positioning = const OverlayPositionConfig(),
    this.consumeOutsideTaps = true,
    this.closeOnClickOutside = true,
    this.useRootOverlay = false,
    this.openOnTap = true,
    this.anchorKey,
    this.triggerFocusNode,
    this.initialFocusNode,
    this.constrainToAvailableSpace = false,
    this.avoidViewInsets = false,
    this.onOpen,
    this.onClose,
    this.onOpenRequested,
    this.onCloseRequested,
    this.controller,
    this.semanticLabel,
    this.excludeSemantics = false,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The static trigger widget.
  ///
  /// A [Focus] child with its own focus node is the trigger itself when
  /// [openOnTap] is true and [triggerFocusNode] is null or that node: the
  /// popover adds activation and semantics around it instead of a
  /// [PureButton], and its node takes focus on open and gets it back on close.
  /// Any other [Focus] child stays out of focus traversal under the trigger.
  /// A [builder] must place such a trigger child in its result. A [FocusScope]
  /// child is plain content.
  final Widget? child;

  /// Builds the trigger surface.
  ///
  /// Its state reports hover, press and focus of the popover's own trigger.
  /// When [openOnTap] is false the trigger is the caller's control, so the
  /// state carries only [PurePopoverState.isOpen].
  final ValueWidgetBuilder<PurePopoverState>? builder;

  /// The builder for popover content.
  ///
  /// Its info carries the [anchorKey] widget's rect when one is set.
  final RawMenuAnchorOverlayBuilder popoverBuilder;

  /// Positioning configuration for the overlay.
  final OverlayPositionConfig positioning;

  /// Whether a tap outside that closes the popover is consumed, so it does not
  /// also reach the widget under it.
  ///
  /// Has no effect when [closeOnClickOutside] is false: taps that close
  /// nothing always pass through. A popover inside another popover's or
  /// menu's panel leaves this to the outermost one.
  final bool consumeOutsideTaps;

  /// Whether tapping outside closes the popover.
  ///
  /// When false, outside taps leave the popover open and reach the widgets
  /// under them; Escape and the [controller] still close it.
  final bool closeOnClickOutside;

  /// Whether to show the panel in the root [Overlay] instead of the nearest.
  ///
  /// A popover inside another popover's or menu's panel uses the outermost
  /// anchor's choice, as [RawMenuAnchor] does.
  final bool useRootOverlay;

  /// Whether the popover makes its own trigger interactive.
  ///
  /// When true, [child] or [builder] opens and closes the popover on tap,
  /// Enter, and Space, and is a focus stop of its own.
  ///
  /// When false, [child] or [builder] is the caller's own control. The popover
  /// adds no tap or keyboard activation, no focus stop and no semantics, so
  /// the control must open and close the popover through [controller] and own
  /// its label and expanded state; [semanticLabel] has no effect. Attach
  /// [triggerFocusNode] to the control so that closing the popover moves focus
  /// back to it. A [Focus] child's own node serves the same role when
  /// [triggerFocusNode] is null.
  final bool openOnTap;

  /// Optional key for a separate widget used as the positioning anchor.
  ///
  /// When null, the trigger is the anchor. The keyed widget can sit anywhere
  /// in the same view; the panel is placed against its painted bounds,
  /// including any scale or rotation between it and the overlay. While the key
  /// is not mounted and laid out, the trigger is the anchor. The rect is read
  /// when the panel rebuilds, so a keyed widget that moves on its own leaves
  /// the panel behind until then. See [AnchoredOverlay.anchorInfo].
  final GlobalKey? anchorKey;

  /// Focus node for the trigger.
  ///
  /// When [openOnTap] is true, the popover's own trigger carries it.
  ///
  /// When [openOnTap] is false, attach it to the caller's own control, as that
  /// control's own focus node. Opening a top-level popover focuses it, and
  /// closing the popover while focus is inside the panel returns focus to it.
  /// Without it (and without a [Focus] child), closing returns focus to
  /// whatever had it before opening.
  final FocusNode? triggerFocusNode;

  /// Preferred focus target inside the panel once it opens, revealed in its
  /// scrollables.
  ///
  /// Attach this node to a focusable descendant of the panel. If it is
  /// detached or cannot take focus, the first focusable descendant is used
  /// instead. Focus already inside the panel (an autofocused field) is kept.
  /// With no eligible descendant, or when null, the panel container takes
  /// focus. The panel always takes focus on open, also from a
  /// [triggerFocusNode] that is a text field.
  final FocusNode? initialFocusNode;

  /// Whether to fit the panel into the space its placement can use.
  ///
  /// Top and bottom placements cap the height beside the trigger; with
  /// collision avoidance, the width is also capped inside the padded overlay.
  /// Content must handle scrolling. See
  /// [OverlayPositioner.constrainToAvailableSpace].
  final bool constrainToAvailableSpace;

  /// Whether to keep the panel inside the view padding (safe area) and above
  /// the view insets (keyboard).
  ///
  /// See [AnchoredOverlay.avoidViewInsets].
  final bool avoidViewInsets;

  /// Called when the popover opens.
  final VoidCallback? onOpen;

  /// Called when the popover closes.
  ///
  /// Not called when the popover is removed from the tree while open.
  final VoidCallback? onClose;

  /// Controls whether the popover overlay is open.
  final MenuController? controller;

  /// Semantics label for the trigger.
  ///
  /// When non-null, replaces the text of the trigger's descendants while
  /// keeping its focus and tap semantics. A control nested in the trigger is
  /// then unreachable to assistive technologies; leave it null there and
  /// label the content instead. Ignored when [openOnTap] is false: the
  /// caller's control owns its label.
  final String? semanticLabel;

  /// Whether to hide the popover trigger subtree from accessibility.
  final bool excludeSemantics;

  /// Called when a request is made to open the popover.
  ///
  /// Use it to delay or animate the opening. Call `showOverlay` to actually
  /// show the popover.
  final RawMenuAnchorOpenRequestedCallback? onOpenRequested;

  /// Called when a request is made to close the popover: the trigger, Escape,
  /// an outside tap, ancestor scroll, view resize or [controller].
  ///
  /// Use it to delay or animate the closing. Call `hideOverlay` to actually
  /// hide the popover. Requests that arrive after the popover has already
  /// closed hide it without calling this.
  ///
  /// A popover inside another popover's panel is closed directly, without
  /// this callback, when the outer one hides; an outer popover that delays its
  /// own hide forwards the request here first.
  final RawMenuAnchorCloseRequestedCallback? onCloseRequested;

  @override
  State<PurePopover> createState() => _PurePopoverState();
}

class _PurePopoverState extends State<PurePopover> with WidgetStatesMixin<PurePopover>, OverlayStateMixin<PurePopover> {
  final _internalMenuController = MenuController();

  // The built-in trigger's node (openOnTap: true) when neither
  // triggerFocusNode nor a Focus child provides one. Created on first use.
  FocusNode? _internalNode;
  FocusNode? _observedChildFocusNode;
  Timer? _keyboardPressTimer;

  MenuController get _menuController => widget.controller ?? _internalMenuController;

  FocusNode get _internalTriggerNode => _internalNode ??= FocusNode(debugLabel: 'PurePopover trigger (internal)');

  /// Whether the child is a plain [Focus] (a [FocusScope] is content).
  bool get _childIsFocus => widget.child is Focus && widget.child is! FocusScope;

  /// The node of a plain [Focus] child, if the child is one.
  FocusNode? get _childFocusNode => _childIsFocus ? (widget.child! as Focus).focusNode : null;

  /// The node that takes focus on open and gets it back on close.
  ///
  /// The built-in trigger always has one. The caller's own control has the
  /// one it attaches, or none: then [RawMenuAnchor] leaves focus where it was.
  FocusNode? get _returnNode => widget.openOnTap
      ? widget.triggerFocusNode ?? _childFocusNode ?? _internalTriggerNode
      : widget.triggerFocusNode ?? _childFocusNode;

  /// The [Focus] child's node when that child is the built-in trigger.
  FocusNode? get _childOwnedTriggerNode {
    final child = _childFocusNode;

    return widget.openOnTap && child != null && identical(_returnNode, child) ? child : null;
  }

  @override
  void initState() {
    super.initState();
    _updateObservedChildFocusNode();
  }

  @override
  void didUpdateWidget(covariant PurePopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateObservedChildFocusNode();
  }

  @override
  void dispose() {
    _keyboardPressTimer?.cancel();
    _keyboardPressTimer = null;
    _observedChildFocusNode?.removeListener(_handleChildFocusChange);
    _observedChildFocusNode = null;
    _internalNode?.dispose();
    super.dispose();
  }

  void _updateObservedChildFocusNode() {
    final next = _childOwnedTriggerNode;
    if (identical(next, _observedChildFocusNode)) {
      return;
    }
    if (next == null) {
      // The child-owned trigger is gone: drop the states only it reported.
      _keyboardPressTimer?.cancel();
      _keyboardPressTimer = null;
      updateHoverState(false, null);
      updatePressState(false, null);
    }
    _observedChildFocusNode?.removeListener(_handleChildFocusChange);
    _observedChildFocusNode = next;
    _observedChildFocusNode?.addListener(_handleChildFocusChange);
    _handleChildFocusChange();
  }

  void _handleChildFocusChange() {
    updateFocusState(_observedChildFocusNode?.hasFocus ?? false, null);
  }

  void _toggle() {
    if (_menuController.isOpen && !OverlayTriggerScope.shouldReopen(context, widget)) {
      _menuController.close();
    } else {
      _menuController.open();
    }
  }

  void _activate() {
    Feedback.forTap(context);
    _toggle();
  }

  void _handleKeyboardActivation() {
    // A pointer press in progress owns the pressed state; no flash over it.
    final pointerPressed = isPressed && _keyboardPressTimer == null;
    _activate();
    if (pointerPressed) {
      return;
    }
    _keyboardPressTimer?.cancel();
    updatePressState(true, null);
    _keyboardPressTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) {
        updatePressState(false, null);
      }
      _keyboardPressTimer = null;
    });
  }

  void _handleOpen() => handleOpen(widget.onOpen);

  void _handleClose() => handleClose(onClose: widget.onClose, triggerFocusNode: _returnNode);

  void _handleOpenRequested(Offset? position, VoidCallback showOverlay) {
    handleOpenRequested(
      isOpen: () => _menuController.isOpen,
      position: position,
      showOverlay: showOverlay,
      onOpenRequested: widget.onOpenRequested,
    );
  }

  void _handleCloseRequested(VoidCallback hideOverlay) {
    handleCloseRequested(
      controller: _menuController,
      onCloseRequested: widget.onCloseRequested,
      hideOverlay: hideOverlay,
    );
  }

  Widget _buildChildOwnedTrigger(FocusNode node, {required bool isOpen}) {
    final content = PureStateScopeBuilder(
      value: PurePopoverState(states: widgetStates, isOpen: isOpen),
      builder: widget.builder,
      child: widget.child,
    );

    Widget trigger = GestureDetector(
      onTapDown: (_) {
        // The pointer takes over the press: a keyboard flash still running
        // must not release it.
        _keyboardPressTimer?.cancel();
        _keyboardPressTimer = null;
        updatePressState(true, null);
      },
      onTapUp: (_) => updatePressState(false, null),
      onTapCancel: () => updatePressState(false, null),
      onTap: _activate,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: content,
    );
    // The Focus child's own semantics (focusable, focused) land on this node.
    // A semanticLabel excludes the descendants, the Focus child's included,
    // so the node states its focus itself.
    final labelled = widget.semanticLabel != null;
    trigger = Semantics(
      enabled: true,
      button: true,
      expanded: isOpen,
      label: widget.semanticLabel,
      excludeSemantics: labelled,
      focusable: labelled ? node.canRequestFocus : null,
      focused: labelled ? node.hasFocus : null,
      onFocus: labelled && node.canRequestFocus ? node.requestFocus : null,
      onTap: _activate,
      child: trigger,
    );
    trigger = MouseRegion(
      onEnter: (_) => updateHoverState(true, null),
      onExit: (_) => updateHoverState(false, null),
      cursor: SystemMouseCursors.click,
      child: trigger,
    );

    return Shortcuts(
      shortcuts: PureIntentActions.button.shortcuts,
      child: Actions(
        actions: PureIntentActions.button.actions(onPressed: _handleKeyboardActivation),
        child: trigger,
      ),
    );
  }

  Widget _buildTrigger({required bool isOpen}) {
    if (!widget.openOnTap) {
      return PureStateScopeBuilder(
        value: PurePopoverState(states: const <WidgetState>{}, isOpen: isOpen),
        builder: widget.builder,
        child: widget.child,
      );
    }

    final childOwnedNode = _childOwnedTriggerNode;
    if (childOwnedNode != null) {
      return _buildChildOwnedTrigger(childOwnedNode, isOpen: isOpen);
    }

    // A Focus child whose node is not the trigger's must not add a tab stop.
    final child = _childIsFocus ? ExcludeFocusTraversal(child: widget.child!) : widget.child;

    return Semantics(
      expanded: isOpen,
      child: MergePureButtonSemantics(
        child: PureButton(
          onPressed: _toggle,
          focusNode: _returnNode,
          semanticLabel: widget.semanticLabel,
          builder: (context, buttonState, child) => PureStateScopeBuilder(
            value: PurePopoverState(states: buttonState.states, isOpen: isOpen),
            builder: widget.builder,
            child: child,
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nested = MenuController.maybeOf(context) != null;
    // A caller can give the trigger's semantics to an enclosing control.
    final groupTrigger = !widget.openOnTap && !MergePureButtonSemantics.isRequested(context);
    final anchor = RawMenuAnchor(
      controller: _menuController,
      childFocusNode: _returnNode,
      // An outside tap that closes nothing must reach the widget under it. All
      // anchors of a nested menu tree share one tap region, and any of them
      // that consumes wins, so a nested popover leaves the choice to the
      // outermost one.
      consumeOutsideTaps: !nested && widget.consumeOutsideTaps && widget.closeOnClickOutside,
      useRootOverlay: widget.useRootOverlay,
      onOpen: _handleOpen,
      onClose: _handleClose,
      onOpenRequested: _handleOpenRequested,
      onCloseRequested: _handleCloseRequested,
      overlayBuilder: (context, info) {
        final anchored = AnchoredOverlay.anchorInfo(context, info, anchorKey: widget.anchorKey);

        return buildPanelSemantics(
          AnchoredOverlay(
            info: anchored,
            positioning: widget.positioning,
            constrainToAvailableSpace: widget.constrainToAvailableSpace,
            closeOnTapOutside: widget.closeOnClickOutside,
            initialFocusNode: widget.initialFocusNode,
            avoidViewInsets: widget.avoidViewInsets,
            child: KeyedSubtree(key: overlayContentKey, child: widget.popoverBuilder(context, anchored)),
          ),
          groupTrigger: groupTrigger,
        );
      },
      // The trigger reads the open state from RawMenuAnchor's inherited scope,
      // so only this subtree rebuilds when the panel opens or closes.
      child: Builder(
        builder: (context) {
          final isOpen = MenuController.maybeIsOpenOf(context) ?? _menuController.isOpen;
          return buildTriggerSemantics(
            _buildTrigger(isOpen: isOpen),
            groupTrigger: groupTrigger,
            excluded: widget.excludeSemantics,
          );
        },
      ),
    );

    return buildAnchorSemantics(anchor, groupTrigger: groupTrigger, excluded: widget.excludeSemantics);
  }
}
