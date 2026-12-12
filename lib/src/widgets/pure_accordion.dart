import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../state/collapsible_panel.dart';
import '../state/focusable_detector.dart';
import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/intents.dart';

/// Immutable state exposed to a [PureAccordionGroup] container.
class PureAccordionGroupState extends PureState {
  /// Creates a group snapshot and derives its expansion affordances.
  factory PureAccordionGroupState({
    required Set<WidgetState> states,
    required int expandedCount,
    required int minExpanded,
    int? maxExpanded,
  }) {
    // Expanding succeeds whenever the cap is nonzero: at capacity the
    // controller evicts the oldest entry (FIFO) rather than refusing.
    final canExpandMore = maxExpanded == null || maxExpanded > 0;
    final canCollapseMore = expandedCount > minExpanded;

    return PureAccordionGroupState._(
      states: states,
      expandedCount: expandedCount,
      canExpandMore: canExpandMore,
      canCollapseMore: canCollapseMore,
      minExpanded: minExpanded,
      maxExpanded: maxExpanded,
    );
  }

  PureAccordionGroupState._({
    required super.states,
    required this.expandedCount,
    required this.canExpandMore,
    required this.canCollapseMore,
    required this.minExpanded,
    required this.maxExpanded,
  });

  /// Number of currently expanded items.
  final int expandedCount;

  /// Whether expanding another item will succeed.
  ///
  /// True unless [maxExpanded] is zero — at capacity the controller evicts
  /// the oldest expanded item (FIFO) instead of refusing. Compare
  /// [expandedCount] with [maxExpanded] to detect "at capacity".
  final bool canExpandMore;

  /// Whether items can be collapsed based on [minExpanded].
  final bool canCollapseMore;

  /// The minimum number of expanded items allowed.
  final int minExpanded;

  /// The maximum number of expanded items allowed (null = unlimited).
  final int? maxExpanded;

  /// Returns the nearest [PureAccordionGroupState] from context.
  static PureAccordionGroupState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureAccordionGroupState] if available.
  static PureAccordionGroupState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns the [WidgetStatesController] from the nearest scope.
  static WidgetStatesController controllerOf(BuildContext context) =>
      PureState.controllerOf<PureAccordionGroupState>(context);

  /// Returns the [WidgetStatesController] from the nearest scope, if any.
  static WidgetStatesController? maybeControllerOf(BuildContext context) =>
      PureState.maybeControllerOf<PureAccordionGroupState>(context);

  @override
  List<Object?> get props => [...super.props, expandedCount, canExpandMore, canCollapseMore, minExpanded, maxExpanded];
}

/// Immutable state exposed to [PureAccordion] builders.
class PureAccordionItemState<T> extends PureState {
  /// Creates an immutable snapshot for the accordion item identified by [value].
  PureAccordionItemState({
    required super.states,
    required this.value,
    required this.isExpanded,
    required this.canCollapse,
    required this.canExpand,
  });

  /// The item's unique identifier.
  final T value;

  /// Whether this item is currently expanded.
  final bool isExpanded;

  /// Whether this item can be collapsed while honoring [PureAccordionController.min].
  final bool canCollapse;

  /// Whether expanding this item will succeed.
  ///
  /// True for a collapsed item unless [PureAccordionController.max] is zero —
  /// at capacity the controller evicts the oldest expanded item (FIFO)
  /// instead of refusing.
  final bool canExpand;

  /// Returns the nearest [PureAccordionItemState] of the requested type.
  static PureAccordionItemState<S> of<S>(BuildContext context) => PureState.of<PureAccordionItemState<S>>(context);

  /// Returns the nearest [PureAccordionItemState] if available.
  static PureAccordionItemState<S>? maybeOf<S>(BuildContext context) =>
      PureState.maybeOf<PureAccordionItemState<S>>(context);

  /// Returns the [WidgetStatesController] from the nearest scope.
  static WidgetStatesController controllerOf<S>(BuildContext context) =>
      PureState.controllerOf<PureAccordionItemState<S>>(context);

  /// Returns the [WidgetStatesController] from the nearest scope, if any.
  static WidgetStatesController? maybeControllerOf<S>(BuildContext context) =>
      PureState.maybeControllerOf<PureAccordionItemState<S>>(context);

  // The controller uses the identifier’s own equality, not collection equality.
  @override
  List<Object?> get props => [...super.props, ValueKey(value), isExpanded, canCollapse, canExpand];
}

/// Maintains accordion expansion state without imposing visuals.
///
/// Enforces optional [min] and [max] constraints and exposes helper methods for
/// updating the expanded set.
///
/// See also:
/// - [PureAccordionGroup], the container that uses this controller.
class PureAccordionController<T> with ChangeNotifier {
  /// Creates a controller with optional expansion count constraints.
  PureAccordionController({this.min = 0, this.max})
    : assert(min >= 0, 'min must be >= 0'),
      assert(max == null || max >= min, 'max must be >= min');

  /// Minimum number of expanded items allowed when closing.
  final int min;

  /// Maximum number of expanded items allowed.
  ///
  /// When `null`, expansion count is unlimited.
  final int? max;

  final LinkedHashSet<T> _values = LinkedHashSet<T>();
  Object? _pendingSeed;

  /// Expanded values in insertion order (oldest → newest).
  ///
  /// The returned view is unmodifiable so all mutations continue to enforce
  /// [min], [max], FIFO eviction, and listener notification.
  Set<T> get values => UnmodifiableSetView<T>(_values);

  /// Reports whether the item with [value] is currently expanded.
  bool contains(T value) => _values.contains(value);

  /// Opens [value], evicting the oldest entry when [max] is reached.
  void open(T value) {
    if (_values.contains(value)) {
      return; // no-op
    }
    final maxValue = max;
    if (maxValue == 0) {
      return; // never allow expands when max is zero
    }
    if (maxValue != null && _values.length >= maxValue) {
      // Close oldest to make room.
      if (_values.isNotEmpty) {
        final oldest = _values.first;
        _values.remove(oldest);
      }
    }
    _values.add(value);
    notifyListeners();
  }

  /// Closes [value] while respecting the [min] floor.
  void close(T value) {
    if (!_values.contains(value)) {
      return; // no-op
    }
    if (min > 0 && _values.length <= min) {
      return; // floor
    }
    _values.remove(value);
    notifyListeners();
  }

  /// Toggles [value], applying both [min] and [max] constraints.
  void toggle(T value) {
    if (_values.contains(value)) {
      close(value); // close() will notify
    } else {
      open(value); // open() will notify
    }
  }

  /// Removes all expanded values but preserves the first [min] entries.
  void clear() {
    if (_values.isEmpty) {
      return;
    }
    if (min <= 0) {
      _values.clear();
      notifyListeners();

      return;
    }
    if (_values.length <= min) {
      return; // already at/under floor
    }
    final keep = _values.take(min).toList(growable: false);
    _values
      ..clear()
      ..addAll(keep);
    notifyListeners();
  }

  /// Opens [newValues] in order without exceeding [max], preserving FIFO.
  void openAll(Iterable<T> newValues) {
    final maxValue = max;
    if (maxValue == 0) {
      return;
    }
    var changed = false;
    for (final v in newValues) {
      if (_values.contains(v)) {
        continue;
      }
      if (maxValue != null && _values.length >= maxValue) {
        if (_values.isNotEmpty) {
          final oldest = _values.first;
          _values.remove(oldest);
        }
      }
      _values.add(v);
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Replaces all expanded values with [newValues], respecting [max].
  ///
  /// This may produce fewer than [min] expanded items because it is a direct
  /// programmatic update. User-initiated closing still honors [min].
  void replaceAll(Iterable<T> newValues) {
    if (_replaceValues(newValues)) {
      notifyListeners();
    }
  }

  void _seedIfEmpty(List<T> initialValues) {
    if (_values.isNotEmpty || initialValues.isEmpty || !_replaceValues(initialValues)) {
      return;
    }
    // Descendants need the values on their first build, but listeners can
    // include an ancestor that calls setState. Notify after the frame instead.
    final seed = _pendingSeed = Object();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(seed, _pendingSeed)) {
        notifyListeners();
      }
    });
  }

  @override
  void notifyListeners() {
    // A synchronous public write already delivers the current values.
    _pendingSeed = null;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _pendingSeed = null;
    super.dispose();
  }

  bool _replaceValues(Iterable<T> newValues) {
    // Dedupe before applying the cap so replaceAll(['a', 'a', 'b']) with
    // max: 2 keeps the first two *unique* values.
    final unique = LinkedHashSet<T>.of(newValues);
    final next = LinkedHashSet<T>.of(max != null ? unique.take(max!) : unique);
    if (listEquals(_values.toList(), next.toList())) {
      return false;
    }
    _values
      ..clear()
      ..addAll(next);

    return true;
  }
}

/// Provides a [PureAccordionController] to descendant widgets.
///
/// This extends [InheritedNotifier] to automatically notify dependents when
/// the controller's state changes, eliminating the need for explicit
/// [ListenableBuilder] wrappers in accordion items.
///
/// All accordion items rebuild when any item changes state - this is intentional
/// as Flutter's Element reconciliation efficiently handles widget reuse, and
/// typical accordion usage involves only 2-5 items where optimization overhead
/// exceeds any benefit.
class PureAccordionScope<T> extends InheritedNotifier<PureAccordionController<T>> {
  /// Creates a scope that exposes [controller] to [child].
  const PureAccordionScope({required PureAccordionController<T> controller, required super.child, super.key})
    : super(notifier: controller);

  /// The controller managing accordion expansion state.
  ///
  /// This is guaranteed non-null because the constructor requires it.
  PureAccordionController<T> get controller => notifier!;

  /// Returns the nearest [PureAccordionScope] without asserting.
  static PureAccordionScope<T>? maybeOf<T>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PureAccordionScope<T>>();

  /// Returns the nearest [PureAccordionScope], throwing when absent.
  static PureAccordionScope<T> of<T>(BuildContext context) {
    final scope = maybeOf<T>(context);
    if (scope == null) {
      throw StateError('PureAccordionScope<$T> not found in context.');
    }
    return scope;
  }
}

/// A group of headless accordion items with shared expansion state.
///
/// Use [PureAccordionController.max] of `1` to allow only one open item.
/// Opening another item then closes the previously expanded one.
///
/// ```dart
/// import 'package:flutter/widgets.dart';
/// import 'package:pure_widgets/pure_widgets.dart';
///
/// Widget buildAccordion(PureAccordionController<String> controller) =>
///     PureAccordionGroup<String>(
///       controller: controller,
///       child: Column(
///         children: [
///           for (final section in ['Shipping', 'Returns'])
///             PureAccordion<String>(
///               value: section,
///               builder: (context, state) => Text(section),
///               child: Text('$section details'),
///             ),
///         ],
///       ),
///     );
/// ```
class PureAccordionGroup<T> extends StatefulWidget {
  /// Creates a group managed by [controller].
  const PureAccordionGroup({
    required this.child,
    required this.controller,
    super.key,
    this.initialExpandedValues = const [],
  });

  /// Accordion items to render.
  final Widget child;

  /// The caller-owned controller that manages expanded values.
  ///
  /// Its owner must dispose it when it is no longer needed.
  final PureAccordionController<T> controller;

  /// Values expanded on the first build when the controller is empty.
  ///
  /// Updated values apply only while the controller is empty. Seeded values
  /// are visible during build; listeners are notified after the frame.
  final List<T> initialExpandedValues;

  @override
  State<PureAccordionGroup<T>> createState() => _PureAccordionGroupState<T>();
}

class _PureAccordionGroupState<T> extends State<PureAccordionGroup<T>> {
  PureAccordionController<T> get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller._seedIfEmpty(widget.initialExpandedValues);
  }

  @override
  void didUpdateWidget(covariant PureAccordionGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller) ||
        !listEquals(oldWidget.initialExpandedValues, widget.initialExpandedValues)) {
      _controller._seedIfEmpty(widget.initialExpandedValues);
    }
  }

  @override
  // PureAccordionScope (InheritedNotifier) notifies dependents when
  // controller state changes. The Builder below depends on the scope,
  // so it rebuilds and updates PureAccordionGroupState automatically.
  Widget build(BuildContext context) => PureAccordionScope<T>(
    controller: _controller,
    child: Builder(
      builder: (context) {
        // Create dependency on the InheritedNotifier.
        // When controller notifies, this Builder rebuilds.
        context.dependOnInheritedWidgetOfExactType<PureAccordionScope<T>>();

        return PureStateScope(
          value: PureAccordionGroupState(
            states: const {},
            expandedCount: _controller.values.length,
            minExpanded: _controller.min,
            maxExpanded: _controller.max,
          ),
          child: FocusTraversalGroup(child: widget.child),
        );
      },
    ),
  );
}

/// Builds an accordion trigger from its current item [state].
typedef PureAccordionTriggerBuilder<T> = Widget Function(BuildContext context, PureAccordionItemState<T> state);

/// A headless accordion item with a customizable trigger and panel.
///
/// The [builder] receives a [PureAccordionItemState] that includes
/// expansion status, constraint affordances, and interaction states.
/// The optional [itemBuilder] receives the same state around the fully
/// assembled trigger and panel.
///
/// The header handles tap, Enter and Space. Tab and arrow keys follow the
/// enclosing Flutter focus traversal policy; the item does not bind its own
/// arrow shortcuts. Put independent controls in [child], not in the header.
///
/// When closing a focused panel and moving focus to another [FocusScope],
/// call [FocusNode.requestFocus] on the destination after the closing frame
/// using [WidgetsBinding.addPostFrameCallback]. A request during the rebuild
/// can be superseded by Flutter when it removes focus from the panel.
///
/// See also:
/// - [PureAccordionGroup], the container that manages accordion items.
class PureAccordion<T> extends StatefulWidget {
  /// Creates a headless accordion item identified by [value].
  const PureAccordion({
    required this.builder,
    required this.value,
    required this.child,
    super.key,
    this.itemBuilder,
    this.transitionBuilder,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.enableFeedback = true,
    this.autofocus = false,
    this.focusNode,
    this.onFocusChange,
    this.onHoverChange,
    this.onPressChange,
    this.semanticLabel,
    this.excludeSemantics = false,
  });

  /// Builds the header or trigger for the item.
  final PureAccordionTriggerBuilder<T> builder;

  /// Builds a presentation wrapper around the fully assembled item.
  ///
  /// The supplied child contains the interactive trigger followed by the
  /// transitioned panel. The callback context is below the item state scope,
  /// so it can access [PureAccordionItemState.controllerOf].
  final ValueWidgetBuilder<PureAccordionItemState<T>>? itemBuilder;

  /// The optional wrapper that animates panel changes.
  ///
  /// It receives [child] when expanded and a zero-size placeholder otherwise.
  /// The caller owns any animation and reduced-motion handling. While
  /// collapsed, the returned subtree can paint but cannot receive pointer
  /// input or focus and is excluded from semantics.
  final Widget Function(Widget panel)? transitionBuilder;

  /// Content rendered while expanded.
  final Widget child;

  /// Unique identifier tracked by the controller.
  final T value;

  /// Called when the header's focus state changes.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the header's hover state changes.
  final ValueChanged<bool>? onHoverChange;

  /// Called when the header's pressed state changes.
  final ValueChanged<bool>? onPressChange;

  /// The accessible name that replaces the header content's semantics.
  ///
  /// When null or blank, semantics from the header content supply its name.
  final String? semanticLabel;

  /// Whether the header is interactive.
  ///
  /// This does not disable panel content or prevent controller updates.
  final bool enabled;

  /// Mouse cursor to use when interactive.
  final MouseCursor mouseCursor;

  /// Whether to provide platform feedback on interactions.
  final bool enableFeedback;

  /// Whether the header should autofocus.
  final bool autofocus;

  /// Focus node associated with the header.
  final FocusNode? focusNode;

  /// Whether to hide the header and panel from the semantics tree.
  ///
  /// This does not change pointer or keyboard behavior.
  final bool excludeSemantics;

  @override
  State<PureAccordion<T>> createState() => _PureAccordionState<T>();
}

class _PureAccordionState<T> extends State<PureAccordion<T>> with WidgetStatesMixin<PureAccordion<T>> {
  final _internalFocusNode = FocusNode(debugLabel: 'PureAccordion trigger');

  FocusNode get _triggerFocusNode => widget.focusNode ?? _internalFocusNode;

  @override
  void dispose() {
    _internalFocusNode.dispose();
    super.dispose();
  }

  void _toggle(PureAccordionController<T> controller) => controller.toggle(widget.value);

  @override
  void initializeWidgetStates() {
    updateDisabledState(!widget.enabled);
  }

  @override
  void didUpdateWidget(covariant PureAccordion<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    releasePressWhenDisabled(disabled: () => !widget.enabled, onPressChange: widget.onPressChange);
  }

  @override
  Widget build(BuildContext context) {
    // Get the controller from scope. This creates a dependency on
    // PureAccordionScope (InheritedNotifier), so this widget rebuilds
    // automatically when controller state changes.
    final controller = PureAccordionScope.of<T>(context).controller;

    return _buildContent(context, controller);
  }

  Widget _buildContent(BuildContext context, PureAccordionController<T> controller) {
    // Derive state directly from controller.
    final isExpanded = controller.contains(widget.value);
    final canCollapse = isExpanded && (controller.values.length > controller.min);
    // Expanding a collapsed item succeeds whenever max != 0: at capacity the
    // controller evicts the oldest entry (FIFO), so the affordance stays on.
    final canExpand = !isExpanded && controller.max != 0;

    // Build the panel only when expanded.
    final Widget panel = isExpanded ? widget.child : const SizedBox.shrink();

    void onTap() {
      if (!widget.enabled) {
        return;
      }
      if (widget.enableFeedback) {
        Feedback.forTap(context);
      }
      _toggle(controller);
    }

    final accordionState = PureAccordionItemState<T>(
      states: widgetStates,
      value: widget.value,
      isExpanded: isExpanded,
      canCollapse: canCollapse,
      canExpand: canExpand,
    );

    final scopedItem = PureStateScopeBuilder<PureAccordionItemState<T>>(
      value: accordionState,
      builder: (context, accordionState, _) {
        final trigger = widget.builder(context, accordionState);
        final label = widget.semanticLabel;
        final hasReplacementLabel = label?.trim().isNotEmpty ?? false;
        final triggerContent = GestureDetector(
          onTapDown: widget.enabled ? (_) => updatePressState(true, widget.onPressChange) : null,
          onTapUp: widget.enabled ? (_) => updatePressState(false, widget.onPressChange) : null,
          onTap: widget.enabled ? onTap : null,
          onTapCancel: widget.enabled ? () => updatePressState(false, widget.onPressChange) : null,
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          child: ExcludeSemantics(excluding: hasReplacementLabel, child: trigger),
        );

        final focusableTrigger = PureFocusableDetector(
          enabled: widget.enabled,
          autofocus: widget.autofocus,
          onFocusChange: (focused) => updateFocusState(focused, widget.onFocusChange),
          onHoverChange: (hovered) => updateHoverState(hovered, widget.onHoverChange),
          focusNode: _triggerFocusNode,
          mouseCursor: widget.enabled ? widget.mouseCursor : SystemMouseCursors.basic,
          shortcuts: PureIntentActions.accordion.shortcuts,
          actions: PureIntentActions.accordion.actions(onToggle: onTap),
          child: triggerContent,
        );
        final semanticTrigger = Semantics(
          container: true,
          enabled: widget.enabled,
          button: true,
          expanded: isExpanded,
          label: hasReplacementLabel ? label : null,
          onTap: widget.enabled ? onTap : null,
          child: focusableTrigger,
        );
        final transitionedPanel = widget.transitionBuilder?.call(panel) ?? panel;
        final assembledItem = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            semanticTrigger,
            CollapsiblePanel(
              expanded: isExpanded,
              triggerFocusNode: widget.enabled ? _triggerFocusNode : null,
              child: Semantics(container: true, child: transitionedPanel),
            ),
          ],
        );

        final itemBuilder = widget.itemBuilder;
        return itemBuilder == null ? assembledItem : itemBuilder(context, accordionState, assembledItem);
      },
    );

    return ExcludeSemantics(excluding: widget.excludeSemantics, child: scopedItem);
  }
}
