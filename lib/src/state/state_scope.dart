import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'pure_state.dart';

/// Internal inherited widget that provides state and controller.
class _PureStateScopeInherited<T extends PureState> extends InheritedWidget {
  const _PureStateScopeInherited({required this.value, required this.controller, required super.child});

  final T value;
  final WidgetStatesController controller;

  // Only notify when the value changes, not the controller.
  // Controller changes are handled through ValueListenableBuilder.
  @override
  bool updateShouldNotify(_PureStateScopeInherited<T> oldWidget) => value != oldWidget.value;
}

/// Provides a [PureState] instance to descendant widgets.
///
/// This widget allows widgets to share a typed state throughout
/// the widget tree with compile-time type safety. It also manages
/// a [WidgetStatesController] based on the state's widget states.
///
/// ```dart
/// PureStateScope<PureMenuState>(
///   value: PureMenuState(states: {...}, isOpen: true),
///   child: MyApp(),
/// )
/// ```
///
/// Access the state and controller anywhere in the subtree:
/// ```dart
/// final menuState = PureState.of<PureMenuState>(context);
/// final controller = PureState.controllerOf<PureMenuState>(context);
/// ```
///
/// ## Multiple States
///
/// For multiple state types, nest providers:
///
/// ```dart
/// PureStateScope<AppThemeState>(
///   value: AppThemeState(isDark: true),
///   child: PureStateScope<PureMenuState>(
///     value: PureMenuState(states: {...}, isOpen: false),
///     child: MyWidget(), // Can access both AppThemeState and PureMenuState
///   ),
/// )
/// ```
///
/// See also:
/// - [PureState], the base class for all provided states
/// - [InheritedWidget], Flutter's foundation for widget state sharing
class PureStateScope<T extends PureState> extends StatefulWidget {
  /// Creates a scope with the given [value].
  const PureStateScope({required this.value, required this.child, super.key});

  /// Gets the state value from the nearest [PureStateScope].
  static T? maybeOf<T extends PureState>(BuildContext context) {
    final inherited = context.dependOnInheritedWidgetOfExactType<_PureStateScopeInherited<T>>();

    return inherited?.value;
  }

  /// Gets the [WidgetStatesController] from the nearest [PureStateScope<T>].
  ///
  /// This method does not create a dependency, so the calling widget won't
  /// rebuild when the controller's value changes.
  ///
  /// Throws if no [PureStateScope] of exactly this type is found.
  static WidgetStatesController controllerOf<T extends PureState>(BuildContext context) {
    final inherited =
        context.getElementForInheritedWidgetOfExactType<_PureStateScopeInherited<T>>()?.widget
            as _PureStateScopeInherited<T>?;

    if (inherited == null) {
      throw FlutterError.fromParts([
        ErrorSummary(
          'PureStateScope.controllerOf<$T>() called with a context that does not contain a PureStateScope<$T>.',
        ),
        ErrorDescription('No PureStateScope<$T> was found above this widget.'),
        ErrorHint(
          'Ensure that a PureStateScope is above this widget in the tree.\n'
          'Example:\n'
          '  PureStateScope<YourStateType>(\n'
          '    value: YourStateType(...),\n'
          '    child: YourWidget(),\n'
          '  )',
        ),
        context.describeElement('The context used was'),
      ]);
    }

    return inherited.controller;
  }

  /// Gets the [WidgetStatesController] from the nearest [PureStateScope<T>].
  ///
  /// Returns null if no scope is found.
  ///
  /// This method does not create a dependency.
  static WidgetStatesController? maybeControllerOf<T extends PureState>(BuildContext context) {
    final inherited =
        context.getElementForInheritedWidgetOfExactType<_PureStateScopeInherited<T>>()?.widget
            as _PureStateScopeInherited<T>?;

    return inherited?.controller;
  }

  /// Gets the [WidgetStatesController] from the nearest [PureStateScope] of
  /// **any** state type, walking ancestor elements.
  ///
  /// Type-erased escape hatch for generic consumers (for example a style
  /// builder that doesn't know the concrete [PureState] subtype). Unlike
  /// [controllerOf], which is an O(1) lookup keyed by the exact scope type,
  /// this walks up the element tree and returns whichever scope is innermost —
  /// in nested scopes (an option inside a select, an item inside a menu) that
  /// may not be the scope you expect. Prefer [controllerOf] whenever the state
  /// type is known.
  ///
  /// Throws if no [PureStateScope] of any type is found.
  static WidgetStatesController controllerOfNearest(BuildContext context) {
    final controller = maybeControllerOfNearest(context);

    if (controller == null) {
      throw FlutterError.fromParts([
        ErrorSummary(
          'PureStateScope.controllerOfNearest() called with a context that does not contain a PureStateScope.',
        ),
        ErrorDescription('No PureStateScope was found above this widget.'),
        ErrorHint(
          'Ensure that a PureStateScope is above this widget in the tree.\n'
          'Example:\n'
          '  PureStateScope<YourStateType>(\n'
          '    value: YourStateType(...),\n'
          '    child: YourWidget(),\n'
          '  )',
        ),
        context.describeElement('The context used was'),
      ]);
    }

    return controller;
  }

  /// Gets the [WidgetStatesController] from the nearest [PureStateScope] of
  /// **any** state type, or null if none is found.
  ///
  /// Type-erased variant of [maybeControllerOf]; see [controllerOfNearest]
  /// for the trade-offs.
  static WidgetStatesController? maybeControllerOfNearest(BuildContext context) {
    _PureStateScopeInherited<PureState>? inherited;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is _PureStateScopeInherited<PureState>) {
        inherited = widget;

        return false; // Stop walking
      }

      return true; // Continue walking
    });

    return inherited?.controller;
  }

  /// The state value to provide to descendant widgets.
  final T value;

  /// The widget subtree that can access the state.
  final Widget child;

  @override
  State<PureStateScope<T>> createState() => _PureStateScopeState<T>();
}

class _PureStateScopeState<T extends PureState> extends State<PureStateScope<T>> {
  late final WidgetStatesController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WidgetStatesController();
    // Pushes the snapshot wholesale: any state a consumer set directly on the
    // controller is overwritten on the next sync. The controller mirrors the
    // scope's value; it is not a place for third parties to store extra state.
    _controller.value = {...widget.value.states};
  }

  @override
  void didUpdateWidget(PureStateScope<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Update controller value if states changed. Listeners hear this during
    // build, so only descendants of the scope should listen to the controller.
    // The copy keeps the controller's own set mutable for
    // WidgetStatesController.update.
    if (!setEquals(widget.value.states, oldWidget.value.states)) {
      _controller.value = {...widget.value.states};
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PureStateScopeInherited<T>(value: widget.value, controller: _controller, child: widget.child);
}

/// Internal helper that installs a [PureStateScope] around either a static
/// [child] or a [builder] that receives the scoped [value].
@internal
class PureStateScopeBuilder<T extends PureState> extends StatelessWidget {
  const PureStateScopeBuilder({required this.value, super.key, this.child, this.builder})
    : assert(child != null || builder != null, 'Either child or builder must be provided');

  final T value;
  final Widget? child;
  final ValueWidgetBuilder<T>? builder;

  @override
  Widget build(BuildContext context) => PureStateScope(
    value: value,
    child: builder != null ? Builder(builder: (context) => builder!(context, value, child)) : child!,
  );
}
