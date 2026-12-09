import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../state/pure_state.dart';
import '../state/state_scope.dart';
import '../widgets/pure_button.dart';
import 'anchored_overlay.dart';
import 'overlay_typeahead.dart';

/// Base class for overlay item widgets (actions, options, etc.)
///
/// This class provides the common pattern for widgets that represent
/// selectable/actionable items within overlay panels.
abstract class OverlayItem<T, S extends PureState> extends StatelessWidget {
  /// Creates an overlay item associated with [value].
  const OverlayItem({
    required this.value,
    super.key,
    this.enabled = true,
    this.semanticLabel,
    this.typeaheadLabel,
    this.child,
    this.builder,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The value associated with this item.
  final T value;

  /// Whether this item is enabled for interaction.
  final bool enabled;

  /// Optional semantic label for accessibility.
  final String? semanticLabel;

  /// The label type-to-focus matches against.
  ///
  /// Falls back to [semanticLabel], then to [child]'s text when it is a
  /// plain [Text]. With no label the item never matches.
  final String? typeaheadLabel;

  /// Optional child widget to display.
  final Widget? child;

  /// Optional builder function for custom styling based on widget states.
  final ValueWidgetBuilder<S>? builder;

  /// Builds a [PureButton] with state mapping, semantics and typeahead
  /// registration for this item.
  ///
  /// [focusNode] is the owner's node for the item, for example so a panel can
  /// open focused on it through `AnchoredOverlay.initialFocusNode`; typeahead
  /// registers that node instead of one of its own. A pointer that moves over
  /// an enabled item focuses it while focus is in the panel
  /// ([AnchoredOverlay.focusItem]), so arrow keys continue from it.
  @protected
  Widget buildButton({
    required VoidCallback? onPressed,
    required bool effectiveEnabled,
    required S Function(Set<WidgetState> states) mapStates,
    bool? isSelected,
    bool? isChecked,
    bool? inMutuallyExclusiveGroup,
    SemanticsRole? semanticsRole,
    FocusNode? focusNode,
  }) {
    Widget makeButton(BuildContext context, FocusNode focusNode) {
      final pureButton = PureButton(
        onPressed: onPressed,
        enabled: effectiveEnabled,
        focusNode: focusNode,
        semanticLabel: semanticLabel,
        builder: builder == null
            ? null
            : (context, buttonState, child) {
                final effectiveStates = <WidgetState>{...buttonState.states};
                if (isSelected == true || isChecked == true) {
                  effectiveStates.add(WidgetState.selected);
                }

                // Install a PureStateScope<S> for the mapped item state so the
                // builder honors the public invariant: every ValueWidgetBuilder<S>
                // receives a context containing a matching PureStateScope<S>,
                // making S.of(context) and S.controllerOf(context) resolve to the
                // item state without leaking the internal PureButton scope.
                // Mirrors how the PureSelect trigger scopes PureSelectState.
                return PureStateScopeBuilder<S>(value: mapStates(effectiveStates), builder: builder, child: child);
              },
        child: child,
      );
      final button = Listener(
        behavior: HitTestBehavior.translucent,
        // The hovered item becomes the focused one, so arrow keys continue
        // from it. Hover enter also fires when content scrolls under a resting
        // pointer, so react only to a hover that moves the pointer. The engine
        // already drops hovers that do not move it; the delta check guards
        // synthetic ones.
        onPointerHover: (event) {
          if (effectiveEnabled && event.delta != Offset.zero) {
            AnchoredOverlay.focusItem(context, focusNode);
          }
        },
        child: pureButton,
      );

      if (semanticsRole == null && isSelected == null && isChecked == null && inMutuallyExclusiveGroup == null) {
        return button;
      }

      return MergeSemantics(
        child: Semantics(
          role: semanticsRole,
          selected: isSelected,
          checked: isChecked,
          inMutuallyExclusiveGroup: inMutuallyExclusiveGroup,
          child: button,
        ),
      );
    }

    final itemChild = child;
    final effectiveTypeaheadLabel = typeaheadLabel ?? semanticLabel ?? (itemChild is Text ? itemChild.data : null);

    return TypeaheadItem(label: effectiveTypeaheadLabel, focusNode: focusNode, builder: makeButton);
  }
}
