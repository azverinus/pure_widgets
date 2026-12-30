import 'dart:async';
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
import '../utils/merge_pure_button_semantics.dart';
import 'pure_button.dart';

/// Immutable view passed to [PureMenu.builder] and [PureMenuSubmenu.builder].
class PureMenuState extends PureState {
  /// Creates an immutable snapshot of menu interaction state.
  PureMenuState({required super.states, required this.isOpen});

  /// Whether the overlay is currently open.
  final bool isOpen;

  @override
  List<Object?> get props => [...super.props, isOpen];

  /// Returns the nearest [PureMenuState] provided by [PureStateScope].
  static PureMenuState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureMenuState] if available.
  static PureMenuState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) => PureState.flagsOf<PureMenuState>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PureMenuState>(context);
}

/// Immutable view passed to the builders of [PureMenuItem],
/// [PureMenuCheckboxItem] and [PureMenuRadioItem].
class PureMenuItemState<T> extends PureState {
  /// Creates an immutable snapshot for the menu item associated with [value].
  PureMenuItemState({required super.states, required this.value});

  /// The menu item's value.
  final T value;

  @override
  List<Object?> get props => [...super.props, ValueKey(value)];

  /// Returns the nearest [PureMenuItemState] of the requested type.
  static PureMenuItemState<S> of<S>(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureMenuItemState] if available.
  static PureMenuItemState<S>? maybeOf<S>(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf<S>(BuildContext context) =>
      PureState.flagsOf<PureMenuItemState<S>>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf<S>(BuildContext context) =>
      PureState.maybeFlagsOf<PureMenuItemState<S>>(context);
}

/// Internal scope provided by [PureMenu] and [PureMenuSubmenu] to their panels.
class _PureMenuScope<T> extends OverlayScope<T> {
  const _PureMenuScope({
    required this.onSelected,
    required this.reportsSelection,
    required this.markSelection,
    required this.controller,
    required this.rootController,
    required super.child,
    this.submenu,
  });

  /// Returns the [_PureMenuScope] that most tightly encloses the given [context].
  ///
  /// If no [PureMenu] ancestor is found, throws a descriptive [FlutterError].
  static _PureMenuScope<T> of<T>(BuildContext context, Type consumer) =>
      OverlayScope.of(context, scopeConsumer: consumer, scopeOwner: PureMenu<T>);

  static _PureMenuScope<T>? maybeOf<T>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PureMenuScope<T>>();

  /// Reports an activated item's value and marks the selection on every menu
  /// up to the root.
  final ValueChanged<T> onSelected;

  /// Whether some menu up to the root has an `onSelected` callback, so an
  /// item without a callback of its own still reports somewhere.
  final bool reportsSelection;

  /// Marks a selection on every menu up to the root, so none of them reports
  /// the coming close as a cancel.
  final VoidCallback markSelection;

  /// The controller of the panel this scope covers.
  final MenuController controller;

  /// The controller of the outermost menu.
  final MenuController rootController;

  /// The submenu whose panel this scope covers; null in the root panel.
  final _PureMenuSubmenuState<T>? submenu;

  void closeAll() => rootController.close();

  @override
  bool updateShouldNotify(covariant _PureMenuScope<T> oldWidget) =>
      onSelected != oldWidget.onSelected ||
      reportsSelection != oldWidget.reportsSelection ||
      markSelection != oldWidget.markSelection ||
      controller != oldWidget.controller ||
      rootController != oldWidget.rootController ||
      submenu != oldWidget.submenu;
}

/// An action item in a [PureMenu] panel.
///
/// Activating it reports [value] to [PureMenu.onSelected] and, unless
/// [closeOnActivate] is false, closes the whole menu. An item that stays
/// open is disabled when neither this menu nor an ancestor handles selection.
class PureMenuItem<T> extends OverlayItem<T, PureMenuItemState<T>> {
  /// Creates a menu item associated with [value].
  const PureMenuItem({
    required super.value,
    super.key,
    super.enabled = true,
    super.semanticLabel,
    super.typeaheadLabel,
    super.child,
    super.builder,
    this.closeOnActivate = true,
  });

  /// Whether the menu closes when this item is activated.
  ///
  /// Defaults to true. Set to false to keep the menu open after this item is
  /// selected, for toggle actions or when the menu holds interactive content.
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) {
    final menu = _PureMenuScope.of<T>(context, PureMenuItem<T>);
    final effectiveEnabled = enabled && (closeOnActivate || menu.reportsSelection);

    void activate() {
      menu.onSelected(value);
      if (closeOnActivate) {
        menu.closeAll();
      }
    }

    return buildButton(
      onPressed: effectiveEnabled ? activate : null,
      effectiveEnabled: effectiveEnabled,
      semanticsRole: SemanticsRole.menuItem,
      mapStates: (states) => PureMenuItemState<T>(states: states, value: value),
    );
  }
}

/// A checkable item in a [PureMenu].
class PureMenuCheckboxItem<T> extends OverlayItem<T, PureMenuItemState<T>> {
  /// Creates a controlled menu checkbox item.
  const PureMenuCheckboxItem({
    required super.value,
    required this.checked,
    super.key,
    this.onChanged,
    this.closeOnActivate = true,
    super.enabled = true,
    super.semanticLabel,
    super.typeaheadLabel,
    super.child,
    super.builder,
  });

  /// Whether the item is checked.
  final bool checked;

  /// Called with the toggled checked value.
  final ValueChanged<bool>? onChanged;

  /// Whether activation closes the whole menu.
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) {
    final menu = _PureMenuScope.of<T>(context, PureMenuCheckboxItem<T>);
    final effectiveEnabled = enabled && (onChanged != null || menu.reportsSelection);

    void activate() {
      menu.onSelected(value);
      onChanged?.call(!checked);
      if (closeOnActivate) {
        menu.closeAll();
      }
    }

    return buildButton(
      onPressed: effectiveEnabled ? activate : null,
      effectiveEnabled: effectiveEnabled,
      isChecked: checked,
      semanticsRole: SemanticsRole.menuItemCheckbox,
      mapStates: (states) => PureMenuItemState<T>(states: states, value: value),
    );
  }
}

/// Provides controlled selection state to [PureMenuRadioItem] descendants.
class PureMenuRadioGroup<T> extends InheritedWidget {
  /// Creates a typed menu radio group.
  const PureMenuRadioGroup({
    required this.value,
    required this.onChanged,
    required super.child,
    super.key,
    this.enabled = true,
  });

  /// The selected item value.
  final T value;

  /// Called when an item requests selection.
  final ValueChanged<T>? onChanged;

  /// Whether items in the group can be activated.
  final bool enabled;

  /// Returns the nearest radio group of type [S].
  static PureMenuRadioGroup<S> of<S>(BuildContext context) {
    final group = context.dependOnInheritedWidgetOfExactType<PureMenuRadioGroup<S>>();
    assert(group != null, 'PureMenuRadioItem<$S> requires a PureMenuRadioGroup<$S>.');

    return group!;
  }

  @override
  bool updateShouldNotify(PureMenuRadioGroup<T> oldWidget) =>
      value != oldWidget.value || onChanged != oldWidget.onChanged || enabled != oldWidget.enabled;
}

/// A mutually exclusive item in a [PureMenuRadioGroup].
class PureMenuRadioItem<T> extends OverlayItem<T, PureMenuItemState<T>> {
  /// Creates a typed menu radio item.
  const PureMenuRadioItem({
    required super.value,
    super.key,
    this.closeOnActivate = true,
    super.enabled = true,
    super.semanticLabel,
    super.typeaheadLabel,
    super.child,
    super.builder,
  });

  /// Whether activation closes the whole menu.
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) {
    final menu = _PureMenuScope.of<T>(context, PureMenuRadioItem<T>);
    final group = PureMenuRadioGroup.of<T>(context);
    final checked = group.value == value;
    final effectiveEnabled = enabled && group.enabled && (group.onChanged != null || menu.reportsSelection);

    void activate() {
      menu.onSelected(value);
      group.onChanged?.call(value);
      if (closeOnActivate) {
        menu.closeAll();
      }
    }

    return buildButton(
      onPressed: effectiveEnabled ? activate : null,
      effectiveEnabled: effectiveEnabled,
      isChecked: checked,
      inMutuallyExclusiveGroup: true,
      semanticsRole: SemanticsRole.menuItemRadio,
      mapStates: (states) => PureMenuItemState<T>(states: states, value: value),
    );
  }
}

class _OpenSubmenuIntent extends Intent {
  const _OpenSubmenuIntent();
}

class _CloseSubmenuIntent extends Intent {
  const _CloseSubmenuIntent();
}

/// A recursively nestable submenu inside a [PureMenu] panel.
///
/// Its trigger is a menu item that opens a nested panel built by
/// [overlayBuilder]: on tap, Enter or Space, on the forward arrow (Arrow Right,
/// Arrow Left in right-to-left text), and after [hoverDelay] when the pointer
/// moves over it. Opening by key or tap focuses the first item of the panel;
/// opening by hover leaves focus on the trigger, so the keys continue in the
/// parent panel and the forward arrow enters the submenu. The panel opens on
/// the trailing side of the trigger by default.
///
/// The panel closes, returning focus to the trigger, on the back arrow,
/// Escape, a tap on the trigger, the trigger becoming disabled, or its
/// [controller]. After a tap or key closes it, hovering the trigger opens it
/// again only once the pointer has left the trigger. It closes after
/// [hoverDelay] when the pointer leaves both the trigger and the panel; then
/// focus still inside the panel moves to the parent panel. A submenu stays
/// open while the pointer is over any panel nested in it, and opening a
/// sibling submenu closes it. Activating an item in it closes the whole menu.
///
/// Give it the type argument of its [PureMenu]: a submenu has no value to
/// infer it from, and `PureMenuSubmenu` inside a `PureMenu<String>` is a
/// `PureMenuSubmenu<dynamic>` that finds no menu.
class PureMenuSubmenu<T> extends StatefulWidget {
  /// Creates a submenu with a menu-item trigger.
  const PureMenuSubmenu({
    required this.overlayBuilder,
    super.key,
    this.child,
    this.builder,
    this.controller,
    this.enabled = true,
    this.hoverDelay = const Duration(milliseconds: 100),
    this.positioning = const OverlayPositionConfig(side: OverlaySide.end, sideOffset: 4),
    this.focusNode,
    this.semanticLabel,
    this.typeaheadLabel,
    this.onOpen,
    this.onClose,
    this.onOpenRequested,
    this.onCloseRequested,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// Static trigger content.
  final Widget? child;

  /// Builds the trigger with its current interaction and open state.
  final ValueWidgetBuilder<PureMenuState>? builder;

  /// Builds the nested menu panel.
  final RawMenuAnchorOverlayBuilder overlayBuilder;

  /// Optional controller for programmatic submenu control.
  final MenuController? controller;

  /// Whether the submenu can be opened, by the user or its [controller].
  final bool enabled;

  /// Delay before pointer hover opens or closes the submenu.
  final Duration hoverDelay;

  /// Placement of the nested panel relative to the submenu trigger.
  final OverlayPositionConfig positioning;

  /// Optional focus node for the submenu trigger.
  final FocusNode? focusNode;

  /// Accessible name for the submenu trigger.
  ///
  /// When non-null, replaces the text of the trigger's descendants.
  final String? semanticLabel;

  /// The label type-to-focus in the parent panel matches against.
  ///
  /// Falls back to [semanticLabel], then to [child]'s text when it is a plain
  /// [Text]. With no label the trigger is never matched.
  final String? typeaheadLabel;

  /// Called after the submenu opens.
  final VoidCallback? onOpen;

  /// Called after the submenu closes.
  final VoidCallback? onClose;

  /// Intercepts open requests so callers can coordinate custom transitions.
  ///
  /// The panel shows when `showOverlay` is called; then [onOpen] runs. While
  /// a request is pending, further hover can request again, so make it safe
  /// to call more than once. Not called while [enabled] is false. When null,
  /// the submenu shows at once.
  final RawMenuAnchorOpenRequestedCallback? onOpenRequested;

  /// Intercepts close requests so callers can coordinate custom transitions.
  ///
  /// Runs whenever the open submenu is asked to close: by the back arrow,
  /// Escape, the pointer leaving, a sibling submenu opening, the trigger
  /// becoming disabled, or its [controller]. The panel stays mounted and
  /// [MenuController.isOpen] stays true until `hideOverlay` is called; then
  /// [onClose] runs and focus returns as usual. A closing panel should not
  /// take focus or input. Because the submenu is still open, its own hover and
  /// keys do not reopen it until then, as on [PureMenu]. When the whole menu
  /// closes, the submenu hides with the root panel even if `hideOverlay` has
  /// not been called yet.
  ///
  /// When null, the submenu hides at once.
  final RawMenuAnchorCloseRequestedCallback? onCloseRequested;

  @override
  State<PureMenuSubmenu<T>> createState() => _PureMenuSubmenuState<T>();
}

class _PureMenuSubmenuState<T> extends State<PureMenuSubmenu<T>> {
  final MenuController _internalController = MenuController();
  final GlobalKey _overlayKey = GlobalKey(debugLabel: 'PureMenuSubmenu panel');
  FocusNode? _internalFocusNode;
  Timer? _hoverTimer;
  bool _focusFirstOnOpen = false;
  bool _isTriggerHovered = false;
  bool _isOverlayHovered = false;
  bool _closedFromHover = false;
  // Opened by hover: the panel leaves focus on the trigger.
  bool _openedByHover = false;
  // Closed by a tap or key while the pointer rests on the trigger: hover does
  // not reopen it until the pointer leaves.
  bool _hoverOpenSuppressed = false;
  late _PureMenuScope<T> _parentMenu;

  MenuController get _controller => widget.controller ?? _internalController;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode(debugLabel: 'PureMenuSubmenu trigger'));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parentMenu = _PureMenuScope.of<T>(context, PureMenuSubmenu<T>);
  }

  @override
  void didUpdateWidget(covariant PureMenuSubmenu<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _controller.isOpen) {
      _close();
    }
  }

  @override
  void dispose() {
    _cancelHoverTimer();
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _cancelHoverTimer() {
    _hoverTimer?.cancel();
    _hoverTimer = null;
  }

  void _cancelAncestorHoverTimers() {
    for (var ancestor = _parentMenu.submenu; ancestor != null; ancestor = ancestor._parentMenu.submenu) {
      ancestor._cancelHoverTimer();
    }
  }

  void _open({required bool focusFirst}) {
    if (!widget.enabled) {
      return;
    }
    _cancelHoverTimer();
    _closedFromHover = false;
    _openedByHover = !focusFirst && !_controller.isOpen;
    _focusFirstOnOpen = _focusFirstOnOpen || focusFirst;
    if (_controller.isOpen) {
      if (_focusFirstOnOpen) {
        _scheduleFirstItemFocus();
      }

      return;
    }
    _parentMenu.controller.closeChildren();
    _controller.open();
  }

  void _close({bool fromHover = false}) {
    _cancelHoverTimer();
    _closedFromHover = fromHover;
    if (!fromHover && _isTriggerHovered && _controller.isOpen) {
      _hoverOpenSuppressed = true;
    }
    _controller.close();
  }

  void _toggle() => _controller.isOpen ? _close() : _open(focusFirst: true);

  void _scheduleHoverOpen() {
    _cancelHoverTimer();
    _hoverTimer = Timer(widget.hoverDelay, () {
      _hoverTimer = null;
      if (mounted) {
        _open(focusFirst: false);
      }
    });
  }

  void _scheduleHoverClose() {
    _cancelHoverTimer();
    _hoverTimer = Timer(widget.hoverDelay, () {
      _hoverTimer = null;
      if (mounted) {
        _close(fromHover: true);
      }
    });
  }

  /// Schedules a close for this level and every ancestor submenu that the
  /// pointer is no longer over.
  void _scheduleHoverCloseUpward() {
    if (!_isTriggerHovered && !_isOverlayHovered) {
      _scheduleHoverClose();
    }
    _parentMenu.submenu?._scheduleHoverCloseUpward();
  }

  void _handleTriggerEnter() {
    _isTriggerHovered = true;
    _cancelHoverTimer();
    _cancelAncestorHoverTimers();
  }

  // Hover enter also fires when items scroll under a resting pointer, so only
  // a hover that moves the pointer focuses the trigger and opens the submenu.
  void _handleTriggerHover(PointerHoverEvent event) {
    if (!widget.enabled || event.delta == Offset.zero) {
      return;
    }
    // The hovered row is the focused one, as for the other items.
    AnchoredOverlay.focusItem(context, _focusNode);
    if (!_controller.isOpen && _hoverTimer == null && !_hoverOpenSuppressed) {
      _scheduleHoverOpen();
    }
  }

  void _handleTriggerExit() {
    _isTriggerHovered = false;
    _hoverOpenSuppressed = false;
    _scheduleHoverCloseUpward();
  }

  void _handleOverlayEnter() {
    _isOverlayHovered = true;
    _cancelHoverTimer();
    _cancelAncestorHoverTimers();
  }

  void _handleOverlayExit() {
    _isOverlayHovered = false;
    _scheduleHoverCloseUpward();
  }

  // Focuses the first item of the panel: now when it is built, else after the
  // frame that builds it.
  void _scheduleFirstItemFocus() {
    if (_focusFirstItem()) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusFirstItem());
  }

  bool _focusFirstItem() {
    final overlayContext = _overlayKey.currentContext;
    if (!mounted || !_controller.isOpen || overlayContext == null) {
      return false;
    }
    AnchoredOverlay.focusFirstItem(overlayContext);
    _focusFirstOnOpen = false;

    return true;
  }

  void _handleOpen() {
    if (mounted) {
      setState(() {});
    }
    widget.onOpen?.call();
    if (_focusFirstOnOpen) {
      _scheduleFirstItemFocus();
    }
  }

  void _handleClose() {
    final closedFromHover = _closedFromHover || (_hoverTimer != null && !_isTriggerHovered && !_isOverlayHovered);
    _cancelHoverTimer();
    _closedFromHover = false;
    _openedByHover = false;
    _isOverlayHovered = false;
    if (mounted) {
      setState(() {});
    }
    widget.onClose?.call();
    // Focus still inside the closing panel would otherwise be lost. A close by
    // the pointer leaving moves it to the parent panel, not to the trigger the
    // pointer is no longer on; any other close returns it to the trigger.
    final overlayContext = _overlayKey.currentContext;
    if (overlayContext != null && FocusScope.of(overlayContext, createDependency: false).hasFocus) {
      if (closedFromHover) {
        if (mounted) {
          AnchoredOverlay.focusContainer(context);
        }
      } else if (mounted) {
        _focusNode.requestFocus();
      }
    }
    _focusFirstOnOpen = false;
  }

  void _handleOpenRequested(Offset? position, VoidCallback showOverlay) {
    if (!widget.enabled) {
      return;
    }
    final onOpenRequested = widget.onOpenRequested;
    if (onOpenRequested == null) {
      showOverlay();
    } else {
      onOpenRequested(position, showOverlay);
    }
  }

  void _handleCloseRequested(VoidCallback hideOverlay) {
    handleCloseRequested(controller: _controller, onCloseRequested: widget.onCloseRequested, hideOverlay: hideOverlay);
  }

  Map<ShortcutActivator, Intent> _shortcuts(TextDirection direction) => {
    SingleActivator(direction == TextDirection.ltr ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft):
        const _OpenSubmenuIntent(),
    SingleActivator(direction == TextDirection.ltr ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight):
        const _CloseSubmenuIntent(),
  };

  Object? _invokeClose(Intent _) {
    _close();

    return null;
  }

  Map<Type, Action<Intent>> _actions({required bool closing}) => {
    _OpenSubmenuIntent: CallbackAction<_OpenSubmenuIntent>(
      onInvoke: (_) {
        _open(focusFirst: true);

        return null;
      },
    ),
    // The back arrow and Escape close this submenu, one level. On the trigger
    // they are bound only while the submenu is open, so that on a closed
    // trigger they reach the parent panel and close that one. In the panel
    // Escape goes through [_close] too, so a close it starts is never taken
    // for a hover close.
    if (closing) ...{
      _CloseSubmenuIntent: CallbackAction<_CloseSubmenuIntent>(onInvoke: _invokeClose),
      DismissIntent: CallbackAction<DismissIntent>(onInvoke: _invokeClose),
    },
  };

  Widget _buildPanel(BuildContext context, RawMenuOverlayInfo info, TextDirection direction) => AnchoredOverlay(
    info: info,
    positioning: widget.positioning,
    focusOnOpen: !_openedByHover,
    child: Shortcuts(
      shortcuts: _shortcuts(direction),
      child: Actions(
        actions: _actions(closing: true),
        child: MouseRegion(
          key: _overlayKey,
          onEnter: (_) => _handleOverlayEnter(),
          onExit: (_) => _handleOverlayExit(),
          child: Semantics(
            role: SemanticsRole.menu,
            container: true,
            explicitChildNodes: true,
            // Preserve a child boundary while transitions hide item semantics.
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: _PureMenuScope<T>(
                onSelected: _parentMenu.onSelected,
                reportsSelection: _parentMenu.reportsSelection,
                markSelection: _parentMenu.markSelection,
                controller: _controller,
                rootController: _parentMenu.rootController,
                submenu: this,
                child: OverlayTypeahead(child: Builder(builder: (context) => widget.overlayBuilder(context, info))),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final isOpen = _controller.isOpen;
    final child = widget.child;
    final typeaheadLabel = widget.typeaheadLabel ?? widget.semanticLabel ?? (child is Text ? child.data : null);

    final trigger = TypeaheadItem(
      label: typeaheadLabel,
      focusNode: _focusNode,
      builder: (context, focusNode) => MouseRegion(
        onEnter: (_) => _handleTriggerEnter(),
        onHover: _handleTriggerHover,
        onExit: (_) => _handleTriggerExit(),
        child: MergeSemantics(
          child: Semantics(
            role: SemanticsRole.menuItem,
            expanded: isOpen,
            child: PureButton(
              onPressed: widget.enabled ? _toggle : null,
              enabled: widget.enabled,
              focusNode: focusNode,
              semanticLabel: widget.semanticLabel,
              builder: (context, state, child) => PureStateScopeBuilder(
                value: PureMenuState(states: state.states, isOpen: isOpen),
                builder: widget.builder,
                child: child,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );

    return RawMenuAnchor(
      controller: _controller,
      childFocusNode: _focusNode,
      onOpen: _handleOpen,
      onClose: _handleClose,
      onOpenRequested: _handleOpenRequested,
      onCloseRequested: _handleCloseRequested,
      overlayBuilder: (context, info) => _buildPanel(context, info, direction),
      child: Shortcuts(
        shortcuts: _shortcuts(direction),
        // RawMenuAnchor binds Escape around an open anchor to closing the whole
        // menu tree; these bindings sit inside it.
        child: Actions(
          actions: _actions(closing: isOpen),
          child: trigger,
        ),
      ),
    );
  }
}

/// A headless menu that renders items in an overlay anchored to its trigger.
///
/// The panel built by [overlayBuilder] holds [PureMenuItem],
/// [PureMenuCheckboxItem], [PureMenuRadioItem] and [PureMenuSubmenu] widgets.
/// Activating an item reports its value to [onSelected] and closes the menu.
///
/// ## Keyboard
///
/// - **Enter or Space on the trigger** toggles the panel (unless [openOnTap]
///   is false).
/// - **Arrow Up and Down** move through the items and wrap; **Home** and
///   **End** jump to the first and last; the target is scrolled into view.
/// - **Typing** moves to the next item whose label starts with the typed text.
/// - **Enter or Space on an item** activates it. Space extends a type-to-focus
///   search that is under way instead.
/// - **Escape** closes one level and returns focus to its trigger.
/// - **Tab** cycles through the items of the open panel.
///
/// When the panel opens, its container takes focus, not the first item; Arrow
/// Down moves to the first item. A pointer that moves over an item focuses it,
/// so the keys continue from there.
///
/// Taps outside the menu close it (unless [closeOnClickOutside] is false), and
/// so do ancestor scrolling and a view resize; each close goes through
/// [onCloseRequested]. When the menu closes, focus returns to the trigger
/// unless it moved elsewhere.
///
/// Nested panels share one outside-tap region: a submenu's panel, and the
/// panel of a menu inside another menu's or a [PurePopover]'s panel, count as
/// inside the outermost one. A tap elsewhere in a parent panel therefore
/// leaves the nested panel open; a tap outside all of them closes them all.
///
/// ```dart
/// PureMenu<String>(
///   controller: menuController,
///   builder: (context, state, child) => const Text('Menu'),
///   overlayBuilder: (context, info) => const Column(
///     mainAxisSize: MainAxisSize.min,
///     children: [
///       PureMenuItem(value: 'copy', child: Text('Copy')),
///       PureMenuItem(value: 'paste', child: Text('Paste')),
///     ],
///   ),
///   onSelected: (value) => debugPrint('Activated: $value'),
/// )
/// ```
///
/// ### Using your own control as the trigger
/// By default the menu wraps [child] or [builder] in its own [PureButton].
/// Set [openOnTap] to false to use a control you already have instead, such as
/// a button from your design system. The menu then draws no button and adds no
/// activation or focus stop, so the control opens and closes the menu through
/// [controller] and carries [triggerFocusNode], which gets focus back when the
/// menu closes unless focus has moved elsewhere. Pass one control: the menu
/// merges its semantics into a single node that also carries the expanded
/// state, so do not wrap it in [MergeSemantics].
///
/// Keep the controller and focus node in a [State] and dispose the node:
/// ```dart
/// class _ActionsMenuState extends State<ActionsMenu> {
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
///     return PureMenu<String>(
///       controller: _controller,
///       openOnTap: false,
///       triggerFocusNode: _triggerFocus,
///       child: PureButton(
///         focusNode: _triggerFocus,
///         onPressed: () => _controller.isOpen ? _controller.close() : _controller.open(),
///         child: const Text('Menu'),
///       ),
///       overlayBuilder: (context, info) => const Column(
///         mainAxisSize: MainAxisSize.min,
///         children: [PureMenuItem(value: 'copy', child: Text('Copy'))],
///       ),
///     );
///   }
/// }
/// ```
///
/// See also:
/// - [PureMenuSubmenu], for nested panels.
/// - [AnchoredOverlay], the panel half this widget builds on.
class PureMenu<T> extends StatefulWidget {
  /// Creates a headless menu managed by [controller].
  const PureMenu({
    required this.overlayBuilder,
    required this.controller,
    super.key,
    this.child,
    this.builder,
    this.onSelected,
    this.onOpen,
    this.onClose,
    this.onCanceled,
    this.onOpenRequested,
    this.onCloseRequested,
    this.consumeOutsideTaps = true,
    this.useRootOverlay = false,
    this.closeOnClickOutside = true,
    this.openOnTap = true,
    this.triggerFocusNode,
    this.positioning = const OverlayPositionConfig(),
    this.constrainToAvailableSpace = false,
    this.semanticLabel,
    this.excludeSemantics = false,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided'),
       assert(
         openOnTap || semanticLabel == null,
         'semanticLabel labels the built-in trigger. With openOnTap false, label the control instead.',
       );

  /// The static trigger widget.
  final Widget? child;

  /// Builds the trigger surface.
  ///
  /// Its state reports hover, press and focus of the built-in trigger. When
  /// [openOnTap] is false the trigger is the caller's control, so the state
  /// carries only [PureMenuState.isOpen].
  final ValueWidgetBuilder<PureMenuState>? builder;

  /// Builds the overlay panel.
  final RawMenuAnchorOverlayBuilder overlayBuilder;

  /// Controls show/hide of the underlying [RawMenuAnchor].
  final MenuController controller;

  /// Called when an item is selected.
  ///
  /// A menu inside the panel of another menu of the same type `T` is part of
  /// its tree: a selection in it closes both, neither reports a cancel, and
  /// without its own [onSelected] it reports to the outer menu's. A menu of
  /// another type stands alone.
  final ValueChanged<T>? onSelected;

  /// Called when the menu opens.
  final VoidCallback? onOpen;

  /// Called when the menu closes.
  ///
  /// Not called when the menu is removed from the tree while open.
  final VoidCallback? onClose;

  /// Called when the menu closes without a selection.
  final VoidCallback? onCanceled;

  /// Called when a request is made to open the menu.
  ///
  /// Use it to delay or animate the opening. Call `showOverlay` to actually
  /// show the menu.
  final RawMenuAnchorOpenRequestedCallback? onOpenRequested;

  /// Called when a request is made to close the menu: the trigger, Escape, an
  /// outside tap, a selection, ancestor scroll, view resize or [controller].
  ///
  /// Use it to delay or animate the closing. Call `hideOverlay` to actually
  /// hide the menu. Requests that arrive after the menu has already closed
  /// hide it without calling this. An open submenu is asked to close too, and
  /// hides with the menu.
  final RawMenuAnchorCloseRequestedCallback? onCloseRequested;

  /// Whether taps outside the menu close it.
  ///
  /// When false, outside taps leave the menu open and reach the widgets under
  /// them; Escape, a selection and the [controller] still close it. An open
  /// submenu still closes on an outside tap: [RawMenuAnchor] closes the
  /// submenus of a menu on any tap outside the menu tree.
  final bool closeOnClickOutside;

  /// Whether a tap outside that closes the menu is consumed, so it does not
  /// also reach the widget under it.
  ///
  /// Has no effect when [closeOnClickOutside] is false: taps that close
  /// nothing always pass through. A menu inside another menu's or popover's
  /// panel leaves this to the outermost one.
  final bool consumeOutsideTaps;

  /// Whether to show the panel in the root [Overlay] instead of the nearest.
  ///
  /// A menu inside another menu's or popover's panel uses the outermost
  /// anchor's choice, as [RawMenuAnchor] does.
  final bool useRootOverlay;

  /// Whether the menu draws its own trigger button.
  ///
  /// When true, [child] or [builder] renders inside a [PureButton] that opens
  /// and closes the menu on tap, Enter, and Space.
  ///
  /// When false, [child] or [builder] is the caller's own control. The menu
  /// adds no button, tap or keyboard activation, or focus stop of its own, so
  /// the control must open and close the menu through [controller], and
  /// [triggerFocusNode] belongs on the control so focus can return to it when
  /// the menu closes. The [builder] receives no widget states in this mode;
  /// only [PureMenuState.isOpen] is meaningful.
  ///
  /// The menu adds the expanded state to the control's semantics, keeping live
  /// announcements separate from its accessible name. Pass a single control
  /// and do not wrap it in [MergeSemantics]. Label the control itself:
  /// [semanticLabel] must be null.
  final bool openOnTap;

  /// Focus node for the trigger.
  ///
  /// Opening the menu focuses the trigger, and when the menu closes focus
  /// returns to it unless something else has claimed it: after Escape or a
  /// selection it returns, but if the user clicked a text field outside the
  /// menu, or a callback such as [onSelected] focused another node, that focus
  /// stays. When null, the built-in trigger uses a node of its own. With
  /// [openOnTap] set to false, attach it to the caller's own control; without
  /// it, focus is not guaranteed to return.
  final FocusNode? triggerFocusNode;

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

  /// Semantic label for the menu trigger.
  ///
  /// When non-null, replaces the text of the trigger's descendants. Must be
  /// null when [openOnTap] is false: the caller's control owns its label.
  final String? semanticLabel;

  /// Whether to hide the trigger from accessibility services.
  final bool excludeSemantics;

  @override
  State<PureMenu<T>> createState() => _PureMenuState<T>();
}

class _PureMenuState<T> extends State<PureMenu<T>> with OverlayStateMixin<PureMenu<T>> {
  // The built-in trigger's node when the caller gives none. Created on first
  // use.
  FocusNode? _internalNode;

  /// The node that takes focus on open and gets it back on close.
  ///
  /// The built-in trigger always has one; the caller's own control has the one
  /// it attaches, or none.
  FocusNode? get _triggerNode => widget.openOnTap
      ? widget.triggerFocusNode ?? (_internalNode ??= FocusNode(debugLabel: 'PureMenu trigger (internal)'))
      : widget.triggerFocusNode;

  @override
  void dispose() {
    _internalNode?.dispose();
    super.dispose();
  }

  void _toggle() {
    if (widget.controller.isOpen && !OverlayTriggerScope.shouldReopen(context, widget)) {
      widget.controller.close();
    } else {
      widget.controller.open();
    }
  }

  void _handleOpen() => handleOpen(widget.onOpen);

  void _handleClose() =>
      handleClose(onClose: widget.onClose, onCanceled: widget.onCanceled, triggerFocusNode: _triggerNode);

  void _handleOpenRequested(Offset? position, VoidCallback showOverlay) {
    handleOpenRequested(
      isOpen: () => widget.controller.isOpen,
      position: position,
      showOverlay: showOverlay,
      onOpenRequested: widget.onOpenRequested,
    );
  }

  void _handleCloseRequested(VoidCallback hideOverlay) {
    handleCloseRequested(
      controller: widget.controller,
      onCloseRequested: widget.onCloseRequested,
      hideOverlay: hideOverlay,
    );
  }

  // The menu whose panel holds this one, of the same type; null at the root.
  _PureMenuScope<T>? _parentMenu;

  void _markSelection() {
    markSelectionMade();
    _parentMenu?.markSelection();
  }

  void _handleSelection(T value) {
    _markSelection();
    final onSelected = widget.onSelected;
    if (onSelected != null) {
      onSelected(value);
    } else {
      _parentMenu?.onSelected(value);
    }
  }

  Widget _buildTrigger({required bool isOpen}) {
    if (!widget.openOnTap) {
      final control = PureStateScopeBuilder(
        value: PureMenuState(states: const <WidgetState>{}, isOpen: isOpen),
        builder: widget.builder,
        child: widget.child,
      );

      // One node for the caller's control that also states the expanded
      // state. A live region inside the control merges into that node too:
      // Flutter 3.50 merges every node under a merge boundary.
      return MergeSemantics(
        child: Semantics(
          expanded: isOpen,
          child: MergePureButtonSemantics(child: control),
        ),
      );
    }

    final button = PureButton(
      onPressed: _toggle,
      focusNode: _triggerNode,
      semanticLabel: widget.semanticLabel,
      builder: (context, buttonState, child) => PureStateScopeBuilder(
        value: PureMenuState(states: buttonState.states, isOpen: isOpen),
        builder: widget.builder,
        child: child,
      ),
      child: widget.child,
    );
    // The trigger node owns the semantics; the button merges into it, so the
    // expanded state, label, actions and focus share one node.
    return Semantics(
      expanded: isOpen,
      child: MergePureButtonSemantics(child: button),
    );
  }

  Widget _buildPanel(BuildContext context, RawMenuOverlayInfo info) {
    final parentMenu = _parentMenu;
    final panel = Semantics(
      role: SemanticsRole.menu,
      container: true,
      explicitChildNodes: true,
      // Preserve a child boundary while transitions hide item semantics.
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: _PureMenuScope<T>(
          onSelected: _handleSelection,
          reportsSelection: widget.onSelected != null || (parentMenu?.reportsSelection ?? false),
          markSelection: _markSelection,
          controller: widget.controller,
          rootController: parentMenu?.rootController ?? widget.controller,
          child: OverlayTypeahead(child: Builder(builder: (context) => widget.overlayBuilder(context, info))),
        ),
      ),
    );

    return AnchoredOverlay(
      info: info,
      positioning: widget.positioning,
      constrainToAvailableSpace: widget.constrainToAvailableSpace,
      closeOnTapOutside: widget.closeOnClickOutside,
      child: KeyedSubtree(key: overlayContentKey, child: panel),
    );
  }

  @override
  Widget build(BuildContext context) {
    _parentMenu = _PureMenuScope.maybeOf<T>(context);
    final nested = MenuController.maybeOf(context) != null;
    final groupTrigger = !widget.openOnTap;

    final anchor = RawMenuAnchor(
      controller: widget.controller,
      childFocusNode: _triggerNode,
      // An outside tap that closes nothing must reach the widget under it. All
      // anchors of a nested menu tree share one tap region, and any of them
      // that consumes wins, so a nested menu leaves the choice to the
      // outermost one.
      consumeOutsideTaps: !nested && widget.consumeOutsideTaps && widget.closeOnClickOutside,
      useRootOverlay: widget.useRootOverlay,
      onOpen: _handleOpen,
      onClose: _handleClose,
      onOpenRequested: _handleOpenRequested,
      onCloseRequested: _handleCloseRequested,
      overlayBuilder: (context, info) => buildPanelSemantics(_buildPanel(context, info), groupTrigger: groupTrigger),
      // The trigger reads the open state from RawMenuAnchor's inherited scope,
      // so only this subtree rebuilds when the panel opens or closes.
      child: Builder(
        builder: (context) {
          final isOpen = MenuController.maybeIsOpenOf(context) ?? widget.controller.isOpen;

          // RawMenuAnchor binds Escape around an open anchor to closing the
          // whole menu tree, which for a menu inside another menu's or a
          // popover's panel closes that panel too. Escape on the trigger
          // closes this menu only.
          return Actions(
            actions: {
              if (isOpen)
                DismissIntent: CallbackAction<DismissIntent>(
                  onInvoke: (_) {
                    widget.controller.close();

                    return null;
                  },
                ),
            },
            child: buildTriggerSemantics(
              _buildTrigger(isOpen: isOpen),
              groupTrigger: groupTrigger,
              excluded: widget.excludeSemantics,
            ),
          );
        },
      ),
    );

    return buildAnchorSemantics(anchor, groupTrigger: groupTrigger, excluded: widget.excludeSemantics);
  }
}
