import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'pure_state.dart';

class _Snapshot<T extends PureState> extends InheritedWidget {
  const _Snapshot(this.value, {required super.child});

  final T value;

  @override
  bool updateShouldNotify(_Snapshot<T> oldWidget) => value != oldWidget.value;
}

// A separate identity dependency rebinds moved descendants without rebuilding
// flag readers on every snapshot change.
class _FlagsScope<T extends PureState> extends InheritedWidget {
  const _FlagsScope(this.flags, {required super.child});

  final ValueListenable<Set<WidgetState>> flags;

  @override
  bool updateShouldNotify(_FlagsScope<T> oldWidget) => flags != oldWidget.flags;
}

// An exact inherited lookup also tracks a missing scope across GlobalKey moves.
class _NearestFlags extends _FlagsScope<PureState> {
  const _NearestFlags(super.flags, {required super.child});
}

// A narrower return type alone would still allow a cast back to ValueNotifier.
class _Flags implements ValueListenable<Set<WidgetState>> {
  _Flags(this._source);

  final ValueListenable<Set<WidgetState>> _source;

  @override
  Set<WidgetState> get value => _source.value;

  @override
  void addListener(VoidCallback listener) => _source.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _source.removeListener(listener);
}

FlutterError _missingScope(
  BuildContext context, {
  required String method,
  required String scope,
  required String hint,
}) => FlutterError.fromParts([
  ErrorSummary('PureStateScope.$method() called with a context that does not contain a $scope.'),
  ErrorDescription('No $scope was found above this widget.'),
  ErrorHint(hint),
  context.describeElement('The context used was'),
]);

/// Provides a typed snapshot and read-only interaction flags to descendants.
///
/// Use [PureState.of] for the full snapshot or [flagsOf] for flag changes only.
class PureStateScope<T extends PureState> extends StatefulWidget {
  /// Creates a scope with the given [value].
  const PureStateScope({required this.value, required this.child, super.key});

  /// Returns the nearest snapshot of exactly [T], or null if absent.
  static T? maybeOf<T extends PureState>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Snapshot<T>>()?.value;

  /// Returns the read-only flags of the nearest scope of exactly [T].
  ///
  /// Throws a [FlutterError] if the scope is absent. The lookup depends on
  /// the scope, not its value. Use a [ValueListenableBuilder] below the scope
  /// to observe changes, which are delivered synchronously during build.
  static ValueListenable<Set<WidgetState>> flagsOf<T extends PureState>(BuildContext context) =>
      maybeFlagsOf<T>(context) ??
      (throw _missingScope(
        context,
        method: 'flagsOf<$T>',
        scope: 'PureStateScope<$T>',
        hint: 'The type argument must match the scope exactly, including the type of any selection identifier.',
      ));

  /// Returns the flags as in [flagsOf], or null if the scope is absent.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf<T extends PureState>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FlagsScope<T>>()?.flags;

  /// Returns the innermost scope's flags, regardless of snapshot type.
  ///
  /// Throws a [FlutterError] if no scope exists. Prefer [flagsOf] to
  /// distinguish nested controls.
  static ValueListenable<Set<WidgetState>> flagsOfNearest(BuildContext context) =>
      maybeFlagsOfNearest(context) ??
      (throw _missingScope(
        context,
        method: 'flagsOfNearest',
        scope: 'PureStateScope',
        hint: 'Look up the flags from a context below a Pure control or a PureStateScope.',
      ));

  /// Returns the flags as in [flagsOfNearest], or null if no scope exists.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOfNearest(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_NearestFlags>()?.flags;

  /// The state value to provide to descendant widgets.
  final T value;

  /// The widget subtree that can access the state.
  final Widget child;

  @override
  State<PureStateScope<T>> createState() => _PureStateScopeState<T>();
}

class _PureStateScopeState<T extends PureState> extends State<PureStateScope<T>> {
  late final _source = ValueNotifier(widget.value.states);
  late final _flags = _Flags(_source);

  @override
  void didUpdateWidget(PureStateScope<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(widget.value.states, oldWidget.value.states)) {
      _source.value = widget.value.states;
    }
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _NearestFlags(
    _flags,
    child: _FlagsScope<T>(_flags, child: _Snapshot<T>(widget.value, child: widget.child)),
  );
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
