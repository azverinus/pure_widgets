import 'dart:async' show scheduleMicrotask;

import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/widgets.dart';

import '../utils/merge_pure_button_semantics.dart';

/// Lets a trigger reverse an exit animation instead of closing again.
///
/// An exit animation holds a closing panel open: its anchor's
/// [RawMenuAnchor.onCloseRequested] delays `hideOverlay` until the animation
/// ends, so [MenuController.isOpen] stays true meanwhile. A trigger that
/// toggles on [MenuController.isOpen] would then ask to close again. The code
/// that runs the animation wraps exactly one anchor in this scope, and the
/// trigger asks [shouldReopen] before closing: when it returns true, the
/// trigger sends an open request to the animation. The animation's
/// `onOpenRequested` should cancel the pending hide and reverse the exit.
/// Its `showOverlay` callback leaves a still-visible panel in place.
///
/// ```dart
/// OverlayTriggerScope(
///   isExiting: () => transition.isExiting,
///   child: anchor, // the widget that builds the RawMenuAnchor
/// )
/// ```
class OverlayTriggerScope extends InheritedWidget {
  /// Wraps a single anchor whose panel can be held open during an exit.
  const OverlayTriggerScope({required this._isExiting, required super.child, super.key});

  final bool Function() _isExiting;

  /// Whether the trigger of [anchor] should reopen its panel instead of
  /// closing it.
  ///
  /// True only when the nearest scope wraps [anchor] itself (the anchor
  /// widget's own `widget`, so scopes around other anchors do not leak) and
  /// its exit is running.
  static bool shouldReopen(BuildContext context, Widget anchor) {
    final scope = context.getInheritedWidgetOfExactType<OverlayTriggerScope>();

    return scope != null && identical(scope.child, anchor) && scope._isExiting();
  }

  @override
  bool updateShouldNotify(OverlayTriggerScope oldWidget) => false;
}

/// Manages selection sessions, lifecycle callbacks and focus return for an
/// overlay widget.
///
/// Call [handleOpen] from [RawMenuAnchor.onOpen], [handleClose] from
/// [RawMenuAnchor.onClose] and [markSelectionMade] when an item is chosen, and
/// key the panel content with [overlayContentKey].
mixin OverlayStateMixin<T extends StatefulWidget> on State<T> {
  bool _selectionMadeDuringSession = false;
  GlobalKey? _callerTriggerSemanticsKey;

  // Bumped on every open so a restore queued by an earlier close can tell the
  // panel was reopened before it ran.
  int _openCount = 0;

  /// Keys the panel content inside its `AnchoredOverlay` focus scope.
  ///
  /// Place it on the overlay content so [handleClose] can tell whether focus
  /// is still inside the closing panel.
  @protected
  final GlobalKey overlayContentKey = GlobalKey(debugLabel: 'overlay content');

  /// Whether a selection was made during the current session.
  @protected
  bool get selectionMadeDuringSession => _selectionMadeDuringSession;

  /// Keeps the portal's traversal-parent identifier on its own anchor.
  ///
  /// An excluded or caller-owned trigger can leave an unlabeled portal
  /// annotation that would otherwise merge with a sibling portal's.
  @protected
  Widget buildAnchorSemantics(Widget anchor, {required bool groupTrigger, required bool excluded}) =>
      Semantics(container: excluded || groupTrigger || !MergePureButtonSemantics.isRequested(context), child: anchor);

  /// Keeps caller-owned semantics together without merging the controls.
  @protected
  Widget buildTriggerSemantics(Widget trigger, {required bool groupTrigger, required bool excluded}) =>
      ExcludeSemantics(
        excluding: excluded,
        child: groupTrigger
            ? Semantics(
                key: _callerTriggerSemanticsKey ??= GlobalKey(debugLabel: 'overlay trigger semantics'),
                container: true,
                explicitChildNodes: true,
                sortKey: const OrdinalSortKey(0),
                child: trigger,
              )
            : trigger,
      );

  /// Orders a panel after the caller-owned trigger subtree.
  @protected
  Widget buildPanelSemantics(Widget panel, {required bool groupTrigger}) {
    if (!groupTrigger) {
      return panel;
    }
    // OverlayPortal wraps the full-view panel in a traversal child node. Its
    // sort key must land on that node, which only merges configurations with
    // the same traversal child identifier. Read the identifier from the
    // portal's anchor annotation rather than depending on its private state.
    Object? identifier;
    _callerTriggerSemanticsKey?.currentContext?.visitAncestorElements((element) {
      final ancestor = element.widget;
      if (ancestor is Semantics && ancestor.properties.traversalParentIdentifier != null) {
        identifier = ancestor.properties.traversalParentIdentifier;
        return false;
      }
      return ancestor is! OverlayPortal;
    });

    return identifier == null
        ? panel
        : Semantics(traversalChildIdentifier: identifier, sortKey: const OrdinalSortKey(1), child: panel);
  }

  /// Forwards the request with a guarded show when reversing a held exit.
  ///
  /// Showing an already-visible [RawMenuAnchor] would close it and start a
  /// new session. If the exit finishes while the caller is deciding, showing
  /// the now-closed panel is a normal open. Read [isOpen] from the current
  /// controller because the caller can replace it while a show is deferred.
  @protected
  void handleOpenRequested({
    required bool Function() isOpen,
    required Offset? position,
    required VoidCallback showOverlay,
    required RawMenuAnchorOpenRequestedCallback? onOpenRequested,
    bool closeHeld = false,
  }) {
    final reversingExit =
        isOpen() && position == null && (closeHeld || OverlayTriggerScope.shouldReopen(context, widget));
    final show = reversingExit
        ? () {
            if (mounted && !isOpen()) {
              showOverlay();
            }
          }
        : showOverlay;
    onOpenRequested == null ? show() : onOpenRequested(position, show);
  }

  /// Starts a selection session and invokes [onOpen].
  @protected
  void handleOpen(VoidCallback? onOpen) {
    _selectionMadeDuringSession = false;
    _openCount++;
    onOpen?.call();
  }

  /// Ends the session: invokes [onCanceled] if no selection was made, then
  /// [onClose], then returns focus to [triggerFocusNode] if nothing else has
  /// claimed it.
  ///
  /// The return is decided in a microtask, after the focus requests made
  /// earlier in the same event (an `onChanged` or `onClose` callback calling
  /// `requestFocus`) have been applied. Focus returns when the primary focus
  /// is then inside the closing panel, as after Escape or a selection, or when
  /// no node holds it (the root scope). It stays where it is when it sits on a
  /// node outside the panel, such as a text field the user clicked or a
  /// callback focused. Nothing is restored if this state is unmounted, or the
  /// overlay opened again, before the microtask runs.
  @protected
  void handleClose({VoidCallback? onClose, VoidCallback? onCanceled, FocusNode? triggerFocusNode}) {
    if (!_selectionMadeDuringSession) {
      onCanceled?.call();
    }
    onClose?.call();
    if (triggerFocusNode == null) {
      return;
    }
    final openCount = _openCount;
    scheduleMicrotask(() {
      if (!mounted || openCount != _openCount) {
        return;
      }
      // The FocusManager applies requests in a microtask of its own. A request
      // made after the close queues that microtask behind this one, so apply
      // them now to read the focus they leave. Applying also gives the focus
      // manager a primary focus, the root scope at the least, never null.
      FocusManager.instance.applyFocusChangesIfNeeded();
      if (_focusBelongsToPanel()) {
        triggerFocusNode.requestFocus();
      }
    });
  }

  bool _focusBelongsToPanel() {
    final manager = FocusManager.instance;
    if (manager.primaryFocus == manager.rootScope) {
      return true;
    }
    // A panel that is already unmounted cannot hold the focus.
    final panel = overlayContentKey.currentContext;

    return panel != null && FocusScope.of(panel, createDependency: false).hasFocus;
  }

  /// Marks that a selection was made during the current session, so
  /// [handleClose] does not invoke `onCanceled`.
  @protected
  void markSelectionMade() {
    _selectionMadeDuringSession = true;
  }
}

/// Forwards [hideOverlay] to [onCloseRequested] only while [controller] is
/// open; otherwise hides at once.
///
/// Use it as the body of [RawMenuAnchor.onCloseRequested]. Flutter delivers
/// some close requests after the anchor has closed, such as one deferred past
/// a frame in which an ancestor hid it (still the case in Flutter 3.50), and
/// the caller's callback should not see those.
void handleCloseRequested({
  required MenuController controller,
  required RawMenuAnchorCloseRequestedCallback? onCloseRequested,
  required VoidCallback hideOverlay,
}) {
  if (!controller.isOpen || onCloseRequested == null) {
    hideOverlay();
  } else {
    onCloseRequested(hideOverlay);
  }
}
