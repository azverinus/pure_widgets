# Style a control from its state

Use the typed `state` argument in a control's builder. Further down the tree,
`PureButtonState.of(context)` returns the same snapshot and rebuilds the reader
when any snapshot property changes. Use `maybeOf` when the scope is optional.

For an icon that only needs interaction flags, replace
`PureButtonState.controllerOf(context)` with `PureButtonState.flagsOf(context)`.
The result is a `ValueListenable<Set<WidgetState>>`, not a controller. Both the
snapshot and the listenable expose immutable flags. To disable a button, pass
`enabled: false` to the button, not an update to its flags.

```dart
import 'package:flutter/widgets.dart';
import 'package:pure_widgets/pure_widgets.dart';

Widget action(VoidCallback onPressed, Widget icon) => PureButton(
  onPressed: onPressed,
  child: Builder(
    builder: (context) => ValueListenableBuilder(
      valueListenable: PureButtonState.flagsOf(context),
      child: icon,
      builder: (_, flags, child) => Opacity(
        opacity: flags.contains(WidgetState.pressed) ? 0.6 : 1,
        child: child,
      ),
    ),
  ),
);
```

Use `flagsOf` and `maybeFlagsOf` on each state type or on `PureState` and
`PureStateScope` with an explicit type argument. For example, inside a Select
trigger, `PureSelectState.flagsOf<String>(context)` observes the select;
`PureButtonState.flagsOf(context)` observes its enclosing button. The type must
match exactly. `PureStateScope.flagsOfNearest` and `maybeFlagsOfNearest` replace
`controllerOfNearest` and `maybeControllerOfNearest` for the innermost scope.

Look up flags in `build`. The lookup tracks the scope, not the flag values.
Unlike `controllerOf`, it registers an inherited dependency, so calling it in
`initState` fails an assertion. `ValueListenableBuilder` removes its listener on
unmount. For manual subscriptions, look up the source in
`didChangeDependencies`, remove the listener from the previous source before
binding a different one, and remove it in `dispose`. Never dispose the source.
Notifications run during the scope's build; only update descendants.

If a `GlobalKey` moves a reader between controls, such as one indicator shared
by all options of a group, read the snapshot with `of` instead of `flagsOf`. The
previous control may notify the moved listener before it switches subscriptions,
which throws "setState() or markNeedsBuild() called during build" in debug mode.

```dart
Widget indicator(GlobalKey key) => Builder(
  key: key,
  builder: (context) => Opacity(
    opacity: PureToggleOptionState.of<int>(context).isPressed ? 0.6 : 1,
    child: const SizedBox.square(dimension: 8),
  ),
);
```

## Selection identifiers

Snapshots compare IDs with Dart `==` and `hashCode`, like selection itself.
Two different lists with the same contents normally identify different options.
IDs are caller-owned references, not deep copies. Keep their equality and hash
stable. Ordinary snapshot data still compares structurally.

Read the ID from `state.value`, not by indexing `state.props`. ID-bearing
snapshots now wrap identifiers in `ValueKey` inside `props` so that deep
comparison stops at the ID boundary, as it already did for Accordion.
