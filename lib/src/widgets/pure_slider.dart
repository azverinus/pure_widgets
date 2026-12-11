import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';

/// Relative tolerance for residue from slider spacing arithmetic.
///
/// Exactly four times binary64 machine epsilon (2^-52), covering the
/// add/subtract and comparison without erasing headroom on small domains.
const double _spacingResidueTolerance = 8.881784197001252e-16;

/// Formats one slider thumb's value for assistive technologies.
typedef PureSliderSemanticFormatterCallback = String Function(double value);

/// Marks the rendered rail whose bounds map pointer positions to values.
///
/// Place one inside [PureSlider.builder] when the painted rail is inset from
/// the full hit target. Without a marker, input uses the slider's full bounds.
/// This widget adds no padding, painting, or gesture handling.
class PureSliderTrack extends StatelessWidget {
  /// Creates a geometry marker around the slider's rail.
  const PureSliderTrack({super.key, required this.child});

  /// The rail, including its complete value span.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PureSliderTrackScope>();
    assert(scope != null, 'PureSliderTrack must be inside PureSlider');

    return _RailLayoutNotifier(key: scope!.trackKey, onGeometryChange: scope.onGeometryChange, child: child);
  }
}

class _PureSliderTrackScope extends InheritedWidget {
  const _PureSliderTrackScope({required this.trackKey, required this.onGeometryChange, required super.child});

  final GlobalKey trackKey;
  final VoidCallback onGeometryChange;

  @override
  bool updateShouldNotify(_PureSliderTrackScope oldWidget) => trackKey != oldWidget.trackKey;
}

/// How pointer drags map to thumb movement in a [PureSlider].
enum PureSliderDragBehavior {
  /// The thumb jumps to the pointer position on touch-down and tracks the
  /// absolute pointer position afterwards. Matches Material sliders.
  absolute,

  /// The thumb keeps its value on touch-down and moves by the pointer's
  /// delta, so it never teleports under the finger. Taps still seek.
  relative,
}

/// Immutable view passed to [PureSlider.builder].
class PureSliderState extends PureState {
  /// Creates an immutable snapshot of slider state.
  PureSliderState({
    required super.states,
    required List<double> values,
    required this.min,
    required this.max,
    required this.step,
    required this.minSpacing,
    required this.orientation,
    required this.inverted,
    required this.textDirection,
    required this.isDragging,
    this.divisions,
    this.activeThumbIndex,
    this.focusedThumbIndex,
  }) : values = List<double>.unmodifiable(values);

  /// The current controlled values, in ascending order.
  final List<double> values;

  /// The minimum value of the slider.
  final double min;

  /// The maximum value of the slider.
  final double max;

  /// The effective interval used for pointer, keyboard, and semantic changes.
  ///
  /// When [divisions] is set this is the division interval; otherwise it is
  /// [PureSlider.step].
  final double step;

  /// The number of discrete divisions, if the slider is discrete.
  ///
  /// Use together with [percentages] to render tick marks.
  final int? divisions;

  /// The minimum value-space distance between adjacent thumbs.
  final double minSpacing;

  /// The axis along which thumbs move.
  final Axis orientation;

  /// Whether the visual value direction is reversed.
  final bool inverted;

  /// The ambient text direction used for horizontal placement.
  final TextDirection textDirection;

  /// Whether a pointer interaction is active.
  final bool isDragging;

  /// The thumb currently controlled by a pointer, if any.
  final int? activeThumbIndex;

  /// The thumb with keyboard focus, if any.
  final int? focusedThumbIndex;

  /// Returns the nearest [PureSliderState] provided by [PureStateScope].
  static PureSliderState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureSliderState] if one is available.
  static PureSliderState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns the [WidgetStatesController] from the nearest scope.
  static WidgetStatesController controllerOf(BuildContext context) => PureState.controllerOf<PureSliderState>(context);

  /// Returns the [WidgetStatesController] from the nearest scope, if any.
  static WidgetStatesController? maybeControllerOf(BuildContext context) =>
      PureState.maybeControllerOf<PureSliderState>(context);

  /// The logical percentage for the value at [index].
  ///
  /// Returns zero when [min] equals [max] to avoid division by zero.
  double percentageAt(int index) => max == min ? 0.0 : (values[index] - min) / (max - min);

  /// The logical percentage for every thumb.
  List<double> get percentages => List<double>.unmodifiable(List<double>.generate(values.length, percentageAt));

  /// The physical alignment along [orientation] for a logical [percentage].
  ///
  /// [percentage] is a logical fraction where zero is [min] and one is [max].
  /// The result is zero at the left/top edge and one at the right/bottom edge,
  /// accounting for [orientation], [textDirection], and [inverted]. Use this for
  /// track decorations that are not tied to a thumb, such as the origin of a
  /// range fill, where [visualPercentageAt] (keyed by thumb index) does not fit.
  double visualPercentageOf(double percentage) {
    var result = percentage;
    if (orientation == Axis.horizontal && textDirection == TextDirection.rtl) {
      result = 1 - result;
    } else if (orientation == Axis.vertical) {
      result = 1 - result;
    }
    if (inverted) {
      result = 1 - result;
    }

    return result;
  }

  /// The physical alignment along [orientation] for the thumb at [index].
  ///
  /// The result is zero at the left/top edge and one at the right/bottom edge.
  double visualPercentageAt(int index) => visualPercentageOf(percentageAt(index));

  @override
  List<Object?> get props => [
    ...super.props,
    values,
    min,
    max,
    step,
    divisions,
    minSpacing,
    orientation,
    inverted,
    textDirection,
    isDragging,
    activeThumbIndex,
    focusedThumbIndex,
  ];
}

/// A headless, controlled, arbitrary multi-thumb slider.
///
/// [values] must be nonempty, ascending, in range, and separated by at least
/// [minSpacing]. Pointer input selects the nearest thumb. Changes snap to the
/// effective step except Home and End when the domain endpoint is reachable.
/// Changes never cross adjacent thumbs. The effective step is
/// `(max - min) / divisions` when [divisions] is set, otherwise [step].
///
/// Each thumb owns an independent focus and slider semantics node. Supply
/// [focusNodes], [semanticLabels], or [semanticFormatterCallbacks] when a
/// product needs to customize them.
///
/// Platform feedback fires on keyboard and semantic value changes only —
/// never per pointer-drag frame.
///
/// ```dart
/// PureSlider(
///   values: values,
///   onChanged: (next) => setState(() => values = next),
///   builder: (context, state, child) => MySlider(
///     percentages: state.percentages,
///     activeThumbIndex: state.activeThumbIndex,
///   ),
/// )
/// ```
class PureSlider extends StatefulWidget {
  /// Creates a headless slider controlled by [values].
  const PureSlider({
    required this.values,
    super.key,
    this.child,
    this.builder,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.divisions,
    this.minSpacing = 0,
    this.orientation = Axis.horizontal,
    this.inverted = false,
    this.dragBehavior = PureSliderDragBehavior.absolute,
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.onHoverChange,
    this.onDragChange,
    this.onFocusChange,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.enableFeedback = true,
    this.focusNodes,
    this.autofocusThumbIndex,
    this.semanticLabels,
    this.semanticFormatterCallbacks,
    this.excludeSemantics = false,
  }) : assert(values.length > 0, 'values must not be empty'),
       assert(
         min > double.negativeInfinity &&
             min < double.infinity &&
             max > double.negativeInfinity &&
             max < double.infinity,
         'min and max must be finite',
       ),
       assert(min < max, 'min must be less than max'),
       assert(max - min < double.infinity, 'max - min must be finite'),
       assert(step > 0 && step < double.infinity, 'step must be finite and positive'),
       assert(divisions == null || divisions > 0, 'divisions must be positive when provided'),
       assert(minSpacing >= 0 && minSpacing < double.infinity, 'minSpacing must be finite and non-negative'),
       assert(focusNodes == null || focusNodes.length == values.length, 'focusNodes must have one entry per value'),
       assert(
         semanticLabels == null || semanticLabels.length == values.length,
         'semanticLabels must have one entry per value',
       ),
       assert(
         semanticFormatterCallbacks == null || semanticFormatterCallbacks.length == values.length,
         'semanticFormatterCallbacks must have one entry per value',
       ),
       assert(
         autofocusThumbIndex == null || (autofocusThumbIndex >= 0 && autofocusThumbIndex < values.length),
         'autofocusThumbIndex must identify a value',
       ),
       assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The slider content (track, range, and visual thumbs).
  final Widget? child;

  /// Builds the visual slider using the current [PureSliderState].
  ///
  /// Use [PureSliderTrack] to mark the rail when its bounds differ from the
  /// full pointer hit target.
  final ValueWidgetBuilder<PureSliderState>? builder;

  /// The current controlled values, in ascending order.
  final List<double> values;

  /// The minimum value of the range.
  final double min;

  /// The maximum value of the range. The span `max - min` must be finite.
  final double max;

  /// The interval used for pointer, keyboard, and semantic changes.
  ///
  /// Ignored when [divisions] is set.
  final double step;

  /// Discretizes the slider into this many equal intervals.
  ///
  /// When set, the effective step becomes `(max - min) / divisions` and
  /// [step] is ignored. Exposed via [PureSliderState.divisions] so the
  /// visual layer can render tick marks.
  final int? divisions;

  /// The minimum value-space distance between adjacent thumbs.
  final double minSpacing;

  /// The axis along which thumbs move.
  final Axis orientation;

  /// Whether the visual value direction is reversed.
  final bool inverted;

  /// How pointer drags move the active thumb.
  ///
  /// [PureSliderDragBehavior.absolute] (default) seeks to the pointer;
  /// [PureSliderDragBehavior.relative] moves by pointer delta so the thumb
  /// never teleports under the finger. Taps seek in both modes.
  final PureSliderDragBehavior dragBehavior;

  /// Called with the complete value list when one thumb changes.
  final ValueChanged<List<double>>? onChanged;

  /// Called with the value list at the start of a pointer interaction.
  final ValueChanged<List<double>>? onChangeStart;

  /// Called with the last pointer request, or the starting values if none.
  ///
  /// The callback supplied when a pointer interaction begins receives its
  /// result, including when a configuration change ends the interaction.
  final ValueChanged<List<double>>? onChangeEnd;

  /// Called when pointer hover changes.
  final ValueChanged<bool>? onHoverChange;

  /// Called when pointer-drag state changes.
  ///
  /// The callback supplied at the start receives both notifications.
  final ValueChanged<bool>? onDragChange;

  /// Called when aggregate thumb focus changes.
  final ValueChanged<bool>? onFocusChange;

  /// Whether user interaction is enabled.
  final bool enabled;

  /// The mouse cursor when enabled.
  final MouseCursor mouseCursor;

  /// Whether to provide platform feedback on keyboard and semantic changes.
  final bool enableFeedback;

  /// Optional externally owned focus nodes, one per thumb.
  ///
  /// A null entry asks the slider to own that thumb's node.
  final List<FocusNode?>? focusNodes;

  /// The thumb that should request focus when first built.
  final int? autofocusThumbIndex;

  /// Optional semantic labels, one per thumb.
  final List<String?>? semanticLabels;

  /// Optional semantic formatters, one per thumb.
  final List<PureSliderSemanticFormatterCallback?>? semanticFormatterCallbacks;

  /// Whether to hide all slider nodes from the semantic tree.
  ///
  /// Keyboard focus and key handling are unchanged.
  final bool excludeSemantics;

  @override
  State<PureSlider> createState() => _PureSliderState();
}

bool _debugValidSliderValues(List<double> values, double min, double max, double minSpacing) {
  for (var index = 0; index < values.length; index++) {
    final value = values[index];
    if (!value.isFinite || value < min || value > max) {
      return false;
    }
    if (index > 0) {
      final previous = values[index - 1];
      final residue = math.max(value.abs(), math.max(previous.abs(), minSpacing)) * _spacingResidueTolerance;
      // Constrained requests can differ from the required spacing by a few
      // rounding units. Ordering itself is exact.
      if (value < previous || minSpacing - (value - previous) > residue) {
        return false;
      }
    }
  }

  return true;
}

class _PureSliderState extends State<PureSlider> with WidgetStatesMixin<PureSlider> {
  late List<FocusNode> _effectiveFocusNodes;
  late List<FocusNode> _ownedFocusNodes;
  late List<double> _workingValues;

  bool _isDragging = false;
  int _pointerSessionGeneration = 0;
  bool _dragCancelPending = false;
  TextDirection? _previousTextDirection;
  int? _activeThumbIndex;
  int? _focusedThumbIndex;
  final Set<int> _focusedThumbIndices = <int>{};
  int _focusLossGeneration = 0;
  final _trackKey = GlobalKey();
  Offset? _pointerStartPosition;
  List<double>? _pointerStartValues;
  List<double>? _lastRequestedValues;
  ValueChanged<List<double>>? _pointerEndCallback;
  ValueChanged<bool>? _pointerDragCallback;
  ({double anchor, int first, int last})? _pendingThumbSelection;

  double get _domain => widget.max - widget.min;

  bool get _isEnabled => widget.enabled && widget.onChanged != null;

  TextDirection get _textDirection => Directionality.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final direction = _textDirection;
    if (_previousTextDirection != direction && widget.orientation == Axis.horizontal) {
      _finishPointerInteraction(deferCallbacks: true);
    }
    _previousTextDirection = direction;
  }

  MouseCursor get _cursor => _isEnabled ? widget.mouseCursor : SystemMouseCursors.basic;

  /// The interval every change snaps to: the division interval when
  /// [PureSlider.divisions] is set, otherwise [PureSlider.step].
  double get _effectiveStep {
    final divisions = widget.divisions;

    return divisions != null && divisions > 0 ? (widget.max - widget.min) / divisions : widget.step;
  }

  void _invalidateThumbGeometry() {
    if (!mounted || widget.excludeSemantics) {
      return;
    }
    final root = context.findRenderObject();
    if (root == null || !root.attached) {
      return;
    }
    void invalidate(RenderObject node) {
      if (node is _RailThumbRender) {
        node.markNeedsSemanticsUpdate();
      } else if (node is! _RailLayoutRender) {
        // The marker's decorative subtree cannot contain this slider's thumbs.
        node.visitChildren(invalidate);
      }
    }

    invalidate(root);
  }

  @override
  void initState() {
    super.initState();
    assert(
      _debugValidSliderValues(widget.values, widget.min, widget.max, widget.minSpacing),
      'values must be finite, ascending, in range, and honor minSpacing',
    );
    _workingValues = List<double>.of(widget.values);
    _createFocusNodes();
  }

  void _createFocusNodes() {
    final supplied = widget.focusNodes;
    _ownedFocusNodes = <FocusNode>[];
    _effectiveFocusNodes = List<FocusNode>.generate(widget.values.length, (index) {
      final external = supplied?[index];
      if (external != null) {
        return external;
      }

      final owned = FocusNode(debugLabel: 'PureSlider thumb $index');
      _ownedFocusNodes.add(owned);

      return owned;
    });
  }

  bool _focusConfigurationChanged() {
    // Compare with mounted nodes: callers may mutate the supplied lists before
    // rebuilding, so oldWidget can already contain the new configuration.
    if (_effectiveFocusNodes.length != widget.values.length) {
      return true;
    }
    for (var index = 0; index < widget.values.length; index++) {
      final node = _effectiveFocusNodes[index];
      final oldExternal = _ownedFocusNodes.contains(node) ? null : node;
      if (!identical(oldExternal, widget.focusNodes?[index])) {
        return true;
      }
    }

    return false;
  }

  bool _hasCurrentFocusRequest(FocusNode node) {
    if (!node.hasFocus) {
      return false;
    }
    // Scope history changes as soon as requestFocus is called, even before
    // FocusManager applies primaryFocus. A parent build may already have
    // requested another control while the retiring thumb is still primary.
    var child = node;
    for (final scope in node.ancestors.whereType<FocusScopeNode>()) {
      if (scope.focusedChild != child) {
        return false;
      }
      child = scope;
    }
    return true;
  }

  void _replaceFocusNodes() {
    final oldOwned = _ownedFocusNodes;
    final oldEffective = _effectiveFocusNodes;
    final transferIndex = _focusedThumbIndex;
    final focusedNode = transferIndex == null ? null : oldEffective[transferIndex];
    _ownedFocusNodes = <FocusNode>[];
    _effectiveFocusNodes = List<FocusNode>.generate(widget.values.length, (index) {
      final external = widget.focusNodes?[index];
      if (external != null) {
        return external;
      }
      final node = index < oldEffective.length && oldOwned.contains(oldEffective[index])
          ? oldEffective[index]
          : FocusNode(debugLabel: 'PureSlider thumb $index');
      _ownedFocusNodes.add(node);

      return node;
    });
    _focusedThumbIndices.clear();
    for (var index = 0; index < _effectiveFocusNodes.length; index++) {
      if (_effectiveFocusNodes[index].hasFocus) {
        _focusedThumbIndices.add(index);
      }
    }
    _focusedThumbIndex = _focusedThumbIndices.firstOrNull;
    final transferNode =
        focusedNode != null &&
            !_effectiveFocusNodes.contains(focusedNode) &&
            oldEffective.length == widget.values.length &&
            transferIndex != null
        ? _effectiveFocusNodes[transferIndex]
        : null;
    final retiredNodes = oldOwned.where((node) => !_ownedFocusNodes.contains(node)).toList();
    if (transferNode != null && _isEnabled && _hasCurrentFocusRequest(focusedNode!)) {
      // FocusNode defers this until the replacement attaches during this
      // rebuild. Later application requests must win, including requests that
      // FocusManager has not applied yet when the frame ends.
      transferNode.requestFocus();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final node in retiredNodes) {
        node.dispose();
      }
      if (!mounted) {
        return;
      }
      // Reconcile aggregate focus after Flutter applies the winning request,
      // without reporting a transient blur while the replacement attaches.
      FocusManager.instance.applyFocusChangesIfNeeded();
      if (mounted && _focusedThumbIndices.isEmpty && isFocused) {
        updateFocusState(false, widget.onFocusChange);
      }
    });
  }

  @override
  void initializeWidgetStates() {
    updateDisabledState(!_isEnabled);
  }

  @override
  void didUpdateWidget(covariant PureSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(
      _debugValidSliderValues(widget.values, widget.min, widget.max, widget.minSpacing),
      'values must be finite, ascending, in range, and honor minSpacing',
    );
    final focusChanged = _focusConfigurationChanged();
    // Values have no stable identity across topology/configuration changes.
    // End the old transaction before adopting the new controlled contract.
    if (focusChanged ||
        !_isEnabled ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max ||
        oldWidget.step != widget.step ||
        oldWidget.divisions != widget.divisions ||
        oldWidget.dragBehavior != widget.dragBehavior ||
        oldWidget.minSpacing != widget.minSpacing ||
        oldWidget.orientation != widget.orientation ||
        oldWidget.inverted != widget.inverted) {
      _finishPointerInteraction(deferCallbacks: true);
    }
    if (focusChanged) {
      _replaceFocusNodes();
    }

    _workingValues = List<double>.of(widget.values);

    if (!_isEnabled) {
      updateState(WidgetState.hovered, false);
    }
  }

  @override
  void dispose() {
    if (_isDragging) {
      // The gesture recognizer is going away with its host. Complete the
      // session without rebuilding this widget or calling into a locked tree.
      final notify = _pointerCompletion();
      WidgetsBinding.instance.addPostFrameCallback((_) => notify());
    }
    for (final node in _ownedFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  double _snap(double value) {
    final step = _effectiveStep;
    final intervals = (value - widget.min) / step;
    if (!intervals.isFinite) {
      return value.clamp(widget.min, widget.max);
    }

    return (widget.min + intervals.roundToDouble() * step).clamp(widget.min, widget.max);
  }

  double _constrainThumb(int index, double value, List<double> sourceValues, {bool snap = true}) {
    final current = sourceValues[index];
    var lower = index == 0 ? widget.min : math.max(widget.min, sourceValues[index - 1] + widget.minSpacing);
    var upper = index == sourceValues.length - 1
        ? widget.max
        : math.min(widget.max, sourceValues[index + 1] - widget.minSpacing);
    // Normalize only spacing arithmetic residue, scaled to its operands.
    // Four double-precision rounding units cover the add/subtract and compare;
    // an absolute epsilon would erase real headroom on small domains. Only
    // correct bounds that exclude the current value: nearby bounds on the
    // other side still leave real headroom, even on large-offset domains. With
    // zero spacing the neighbor bound is exact, so no normalization is needed.
    double spacingResidue(double neighbor) => widget.minSpacing == 0
        ? 0
        : math.max(current.abs(), math.max(neighbor.abs(), widget.minSpacing)) * _spacingResidueTolerance;
    if (index > 0 && lower > current && (lower - current).abs() <= spacingResidue(sourceValues[index - 1])) {
      lower = current;
    }
    if (index < sourceValues.length - 1 &&
        upper < current &&
        (upper - current).abs() <= spacingResidue(sourceValues[index + 1])) {
      upper = current;
    }
    if (lower > upper) {
      return current;
    }
    final constrained = value.clamp(lower, upper);
    // Do not snap a blocked, possibly off-grid controlled value into a request.
    // Home and End can reach the domain endpoints even if they are off-grid.
    // A neighbor-constrained request retains snapping to avoid rounding drift.
    if (constrained == current || (!snap && constrained == value)) {
      return constrained;
    }
    final snapped = _snap(constrained);

    return snapped.clamp(lower, upper);
  }

  List<double> _replaceThumb(List<double> sourceValues, int index, double value, {bool snap = true}) {
    final result = List<double>.of(sourceValues);
    result[index] = _constrainThumb(index, value, sourceValues, snap: snap);

    return result;
  }

  // Keyboard and semantic changes give feedback but don't change the outcome
  // of any concurrent pointer interaction.
  void _emitValues(List<double> values, {required bool fromPointer}) {
    if (listEquals(values, _workingValues)) {
      return;
    }
    _workingValues = values;
    final request = List<double>.unmodifiable(values);
    if (fromPointer) {
      _lastRequestedValues = request;
    } else if (widget.enableFeedback) {
      HapticFeedback.selectionClick();
    }
    widget.onChanged?.call(request);
  }

  RenderBox? get _pointerRail {
    final track = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    final box = track ?? (context.findRenderObject() as RenderBox?);
    if (box == null || !box.attached || !box.hasSize) {
      return null;
    }
    final extent = widget.orientation == Axis.horizontal ? box.size.width : box.size.height;

    return extent > 0 ? box : null;
  }

  // Unclamped so a relative drag can start anywhere in the hit target and
  // measures the full displacement, even outside the painted rail.
  double _railFraction(RenderBox rail, Offset globalPosition) {
    final point = rail.globalToLocal(globalPosition);
    final horizontal = widget.orientation == Axis.horizontal;
    final fraction = horizontal ? point.dx / rail.size.width : point.dy / rail.size.height;
    final reversed = !horizontal || _textDirection == TextDirection.rtl;

    return reversed != widget.inverted ? 1 - fraction : fraction;
  }

  double _valueAt(double fraction) => widget.min + fraction.clamp(0.0, 1.0) * _domain;

  bool _nearValue(double delta) => _domain == 0 || delta.abs() / _domain <= precisionErrorTolerance;

  int _nearestThumbIndex(double value) {
    var nearestIndex = 0;
    var nearestDistance = double.infinity;
    for (var index = 0; index < _workingValues.length; index++) {
      final distance = (_workingValues[index] - value).abs();
      if (distance < nearestDistance || (_nearValue(distance - nearestDistance) && index == _focusedThumbIndex)) {
        nearestIndex = index;
        nearestDistance = distance;
      }
    }

    final anchor = _workingValues[nearestIndex];
    final first = _workingValues.indexOf(anchor);
    final last = _workingValues.lastIndexOf(anchor);
    if (first != last) {
      if (!_nearValue(value - anchor)) {
        return value < anchor ? first : last;
      }
      _pendingThumbSelection = (anchor: anchor, first: first, last: last);
    }

    return nearestIndex;
  }

  void _beginPointerInteraction(Offset globalPosition) {
    if (_dragCancelPending) {
      // Another down before the next frame means the previous cancel wasn't
      // followed by a winning tap-up. Close that transaction before this one.
      _finishPointerInteraction();
    }
    if (!_isEnabled || _isDragging) {
      return;
    }
    final rail = _pointerRail;
    if (rail == null) {
      return;
    }
    _workingValues = List<double>.of(widget.values);
    final value = _valueAt(_railFraction(rail, globalPosition));
    final thumbIndex = _nearestThumbIndex(value);
    final startValues = List<double>.unmodifiable(widget.values);
    _isDragging = true;
    _pointerSessionGeneration++;
    _activeThumbIndex = thumbIndex;
    _pointerStartPosition = globalPosition;
    _pointerStartValues = startValues;
    _pointerDragCallback = widget.onDragChange;
    _pointerEndCallback = widget.onChangeEnd;
    updateState(WidgetState.pressed, true);
    _pointerDragCallback?.call(true);
    widget.onChangeStart?.call(startValues);
    _effectiveFocusNodes[thumbIndex].requestFocus();

    if (widget.dragBehavior == PureSliderDragBehavior.absolute) {
      _seekPointerThumb(thumbIndex, value);
    }
  }

  void _updatePointerInteraction(Offset globalPosition, {bool seek = false}) {
    var thumbIndex = _activeThumbIndex;
    if (!_isEnabled || thumbIndex == null) {
      return;
    }
    final rail = _pointerRail;
    if (rail == null) {
      return;
    }
    final fraction = _railFraction(rail, globalPosition);
    final relative = !seek && widget.dragBehavior == PureSliderDragBehavior.relative;
    final delta = relative ? (fraction - _railFraction(rail, _pointerStartPosition!)) * _domain : null;
    if (delta != null && _nearValue(delta) && _lastRequestedValues == null) {
      return;
    }
    var value = delta == null ? _valueAt(fraction) : _pointerStartValues![thumbIndex] + delta;
    final pending = _pendingThumbSelection;
    if (pending != null) {
      final movement = delta ?? value - pending.anchor;
      if (_nearValue(movement)) {
        return;
      }
      thumbIndex = movement < 0 ? pending.first : pending.last;
      _pendingThumbSelection = null;
      _activeThumbIndex = thumbIndex;
      _effectiveFocusNodes[thumbIndex].requestFocus();
      if (delta != null) {
        value = _pointerStartValues![thumbIndex] + delta;
      }
    }
    _seekPointerThumb(thumbIndex, value);
  }

  void _seekPointerThumb(int index, double value) {
    // Don't snap an off-grid controlled value just for grabbing its center.
    if (!_nearValue(value - _workingValues[index])) {
      _emitValues(_replaceThumb(_workingValues, index, value), fromPointer: true);
    }
  }

  VoidCallback _pointerCompletion() {
    final result = _lastRequestedValues ?? _pointerStartValues!;
    final onDragChange = _pointerDragCallback;
    final onChangeEnd = _pointerEndCallback;
    return () {
      onDragChange?.call(false);
      onChangeEnd?.call(result);
    };
  }

  void _finishPointerInteraction({bool deferCallbacks = false}) {
    if (!_isDragging) {
      return;
    }
    final notify = _pointerCompletion();
    _dragCancelPending = false;
    _isDragging = false;
    _activeThumbIndex = null;
    _pendingThumbSelection = null;
    _pointerStartPosition = null;
    _pointerStartValues = null;
    _lastRequestedValues = null;
    _pointerDragCallback = null;
    _pointerEndCallback = null;
    updateState(WidgetState.pressed, false);

    if (deferCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => notify());
    } else {
      notify();
    }
  }

  void _handleDragDown(DragDownDetails details) => _beginPointerInteraction(details.globalPosition);

  void _handleDragStart(DragStartDetails details) => _updatePointerInteraction(details.globalPosition);

  void _handleDragUpdate(DragUpdateDetails details) => _updatePointerInteraction(details.globalPosition);

  void _handleDragEnd(DragEndDetails details) => _finishPointerInteraction();

  // Drag-down opens the interaction. A winning tap receives drag-cancel
  // before tap-up; the deferred cancel lets this handler finish first.
  void _handleTapUp(TapUpDetails details) {
    if (widget.dragBehavior == PureSliderDragBehavior.relative) {
      _updatePointerInteraction(details.globalPosition, seek: true);
    }
    _finishPointerInteraction();
  }

  void _handleDragCancel() {
    if (!_isDragging) {
      return;
    }
    // Either onTapUp completes this session synchronously within the same
    // pointer-up dispatch, or nothing does (the arena was genuinely stolen)
    // and the deferred finish below closes it. The generation pins the
    // deferred finish to THIS session: a new gesture starting before the
    // next frame must not be ended by the previous gesture's cancel.
    _dragCancelPending = true;
    final generation = _pointerSessionGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _pointerSessionGeneration) {
        _finishPointerInteraction();
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _handleThumbFocusChange(FocusNode node, bool focused) {
    final index = _effectiveFocusNodes.indexOf(node);
    if (index < 0) {
      return;
    }
    if (focused) {
      _focusLossGeneration++;
      _focusedThumbIndices.add(index);
      _focusedThumbIndex = index;
      if (!isFocused) {
        updateFocusState(true, widget.onFocusChange);
      } else if (mounted) {
        setState(() {});
      }

      return;
    }

    _focusedThumbIndices.remove(index);
    if (_focusedThumbIndex == index) {
      _focusedThumbIndex = _focusedThumbIndices.firstOrNull;
    }
    if (_focusedThumbIndices.isNotEmpty) {
      if (mounted) {
        setState(() {});
      }

      return;
    }

    final generation = ++_focusLossGeneration;
    if (mounted) {
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _focusLossGeneration || _focusedThumbIndices.isNotEmpty) {
        return;
      }
      if (isFocused) {
        updateFocusState(false, widget.onFocusChange);
      }
    });
  }

  double _keyboardDelta(LogicalKeyboardKey key) {
    final large = HardwareKeyboard.instance.isShiftPressed;
    var magnitude = _effectiveStep * (large ? 10 : 1);
    var positive =
        key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp;
    if (key == LogicalKeyboardKey.pageUp || key == LogicalKeyboardKey.pageDown) {
      magnitude = math.max(magnitude, (widget.max - widget.min) / 10);
    }
    if (widget.orientation == Axis.horizontal &&
        _textDirection == TextDirection.rtl &&
        (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight)) {
      positive = !positive;
    }
    if (widget.inverted) {
      positive = !positive;
    }

    return positive ? magnitude : -magnitude;
  }

  KeyEventResult _handleThumbKey(int index, KeyEvent event) {
    if (!_isEnabled || event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    double? requestedValue;
    if (key == LogicalKeyboardKey.home) {
      requestedValue = widget.min;
    } else if (key == LogicalKeyboardKey.end) {
      requestedValue = widget.max;
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.pageDown) {
      requestedValue = widget.values[index] + _keyboardDelta(key);
    }
    if (requestedValue == null) {
      return KeyEventResult.ignored;
    }

    _workingValues = List<double>.of(widget.values);
    final snap = key != LogicalKeyboardKey.home && key != LogicalKeyboardKey.end;
    _emitValues(_replaceThumb(_workingValues, index, requestedValue, snap: snap), fromPointer: false);

    return KeyEventResult.handled;
  }

  String _percentString(double value) {
    final total = widget.max - widget.min;
    if (total == 0) {
      return '0%';
    }
    final percentage = ((value - widget.min) / total * 100).round();

    return '$percentage%';
  }

  String _semanticValue(int index, double value) {
    final formatter = widget.semanticFormatterCallbacks?[index];

    return formatter?.call(value) ?? _percentString(value);
  }

  Widget _buildThumbSemantics(PureSliderState state, int index) {
    final focusNode = _effectiveFocusNodes[index];
    final value = widget.values[index];
    final increased = _constrainThumb(index, value + _effectiveStep, widget.values);
    final decreased = _constrainThumb(index, value - _effectiveStep, widget.values);
    final visualPercentage = state.visualPercentageAt(index);
    final alignment = widget.orientation == Axis.horizontal
        ? Alignment(visualPercentage * 2 - 1, 0)
        : Alignment(0, visualPercentage * 2 - 1);

    return _RailThumbPosition(
      key: ObjectKey(focusNode),
      trackKey: _trackKey,
      percentage: visualPercentage,
      axis: widget.orientation,
      alignment: alignment,
      child: Focus(
        focusNode: focusNode,
        autofocus: widget.autofocusThumbIndex == index,
        canRequestFocus: _isEnabled,
        skipTraversal: !_isEnabled,
        includeSemantics: false,
        onFocusChange: (focused) => _handleThumbFocusChange(focusNode, focused),
        onKeyEvent: (_, event) => _handleThumbKey(index, event),
        child: Semantics(
          container: true,
          enabled: _isEnabled,
          slider: true,
          focused: _isEnabled ? _focusedThumbIndex == index : null,
          label: widget.semanticLabels?[index],
          value: _semanticValue(index, value),
          increasedValue: increased == value ? null : _semanticValue(index, increased),
          decreasedValue: decreased == value ? null : _semanticValue(index, decreased),
          onIncrease: _isEnabled && increased != value
              ? () {
                  _workingValues = List<double>.of(widget.values);
                  _emitValues(_replaceThumb(_workingValues, index, increased), fromPointer: false);
                }
              : null,
          onDecrease: _isEnabled && decreased != value
              ? () {
                  _workingValues = List<double>.of(widget.values);
                  _emitValues(_replaceThumb(_workingValues, index, decreased), fromPointer: false);
                }
              : null,
          onFocus: _isEnabled ? focusNode.requestFocus : null,
          child: const SizedBox.square(dimension: 48),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sliderState = PureSliderState(
      states: widgetStates,
      values: widget.values,
      min: widget.min,
      max: widget.max,
      step: _effectiveStep,
      divisions: widget.divisions,
      minSpacing: widget.minSpacing,
      orientation: widget.orientation,
      inverted: widget.inverted,
      textDirection: _textDirection,
      isDragging: _isDragging,
      activeThumbIndex: _activeThumbIndex,
      focusedThumbIndex: _focusedThumbIndex,
    );

    final result = PureStateScope<PureSliderState>(
      value: sliderState,
      child: Builder(
        builder: (context) {
          final content = widget.builder?.call(context, sliderState, widget.child) ?? widget.child!;

          final horizontal = _isEnabled && widget.orientation == Axis.horizontal;
          final vertical = _isEnabled && widget.orientation == Axis.vertical;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: _isEnabled ? _handleTapUp : null,
            onHorizontalDragDown: horizontal ? _handleDragDown : null,
            onHorizontalDragStart: horizontal ? _handleDragStart : null,
            onHorizontalDragUpdate: horizontal ? _handleDragUpdate : null,
            onHorizontalDragEnd: horizontal ? _handleDragEnd : null,
            onHorizontalDragCancel: horizontal ? _handleDragCancel : null,
            onVerticalDragDown: vertical ? _handleDragDown : null,
            onVerticalDragStart: vertical ? _handleDragStart : null,
            onVerticalDragUpdate: vertical ? _handleDragUpdate : null,
            onVerticalDragEnd: vertical ? _handleDragEnd : null,
            onVerticalDragCancel: vertical ? _handleDragCancel : null,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.passthrough,
              children: [
                content,
                Positioned.fill(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: List<Widget>.generate(
                      widget.values.length,
                      (index) => _buildThumbSemantics(sliderState, index),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    return MouseRegion(
      cursor: _cursor,
      onEnter: _isEnabled ? (_) => updateHoverState(true, widget.onHoverChange) : null,
      onExit: _isEnabled ? (_) => updateHoverState(false, widget.onHoverChange) : null,
      child: ExcludeSemantics(
        excluding: widget.excludeSemantics,
        child: _PureSliderTrackScope(trackKey: _trackKey, onGeometryChange: _invalidateThumbGeometry, child: result),
      ),
    );
  }
}

// The marker invalidates its known semantic siblings during layout, including
// layouts contained by a RepaintBoundary. A position-only ancestor change can
// reuse the marker's layout; painting its rail then invalidates semantics too.
// Neither callback measures siblings or waits for a later frame.
class _RailLayoutNotifier extends SingleChildRenderObjectWidget {
  const _RailLayoutNotifier({super.key, required this.onGeometryChange, required super.child});
  final VoidCallback onGeometryChange;

  @override
  RenderObject createRenderObject(BuildContext context) => _RailLayoutRender(onGeometryChange);

  @override
  void updateRenderObject(BuildContext context, covariant _RailLayoutRender renderObject) {
    renderObject.onGeometryChange = onGeometryChange;
  }
}

class _RailLayoutRender extends RenderProxyBox {
  _RailLayoutRender(this.onGeometryChange);
  VoidCallback onGeometryChange;

  @override
  void performLayout() {
    super.performLayout();
    onGeometryChange();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    onGeometryChange();
    super.paint(context, offset);
  }
}

// Keep the focus/semantic subtree in index order. Its transform reads current
// rail geometry after layout, including during the semantics flush when this
// sibling is not painted. Never read sibling sizes during performLayout.
class _RailThumbPosition extends SingleChildRenderObjectWidget {
  const _RailThumbPosition({
    super.key,
    required this.trackKey,
    required this.percentage,
    required this.axis,
    required this.alignment,
    required super.child,
  });
  final GlobalKey trackKey;
  final double percentage;
  final Axis axis;
  final Alignment alignment;
  @override
  RenderObject createRenderObject(BuildContext context) => _RailThumbRender(trackKey, percentage, axis, alignment);
  @override
  void updateRenderObject(BuildContext context, covariant _RailThumbRender renderObject) {
    renderObject
      ..trackKey = trackKey
      ..percentage = percentage
      ..axis = axis
      ..alignment = alignment
      ..markNeedsLayout();
  }
}

class _RailThumbRender extends RenderShiftedBox {
  _RailThumbRender(this.trackKey, this.percentage, this.axis, this.alignment) : super(null);
  GlobalKey trackKey;
  double percentage;
  Axis axis;
  Alignment alignment;
  Offset? _lastPaintedOffset;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : 48,
      constraints.hasBoundedHeight ? constraints.maxHeight : 48,
    ),
  );

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    const thumbConstraints = BoxConstraints.tightFor(width: 48, height: 48);
    child!.layout(thumbConstraints.enforce(constraints.loosen()), parentUsesSize: true);
    (child!.parentData! as BoxParentData).offset = alignment.alongOffset(
      Offset(size.width - child!.size.width, size.height - child!.size.height),
    );
  }

  void _updateOffset() {
    if (!attached || !hasSize || child == null || !child!.hasSize) {
      return;
    }
    final rail = trackKey.currentContext?.findRenderObject() as RenderBox?;
    Offset center;
    if (rail != null && rail.attached && rail.hasSize) {
      final point = axis == Axis.horizontal
          ? Offset(rail.size.width * percentage, rail.size.height / 2)
          : Offset(rail.size.width / 2, rail.size.height * percentage);
      center = globalToLocal(rail.localToGlobal(point));
    } else {
      center =
          alignment.alongOffset(Offset(size.width - child!.size.width, size.height - child!.size.height)) +
          child!.size.center(Offset.zero);
    }
    (child!.parentData! as BoxParentData).offset = center - child!.size.center(Offset.zero);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    _updateOffset();
    super.applyPaintTransform(child, transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    _updateOffset();
    return super.hitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _updateOffset();
    final currentOffset = (child!.parentData! as BoxParentData).offset;
    if (_lastPaintedOffset != currentOffset) {
      // Padding can move a cached rail layer without invoking its layout or
      // paint. The visible thumb still paints: invalidate cached semantics in
      // this frame, while keeping invalidation out of applyPaintTransform
      // (which is also called during the semantics flush).
      _lastPaintedOffset = currentOffset;
      markNeedsSemanticsUpdate();
    }
    super.paint(context, offset);
  }
}
