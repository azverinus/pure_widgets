# Control callbacks and actions

Use `child` for static content, `builder` to render from state, or both to
keep the same child while its surroundings change. A builder without a child
receives `null`. One button represents one action. Put a second action beside
the card, not inside it: an explicit `semanticLabel` replaces descendant labels
and actions.

```dart
import 'package:flutter/widgets.dart';
import 'package:pure_widgets/pure_widgets.dart';

Widget saveIcon(Widget icon, VoidCallback save) => PureButton(
  semanticLabel: 'Save invoice',
  onPressed: save,
  child: icon,
);

Widget invoiceCard(VoidCallback open, ValueChanged<bool> report) => PureButton(
  onPressed: open,
  onPressChanged: report,
  builder: (context, state, child) => Opacity(
    opacity: state.isPressed ? 0.5 : 1,
    child: child,
  ),
  child: const Column(
    mainAxisSize: MainAxisSize.min,
    children: [Text('Invoice'), Text('April')],
  ),
);
```

## Migrating pre-1.0 code

Interaction observers now end in `Changed`, like `onOpenChanged` and
`onExpandedChanged`. Rename arguments, field reads and mixin overrides together.
There are no forwarding aliases. For example, replace
`PureButton(onPressed: save, onPressChange: report, child: icon)` with
`PureButton(onPressed: save, onPressChanged: report, child: icon)`.

| Before | Now |
| --- | --- |
| `onFocusChange` | `onFocusChanged` |
| `onHoverChange` | `onHoverChanged` |
| `onPressChange` | `onPressChanged` |
| `onDragChange` | `onDragChanged` |
| `PureTextField.onTapChange` | `PureTextField.onTapChanged` |
| `PureFocusableDetector.onEnableChange` | `PureFocusableDetector.onEnabledChanged` |

This includes `FocusNodeMixin.onFocusChanged` and the `onPressChanged` named
argument of `WidgetStatesMixin.releasePressWhenDisabled`. Do not rename Flutter's
own `Focus.onFocusChange`.

- A pointer tap reports press, release, then `onPressed`. Keyboard activation
  runs the action before the short press indication. A long-press-only button
  accepts keyboard activation but exposes only the long-press action to assistive
  technology. Disabling a pressed button clears its state immediately and reports
  the release after the frame, without activating it.
- Value proposals still use `onChanged`. The owner passes the accepted value
  back. Slider pointer gestures report `onDragChanged(true)` before
  `onChangeStart`, then proposals, then `onDragChanged(false)` before `onChangeEnd`.
- A field reports `onTapChanged` before `onPressChanged` for the same press
  transition. `onTap` remains the action. Menu selection is also an action:
  checkable items report `onSelected` before their value callback.

## When a control is active

`enabled: false` wins. An observer cannot enable a button without `onPressed`
or `onLongPress`. A checkbox, toggle, slider or select needs `onChanged`.
Radio and toggle options also respect the group's enabled state and handler.
A plain menu item can close the menu without a selection handler. With
`closeOnActivate: false` it now needs `onSelected` on its menu or an enclosing
menu of the same value type; otherwise it has no action and is disabled.

Editors can edit without an `onChanged` observer. Use `readOnly` to prevent
edits without disabling the field. Place the supplied editor in the builder.
For a PIN or one-time code, provide either `initialValue` for internal storage
or a controller, not both. Both `PurePinField` constructors now reject conflicting
sources and non-positive lengths with `ArgumentError` even in release builds.
Remove `const` from `const PurePinField(...)` and `const PurePinField.otp(...)`
(and from any enclosing constant expression) to allow this runtime check.
A borrowed focus node controls focus, not text, and
can accompany either choice. Dispose borrowed resources in their owner.
