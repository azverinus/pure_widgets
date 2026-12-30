import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/focusable_detector.dart';
import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/focus_in_view.dart';
import '../utils/intents.dart';

/// Immutable view passed to [PureToggle.builder].
class PureToggleState extends PureState {
  /// Creates an immutable snapshot of binary toggle state.
  PureToggleState({required super.states, required this.isToggled, this.position = 0.0});

  /// Whether the toggle is currently on.
  final bool isToggled;

  /// Continuous thumb position in `0.0..1.0`.
  ///
  /// While the user drags (see [PureToggle.draggable]) this tracks the live
  /// drag value; otherwise it snaps to the discrete target
  /// (`isToggled ? 1 : 0`). Styled layers use it to drive thumb travel and
  /// any drag-driven effects.
  final double position;

  /// Whether the toggle is currently being dragged.
  bool get isDragging => states.contains(WidgetState.dragged);

  /// Returns the nearest [PureToggleState] from context.
  static PureToggleState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureToggleState] if available.
  static PureToggleState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) => PureState.flagsOf<PureToggleState>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PureToggleState>(context);

  @override
  List<Object?> get props => [...super.props, isToggled, position];
}

/// Immutable view passed to [PureToggleOption.builder].
class PureToggleOptionState<T> extends PureState {
  /// Creates an immutable snapshot for the option associated with [value].
  PureToggleOptionState({required super.states, required this.value});

  /// The option's value.
  final T value;

  /// Returns the nearest [PureToggleOptionState] of the requested type.
  static PureToggleOptionState<S> of<S>(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureToggleOptionState] if available.
  static PureToggleOptionState<S>? maybeOf<S>(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf<S>(BuildContext context) =>
      PureState.flagsOf<PureToggleOptionState<S>>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf<S>(BuildContext context) =>
      PureState.maybeFlagsOf<PureToggleOptionState<S>>(context);

  @override
  List<Object?> get props => [...super.props, ValueKey(value)];
}

/// A headless binary toggle control without visuals.
///
/// Behaves as a toggle button or switch based on [asSwitch]. The builder receives
/// a [PureToggleState] with the toggle value and interaction states.
///
/// ```dart
/// PureToggle(
///   value: isToggled,
///   onChanged: (value) => setState(() => isToggled = value),
///   child: MyCustomToggleUI(),
/// )
/// ```
///
/// See also:
/// - [PureCheckbox], for a boolean form control alternative.
/// - [PureRadio], for exclusive selection among options.
class PureToggle extends StatefulWidget {
  /// Creates a headless binary toggle controlled by [value].
  const PureToggle({
    required this.value,
    super.key,
    this.onChanged,
    this.child,
    this.enabled = true,
    this.mouseCursor,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChanged,
    this.onHoverChanged,
    this.onPressChanged,
    this.builder,
    this.semanticLabel,
    this.asSwitch = false,
    this.excludeSemantics = false,
    this.draggable = false,
    this.dragExtent,
    this.onDragChanged,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The current selection state.
  final bool value;

  /// Called when selection changes.
  final ValueChanged<bool>? onChanged;

  /// The visual content. Passed to [builder] when one is provided.
  final Widget? child;

  /// Whether the control is interactive.
  final bool enabled;

  /// The mouse cursor when interactive.
  final MouseCursor? mouseCursor;

  /// Whether activation and a drag that changes the value use [Feedback.forTap].
  final bool enableFeedback;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to autofocus.
  final bool autofocus;

  /// Called when focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Called when hover changes.
  final ValueChanged<bool>? onHoverChanged;

  /// Called when the pressed state changes.
  final ValueChanged<bool>? onPressChanged;

  /// Builds the toggle using the current [PureToggleState].
  final ValueWidgetBuilder<PureToggleState>? builder;

  /// Semantic label for screen readers.
  ///
  /// When non-null, replaces the semantics of the visual content, including
  /// any nested controls.
  final String? semanticLabel;

  /// Whether to use switch semantics instead of button semantics.
  final bool asSwitch;

  /// Whether to exclude this widget from the semantic tree.
  ///
  /// When true, the widget and its children are hidden from accessibility services.
  final bool excludeSemantics;

  /// Enables horizontal drag-to-toggle. Off by default — a plain tap toggle.
  ///
  /// When on, the thumb follows the pointer and snaps to the nearest end on
  /// release (crossing the midpoint flips [value]). The live drag value is
  /// surfaced through [PureToggleState.position].
  final bool draggable;

  /// Pixel distance that maps to a full `0 → 1` drag travel.
  ///
  /// Defaults to the widget's own width. Pass the thumb's actual travel
  /// distance for a 1:1 feel with the rendered thumb. A drag uses the extent
  /// and text direction in effect when the gesture starts.
  final double? dragExtent;

  /// Called when a drag gesture starts (`true`) and ends (`false`).
  final ValueChanged<bool>? onDragChanged;

  bool get _effectiveEnabled => enabled && onChanged != null;

  @override
  State<PureToggle> createState() => _PureToggleState();
}

class _PureToggleState extends State<PureToggle> with WidgetStatesMixin<PureToggle> {
  double _dragPosition = 0;
  double _dragStartX = 0;
  double _dragStartValue = 0;
  double _dragScale = 0;

  void _handleDragStart(DragStartDetails details) {
    if (!_dragEnabled) {
      return;
    }

    final box = context.findRenderObject() as RenderBox?;
    final extent = widget.dragExtent ?? box?.size.width ?? 0;
    final direction = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    _dragScale = extent > 0 && extent.isFinite ? direction / extent : 0;
    _dragStartX = details.localPosition.dx;
    _dragStartValue = widget.value ? 1.0 : 0.0;
    _dragPosition = _dragStartValue;
    updateDragState(true, widget.onDragChanged);
    updatePressState(true, widget.onPressChanged);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!isDragged || !_dragEnabled) {
      return;
    }

    final delta = (details.localPosition.dx - _dragStartX) * _dragScale;
    setState(() => _dragPosition = (_dragStartValue + delta).clamp(0.0, 1.0));
  }

  // A cancelled pointer sequence must not commit a value change — mirror the
  // mid-drag disable path: drop the drag state without calling onChanged.
  void _abandonDrag() {
    if (updateDragState(false, widget.onDragChanged)) {
      updatePressState(false, widget.onPressChanged);
    }
  }

  void _finishDrag() {
    if (!isDragged || !_dragEnabled) {
      return;
    }

    final landed = _dragPosition >= 0.5;
    updateDragState(false, widget.onDragChanged);
    updatePressState(false, widget.onPressChanged);

    if (landed != widget.value) {
      _proposeValue(landed);
    }
  }

  void _activate() => _proposeValue(!widget.value);

  void _proposeValue(bool value) {
    if (!widget._effectiveEnabled) {
      return;
    }

    if (widget.enableFeedback) {
      Feedback.forTap(context);
    }

    widget.onChanged!(value);
  }

  Widget _buildContent() {
    final position = isDragged ? _dragPosition : (widget.value ? 1.0 : 0.0);
    final toggleState = PureToggleState(states: widgetStates, isToggled: widget.value, position: position);

    return PureStateScopeBuilder(value: toggleState, builder: widget.builder, child: widget.child);
  }

  Widget _buildToggle() {
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    final gestureDetector = RawGestureDetector(
      gestures: <Type, GestureRecognizerFactory<GestureRecognizer>>{
        if (widget._effectiveEnabled)
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            () => TapGestureRecognizer(debugOwner: this),
            (recognizer) {
              recognizer
                ..gestureSettings = gestureSettings
                ..onTapDown = (_) {
                  updatePressState(true, widget.onPressChanged);
                }
                ..onTapUp = (_) {
                  updatePressState(false, widget.onPressChanged);
                }
                ..onTap = _activate
                ..onTapCancel = () => updatePressState(false, widget.onPressChanged);
            },
          ),
        if (_dragEnabled)
          _ToggleDragRecognizer: GestureRecognizerFactoryWithHandlers<_ToggleDragRecognizer>(
            () => _ToggleDragRecognizer(debugOwner: this),
            (recognizer) => recognizer
              ..gestureSettings = gestureSettings
              ..multitouchDragStrategy = ScrollConfiguration.of(context).getMultitouchDragStrategy(context)
              ..onStart = _handleDragStart
              ..onUpdate = _handleDragUpdate
              ..onCancel = _abandonDrag
              ..onEnd = (_) => recognizer.endingWithPointerCancel ? _abandonDrag() : _finishDrag(),
          ),
      },
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: _buildContent(),
    );

    return Semantics(
      enabled: widget._effectiveEnabled,
      toggled: widget.value,
      button: !widget.asSwitch,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget._effectiveEnabled ? _activate : null,
      child: gestureDetector,
    );
  }

  MouseCursor get _effectiveCursor =>
      widget._effectiveEnabled ? (widget.mouseCursor ?? SystemMouseCursors.click) : SystemMouseCursors.basic;

  bool get _dragEnabled => widget.draggable && widget._effectiveEnabled;

  @override
  void initializeWidgetStates() {
    updateDisabledState(!widget._effectiveEnabled);
    updateSelectedState(widget.value, null);
  }

  @override
  void didUpdateWidget(covariant PureToggle oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Turning off drag detaches the recognizer, so an accepted drag will no
    // longer get an end or cancel callback. Notify after build, drag first.
    final abandonedDrag = !_dragEnabled && updateDragState(false, null);
    final onDragChanged = widget.onDragChanged;
    if (abandonedDrag && onDragChanged != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !isDragged) {
          onDragChanged(false);
        }
      });
    }
    releasePressWhenDisabled(
      disabled: () => abandonedDrag || !widget._effectiveEnabled,
      onPressChanged: widget.onPressChanged,
    );
  }

  @override
  void dispose() {
    // A recognizer can be disposed before reporting the end of an accepted
    // gesture. Report any remaining releases after the tree unlocks.
    final onDragChanged = isDragged ? widget.onDragChanged : null;
    final onPressChanged = isPressed ? widget.onPressChanged : null;
    if (onDragChanged != null || onPressChanged != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        onDragChanged?.call(false);
        onPressChanged?.call(false);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: widget.excludeSemantics,
    child: PureFocusableDetector(
      enabled: widget._effectiveEnabled,
      autofocus: widget.autofocus,
      onFocusChanged: (f) => updateFocusState(f, widget.onFocusChanged),
      onHoverChanged: (h) => updateHoverState(h, widget.onHoverChanged),
      focusNode: widget.focusNode,
      mouseCursor: _effectiveCursor,
      shortcuts: PureIntentActions.toggle.shortcuts,
      actions: PureIntentActions.toggle.actions(onToggle: _activate),
      child: _buildToggle(),
    ),
  );
}

class _ToggleDragRecognizer extends HorizontalDragGestureRecognizer {
  _ToggleDragRecognizer({super.debugOwner});

  bool endingWithPointerCancel = false;

  @override
  void handleEvent(PointerEvent event) {
    // Flutter reports an accepted drag's cancellation as an onEnd. Distinguish
    // it here, where only pointers tracked by this recognizer can end the drag.
    endingWithPointerCancel = event is PointerCancelEvent;
    try {
      super.handleEvent(event);
    } finally {
      endingWithPointerCancel = false;
    }
  }
}

/// Headless single-select toggle group (segmented control-like).
///
/// Provides an inherited scope for items to read `selectedValue` and call
/// `onChanged` when activated. No styling is provided.
class PureToggleGroup<T> extends StatefulWidget {
  /// Creates a single-select group controlled by [selectedValue].
  const PureToggleGroup({
    required this.child,
    required this.selectedValue,
    super.key,
    this.onChanged,
    this.enabled = true,
    this.orientation = Axis.horizontal,
    this.loop = true,
    this.semanticLabel,
    this.excludeSemantics = false,
  });

  /// The widget containing toggle options.
  final Widget child;

  /// The currently selected value.
  final T? selectedValue;

  /// Called when selection changes.
  final ValueChanged<T?>? onChanged;

  /// The enabled state of the group.
  final bool enabled;

  /// The axis along which arrow keys move focus between options.
  final Axis orientation;

  /// Whether arrow-key focus movement wraps at either end of the group.
  ///
  /// Arrow, Home, and End navigation can only reach mounted options. Build
  /// every option eagerly if the group must navigate across its full contents.
  final bool loop;

  /// The accessibility label for the group.
  final String? semanticLabel;

  /// Whether to hide the group and its options from accessibility services.
  final bool excludeSemantics;

  bool get _effectiveEnabled => enabled && onChanged != null;

  @override
  State<PureToggleGroup<T>> createState() => _PureToggleGroupState<T>();
}

class _PureToggleGroupState<T> extends State<PureToggleGroup<T>> {
  late final _ToggleGroupController<T> _controller = _ToggleGroupController<T>(this);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    _controller.updateConfiguration(
      selectedValue: widget.selectedValue,
      enabled: widget._effectiveEnabled,
      orientation: widget.orientation,
      loop: widget.loop,
      textDirection: textDirection,
    );

    final Widget result = FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: _ToggleScope<T>(
        controller: _controller,
        selectedValue: widget.selectedValue,
        onChanged: widget._effectiveEnabled ? widget.onChanged : null,
        enabled: widget._effectiveEnabled,
        orientation: widget.orientation,
        textDirection: textDirection,
        child: widget.child,
      ),
    );

    return ExcludeSemantics(
      excluding: widget.excludeSemantics,
      child: Semantics(container: true, explicitChildNodes: true, label: widget.semanticLabel, child: result),
    );
  }
}

class _ToggleScope<T> extends InheritedWidget {
  const _ToggleScope({
    required this.controller,
    required this.selectedValue,
    required this.onChanged,
    required this.enabled,
    required this.orientation,
    required this.textDirection,
    required super.child,
  });

  static _ToggleScope<T>? maybeOf<T>(BuildContext context) => context.dependOnInheritedWidgetOfExactType();
  static _ToggleScope<T> of<T>(BuildContext context) {
    final scope = maybeOf<T>(context);
    if (scope == null) {
      throw FlutterError('PureToggleGroup<$T> scope not found. Wrap options in PureToggleGroup.');
    }

    return scope;
  }

  final _ToggleGroupController<T> controller;
  final T? selectedValue;
  final ValueChanged<T?>? onChanged;
  final bool enabled;
  final Axis orientation;
  final TextDirection textDirection;

  int horizontalDeltaFor(LogicalKeyboardKey key) {
    final movesForward = key == LogicalKeyboardKey.arrowRight;
    if (textDirection == TextDirection.rtl) {
      return movesForward ? -1 : 1;
    }
    return movesForward ? 1 : -1;
  }

  @override
  bool updateShouldNotify(_ToggleScope<T> old) =>
      selectedValue != old.selectedValue ||
      enabled != old.enabled ||
      onChanged != old.onChanged ||
      orientation != old.orientation ||
      textDirection != old.textDirection;
}

class _ToggleGroupEntry<T> {
  _ToggleGroupEntry(this.owner) {
    syncExternalFocusNode();
  }

  final _PureToggleOptionState<T> owner;
  late T value;
  bool effectiveEnabled = false;
  bool autofocus = false;
  FocusNode? _managedExternalFocusNode;
  ({bool canRequestFocus, bool skipTraversal, bool descendantsAreFocusable, bool descendantsAreTraversable})?
  _originalExternalProperties;

  FocusNode get focusNode => owner.effectiveFocusNode;

  void syncExternalFocusNode() {
    final externalFocusNode = owner.widget.focusNode;
    if (identical(externalFocusNode, _managedExternalFocusNode)) {
      return;
    }

    restoreExternalFocusNode();
    if (externalFocusNode == null) {
      return;
    }

    _managedExternalFocusNode = externalFocusNode;
    _originalExternalProperties = (
      canRequestFocus: externalFocusNode.canRequestFocus,
      skipTraversal: externalFocusNode.skipTraversal,
      descendantsAreFocusable: externalFocusNode.descendantsAreFocusable,
      descendantsAreTraversable: externalFocusNode.descendantsAreTraversable,
    );
  }

  void restoreExternalFocusNode() {
    final externalFocusNode = _managedExternalFocusNode;
    final originalProperties = _originalExternalProperties;
    if (externalFocusNode != null && originalProperties != null) {
      externalFocusNode
        ..canRequestFocus = originalProperties.canRequestFocus
        ..skipTraversal = originalProperties.skipTraversal
        ..descendantsAreFocusable = originalProperties.descendantsAreFocusable
        ..descendantsAreTraversable = originalProperties.descendantsAreTraversable;
    }
    _managedExternalFocusNode = null;
    _originalExternalProperties = null;
  }
}

class _ToggleGroupController<T> {
  _ToggleGroupController(this.owner);

  final _PureToggleGroupState<T> owner;
  final List<_ToggleGroupEntry<T>> _entries = [];
  final List<_ToggleGroupEntry<T>> _orderedEntries = [];

  _ToggleGroupEntry<T>? _target;
  _ToggleGroupEntry<T>? _lastFocused;
  _ToggleGroupEntry<T>? _focusedEntry;
  T? _selectedValue;
  var _enabled = false;
  var _orientation = Axis.horizontal;
  var _loop = true;
  var _textDirection = TextDirection.ltr;
  var _reconcileScheduled = false;
  var _disposed = false;
  var _autofocusHandled = false;
  ({int successorIndex, int predecessorIndex, FocusNode? previousFocus})? _pendingFocusRepair;

  _ToggleGroupEntry<T> register(_PureToggleOptionState<T> option) {
    final entry = _ToggleGroupEntry<T>(option);
    _entries.add(entry);
    _orderedEntries.add(entry);
    _scheduleReconcile();
    return entry;
  }

  void unregister(_ToggleGroupEntry<T> entry, {bool repairFocus = true}) {
    if (!_entries.contains(entry)) {
      return;
    }

    final oldIndex = _orderedEntries.indexOf(entry);
    final repairFocusedEntry =
        repairFocus && (entry.focusNode.hasFocus || identical(_focusedEntry, entry)) && oldIndex >= 0;
    if (repairFocusedEntry) {
      _pendingFocusRepair = (
        successorIndex: oldIndex,
        predecessorIndex: oldIndex - 1,
        previousFocus: entry.focusNode.hasFocus ? FocusManager.instance.primaryFocus : entry.focusNode,
      );
    }

    _entries.remove(entry);
    _orderedEntries.remove(entry);
    entry.restoreExternalFocusNode();
    if (identical(_target, entry)) {
      _target = null;
    }
    if (identical(_lastFocused, entry)) {
      _lastFocused = null;
    }
    if (identical(_focusedEntry, entry)) {
      _focusedEntry = null;
    }
    if (!repairFocusedEntry) {
      _choosePriorityTarget();
    }
    _scheduleReconcile();
  }

  void updateConfiguration({
    required T? selectedValue,
    required bool enabled,
    required Axis orientation,
    required bool loop,
    required TextDirection textDirection,
  }) {
    _selectedValue = selectedValue;
    _enabled = enabled;
    _orientation = orientation;
    _loop = loop;
    _textDirection = textDirection;
    _choosePriorityTarget();
    _scheduleReconcile();
  }

  void updateEntry(
    _ToggleGroupEntry<T> entry, {
    required T value,
    required bool effectiveEnabled,
    required bool autofocus,
  }) {
    entry.syncExternalFocusNode();
    final wasEnabled = entry.effectiveEnabled;
    final wasFocused = entry.focusNode.hasFocus || identical(_focusedEntry, entry);
    final oldIndex = _orderedEntries.indexOf(entry);
    final shouldRepairFocus = wasEnabled && !effectiveEnabled && wasFocused && oldIndex >= 0;
    entry
      ..value = value
      ..effectiveEnabled = effectiveEnabled
      ..autofocus = autofocus;

    if (shouldRepairFocus) {
      _pendingFocusRepair = (
        successorIndex: oldIndex,
        predecessorIndex: oldIndex - 1,
        previousFocus: entry.focusNode.hasFocus ? FocusManager.instance.primaryFocus : entry.focusNode,
      );
    }

    if (!effectiveEnabled) {
      if (identical(_target, entry)) {
        _target = null;
      }
      if (identical(_lastFocused, entry)) {
        _lastFocused = null;
      }
      if (identical(_focusedEntry, entry)) {
        _focusedEntry = null;
      }
    }

    if (effectiveEnabled && wasFocused) {
      _focusedEntry = entry;
      _lastFocused = entry;
      _setTarget(entry);
    } else if (!shouldRepairFocus) {
      _choosePriorityTarget(preferredEntry: entry);
    }
    _applyFocusability(entry);
    _scheduleReconcile();
  }

  bool isRovingTarget(_ToggleGroupEntry<T> entry) => _enabled && entry.effectiveEnabled && identical(_target, entry);

  void handleFocusChange(_ToggleGroupEntry<T> entry, bool focused) {
    if (focused && entry.effectiveEnabled) {
      _focusedEntry = entry;
      _lastFocused = entry;
      _target = entry;
      _scheduleReconcile();
      return;
    }
    if (!focused && identical(_focusedEntry, entry)) {
      scheduleMicrotask(() {
        if (!_disposed && identical(_focusedEntry, entry) && !entry.focusNode.hasFocus) {
          _focusedEntry = null;
        }
      });
    }
  }

  void move(_ToggleGroupEntry<T> entry, int delta) {
    if (!entry.effectiveEnabled) {
      return;
    }
    _refreshOrderedEntries();
    if (_orderedEntries.isEmpty) {
      return;
    }
    final currentIndex = _orderedEntries.indexOf(entry);
    if (currentIndex < 0) {
      return;
    }

    var index = currentIndex;
    for (var visited = 0; visited < _orderedEntries.length; visited++) {
      index += delta;
      if (index < 0 || index >= _orderedEntries.length) {
        if (!_loop) {
          return;
        }
        index = index < 0 ? _orderedEntries.length - 1 : 0;
      }

      final candidate = _orderedEntries[index];
      if (candidate.effectiveEnabled) {
        _focus(candidate);
        return;
      }
    }
  }

  void focusFirst() {
    _refreshOrderedEntries();
    for (final entry in _orderedEntries) {
      if (entry.effectiveEnabled) {
        _focus(entry);
        return;
      }
    }
  }

  void focusLast() {
    _refreshOrderedEntries();
    for (final entry in _orderedEntries.reversed) {
      if (entry.effectiveEnabled) {
        _focus(entry);
        return;
      }
    }
  }

  void _focus(_ToggleGroupEntry<T> entry) {
    if (!entry.effectiveEnabled) {
      return;
    }
    _setTarget(entry);
    requestFocusInView(entry.focusNode);
  }

  _ToggleGroupEntry<T>? _findRepairTarget({required int successorIndex, required int predecessorIndex}) {
    for (var i = successorIndex; i < _orderedEntries.length; i++) {
      if (_orderedEntries[i].effectiveEnabled) {
        return _orderedEntries[i];
      }
    }

    final lastIndex = _orderedEntries.length - 1;
    for (var i = predecessorIndex.clamp(-1, lastIndex); i >= 0; i--) {
      if (_orderedEntries[i].effectiveEnabled) {
        return _orderedEntries[i];
      }
    }

    return null;
  }

  void _choosePriorityTarget({_ToggleGroupEntry<T>? preferredEntry}) {
    final validLastFocused = _lastFocused != null && _entries.contains(_lastFocused) && _lastFocused!.effectiveEnabled;
    if (validLastFocused) {
      _setTarget(_lastFocused);
      return;
    }

    if (preferredEntry != null && preferredEntry.effectiveEnabled && preferredEntry.value == _selectedValue) {
      _setTarget(preferredEntry);
      return;
    }

    for (final entry in _orderedEntries) {
      if (entry.effectiveEnabled && entry.value == _selectedValue) {
        _setTarget(entry);
        return;
      }
    }

    for (final entry in _orderedEntries) {
      if (entry.effectiveEnabled) {
        _setTarget(entry);
        return;
      }
    }
    _setTarget(null);
  }

  void _setTarget(_ToggleGroupEntry<T>? entry) {
    _target = entry;
    _applyAllFocusability();
  }

  void _applyAllFocusability() {
    for (final entry in _entries) {
      _applyFocusability(entry);
    }
  }

  void _applyFocusability(_ToggleGroupEntry<T> entry) {
    entry.syncExternalFocusNode();
    final isEnabled = _enabled && entry.effectiveEnabled;
    entry.focusNode
      ..canRequestFocus = isEnabled
      ..skipTraversal = !isEnabled || !identical(_target, entry);
  }

  void _scheduleReconcile() {
    if (_disposed || _reconcileScheduled) {
      return;
    }
    _reconcileScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reconcileScheduled = false;
      if (!_disposed && owner.mounted) {
        _reconcile();
      }
    });
  }

  void _reconcile() {
    _refreshOrderedEntries();

    final pendingFocusRepair = _pendingFocusRepair;
    _pendingFocusRepair = null;
    // Honor requests queued by the caller, including from earlier post-frame callbacks.
    final focusManager = FocusManager.instance;
    if (pendingFocusRepair != null) {
      focusManager.applyFocusChangesIfNeeded();
    }
    final primaryFocus = focusManager.primaryFocus;
    final repairTarget =
        pendingFocusRepair != null &&
            (primaryFocus == pendingFocusRepair.previousFocus || primaryFocus == null || primaryFocus is FocusScopeNode)
        ? _findRepairTarget(
            successorIndex: pendingFocusRepair.successorIndex,
            predecessorIndex: pendingFocusRepair.predecessorIndex,
          )
        : null;

    if (repairTarget != null) {
      _lastFocused = repairTarget;
      _setTarget(repairTarget);
      repairTarget.focusNode.requestFocus();
    } else {
      _choosePriorityTarget();
    }

    if (!_autofocusHandled && _entries.any((entry) => entry.autofocus)) {
      _autofocusHandled = true;
      final autofocusEntry = _orderedEntries.where((entry) => entry.autofocus && entry.effectiveEnabled).firstOrNull;
      if (autofocusEntry != null) {
        _setTarget(autofocusEntry);
        FocusScope.of(autofocusEntry.owner.context).autofocus(autofocusEntry.focusNode);
      }
    }
  }

  void _refreshOrderedEntries() {
    final attachedEntries = _entries.where((entry) => entry.owner.mounted && entry.focusNode.context != null).toList();
    final visualEntries = _sortInVisualOrder(attachedEntries);

    _orderedEntries
      ..clear()
      ..addAll(visualEntries);
  }

  List<_ToggleGroupEntry<T>> _sortInVisualOrder(List<_ToggleGroupEntry<T>> entries) {
    if (entries.length < 2) {
      return entries;
    }

    final crossAxisSorted = [...entries]
      ..sort((a, b) {
        final aRect = a.focusNode.rect;
        final bRect = b.focusNode.rect;
        final crossAxisComparison = _compareCrossAxis(aRect, bRect);
        if (crossAxisComparison != 0) {
          return crossAxisComparison;
        }
        return _entries.indexOf(a).compareTo(_entries.indexOf(b));
      });

    final runs = <List<_ToggleGroupEntry<T>>>[];
    var currentRun = <_ToggleGroupEntry<T>>[];
    var runCrossAxisEnd = double.negativeInfinity;
    for (final entry in crossAxisSorted) {
      final bounds = _crossAxisBounds(entry.focusNode.rect);
      if (currentRun.isNotEmpty && bounds.start >= runCrossAxisEnd) {
        runs.add(currentRun);
        currentRun = <_ToggleGroupEntry<T>>[];
        runCrossAxisEnd = double.negativeInfinity;
      }
      currentRun.add(entry);
      if (bounds.end > runCrossAxisEnd) {
        runCrossAxisEnd = bounds.end;
      }
    }
    if (currentRun.isNotEmpty) {
      runs.add(currentRun);
    }

    for (final run in runs) {
      run.sort((a, b) {
        final aRect = a.focusNode.rect;
        final bRect = b.focusNode.rect;
        final primaryAxisComparison = _comparePrimaryAxis(aRect, bRect);
        if (primaryAxisComparison != 0) {
          return primaryAxisComparison;
        }
        return _entries.indexOf(a).compareTo(_entries.indexOf(b));
      });
    }
    return [for (final run in runs) ...run];
  }

  int _compareHorizontal(Rect a, Rect b) =>
      _textDirection == TextDirection.ltr ? a.left.compareTo(b.left) : b.right.compareTo(a.right);

  int _compareCrossAxis(Rect a, Rect b) =>
      _orientation == Axis.horizontal ? a.top.compareTo(b.top) : _compareHorizontal(a, b);

  int _comparePrimaryAxis(Rect a, Rect b) =>
      _orientation == Axis.horizontal ? _compareHorizontal(a, b) : a.top.compareTo(b.top);

  ({double start, double end}) _crossAxisBounds(Rect rect) {
    if (_orientation == Axis.horizontal) {
      return (start: rect.top, end: rect.bottom);
    }
    if (_textDirection == TextDirection.ltr) {
      return (start: rect.left, end: rect.right);
    }
    return (start: -rect.right, end: -rect.left);
  }

  void dispose() {
    _disposed = true;
    for (final entry in _entries) {
      entry.restoreExternalFocusNode();
    }
    _entries.clear();
    _orderedEntries.clear();
    _target = null;
    _lastFocused = null;
    _focusedEntry = null;
    _pendingFocusRepair = null;
  }
}

class _ToggleGroupMoveIntent extends Intent {
  const _ToggleGroupMoveIntent(this.delta);

  final int delta;
}

class _ToggleGroupFirstIntent extends Intent {
  const _ToggleGroupFirstIntent();
}

class _ToggleGroupLastIntent extends Intent {
  const _ToggleGroupLastIntent();
}

/// A headless toggle option that participates in a [PureToggleGroup].
///
/// Uses button-like semantics and exposes selected state via WidgetStates.
class PureToggleOption<T> extends StatefulWidget {
  /// Creates a headless group option associated with [value].
  const PureToggleOption({
    required this.value,
    super.key,
    this.child,
    this.enabled = true,
    this.mouseCursor,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChanged,
    this.onHoverChanged,
    this.onPressChanged,
    this.builder,
    this.semanticLabel,
    this.excludeSemantics = false,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The value selected when this option is activated.
  final T value;

  /// The visual content. Passed to [builder] when one is provided.
  final Widget? child;

  /// Whether this option can be activated.
  final bool enabled;

  /// The cursor shown while hovering over an enabled option.
  final MouseCursor? mouseCursor;

  /// Whether activation uses [Feedback.forTap].
  final bool enableFeedback;

  /// The focus node used by this option.
  ///
  /// The caller owns disposal; the option manages its focusability and traversal
  /// properties while hosted.
  final FocusNode? focusNode;

  /// Whether this option requests focus when first built.
  final bool autofocus;

  /// Called when the option's focus state changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Called when the pointer enters or leaves the option.
  final ValueChanged<bool>? onHoverChanged;

  /// Called when the option's pressed state changes.
  final ValueChanged<bool>? onPressChanged;

  /// Builds the option from its current interaction and selection state.
  final ValueWidgetBuilder<PureToggleOptionState<T>>? builder;

  /// The accessibility label for this option.
  ///
  /// When non-null, replaces the semantics of the visual content, including
  /// any nested controls.
  final String? semanticLabel;

  /// Whether to exclude this widget from the semantic tree.
  ///
  /// When true, the widget and its children are hidden from accessibility services.
  final bool excludeSemantics;

  @override
  State<PureToggleOption<T>> createState() => _PureToggleOptionState<T>();
}

class _PureToggleOptionState<T> extends State<PureToggleOption<T>>
    with WidgetStatesMixin<PureToggleOption<T>>, FocusNodeMixin<PureToggleOption<T>> {
  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  _ToggleScope<T>? _scope;
  _ToggleGroupEntry<T>? _entry;
  var _effectiveEnabledEpoch = 0;

  void _activate(_ToggleScope<T> scope) {
    final isEnabled = scope.enabled && widget.enabled;
    if (!isEnabled) {
      return;
    }
    if (widget.enableFeedback) {
      Feedback.forTap(context);
    }
    if (scope.onChanged != null && scope.selectedValue != widget.value) {
      scope.onChanged!(widget.value);
    }
  }

  void _updateEffectiveEnabled(bool isEnabled) {
    if (!updateDisabledState(!isEnabled)) {
      return;
    }
    final epoch = ++_effectiveEnabledEpoch;
    if (isEnabled) {
      return;
    }

    _reportDisabledState(updateHoverState(false, null) ? widget.onHoverChanged : null, epoch);
    releasePressWhenDisabled(disabled: () => isDisabled, onPressChanged: widget.onPressChanged);
    _reportDisabledState(updateFocusState(false, null) ? widget.onFocusChanged : null, epoch);
  }

  void _reportDisabledState(ValueChanged<bool>? callback, int epoch) {
    if (callback == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _effectiveEnabledEpoch == epoch && isDisabled) {
        callback(false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncScope();
  }

  @override
  void didUpdateWidget(covariant PureToggleOption<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncScope();
  }

  void _syncScope() {
    final scope = _ToggleScope.of<T>(context);
    var entry = _entry;
    if (entry == null || !identical(_scope?.controller, scope.controller)) {
      if (entry != null) {
        _scope!.controller.unregister(entry, repairFocus: false);
      }
      entry = scope.controller.register(this);
      _entry = entry;
    }
    _scope = scope;
    final isEnabled = scope.enabled && widget.enabled;
    scope.controller.updateEntry(entry, value: widget.value, effectiveEnabled: isEnabled, autofocus: widget.autofocus);
    _updateEffectiveEnabled(isEnabled);
    updateSelectedState(scope.selectedValue == widget.value, null);
  }

  @override
  void dispose() {
    final entry = _entry;
    if (entry != null) {
      _scope?.controller.unregister(entry);
    }
    _entry = null;
    _scope = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = _ToggleScope.of<T>(context);
    final entry = _entry!;
    final isEnabled = scope.enabled && widget.enabled;
    final isSelected = scope.selectedValue == widget.value;

    final optionState = PureToggleOptionState<T>(states: widgetStates, value: widget.value);

    final content = widget.builder != null ? widget.builder!(context, optionState, widget.child) : widget.child!;

    final wrappedContent = PureStateScope(value: optionState, child: content);

    final cursor = isEnabled ? (widget.mouseCursor ?? SystemMouseCursors.click) : SystemMouseCursors.basic;

    final Widget gestureDetector = GestureDetector(
      onTapDown: isEnabled ? (_) => updatePressState(true, widget.onPressChanged) : null,
      onTapUp: isEnabled ? (_) => updatePressState(false, widget.onPressChanged) : null,
      onTap: isEnabled ? () => _activate(scope) : null,
      onTapCancel: isEnabled ? () => updatePressState(false, widget.onPressChanged) : null,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: wrappedContent,
    );

    final optionChild = Semantics(
      enabled: isEnabled,
      selected: isSelected,
      button: true,
      inMutuallyExclusiveGroup: true,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: isEnabled ? () => _activate(scope) : null,
      child: gestureDetector,
    );

    final shortcuts = <ShortcutActivator, Intent>{
      ...PureIntentActions.toggle.shortcuts,
      if (scope.orientation == Axis.horizontal) ...{
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _ToggleGroupMoveIntent(
          scope.horizontalDeltaFor(LogicalKeyboardKey.arrowLeft),
        ),
        const SingleActivator(LogicalKeyboardKey.arrowRight): _ToggleGroupMoveIntent(
          scope.horizontalDeltaFor(LogicalKeyboardKey.arrowRight),
        ),
      } else ...{
        const SingleActivator(LogicalKeyboardKey.arrowUp): const _ToggleGroupMoveIntent(-1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): const _ToggleGroupMoveIntent(1),
      },
      const SingleActivator(LogicalKeyboardKey.home): const _ToggleGroupFirstIntent(),
      const SingleActivator(LogicalKeyboardKey.end): const _ToggleGroupLastIntent(),
    };
    final actions = <Type, Action<Intent>>{
      ...PureIntentActions.toggle.actions(onToggle: () => _activate(scope)),
      _ToggleGroupMoveIntent: CallbackAction<_ToggleGroupMoveIntent>(
        onInvoke: (intent) => scope.controller.move(entry, intent.delta),
      ),
      _ToggleGroupFirstIntent: CallbackAction<_ToggleGroupFirstIntent>(onInvoke: (_) => scope.controller.focusFirst()),
      _ToggleGroupLastIntent: CallbackAction<_ToggleGroupLastIntent>(onInvoke: (_) => scope.controller.focusLast()),
    };

    return ExcludeSemantics(
      excluding: widget.excludeSemantics,
      child: PureFocusableDetector(
        enabled: isEnabled,
        canRequestFocus: isEnabled,
        skipTraversal: !scope.controller.isRovingTarget(entry),
        descendantsAreTraversable: false,
        onFocusChanged: (f) {
          scope.controller.handleFocusChange(entry, f);
          updateFocusState(f, widget.onFocusChanged);
        },
        onHoverChanged: (h) => updateHoverState(h, widget.onHoverChanged),
        focusNode: effectiveFocusNode,
        mouseCursor: cursor,
        shortcuts: shortcuts,
        actions: actions,
        child: optionChild,
      ),
    );
  }
}
