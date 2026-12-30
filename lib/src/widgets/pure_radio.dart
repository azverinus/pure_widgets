import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/hit_testable_container.dart';

/// Immutable view passed to [PureRadio.builder].
class PureRadioState<T> extends PureState {
  /// Creates an immutable snapshot for the radio associated with [value].
  PureRadioState({required super.states, required this.value});

  /// The value represented by this radio.
  final T value;

  @override
  List<Object?> get props => [...super.props, ValueKey(value)];

  /// Returns the nearest [PureRadioState] with exactly the requested value type.
  static PureRadioState<S> of<S>(BuildContext context) => PureState.of(context);

  /// Returns the nearest matching [PureRadioState], or `null` if none exists.
  static PureRadioState<S>? maybeOf<S>(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest matching scope.
  static ValueListenable<Set<WidgetState>> flagsOf<S>(BuildContext context) =>
      PureState.flagsOf<PureRadioState<S>>(context);

  /// Returns read-only flags from the nearest matching scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf<S>(BuildContext context) =>
      PureState.maybeFlagsOf<PureRadioState<S>>(context);
}

/// A headless radio built on Flutter's [RawRadio].
///
/// Provide the appearance with [child] or [builder]. The builder receives a
/// [PureRadioState] with the option's value, selection and interaction states.
/// The current selection comes from a [RadioGroup], a [PureRadioGroup], or
/// an explicit [groupRegistry]; activation only requests a change.
///
/// Uses Flutter's keyboard behavior: Space activates, as does Enter on native
/// platforms with the default app shortcuts. Enter does not activate on web.
/// A [RadioGroup] also handles Tab traversal and arrow-key selection.
///
/// ```dart
/// PureRadioGroup<String>(
///   groupValue: selectedValue,
///   onChanged: (value) => setState(() => selectedValue = value),
///   child: Column(children: [
///     PureRadio(value: 'option1', child: Text('Option 1')),
///     PureRadio(value: 'option2', child: Text('Option 2')),
///   ]),
/// )
/// ```
///
/// ## Accessibility
///
/// Provide a touch target of at least 48×48 logical pixels. The radio merges
/// its content into a single accessible option; do not nest interactive
/// controls inside it.
class PureRadio<T> extends StatefulWidget {
  /// Creates a headless radio associated with [value].
  ///
  /// Either [child] or [builder] must be provided.
  const PureRadio({
    required this.value,
    super.key,
    this.child,
    this.enabled = true,
    this.mouseCursor,
    this.focusNode,
    this.autofocus = false,
    this.toggleable = false,
    this.onFocusChanged,
    this.onHoverChanged,
    this.onPressChanged,
    this.builder,
    this.groupRegistry,
    this.semanticLabel,
    this.excludeSemantics = false,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The value represented by this radio.
  final T value;

  /// The visual content when not using [builder].
  final Widget? child;

  /// Whether the radio can be activated.
  ///
  /// A matching [PureRadioGroup] must also be enabled and have an
  /// [PureRadioGroup.onChanged] callback.
  final bool enabled;

  /// The mouse cursor when hovering.
  ///
  /// Defaults to [SystemMouseCursors.click] when enabled and
  /// [SystemMouseCursors.basic] when disabled.
  final MouseCursor? mouseCursor;

  /// The caller-owned focus node, or `null` to use an internally owned node.
  final FocusNode? focusNode;

  /// Whether this radio requests focus when first built.
  final bool autofocus;

  /// Whether tapping the selected radio clears the selection.
  final bool toggleable;

  /// Called when focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Called after the frame when the hover highlight changes.
  ///
  /// Disabling or removing a hovered radio reports `false`. On removal, the
  /// notification can arrive after the callback owner has been disposed. If
  /// the callback uses [State.setState], check [State.mounted] first.
  final ValueChanged<bool>? onHoverChanged;

  /// Called after the frame when the pointer press state changes.
  ///
  /// Disabling or removing a pressed radio reports `false`. The same lifetime
  /// rules as [onHoverChanged] apply.
  final ValueChanged<bool>? onPressChanged;

  /// Builds the radio using the current [PureRadioState].
  final ValueWidgetBuilder<PureRadioState<T>>? builder;

  /// The registry override for advanced usage and testing.
  ///
  /// When `null`, the nearest [RadioGroup] with the same value type is used.
  /// An enclosing [PureRadioGroup] of that type still controls enablement.
  /// A custom registry must skip disabled [RadioClient]s when handling input.
  final RadioGroupRegistry<T>? groupRegistry;

  /// The accessible name of this option.
  ///
  /// When non-null, replaces the semantics of [child] or the content returned
  /// by [builder], not just its text. The option retains its own state and
  /// actions.
  final String? semanticLabel;

  /// Whether to hide the radio, including its focus and visual semantics.
  final bool excludeSemantics;

  @override
  State<PureRadio<T>> createState() => _PureRadioState<T>();
}

class _PureRadioState<T> extends State<PureRadio<T>> with FocusNodeMixin<PureRadio<T>> {
  static final _disabledActions = <Type, Action<Intent>>{
    ActivateIntent: DoNothingAction(),
    ButtonActivateIntent: DoNothingAction(),
  };

  bool? _lastReportedPressed;
  bool? _lastReportedHover;
  bool? _pressed;
  bool? _hovered;
  bool _reportScheduled = false;
  ToggleableStateMixin<StatefulWidget>? _rawState;
  Key? _radioKey;
  bool? _couldRequestFocus;
  final _contentKey = GlobalKey();

  @protected
  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  @protected
  @override
  ValueChanged<bool>? get onFocusChanged => widget.onFocusChanged;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (effectiveFocusNode.hasFocus) {
      setState(() {});
    }
  }

  void _scheduleInteractionReport({required bool enabled, required bool pressed, required bool hovered}) {
    _pressed = enabled || _lastReportedPressed != null ? pressed : null;
    _hovered = enabled || _lastReportedHover != null ? hovered : null;
    if (_reportScheduled || (_lastReportedPressed == _pressed && _lastReportedHover == _hovered)) {
      return;
    }
    _reportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportScheduled = false;
      if (!mounted) {
        return;
      }
      if (_lastReportedHover != _hovered) {
        _lastReportedHover = _hovered;
        widget.onHoverChanged?.call(_hovered!);
      }
      if (_lastReportedPressed != _pressed) {
        _lastReportedPressed = _pressed;
        widget.onPressChanged?.call(_pressed!);
      }
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    final releaseHover = _lastReportedHover == true ? widget.onHoverChanged : null;
    final releasePress = _lastReportedPressed == true ? widget.onPressChanged : null;
    if (releaseHover != null || releasePress != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        releaseHover?.call(false);
        releasePress?.call(false);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inheritedRegistry = RadioGroup.maybeOf<T>(context);
    final registry = widget.groupRegistry ?? inheritedRegistry;
    if (registry == null) {
      throw FlutterError('PureRadio<$T> must be used within a RadioGroup<$T>.');
    }

    // Typed to match the registry lookup above: with nested groups of
    // different value types, this radio must read the enabled state of the
    // same group that registered it, not merely the nearest one.
    final groupEnabled = PureRadioGroupScope.maybeOf<T>(context)?.enabled ?? true;
    final effectiveEnabled = widget.enabled && groupEnabled;

    final effectiveCursor =
        widget.mouseCursor ?? (effectiveEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic);

    final canRequestFocus = effectiveEnabled || MediaQuery.maybeNavigationModeOf(context) == NavigationMode.directional;
    final focusabilityChanged = _couldRequestFocus != null && _couldRequestFocus != canRequestFocus;
    _couldRequestFocus = canRequestFocus;

    if (focusabilityChanged || (!effectiveEnabled && _rawState?.downPosition != null)) {
      // RawRadio's Focus caches focusability for its semantics until the next
      // frame. A new one reads the current value at once.
      //
      // Updating a pressed RawRadio in place removes its tap recognizer
      // during build. Its synchronous tap cancellation tries to rebuild an
      // ancestor of that recognizer.
      //
      // Retire the RawRadio in both cases, preserving the caller's content
      // and its state scope.
      _radioKey = UniqueKey();
      _rawState = null;
    }

    final radio = RawRadio<T>(
      key: _radioKey,
      value: widget.value,
      mouseCursor: WidgetStateMouseCursor.resolveWith((_) => effectiveCursor),
      toggleable: widget.toggleable,
      focusNode: effectiveFocusNode,
      autofocus: widget.autofocus && effectiveEnabled,
      // The enclosing SDK RadioGroup handles Space without checking whether
      // its focused client is enabled. Keep disabled options out of that
      // registry but preserve their selection and custom registry membership.
      groupRegistry: !effectiveEnabled && identical(registry, inheritedRegistry)
          ? _DisabledRadioRegistry<T>(registry.groupValue)
          : registry,
      enabled: effectiveEnabled,
      builder: (context, radioState) {
        _rawState = radioState;
        return Builder(builder: (context) => _buildContent(context, radioState, effectiveEnabled));
      },
    );

    return ExcludeSemantics(
      excluding: widget.excludeSemantics,
      child: MergeSemantics(
        child: Semantics(
          label: widget.semanticLabel,
          child: ExcludeFocusTraversal(
            excluding: !effectiveEnabled,
            child: Actions(actions: effectiveEnabled ? const {} : _disabledActions, child: radio),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, ToggleableStateMixin<StatefulWidget> radioState, bool effectiveEnabled) {
    // Derive "pressed" from RawRadio's down position, not a second gesture handler.
    final pressed = effectiveEnabled && radioState.downPosition != null;
    final states = {...radioState.states, if (pressed) WidgetState.pressed};
    // A newly mounted RawRadio may not receive a focus change when the
    // borrowed node is already focused. Use that node for the snapshot,
    // with the same visual highlight policy as RawRadio.
    if (Focus.of(context).hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional &&
        (effectiveEnabled || MediaQuery.maybeNavigationModeOf(context) == NavigationMode.directional)) {
      states.add(WidgetState.focused);
    } else {
      states.remove(WidgetState.focused);
    }
    if (!effectiveEnabled) {
      // The SDK updates its hover highlight after the frame.
      states.remove(WidgetState.hovered);
    }

    // Defer callbacks until after build so listeners may rebuild safely.
    // Disabling reports the end of an interaction without starting one.
    _scheduleInteractionReport(
      enabled: effectiveEnabled,
      pressed: pressed,
      hovered: states.contains(WidgetState.hovered),
    );
    final radioStateTyped = PureRadioState<T>(states: states, value: widget.value);

    // Ensure the area is hit-testable so RawRadio's GestureDetector
    // can receive taps even if the built widget has no gesture handlers.
    return ExcludeSemantics(
      excluding: widget.semanticLabel != null,
      child: HitTestableContainer(
        child: PureStateScopeBuilder(
          key: _contentKey,
          value: radioStateTyped,
          builder: widget.builder,
          child: widget.child,
        ),
      ),
    );
  }
}

/// A group of [PureRadio] widgets sharing a selection and enabled state.
///
/// Uses Flutter's [RadioGroup] for selection and keyboard navigation.
/// The caller owns [groupValue] and decides whether to update it in
/// [onChanged]. Options are interactive only when [enabled] is true,
/// [onChanged] is non-null, and their own [PureRadio.enabled] is true.
///
/// Do not nest a plain [RadioGroup] of the same value type inside this
/// group: its radios would register with the inner registry while still
/// inheriting this group's enabled state. Nest another [PureRadioGroup]
/// instead, which keeps both aligned.
class PureRadioGroup<T> extends StatelessWidget {
  /// Creates a radio group.
  const PureRadioGroup({
    required this.groupValue,
    required this.child,
    super.key,
    this.onChanged,
    this.enabled = true,
    this.semanticLabel,
  });

  /// The currently selected value.
  final T? groupValue;

  /// Called when a radio in the group is selected.
  ///
  /// When `null`, the options are disabled even if [enabled] is true.
  /// A toggleable selected option can request `null` to clear the selection.
  final ValueChanged<T?>? onChanged;

  /// Whether the group is enabled.
  ///
  /// Does not override a disabled [PureRadio] or a missing [onChanged].
  final bool enabled;

  /// The accessible name for the group, on a container around its role node.
  final String? semanticLabel;

  /// Radios that participate in this group.
  final Widget child;

  bool get _interactive => enabled && onChanged != null;

  @override
  Widget build(BuildContext context) {
    final label = semanticLabel;
    final hasLabel = label != null && label.isNotEmpty;
    // Use a plain container for the label. RadioGroup supplies the role.
    return Semantics(
      container: hasLabel,
      explicitChildNodes: hasLabel,
      label: hasLabel ? label : null,
      child: RadioGroup<T>(
        groupValue: groupValue,
        onChanged: _interactive ? onChanged! : _ignoreRadioChange,
        child: PureRadioGroupScope<T>(enabled: _interactive, child: child),
      ),
    );
  }
}

void _ignoreRadioChange<T>(T? _) {}

class _DisabledRadioRegistry<T> implements RadioGroupRegistry<T> {
  _DisabledRadioRegistry(this.groupValue);

  @override
  final T? groupValue;

  @override
  ValueChanged<T?> get onChanged => _ignoreRadioChange;

  @override
  void registerClient(RadioClient<T> radio) {}

  @override
  void unregisterClient(RadioClient<T> radio) {}
}

/// Enabled state published by [PureRadioGroup].
///
/// Typed by the group's value type so the lookup stays aligned with
/// Flutter's typed [RadioGroup.maybeOf] registry lookup under nested
/// groups of different value types.
class PureRadioGroupScope<T> extends InheritedWidget {
  /// Creates a group-enabled scope.
  const PureRadioGroupScope({required this.enabled, required super.child, super.key});

  /// Whether radios in this group are interactive.
  final bool enabled;

  /// The nearest group scope for value type [T], if any.
  static PureRadioGroupScope<T>? maybeOf<T>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PureRadioGroupScope<T>>();

  @override
  bool updateShouldNotify(PureRadioGroupScope<T> oldWidget) => enabled != oldWidget.enabled;
}
