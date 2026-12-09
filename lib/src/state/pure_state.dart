import 'package:flutter/widgets.dart';

import '../utils/equality.dart';
import 'state_scope.dart';

/// Immutable view over a widget's state set with convenient helpers.
///
/// Use subclasses to expose component-specific metadata while retaining
/// access to the underlying [WidgetState] set for custom styling.
///
/// Equality and [hashCode] derive from [props]: two snapshots are equal when
/// they have the same runtime type, the same [states] (in any order) and equal
/// subclass properties.
@immutable
abstract class PureState {
  /// Creates a [PureState] snapshot from the given [states] set.
  ///
  /// The [states] parameter contains the widget states to track.
  PureState({required Set<WidgetState> states}) : _states = Set<WidgetState>.unmodifiable(states);

  final Set<WidgetState> _states;

  /// Gets the state of type [T] from the nearest [PureStateScope].
  ///
  /// The lookup matches the scope's type argument exactly: `of<PureState>`
  /// does not find a `PureStateScope<PureButtonState>`, and a subclass of
  /// [T] in a scope of the subclass type is not found either. Ask for the
  /// type the widget documents for its builder.
  ///
  /// Throws a [FlutterError] if no provider is found.
  ///
  /// ```dart
  /// final menuState = PureState.of<PureMenuState>(context);
  /// ```
  ///
  /// See also:
  /// - [maybeOf], which returns null instead of throwing
  /// - [PureStateScope], for providing states to the widget tree
  static T of<T extends PureState>(BuildContext context) {
    final T? state = maybeOf<T>(context);
    if (state == null) {
      throw FlutterError.fromParts([
        ErrorSummary('PureState.of<$T>() called with a context that does not contain a $T.'),
        ErrorDescription('No PureStateScope<$T> was found above this widget.'),
        ErrorHint(
          'Ensure that a PureStateScope<$T> is above this widget in the tree.\n'
          'Example:\n'
          '  PureStateScope<$T>(\n'
          '    value: $T(...),\n'
          '    child: YourWidget(),\n'
          '  )',
        ),
        context.describeElement('The context used was'),
      ]);
    }

    return state;
  }

  /// Gets the state of type [T] from the nearest [PureStateScope].
  ///
  /// Matches the scope's type argument exactly, like [of].
  ///
  /// Returns null if no provider is found.
  ///
  /// ```dart
  /// final menuState = PureState.maybeOf<PureMenuState>(context);
  /// if (menuState != null) {
  ///   // Use the state
  /// }
  /// ```
  ///
  /// See also:
  /// - [of], which throws instead of returning null
  /// - [PureStateScope], for providing states to the widget tree
  static T? maybeOf<T extends PureState>(BuildContext context) => PureStateScope.maybeOf(context);

  /// Gets the [WidgetStatesController] from the nearest [PureStateScope].
  ///
  /// This method does not create a dependency, so the calling widget won't
  /// rebuild when the controller's value changes. Use this when you need
  /// the controller but want to manage subscriptions manually.
  ///
  /// Throws if no [PureStateScope] with a controller is found.
  ///
  /// ```dart
  /// final controller = PureState.controllerOf<PureMenuState>(context);
  /// ```
  ///
  /// See also:
  /// - [maybeControllerOf], which returns null instead of throwing
  /// - [PureStateScope], for providing states and controllers
  static WidgetStatesController controllerOf<T extends PureState>(BuildContext context) =>
      PureStateScope.controllerOf<T>(context);

  /// Gets the [WidgetStatesController] from the nearest [PureStateScope].
  ///
  /// Returns null if no scope with a controller is found.
  ///
  /// This method does not create a dependency, so the calling widget won't
  /// rebuild when the controller's value changes.
  ///
  /// ```dart
  /// final controller = PureState.maybeControllerOf<PureMenuState>(context);
  /// if (controller != null) {
  ///   // Use the controller
  /// }
  /// ```
  ///
  /// See also:
  /// - [controllerOf], which throws instead of returning null
  /// - [PureStateScope], for providing states and controllers
  static WidgetStatesController? maybeControllerOf<T extends PureState>(BuildContext context) =>
      PureStateScope.maybeControllerOf<T>(context);

  /// Raw set of [WidgetState]s reported by the underlying control.
  ///
  /// Remains useful for custom logic not covered by convenience getters.
  Set<WidgetState> get states => _states;

  /// Properties equality is derived from.
  ///
  /// Subclasses override this to append their own fields, and get `==` and
  /// [hashCode] for free:
  ///
  /// ```dart
  /// @override
  /// List<Object?> get props => [...super.props, isChecked, tristate];
  /// ```
  List<Object?> get props => [_states];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PureState && runtimeType == other.runtimeType && propsEquals(props, other.props);

  @override
  int get hashCode => propsHash(runtimeType, props);

  /// Whether the pointer is hovering over the control.
  bool get isHovered => _states.contains(WidgetState.hovered);

  /// Whether the control currently has focus.
  bool get isFocused => _states.contains(WidgetState.focused);

  /// Whether the control is currently pressed.
  bool get isPressed => _states.contains(WidgetState.pressed);

  /// Whether the control is currently being dragged.
  bool get isDragged => _states.contains(WidgetState.dragged);

  /// Whether the control is selected.
  bool get isSelected => _states.contains(WidgetState.selected);

  /// Whether the control is disabled.
  bool get isDisabled => _states.contains(WidgetState.disabled);

  /// Whether the control is in an error state.
  bool get isError => _states.contains(WidgetState.error);

  /// Whether content has scrolled beneath the control.
  bool get isScrolledUnder => _states.contains(WidgetState.scrolledUnder);

  /// Whether the control is enabled.
  bool get isEnabled => !isDisabled;

  /// Whether every state in [requiredStates] is present in this snapshot.
  bool matches(Set<WidgetState> requiredStates) => _states.containsAll(requiredStates);

  /// Resolves to the first matching branch in priority order.
  ///
  /// Checks widget states in priority order and returns the first
  /// matching value. If no states match, returns [orElse].
  ///
  /// Priority order: disabled → pressed → dragged → selected → hovered
  /// → focused → error → scrolledUnder → [orElse].
  ///
  /// Note that `selected` deliberately outranks `hovered` and `focused`:
  /// a selected control should keep its selected treatment while merely
  /// hovered or focused, and only transient interactions (pressed, dragged)
  /// or hard states (disabled) may override it.
  T when<T>({
    required T orElse,
    T? selected,
    T? hovered,
    T? focused,
    T? pressed,
    T? disabled,
    T? dragged,
    T? error,
    T? scrolledUnder,
  }) {
    if (disabled != null && isDisabled) {
      return disabled;
    }
    if (pressed != null && isPressed) {
      return pressed;
    }
    if (dragged != null && isDragged) {
      return dragged;
    }
    if (selected != null && isSelected) {
      return selected;
    }
    if (hovered != null && isHovered) {
      return hovered;
    }
    if (focused != null && isFocused) {
      return focused;
    }
    if (error != null && isError) {
      return error;
    }
    if (scrolledUnder != null && isScrolledUnder) {
      return scrolledUnder;
    }

    return orElse;
  }

  /// Nullable variant of [when] that returns null when no branch matches.
  ///
  /// Like [when], but returns null if no states match and [orElse] is null.
  /// Useful when you want to check for specific states without a fallback.
  ///
  /// Returns the first matching state value, [orElse], or null.
  T? whenOrNull<T>({
    T? selected,
    T? hovered,
    T? focused,
    T? pressed,
    T? disabled,
    T? dragged,
    T? error,
    T? scrolledUnder,
  }) => when(
    orElse: null,
    selected: selected,
    hovered: hovered,
    focused: focused,
    pressed: pressed,
    disabled: disabled,
    dragged: dragged,
    error: error,
    scrolledUnder: scrolledUnder,
  );
}
