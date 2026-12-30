import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../state/focusable_detector.dart';
import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/intents.dart';

/// Immutable view passed to [PureCheckbox.builder].
class PureCheckboxState extends PureState {
  /// Creates an immutable snapshot of checkbox state.
  PureCheckboxState({required super.states, required this.isChecked, required this.tristate});

  /// The current checked value: `null` is the mixed state of a [tristate]
  /// checkbox.
  final bool? isChecked;

  /// Whether the checkbox is in tristate mode.
  final bool tristate;

  /// Returns the nearest [PureCheckboxState] provided by [PureStateScope].
  static PureCheckboxState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureCheckboxState] if available.
  static PureCheckboxState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) =>
      PureState.flagsOf<PureCheckboxState>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PureCheckboxState>(context);

  /// Whether a [tristate] checkbox shows the mixed (indeterminate) state.
  ///
  /// The mixed state is not [WidgetState.selected]; style it through this
  /// getter.
  bool get isMixed => tristate && isChecked == null;

  @override
  List<Object?> get props => [...super.props, isChecked, tristate];
}

/// A headless checkbox without visuals.
///
/// Give it a [child], a [builder], or both. The [builder] receives a
/// [PureCheckboxState] with the checked value, tristate mode and interaction
/// states; [WidgetState.selected] is set only when [value] is true (a mixed
/// checkbox is not selected, unlike Material's `Checkbox`).
///
/// A tap, Space, Enter, Numpad Enter or the accessibility tap action calls
/// [onChanged] with the next value. A held key toggles on every repeat, as
/// Material does.
///
/// The checkbox and its content form one semantics node: text in [child]
/// becomes the label, and actionable widgets inside [child] are not reachable
/// by assistive technologies on their own. Do not nest interactive controls in
/// it.
///
/// ```dart
/// PureCheckbox(
///   value: isChecked,
///   onChanged: (value) => setState(() => isChecked = value),
///   child: MyCustomCheckboxUI(),
/// )
/// ```
///
/// See also:
/// - [PureButton], for a headless activation control.
class PureCheckbox extends StatefulWidget {
  /// Creates a headless checkbox controlled by [value].
  const PureCheckbox({
    super.key,
    this.child,
    this.value = false,
    this.tristate = false,
    this.onChanged,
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
  }) : assert((tristate || value != null), 'Non-tristate checkbox must have a non-null value'),
       assert(child != null || builder != null, 'Provide at least one of child or builder');

  /// The visual representation of the checkbox.
  final Widget? child;

  /// The current checked state.
  ///
  /// When [tristate] is true, null represents mixed state.
  final bool? value;

  /// Whether tristate is supported.
  ///
  /// When true, tapping cycles through false → true → null → false.
  /// When false, [value] must not be null.
  final bool tristate;

  /// Called with the next value when the checkbox is activated.
  ///
  /// The value is `null` only for a [tristate] checkbox moving to mixed. When
  /// null, the checkbox is disabled.
  final ValueChanged<bool?>? onChanged;

  /// Called when focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Called when hover changes.
  final ValueChanged<bool>? onHoverChanged;

  /// Called when press state changes.
  final ValueChanged<bool>? onPressChanged;

  /// Whether the checkbox is enabled.
  final bool enabled;

  /// The mouse cursor over the checkbox.
  ///
  /// Defaults to [SystemMouseCursors.click]; a disabled checkbox always shows
  /// [SystemMouseCursors.basic].
  final MouseCursor? mouseCursor;

  /// Whether activation plays the platform's tap feedback ([Feedback.forTap]).
  final bool enableFeedback;

  /// The focus node for the checkbox.
  final FocusNode? focusNode;

  /// Whether to autofocus.
  final bool autofocus;

  /// Builds the checkbox using the current [PureCheckboxState].
  final ValueWidgetBuilder<PureCheckboxState>? builder;

  /// Semantic label for accessibility.
  ///
  /// When non-null, replaces all descendant semantics: the text of [child],
  /// and also any control nested in it, which assistive technologies then
  /// cannot reach. Leave it null on a checkbox whose label contains another
  /// control (a link to the terms) and label the content instead.
  final String? semanticLabel;

  /// Whether to exclude this widget from the semantic tree.
  ///
  /// When true, the widget and its children are hidden from accessibility services.
  final bool excludeSemantics;

  bool get _effectiveEnabled => enabled && onChanged != null;

  @override
  State<PureCheckbox> createState() => _PureCheckboxState();
}

class _PureCheckboxState extends State<PureCheckbox> with WidgetStatesMixin<PureCheckbox> {
  void _handleActivation() {
    if (!widget._effectiveEnabled) {
      return;
    }

    if (widget.enableFeedback) {
      Feedback.forTap(context);
    }

    final bool? nextValue;
    if (widget.tristate) {
      if (widget.value == null) {
        nextValue = false;
      } else if (widget.value == false) {
        nextValue = true;
      } else {
        nextValue = null; // true → null
      }
    } else {
      nextValue = widget.value != true;
    }

    widget.onChanged!(nextValue);
  }

  Widget _buildContent() {
    final checkboxState = PureCheckboxState(states: widgetStates, isChecked: widget.value, tristate: widget.tristate);

    return PureStateScopeBuilder(value: checkboxState, builder: widget.builder, child: widget.child);
  }

  Widget _buildCheckbox() {
    final Widget gestureDetector = GestureDetector(
      onTapDown: widget._effectiveEnabled
          ? (details) {
              updatePressState(true, widget.onPressChanged);
            }
          : null,
      onTapUp: widget._effectiveEnabled
          ? (details) {
              updatePressState(false, widget.onPressChanged);
            }
          : null,
      onTap: widget._effectiveEnabled ? _handleActivation : null,
      onTapCancel: widget._effectiveEnabled
          ? () {
              updatePressState(false, widget.onPressChanged);
            }
          : null,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: _buildContent(),
    );

    return Semantics(
      enabled: widget._effectiveEnabled,
      checked: widget.value == true,
      mixed: widget.tristate && widget.value == null,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: _semanticsTapHandler,
      child: gestureDetector,
    );
  }

  MouseCursor get _effectiveCursor =>
      widget._effectiveEnabled ? (widget.mouseCursor ?? SystemMouseCursors.click) : SystemMouseCursors.basic;

  VoidCallback? get _semanticsTapHandler => widget._effectiveEnabled ? _handleActivation : null;

  @override
  void initializeWidgetStates() {
    updateDisabledState(!widget._effectiveEnabled);
    updateSelectedState(widget.value == true, null);
  }

  @override
  void didUpdateWidget(covariant PureCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A mid-press disable would otherwise leave the pressed state stuck: the
    // gesture handlers are detached, so the up/cancel never arrives.
    releasePressWhenDisabled(disabled: () => !widget._effectiveEnabled, onPressChanged: widget.onPressChanged);
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    // Wraps the focus detector, so excludeSemantics hides its focus node too.
    child: ExcludeSemantics(
      excluding: widget.excludeSemantics,
      child: PureFocusableDetector(
        enabled: widget._effectiveEnabled,
        autofocus: widget.autofocus,
        onFocusChanged: (focused) {
          updateFocusState(focused, widget.onFocusChanged);
        },
        onHoverChanged: (hovered) {
          updateHoverState(hovered, widget.onHoverChanged);
        },
        focusNode: widget.focusNode,
        mouseCursor: _effectiveCursor,
        shortcuts: PureIntentActions.checkbox.shortcuts,
        actions: PureIntentActions.checkbox.actions(onToggle: _handleActivation),
        child: _buildCheckbox(),
      ),
    ),
  );
}
