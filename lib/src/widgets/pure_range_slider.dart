import 'package:flutter/widgets.dart';

import 'pure_slider.dart';

/// An immutable start/end pair for a [PureRangeSlider].
@immutable
class PureRangeValues {
  /// Creates a range with [start] and [end].
  const PureRangeValues(this.start, this.end);

  /// The lower bound of the selected range.
  final double start;

  /// The upper bound of the selected range.
  final double end;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    return other is PureRangeValues && other.start == start && other.end == end;
  }

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'PureRangeValues($start, $end)';
}

/// A headless two-thumb range slider.
///
/// A thin facade over the multi-thumb [PureSlider], so both thumbs keep the
/// per-thumb focus nodes, keyboard handling, and slider semantics of the
/// core — a keyboard or screen-reader user can address each thumb
/// independently. `start <= end` is enforced through the core's neighbor
/// clamping; [minSpacing] keeps the thumbs apart.
///
/// ```dart
/// PureRangeSlider(
///   values: range,
///   onChanged: (next) => setState(() => range = next),
///   builder: (context, state, child) => MyRangeTrack(
///     startPercent: state.percentageAt(0),
///     endPercent: state.percentageAt(1),
///   ),
/// )
/// ```
class PureRangeSlider extends StatelessWidget {
  /// Creates a headless range slider controlled by [values].
  const PureRangeSlider({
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
    this.onHoverChanged,
    this.onDragChanged,
    this.onFocusChanged,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.enableFeedback = true,
    this.startFocusNode,
    this.endFocusNode,
    this.startSemanticLabel,
    this.endSemanticLabel,
    this.semanticFormatterCallback,
    this.excludeSemantics = false,
  });

  /// The current range.
  final PureRangeValues values;

  /// The slider content (track, range fill, and visual thumbs).
  final Widget? child;

  /// Builds the visual slider using the two-thumb [PureSliderState].
  ///
  /// Index zero is the start thumb; index one is the end thumb. Use
  /// [PureSliderTrack] to mark an inset rail without shrinking the hit target.
  final ValueWidgetBuilder<PureSliderState>? builder;

  /// The minimum value of the range.
  final double min;

  /// The maximum value of the range.
  final double max;

  /// The interval used for pointer, keyboard, and semantic changes.
  ///
  /// Ignored when [divisions] is set.
  final double step;

  /// Discretizes the slider into this many equal intervals.
  final int? divisions;

  /// The minimum value-space distance between the two thumbs.
  final double minSpacing;

  /// The axis along which thumbs move.
  final Axis orientation;

  /// Whether the visual value direction is reversed.
  final bool inverted;

  /// How pointer drags move the active thumb.
  final PureSliderDragBehavior dragBehavior;

  /// Called with the new range when either thumb changes.
  final ValueChanged<PureRangeValues>? onChanged;

  /// Called with the range at the start of a pointer interaction.
  final ValueChanged<PureRangeValues>? onChangeStart;

  /// Called with the last pointer request, or the starting range if none.
  ///
  /// The callback supplied when a pointer interaction begins receives its result.
  final ValueChanged<PureRangeValues>? onChangeEnd;

  /// Called when pointer hover changes.
  final ValueChanged<bool>? onHoverChanged;

  /// Called when pointer-drag state changes.
  ///
  /// The callback supplied at the start receives both notifications.
  final ValueChanged<bool>? onDragChanged;

  /// Called when aggregate thumb focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Whether user interaction is enabled.
  final bool enabled;

  /// The mouse cursor when enabled.
  final MouseCursor mouseCursor;

  /// Whether to provide platform feedback on keyboard and semantic changes.
  final bool enableFeedback;

  /// Optional externally owned focus node for the start thumb.
  final FocusNode? startFocusNode;

  /// Optional externally owned focus node for the end thumb.
  final FocusNode? endFocusNode;

  /// Semantic label for the start thumb.
  final String? startSemanticLabel;

  /// Semantic label for the end thumb.
  final String? endSemanticLabel;

  /// Formats either thumb's value for assistive technologies.
  final PureSliderSemanticFormatterCallback? semanticFormatterCallback;

  /// Whether to hide all slider nodes from the semantic tree.
  ///
  /// Keyboard focus and key handling are unchanged.
  final bool excludeSemantics;

  PureRangeValues _toRange(List<double> values) => PureRangeValues(values[0], values[1]);

  @override
  Widget build(BuildContext context) {
    final hasFocusNodes = startFocusNode != null || endFocusNode != null;
    final hasLabels = startSemanticLabel != null || endSemanticLabel != null;
    final formatter = semanticFormatterCallback;

    return PureSlider(
      values: [values.start, values.end],
      min: min,
      max: max,
      step: step,
      divisions: divisions,
      minSpacing: minSpacing,
      orientation: orientation,
      inverted: inverted,
      dragBehavior: dragBehavior,
      onChanged: onChanged == null ? null : (next) => onChanged!(_toRange(next)),
      onChangeStart: onChangeStart == null ? null : (next) => onChangeStart!(_toRange(next)),
      onChangeEnd: onChangeEnd == null ? null : (next) => onChangeEnd!(_toRange(next)),
      onHoverChanged: onHoverChanged,
      onDragChanged: onDragChanged,
      onFocusChanged: onFocusChanged,
      enabled: enabled,
      mouseCursor: mouseCursor,
      enableFeedback: enableFeedback,
      focusNodes: hasFocusNodes ? [startFocusNode, endFocusNode] : null,
      semanticLabels: hasLabels ? [startSemanticLabel, endSemanticLabel] : null,
      semanticFormatterCallbacks: formatter != null ? [formatter, formatter] : null,
      excludeSemantics: excludeSemantics,
      builder: builder,
      child: child,
    );
  }
}
