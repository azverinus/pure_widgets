import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../overlay/anchored_overlay.dart';
import '../overlay/overlay_base.dart';
import '../overlay/overlay_item.dart';
import '../overlay/overlay_scope.dart';
import '../overlay/overlay_typeahead.dart';
import '../overlay/positioning.dart';
import '../state/pure_state.dart';
import '../state/state_scope.dart';
import '../utils/intents.dart';
import '../utils/merge_pure_button_semantics.dart';
import 'pure_button.dart';

/// Immutable view passed to [PureSelect.builder].
class PureSelectState<T> extends PureState {
  /// Creates an immutable snapshot of select state.
  PureSelectState({required super.states, required this.isOpen, required this.value});

  /// Whether the overlay is currently open.
  final bool isOpen;

  /// Currently selected value, if any.
  final T? value;

  @override
  List<Object?> get props => [...super.props, isOpen, ValueKey(value)];

  /// Returns the nearest [PureSelectState] of the requested type.
  static PureSelectState<S> of<S>(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureSelectState] if available.
  static PureSelectState<S>? maybeOf<S>(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf<S>(BuildContext context) =>
      PureState.flagsOf<PureSelectState<S>>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf<S>(BuildContext context) =>
      PureState.maybeFlagsOf<PureSelectState<S>>(context);

  /// Whether a selection exists.
  bool get hasValue => value != null;
}

/// Immutable view passed to [PureSelectOption] builders.
class PureSelectOptionState<T> extends PureState {
  /// Creates an immutable snapshot for the option associated with [value].
  PureSelectOptionState({required super.states, required this.value});

  /// The option's value.
  final T value;

  @override
  List<Object?> get props => [...super.props, ValueKey(value)];

  /// Returns the nearest [PureSelectOptionState] of the requested type.
  static PureSelectOptionState<S> of<S>(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureSelectOptionState] if available.
  static PureSelectOptionState<S>? maybeOf<S>(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf<S>(BuildContext context) =>
      PureState.flagsOf<PureSelectOptionState<S>>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf<S>(BuildContext context) =>
      PureState.maybeFlagsOf<PureSelectOptionState<S>>(context);
}

/// Internal scope provided by [PureSelect] to its overlay subtree.
class _PureSelectScope<T> extends OverlayScope<T> {
  const _PureSelectScope({
    required super.child,
    required this.close,
    required this.closeOnSelect,
    required this.enabled,
    required this.selectedOptionFocusNode,
    this.onChanged,
    this.value,
  });

  /// Returns the [_PureSelectScope] that most tightly encloses the given [context].
  ///
  /// If no [PureSelect] ancestor is found, this method throws a [FlutterError].
  static _PureSelectScope<T> of<T>(BuildContext context) =>
      OverlayScope.of(context, scopeConsumer: PureSelectOption, scopeOwner: PureSelect);

  final VoidCallback close;
  final bool closeOnSelect;
  final bool enabled;

  /// The focus node of the selected option, which takes focus on open.
  final FocusNode selectedOptionFocusNode;
  final ValueChanged<T?>? onChanged;

  final T? value;

  @override
  bool updateShouldNotify(covariant _PureSelectScope<T> oldWidget) =>
      close != oldWidget.close ||
      closeOnSelect != oldWidget.closeOnSelect ||
      enabled != oldWidget.enabled ||
      selectedOptionFocusNode != oldWidget.selectedOptionFocusNode ||
      onChanged != oldWidget.onChanged ||
      value != oldWidget.value;
}

/// An option of a [PureSelect], placed inside [PureSelect.overlayBuilder].
///
/// The [value] of each option must be unique within its [PureSelect]: options
/// with equal values all show as selected and share one focus node. The type
/// argument must match the select's: in a `PureSelect<num>`, write
/// `PureSelectOption<num>(value: 1)`, since `PureSelectOption(value: 1)` infers
/// `int` and finds no `PureSelect<int>` above it.
///
/// Typing the start of an option's label moves focus to it. The label is
/// [typeaheadLabel], else [semanticLabel], else the text of a plain [Text]
/// child; an option with none of these is skipped.
class PureSelectOption<T> extends OverlayItem<T, PureSelectOptionState<T>> {
  /// Creates a selectable option associated with [value].
  const PureSelectOption({
    required super.value,
    super.key,
    super.enabled = true,
    super.semanticLabel,
    super.typeaheadLabel,
    super.child,
    super.builder,
  });

  /// Handles selection of this option.
  void _handleSelection(_PureSelectScope<T> scope) {
    scope.onChanged?.call(value);
    if (scope.closeOnSelect) {
      scope.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = _PureSelectScope.of<T>(context);

    final isSelected = scope.value == value;
    final effectiveEnabled = enabled && scope.enabled;
    final onPressed = effectiveEnabled ? () => _handleSelection(scope) : null;

    return buildButton(
      onPressed: onPressed,
      effectiveEnabled: effectiveEnabled,
      isSelected: isSelected,
      semanticsRole: SemanticsRole.menuItem,
      focusNode: isSelected ? scope.selectedOptionFocusNode : null,
      mapStates: (states) => PureSelectOptionState<T>(states: states, value: value),
    );
  }
}

/// Headless select (dropdown): a trigger button and a panel of
/// [PureSelectOption]s anchored to it.
///
/// The select draws nothing. [builder] or [child] renders the trigger inside a
/// [PureButton]; [overlayBuilder] renders the panel, which positions itself
/// against the trigger through [positioning].
///
/// ## Keyboard
///
/// On the trigger:
/// - **Space, Enter**: open or close the panel.
/// - **Alt+Arrow Down**: open the panel. **Alt+Arrow Up**, **Escape**: close it.
/// - Escape on a closed trigger is left to enclosing widgets, so a select
///   inside a dialog or popover lets Escape dismiss that.
/// - Arrow Up/Down on the trigger move focus to the neighbouring control, as
///   for any button; they do not open the panel.
///
/// In the panel:
/// - **Arrow Up/Down**: move between options. **Home/End**: first and last
///   option, scrolled into view. **Page Up/Down**: ten options at a time,
///   stopping at the first or last.
/// - **Enter, Space**: select the focused option.
/// - **Escape**, **Alt+Arrow Up**: close the panel.
/// - **Typing**: moves focus to the next option whose label starts with the
///   typed text (see [PureSelectOption]); Space extends a search under way.
/// - **Tab** cycles through the options inside the open panel.
///
/// ## Focus
///
/// Opening focuses the trigger, then the selected option, scrolled into view,
/// so Arrow Up and Arrow Down continue from it. Without a selected option, or
/// when it is disabled or not built yet, the first option that can take focus
/// does: a lazily built list builds only the options near its initial scroll
/// offset. Content in the panel that takes focus while it opens, such as a
/// field with `autofocus: true`, keeps it.
///
/// Hovering an option with the mouse focuses it, so the keyboard continues
/// from the pointer. When the panel closes, focus returns to the trigger
/// unless something else has claimed it (see [triggerFocusNode]).
///
/// ## Semantics
///
/// The trigger is one node: a button with the [semanticLabel] (or its text),
/// the expanded state and the selection as its value ([semanticValue]). The
/// panel is a menu whose options are menu items with a selected state, and
/// follows the trigger in traversal order. Give the trigger a [semanticLabel]
/// when it shows the selection as text, or the selection is read twice, as
/// the label and as the value. Do not wrap the select in a [MergeSemantics]:
/// the trigger merges itself, and merging it into another node leaves the
/// open panel without a parent node.
///
/// A tap outside the panel closes it (see [closeOnClickOutside]). A select in
/// another overlay's panel shares that panel's outside-tap region, so a tap
/// elsewhere in the outer panel leaves the select open.
///
/// ```dart
/// PureSelect<String>(
///   value: fruit,
///   onChanged: (value) => setState(() => fruit = value),
///   semanticLabel: 'Fruit',
///   builder: (context, state, child) => Text(state.value ?? 'Pick a fruit'),
///   overlayBuilder: (context, info) => const Column(
///     mainAxisSize: MainAxisSize.min,
///     children: [
///       PureSelectOption(value: 'apple', child: Text('Apple')),
///       PureSelectOption(value: 'banana', child: Text('Banana')),
///     ],
///   ),
/// )
/// ```
///
/// See also:
/// - [PureSelectOption], an option in the panel.
/// - [PureMenu], for menus of actions.
class PureSelect<T> extends StatefulWidget {
  /// Creates a headless select controlled by [value].
  const PureSelect({
    required this.overlayBuilder,
    super.key,
    this.child,
    this.builder,
    this.value,
    this.onChanged,
    this.closeOnSelect = true,
    this.closeOnClickOutside = true,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.triggerFocusNode,
    this.semanticLabel,
    this.semanticValue,
    this.positioning = const OverlayPositionConfig(alignment: OverlayAlignment.center),
    this.constrainToAvailableSpace = false,
    this.onOpen,
    this.onClose,
    this.open,
    this.onOpenChanged,
    this.onCanceled,
    this.onOpenRequested,
    this.onCloseRequested,
    this.consumeOutsideTaps = true,
    this.useRootOverlay = false,
    this.excludeSemantics = false,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The static trigger widget.
  final Widget? child;

  /// Builds the trigger surface.
  final ValueWidgetBuilder<PureSelectState<T>>? builder;

  /// Builds the overlay panel.
  final RawMenuAnchorOverlayBuilder overlayBuilder;

  /// The selected value, or null for no selection.
  ///
  /// The select is controlled: it shows this value and reports a new one
  /// through [onChanged], which the owner applies. Matches the
  /// [PureSelectOption] with an equal value, so option values must be unique.
  final T? value;

  /// Called with the option the user selects.
  ///
  /// When null, the select is disabled.
  final ValueChanged<T?>? onChanged;

  /// Whether selecting an option closes the panel.
  final bool closeOnSelect;

  /// Whether a tap outside the panel closes it.
  ///
  /// When false, such taps also pass through to the widget under them.
  final bool closeOnClickOutside;

  /// Whether the select is interactive.
  ///
  /// The select is also disabled when [onChanged] is null. Disabling an open
  /// select closes it.
  final bool enabled;

  /// The mouse cursor for the trigger when the select is interactive.
  ///
  /// Defaults to [SystemMouseCursors.click]. When the select is disabled, the
  /// trigger falls back to [SystemMouseCursors.basic].
  final MouseCursor mouseCursor;

  /// Focus node for the trigger.
  ///
  /// Opening the select focuses the trigger, and when the select closes,
  /// focus returns to it unless something else has claimed it: after Escape
  /// or a selection it returns, but if the user clicked a text field outside
  /// the panel, or a callback such as [onChanged] focused another node, that
  /// focus stays. When null, the trigger uses a node of its own.
  final FocusNode? triggerFocusNode;

  /// Semantic label for the trigger.
  ///
  /// When non-null, replaces the text of the trigger's descendants.
  final String? semanticLabel;

  /// Human-readable value announced for the current selection.
  ///
  /// When null, the trigger falls back to [value]?.toString().
  final String? semanticValue;

  /// Overlay positioning configuration.
  final OverlayPositionConfig positioning;

  /// Whether to lay the overlay panel out within the space it can use.
  ///
  /// By default the panel can be as large as the whole overlay, so one taller
  /// than the space beside the trigger slides over the trigger. When true, the
  /// panel is capped at the space on the side [positioning] resolves to, after
  /// its side offset and collision padding, so a scrollable panel scrolls
  /// there. With collision avoidance, if neither side has
  /// [OverlayPositionConfig.minimumAvailableHeight] of room, the panel may
  /// overlap the trigger within the collision-padded overlay bounds instead.
  ///
  /// When both this flag and [OverlayPositionConfig.avoidCollisions] are true
  /// (the default), the panel is also never wider than the collision-padded
  /// overlay. Content that cannot scroll overflows the capped panel. See
  /// [OverlayPositioner.constrainToAvailableSpace].
  final bool constrainToAvailableSpace;

  /// Called when the panel opens.
  final VoidCallback? onOpen;

  /// Called when the panel closes.
  ///
  /// Not called when the select is removed from the tree while open.
  final VoidCallback? onClose;

  /// Controls whether the panel is open.
  ///
  /// When null, the select manages its own open state and reports changes
  /// through [onOpenChanged]. When non-null, every open and close becomes a
  /// request to [onOpenChanged], and the panel follows this value once the
  /// owner sets it. The requests include the closes [RawMenuAnchor] starts
  /// itself: Escape, a tap outside, a view resize, and an ancestor scroll,
  /// which requests once when scrolling starts and again when it ends.
  /// Changes the owner makes to this value are not echoed through
  /// [onOpenChanged]. A disabled select stays closed whatever this says.
  final bool? open;

  /// Called when the panel opens or closes ([open] null), or with the open
  /// state the user asks for ([open] non-null).
  final ValueChanged<bool>? onOpenChanged;

  /// Called when the panel closes without a selection.
  final VoidCallback? onCanceled;

  /// Intercepts open requests so callers can coordinate custom transitions.
  ///
  /// For a controlled select, this runs once the owner has set [open] to true.
  final RawMenuAnchorOpenRequestedCallback? onOpenRequested;

  /// Intercepts close requests so callers can coordinate custom transitions.
  ///
  /// For a controlled select, this runs once the owner has set [open] to
  /// false. Not called for a select that is already closed, such as one an
  /// enclosing overlay hid together with its own panel.
  final RawMenuAnchorCloseRequestedCallback? onCloseRequested;

  /// Whether a tap outside that closes the panel is consumed, so it does not
  /// also reach the widget under it.
  ///
  /// Has no effect when [closeOnClickOutside] is false: taps that close
  /// nothing always pass through. A select inside another overlay's panel
  /// leaves this to the outermost one.
  final bool consumeOutsideTaps;

  /// Whether to show the panel in the root [Overlay] instead of the nearest.
  ///
  /// A select inside another overlay's panel uses the outermost anchor's
  /// choice, as [RawMenuAnchor] does.
  final bool useRootOverlay;

  /// Whether to hide the trigger from accessibility services.
  final bool excludeSemantics;

  @override
  State<PureSelect<T>> createState() => _PureSelectState<T>();
}

class _PureSelectState<T> extends State<PureSelect<T>> with OverlayStateMixin<PureSelect<T>> {
  final _menuController = MenuController();

  // The trigger's node when the caller gives none. Created on first use.
  FocusNode? _internalTriggerFocusNode;
  FocusNode get _triggerFocusNode =>
      widget.triggerFocusNode ?? (_internalTriggerFocusNode ??= FocusNode(debugLabel: 'PureSelect trigger (internal)'));

  // Handed to the selected option, so the panel can open focused on it.
  final _selectedOptionFocusNode = FocusNode(debugLabel: 'PureSelect selected option');

  /// Number of items to jump when pressing PageUp/PageDown.
  static const int _pageJumpSize = 10;

  // Whether a close went to widget.onCloseRequested and its hideOverlay has
  // not run yet: the panel is held open, for example by an exit animation.
  bool _closeHeld = false;

  @override
  void dispose() {
    _internalTriggerFocusNode?.dispose();
    _selectedOptionFocusNode.dispose();
    super.dispose();
  }

  bool get _isEnabled => widget.enabled && widget.onChanged != null;

  /// The open state the owner asked for, or null when uncontrolled.
  bool? get _controlledOpen => widget.open == null ? null : _isEnabled && widget.open!;

  void _requestOpen(bool open) {
    if (open == _menuController.isOpen || (open && !_isEnabled)) {
      return;
    }
    open ? _menuController.open() : _menuController.close();
  }

  void _toggle() {
    if (_isEnabled && OverlayTriggerScope.shouldReopen(context, widget)) {
      _menuController.open();
    } else {
      _requestOpen(!_menuController.isOpen);
    }
  }

  // Every open and close, including the ones RawMenuAnchor starts itself
  // (Escape, outside taps, ancestor scroll, view resize), arrives here. A
  // request that disagrees with the controlled state goes to the owner.
  void _handleOpenRequested(Offset? position, VoidCallback showOverlay) {
    if (_controlledOpen == false) {
      if (_isEnabled) {
        widget.onOpenChanged?.call(true);
      }

      return;
    }
    final closeHeld = _closeHeld;
    _closeHeld = false;
    handleOpenRequested(
      isOpen: () => _menuController.isOpen,
      position: position,
      showOverlay: showOverlay,
      onOpenRequested: widget.onOpenRequested,
      closeHeld: closeHeld,
    );
  }

  void _handleCloseRequested(VoidCallback hideOverlay) {
    // Flutter also sends close requests to anchors that are not open, such
    // as this select while an enclosing anchor opens or closes.
    if (!_menuController.isOpen) {
      hideOverlay();

      return;
    }
    if (_controlledOpen ?? false) {
      widget.onOpenChanged?.call(false);

      return;
    }
    _closeHeld = widget.onCloseRequested != null;
    handleCloseRequested(
      controller: _menuController,
      onCloseRequested: widget.onCloseRequested,
      hideOverlay: hideOverlay,
    );
  }

  void _scheduleControlledSync() {
    if (_controlledOpen == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final shouldOpen = _controlledOpen;
      if (shouldOpen == null) {
        return;
      }
      if (shouldOpen && _menuController.isOpen && _closeHeld) {
        // The owner reopened while the panel is held open by its close:
        // request an open, so onOpenRequested can reverse the exit.
        _menuController.open();

        return;
      }
      if (shouldOpen != _menuController.isOpen) {
        shouldOpen ? _menuController.open() : _menuController.close();
      }
    });
  }

  void _handleOpen() {
    _closeHeld = false;
    handleOpen(widget.onOpen);
    if (_controlledOpen == null) {
      widget.onOpenChanged?.call(true);
    }
  }

  void _handleClose() {
    _closeHeld = false;
    handleClose(onClose: widget.onClose, onCanceled: widget.onCanceled, triggerFocusNode: _triggerFocusNode);
    if (_controlledOpen == null) {
      widget.onOpenChanged?.call(false);
    } else {
      // A held close that finishes after the owner asked to open again.
      _scheduleControlledSync();
    }
  }

  void _handleSelection(T? value) {
    markSelectionMade();
    widget.onChanged?.call(value);
  }

  void _movePage({required bool forward}) {
    if (!_menuController.isOpen) {
      return;
    }
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) {
      return;
    }
    final focusScope = FocusScope.of(focusContext);
    final policy = FocusTraversalGroup.maybeOf(focusContext);
    // The panel's traversal wraps around; a page move stops at the edge.
    final edge = forward
        ? policy?.findLastFocus(focusScope, ignoreCurrentFocus: true)
        : policy?.findFirstFocus(focusScope, ignoreCurrentFocus: true);
    for (var i = 0; i < _pageJumpSize && focusScope.focusedChild != edge; i++) {
      forward ? focusScope.nextFocus() : focusScope.previousFocus();
    }
  }

  @override
  void didUpdateWidget(covariant PureSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEnabled && _menuController.isOpen) {
      _requestOpen(false);
    }
    if (widget.open != oldWidget.open ||
        widget.enabled != oldWidget.enabled ||
        widget.onChanged != oldWidget.onChanged) {
      _scheduleControlledSync();
    }
  }

  Widget _buildPanel(BuildContext context, RawMenuOverlayInfo info) => AnchoredOverlay(
    info: info,
    positioning: widget.positioning,
    constrainToAvailableSpace: widget.constrainToAvailableSpace,
    closeOnTapOutside: widget.closeOnClickOutside,
    initialFocusNode: _selectedOptionFocusNode,
    child: KeyedSubtree(
      key: overlayContentKey,
      child: Semantics(
        role: SemanticsRole.menu,
        container: true,
        explicitChildNodes: true,
        // Preserve a child boundary while transitions hide option semantics.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: _PureSelectScope<T>(
            close: () => _requestOpen(false),
            closeOnSelect: widget.closeOnSelect,
            enabled: _isEnabled,
            selectedOptionFocusNode: _selectedOptionFocusNode,
            onChanged: _handleSelection,
            value: widget.value,
            child: OverlayTypeahead(child: Builder(builder: (context) => widget.overlayBuilder(context, info))),
          ),
        ),
      ),
    ),
  );

  Widget _buildTrigger(BuildContext context, {required bool isOpen}) {
    final button = PureButton(
      onPressed: _isEnabled ? _toggle : null,
      enabled: _isEnabled,
      mouseCursor: widget.mouseCursor,
      focusNode: _triggerFocusNode,
      semanticLabel: widget.semanticLabel,
      builder: (context, buttonState, child) => PureStateScopeBuilder(
        value: PureSelectState<T>(states: buttonState.states, isOpen: isOpen, value: widget.value),
        builder: widget.builder,
        child: child,
      ),
      child: widget.child,
    );
    if (widget.excludeSemantics) {
      // Inside the anchor, so the portal's traversal-parent node stays and
      // the panel keeps a parent in the semantics tree.
      return ExcludeSemantics(child: button);
    }

    // Merges up into the node _mergeTriggerSemantics forms around the anchor.
    // The open state is read here, under the anchor, so it needs no setState.
    return Semantics(
      expanded: isOpen,
      child: MergePureButtonSemantics(child: button),
    );
  }

  // Flutter exposes SemanticsRole.comboBox, but debug semantics still throw
  // "Missing checks for role SemanticsRole.comboBox" (flutter/flutter#172918).
  // The trigger is one merged node: button, label, actions, focus, expanded
  // state and value.
  //
  // The merge wraps the whole anchor, so its node also takes the anchor's
  // traversal-parent identifier and the panel follows the trigger in
  // traversal order. Nothing inside is a container: a container folded into a
  // merge still reaches the platform without a parent, which the macOS
  // accessibility bridge rejects.
  Widget _mergeTriggerSemantics(Widget anchor) => widget.excludeSemantics
      ? anchor
      : MergeSemantics(
          child: Semantics(value: widget.semanticValue ?? widget.value?.toString(), child: anchor),
        );

  @override
  Widget build(BuildContext context) {
    _scheduleControlledSync();
    final nested = MenuController.maybeOf(context) != null;

    return Shortcuts(
      shortcuts: PureIntentActions.select.shortcuts,
      child: Actions(
        actions: PureIntentActions.select.actions(
          onOpenOverlay: _isEnabled ? () => _requestOpen(true) : null,
          onPageUp: () => _movePage(forward: false),
          onPageDown: () => _movePage(forward: true),
        ),
        child: _mergeTriggerSemantics(
          RawMenuAnchor(
            controller: _menuController,
            childFocusNode: _triggerFocusNode,
            // An outside tap that closes nothing must reach the widget under
            // it. All anchors of a nested tree share one tap region, and any of
            // them that consumes wins, so a nested select leaves the choice to
            // the outermost anchor.
            consumeOutsideTaps: !nested && widget.consumeOutsideTaps && widget.closeOnClickOutside,
            useRootOverlay: widget.useRootOverlay,
            onOpen: _handleOpen,
            onClose: _handleClose,
            onOpenRequested: _handleOpenRequested,
            onCloseRequested: _handleCloseRequested,
            overlayBuilder: _buildPanel,
            // The trigger reads the open state from RawMenuAnchor's inherited
            // scope, so only this subtree rebuilds when the panel opens or
            // closes.
            child: Builder(
              builder: (context) {
                final isOpen = MenuController.maybeIsOpenOf(context) ?? _menuController.isOpen;

                // RawMenuAnchor binds Escape around an open anchor to closing
                // the whole menu tree, which for a select in a popover or menu
                // panel closes that panel too. Escape on the trigger closes this
                // select only, and only while it is open: on a closed trigger
                // it reaches enclosing dismiss actions.
                // Alt+Arrow Up only closes an open select: on a closed one it
                // must not dismiss an enclosing popover or dialog as Escape
                // does.
                return Shortcuts(
                  shortcuts: {
                    if (!isOpen)
                      const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true):
                          const DoNothingAndStopPropagationIntent(),
                  },
                  child: Actions(
                    actions: {
                      if (isOpen)
                        DismissIntent: CallbackAction<DismissIntent>(
                          onInvoke: (_) {
                            _requestOpen(false);

                            return null;
                          },
                        ),
                    },
                    child: _buildTrigger(context, isOpen: isOpen),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
