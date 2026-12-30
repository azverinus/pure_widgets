/// Headless Flutter widgets: behaviour, state, focus, keyboard and
/// accessibility, with no visual styling.
///
/// Widgets and their state types carry the `Pure` prefix. Utilities, including
/// the overlay building blocks, positioning types and mixins keep plain names. The package is under construction; widgets are exported
/// here as they land.
library;

export 'src/overlay/anchored_overlay.dart';
export 'src/overlay/overlay_base.dart' show OverlayTriggerScope;
export 'src/overlay/overlay_typeahead.dart';
// OverlayPlacementScope is the bridge for overlays that position themselves
// (the tooltip); read placement through OverlayPlacement.of.
export 'src/overlay/positioning.dart' hide OverlayPlacementScope;
export 'src/state/focusable_detector.dart';
export 'src/state/pure_state.dart' show PureState;
export 'src/state/state_mixins.dart';
export 'src/state/state_scope.dart' show PureStateScope;
export 'src/utils/conditional_builder.dart';
export 'src/utils/hit_testable_container.dart';
export 'src/utils/merge_pure_button_semantics.dart';
export 'src/utils/platform_resolver.dart';
export 'src/widgets/pure_accordion.dart';
export 'src/widgets/pure_button.dart';
export 'src/widgets/pure_checkbox.dart';
export 'src/widgets/pure_dialog.dart';
export 'src/widgets/pure_disclosure.dart';
export 'src/widgets/pure_menu.dart';
export 'src/widgets/pure_pin_field.dart';
export 'src/widgets/pure_popover.dart';
export 'src/widgets/pure_radio.dart' hide PureRadioGroupScope;
export 'src/widgets/pure_range_slider.dart';
export 'src/widgets/pure_select.dart';
export 'src/widgets/pure_slider.dart';
export 'src/widgets/pure_text_field.dart';
export 'src/widgets/pure_toggle.dart';
export 'src/widgets/pure_tooltip.dart';
