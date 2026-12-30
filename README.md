# pure_widgets

Headless Flutter widgets: interaction behaviour, widget states, focus, keyboard and accessibility semantics, with zero
visual styling. You bring the look; `pure_widgets` brings the behaviour. Widgets and their state types carry the `Pure` prefix
(`PureButton`, `PureCheckboxState`, …), and so does anything that would clash with `flutter/widgets.dart`, so the
widgets sit next to Flutter's own without name clashes. Utilities, positioning types and mixins keep plain names. The package is meant
as the foundation a design-system package builds on, and is derived in part from
[naked_ui](https://github.com/btwld/remix/tree/main/packages/naked_ui).

[Control callbacks and actions](doc/control-contracts.md) covers button composition, disabled state and callback migration.

[Style a control from its state](doc/interaction-state.md) explains typed snapshots and read-only flag subscriptions.

**Under construction.** The widgets land here one by one; the API is not usable until 1.0.0 is published.
