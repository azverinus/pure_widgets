import 'dart:async' show scheduleMicrotask;
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../utils/focus_in_view.dart';
import '../utils/intents.dart';
import '../utils/merge_pure_button_semantics.dart';
import 'positioning.dart';

/// The overlay half of a [RawMenuAnchor]: return it from
/// [RawMenuAnchor.overlayBuilder].
///
/// [RawMenuAnchor] owns the overlay entry, the [MenuController], the anchor
/// rect, and closing on ancestor scroll or view resize. It leaves three things
/// to the overlay, and this widget adds exactly those around [child]:
///
/// 1. Placement: [OverlayPositioner] puts [child] next to the anchor.
/// 2. Outside taps: a [TapRegion] in the menu's group closes the overlay.
/// 3. Focus and keys: the overlay is a focus scope that takes focus on open
///    (unless [focusOnOpen] is false), on its container unless
///    [initialFocusNode] asks for an item, and
///    handles Escape, Arrow Up/Down, Home, and End. A text field in the panel
///    keeps Home and End, and Arrow Up/Down when it is multiline. Moving focus
///    by key or Tab scrolls only the scrollables inside the panel, never those
///    the anchor sits in.
///
/// [MenuController.open] with a position places the panel at that point,
/// relative to the anchor's top-left corner like [RawMenuOverlayInfo.position],
/// instead of beside the anchor; [positioning] then applies to that point.
///
/// Escape and outside taps close the nearest [MenuController], so they reach
/// [RawMenuAnchor.onCloseRequested] like the closes [RawMenuAnchor] starts
/// itself. A controlled overlay intercepts every close there. [RawMenuAnchor]
/// binds Escape around the anchor only, and that binding closes the whole menu
/// tree; Escape here closes one level.
///
/// The panel resets any button-semantics merge requested by the trigger, so
/// buttons inside the panel keep their own semantics nodes.
///
/// ```dart
/// RawMenuAnchor(
///   controller: controller,
///   overlayBuilder: (context, info) => AnchoredOverlay(
///     info: info,
///     child: panel,
///   ),
///   child: trigger,
/// )
/// ```
///
/// To place the panel next to a widget other than the anchor's child, pass
/// the info through [anchorInfo] first.
class AnchoredOverlay extends StatefulWidget {
  /// Creates the overlay content for the [RawMenuAnchor] described by [info].
  const AnchoredOverlay({
    required this.info,
    required this.child,
    super.key,
    this.positioning = const OverlayPositionConfig(),
    this.constrainToAvailableSpace = false,
    this.closeOnTapOutside = true,
    this.initialFocusNode,
    this.focusOnOpen = true,
    this.avoidViewInsets = false,
  });

  /// The info passed to [RawMenuAnchor.overlayBuilder], or [anchorInfo]'s
  /// result for it.
  final RawMenuOverlayInfo info;

  /// Where [child] sits relative to [RawMenuOverlayInfo.anchorRect].
  final OverlayPositionConfig positioning;

  /// Whether to fit [child] into the space its placement can use. Top and
  /// bottom placements cap height beside the trigger; collision avoidance
  /// also caps width inside the padded overlay. Content must handle scrolling.
  ///
  /// See [OverlayPositioner.constrainToAvailableSpace].
  final bool constrainToAvailableSpace;

  /// Whether a tap outside the menu's tap region closes the overlay.
  final bool closeOnTapOutside;

  /// The item that takes focus once the overlay is built, in place of the
  /// container.
  ///
  /// When this node is not attached to an item inside this overlay, or cannot
  /// take focus, the first item that can take focus does. Items a lazy list
  /// has not built yet have no attached node, so they fall back the same way.
  /// The item is revealed in the scrollables that contain it. Focus stays put
  /// when something inside the overlay already holds it, and on the container
  /// when no item can take it.
  ///
  /// Without an item to focus, the container holds focus. It has no semantics
  /// node of its own, so a screen reader is not moved into the panel by that
  /// focus; give the panel an [initialFocusNode] where it must be.
  final FocusNode? initialFocusNode;

  /// Whether the overlay takes focus once it is built.
  ///
  /// When false, focus stays where it is, for a panel that opens beside the
  /// focused control without moving the keys into it, such as a submenu
  /// opened by hovering its trigger. Autofocus inside the panel still applies,
  /// and keys reach the panel once focus moves into it.
  final bool focusOnOpen;

  /// Whether to keep the panel inside the view padding (safe area) and above
  /// the view insets (keyboard), on both axes.
  ///
  /// View safety may flip or shift the panel even when
  /// [OverlayPositionConfig.avoidCollisions] is false. With
  /// [constrainToAvailableSpace], it also uses the safe bounds to choose a
  /// usable side instead of capping an obscured side to zero height.
  /// Fixed-size content larger than the cap overflows unless it adapts or
  /// scrolls. The open panel re-fits when these insets change. Nested anchored
  /// overlays inherit this preference from the open panel.
  final bool avoidViewInsets;

  /// The overlay panel.
  final Widget child;

  /// Moves focus back to the nearest [AnchoredOverlay] container if focus is
  /// currently on a descendant item within the same overlay [FocusScope].
  ///
  /// For example, a submenu trigger hovered by the pointer can drop keyboard
  /// focus from an item without taking it.
  static void clearItemFocus(BuildContext context) {
    final containerNode = context.getInheritedWidgetOfExactType<_AnchoredOverlayScope>()?.containerFocusNode;
    if (containerNode == null || containerNode.hasPrimaryFocus) {
      return;
    }
    final scope = containerNode.enclosingScope;
    if (scope != null && scope.hasFocus) {
      containerNode.requestFocus();
    }
  }

  /// Focuses [item] if focus is already inside the nearest [AnchoredOverlay].
  ///
  /// Items call this when the pointer moves over them, so the hovered item is
  /// the focused one and arrow keys continue from it. Focus inside a parent
  /// [AnchoredOverlay] counts too, so a submenu item takes focus back from its
  /// trigger. Focus elsewhere, such as a text field outside the panel, is left
  /// alone, and so is focus in a text field, inside the panel or not.
  static void focusItem(BuildContext context, FocusNode item) {
    if (item.hasPrimaryFocus || !item.canRequestFocus || _isEditingText(FocusManager.instance.primaryFocus)) {
      return;
    }
    for (
      var overlay = context.getInheritedWidgetOfExactType<_AnchoredOverlayScope>();
      overlay != null;
      overlay = overlay.parent
    ) {
      if (overlay.containerFocusNode.enclosingScope?.hasFocus ?? false) {
        item.requestFocus();
        return;
      }
    }
  }

  /// Requests focus on the nearest [AnchoredOverlay] container node.
  static void focusContainer(BuildContext context) {
    context.getInheritedWidgetOfExactType<_AnchoredOverlayScope>()?.containerFocusNode.requestFocus();
  }

  /// Moves focus to the first item of the nearest [AnchoredOverlay] that can
  /// take it, revealing it in view, or to the container when none can.
  static void focusFirstItem(BuildContext context) {
    final container = context.getInheritedWidgetOfExactType<_AnchoredOverlayScope>()?.containerFocusNode;
    if (container == null) {
      return;
    }
    final first = FocusTraversalGroup.maybeOfNode(container)?.findFirstFocus(container, ignoreCurrentFocus: true);
    if (first == null) {
      container.requestFocus();
    } else {
      requestFocusInView(first);
    }
  }

  /// Returns [info] with its anchor rect replaced by the painted bounds of the
  /// widget that [anchorKey] identifies, in the overlay's coordinate space.
  ///
  /// Call it from [RawMenuAnchor.overlayBuilder] with that builder's context.
  /// The rect follows every transform between the keyed widget and the
  /// overlay: under scale it is the scaled rect, under rotation the
  /// axis-aligned bounding box. Returns [info] itself when [anchorKey] is null
  /// or not mounted.
  ///
  /// The rect is read when the overlay builder runs, which follows the
  /// anchor's own size and position. A keyed widget that moves or resizes while
  /// the anchor does not leaves the panel at the old rect until the next
  /// rebuild.
  ///
  /// A [RawMenuOverlayInfo.position] keeps pointing at the same spot: it is
  /// re-expressed relative to the new rect.
  ///
  /// Only the anchor's child is inside the menu's tap region: a tap on the
  /// keyed widget, when it lies outside that child, is an outside tap and
  /// closes the panel. Wrap it in a [TapRegion] with the info's
  /// [RawMenuOverlayInfo.tapRegionGroupId] to keep the panel open.
  static RawMenuOverlayInfo anchorInfo(BuildContext context, RawMenuOverlayInfo info, {required GlobalKey? anchorKey}) {
    final anchorBox = anchorKey?.currentContext?.findRenderObject();
    final overlayBox = _targetOverlay(context)?.context.findRenderObject();
    if (anchorBox is! RenderBox || overlayBox is! RenderBox || !anchorBox.attached || !anchorBox.hasSize) {
      return info;
    }
    final anchorRect = MatrixUtils.transformRect(anchorBox.getTransformTo(overlayBox), Offset.zero & anchorBox.size);
    final position = info.position;

    return RawMenuOverlayInfo(
      anchorRect: anchorRect,
      overlaySize: info.overlaySize,
      tapRegionGroupId: info.tapRegionGroupId,
      position: position == null ? null : info.anchorRect.topLeft + position - anchorRect.topLeft,
    );
  }

  @override
  State<AnchoredOverlay> createState() => _AnchoredOverlayState();
}

/// The [Overlay] a [RawMenuAnchor] renders its panel in, seen from that
/// panel's [context].
///
/// [RawMenuAnchor] inherits the outermost anchor's `useRootOverlay`, stopping
/// at a [RawMenuAnchorGroup]. Follow that logical ancestry, not paint
/// ancestry: an [OverlayPortal] can paint in a different [Overlay] from its
/// widget tree.
///
/// The panel is always built under its own anchor, so this needs no
/// `useRootOverlay` from the caller.
OverlayState? _targetOverlay(BuildContext context) {
  var rootOverlay = false;
  context.visitAncestorElements((element) {
    final ancestor = element.widget;
    if (ancestor is RawMenuAnchorGroup) {
      return false;
    }
    if (ancestor is RawMenuAnchor) {
      rootOverlay = ancestor.useRootOverlay;
    }

    return true;
  });

  return Overlay.maybeOf(context, rootOverlay: rootOverlay);
}

/// Whether [node] is a text field's focus, or inside one.
bool _isEditingText(FocusNode? node) => node?.context?.findAncestorStateOfType<EditableTextState>() != null;

class _AnchoredOverlayScope extends InheritedWidget {
  const _AnchoredOverlayScope({
    required this.containerFocusNode,
    required this.avoidViewInsets,
    required this.parent,
    required super.child,
  });

  final FocusNode containerFocusNode;
  final bool avoidViewInsets;

  /// The scope of the overlay this one was opened from, if any.
  final _AnchoredOverlayScope? parent;

  @override
  bool updateShouldNotify(_AnchoredOverlayScope oldWidget) =>
      containerFocusNode != oldWidget.containerFocusNode ||
      avoidViewInsets != oldWidget.avoidViewInsets ||
      parent != oldWidget.parent;
}

class _AnchoredOverlayState extends State<AnchoredOverlay> {
  final FocusNode _containerFocusNode = FocusNode(debugLabel: 'AnchoredOverlay container', skipTraversal: true);

  // Key and Tab traversal reveal the item only in the panel's own
  // scrollables: the default would also scroll those the anchor sits in.
  late final FocusTraversalPolicy _policy = ReadingOrderTraversalPolicy(
    requestFocusCallback: (node, {alignment, alignmentPolicy, curve, duration}) => requestFocusInView(node),
  );

  @override
  void initState() {
    super.initState();
    // Not `autofocus` on the container: it would be applied before any
    // autofocus inside the panel and win over it. Decide after the first frame,
    // in a microtask, because EditableText requests its autofocus from a
    // post-frame callback that runs after this one.
    WidgetsBinding.instance.addPostFrameCallback((_) => scheduleMicrotask(_focusInitial));
  }

  @override
  void dispose() {
    _containerFocusNode.dispose();
    super.dispose();
  }

  FocusNode? _findBoundary(FocusNode from, {required bool last}) {
    final policy = FocusTraversalGroup.maybeOfNode(from);
    if (policy == null) {
      return null;
    }

    return last
        ? policy.findLastFocus(from, ignoreCurrentFocus: true)
        : policy.findFirstFocus(from, ignoreCurrentFocus: true);
  }

  void _focusInitial() {
    if (!mounted) {
      return;
    }
    // Something in the panel took focus while it mounted (autofocus, or a
    // request of its own): keep it. The focus manager applies requests in a
    // microtask that may not have run yet, so apply them first.
    FocusManager.instance.applyFocusChangesIfNeeded();
    final focused = _containerFocusNode.enclosingScope?.focusedChild;
    if (!widget.focusOnOpen || (focused != null && focused != _containerFocusNode)) {
      return;
    }
    final item = widget.initialFocusNode;
    final target = item == null
        ? null
        : item.context?.mounted == true && item.canRequestFocus && item.ancestors.contains(_containerFocusNode)
        ? item
        : _findBoundary(_containerFocusNode, last: false);
    if (target != null) {
      requestFocusInView(target);
    } else {
      _containerFocusNode.requestFocus();
    }
  }

  void _focusBoundary({required bool last}) {
    var current = FocusManager.instance.primaryFocus;
    if (current == null) {
      return;
    }
    // Focus fell to the panel's scope node (its item was removed): search
    // from the container, which sits inside the traversal group.
    if (current == _containerFocusNode.enclosingScope) {
      current = _containerFocusNode;
    }
    final target = _findBoundary(current, last: last);
    if (target != null) {
      requestFocusInView(target);
    }
  }

  OverlayPositionConfig _positioning(BuildContext context, bool avoidViewInsets) {
    final config = widget.positioning;
    if (!avoidViewInsets) {
      return config;
    }
    // In nearest-overlay mode an intermediary Overlay changes the target.
    final overlayState = _targetOverlay(context);
    final overlay = overlayState?.context.findRenderObject();
    // The anchor can be inside SafeArea, whose MediaQuery has consumed padding.
    // The panel is placed in Overlay coordinates, so use that Overlay's media.
    final mediaElement = overlayState?.context.getElementForInheritedWidgetOfExactType<MediaQuery>();
    // Listen from this panel, not the Overlay context: SafeArea can consume
    // an inset update without otherwise rebuilding the open panel.
    final media = mediaElement == null ? null : (context.dependOnInheritedElement(mediaElement) as MediaQuery).data;
    if (media == null || overlay is! RenderBox) {
      return config;
    }
    // Keyboard and safe areas overlap, rather than occupying adjacent bands.
    final left = math.max(media.viewPadding.left, media.viewInsets.left);
    final top = math.max(media.viewPadding.top, media.viewInsets.top);
    final right = math.max(media.viewPadding.right, media.viewInsets.right);
    final bottom = math.max(media.viewPadding.bottom, media.viewInsets.bottom);
    // Use Flutter's coordinate conversion so scaled nested overlays receive
    // exclusions in their own logical pixels, not untranslated view distances.
    final safeBounds = Rect.fromPoints(
      overlay.globalToLocal(Offset(left, top)),
      overlay.globalToLocal(Offset(media.size.width - right, media.size.height - bottom)),
    );
    final overlaySize = widget.info.overlaySize;

    return config.copyWith(
      // Opting into view safety requires placement as well as size bounds,
      // independently of the caller's ordinary collision-avoidance preference.
      avoidCollisions: true,
      collisionPadding:
          config.collisionPadding +
          EdgeInsets.fromLTRB(
            math.max(0, safeBounds.left),
            math.max(0, safeBounds.top),
            math.max(0, overlaySize.width - safeBounds.right),
            math.max(0, overlaySize.height - safeBounds.bottom),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = MenuController.maybeOf(context);
    assert(controller != null, 'AnchoredOverlay requires a RawMenuAnchor.');
    void close() => controller?.close();

    final parent = context.dependOnInheritedWidgetOfExactType<_AnchoredOverlayScope>();
    final avoidViewInsets = widget.avoidViewInsets || (parent?.avoidViewInsets ?? false);
    final positioning = _positioning(context, avoidViewInsets);
    // View safety caps both axes even for lateral placement. Without it the
    // panel stays unconstrained; the positioner still chooses the side and
    // collision shift.
    final overlaySize = widget.info.overlaySize;
    final panel = avoidViewInsets
        ? ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(0, overlaySize.width - positioning.collisionPadding.horizontal),
              maxHeight: math.max(0, overlaySize.height - positioning.collisionPadding.vertical),
            ),
            child: widget.child,
          )
        : widget.child;

    final info = widget.info;
    final position = info.position;

    return OverlayPositioner(
      targetRect: position == null ? info.anchorRect : (info.anchorRect.topLeft + position) & Size.zero,
      positioning: positioning,
      constrainToAvailableSpace: widget.constrainToAvailableSpace,
      child: TapRegion(
        onTapOutside: widget.closeOnTapOutside ? (_) => close() : null,
        groupId: widget.info.tapRegionGroupId,
        // The bindings sit above the panel's FocusScope: when the focused item
        // is removed, focus can fall to the scope node itself, and keys must
        // still close this level and move focus within it.
        child: Shortcuts(
          shortcuts: PureIntentActions.menu.shortcuts,
          child: Actions(
            actions: PureIntentActions.menu.actions(
              onDismiss: close,
              onFirstFocus: () => _focusBoundary(last: false),
              onLastFocus: () => _focusBoundary(last: true),
            ),
            child: FocusScope(
              child: FocusTraversalGroup(
                policy: _policy,
                child: Focus(
                  focusNode: _containerFocusNode,
                  skipTraversal: true,
                  includeSemantics: false,
                  child: _AnchoredOverlayScope(
                    containerFocusNode: _containerFocusNode,
                    avoidViewInsets: avoidViewInsets,
                    parent: parent,
                    child: MergePureButtonSemantics(enabled: false, child: panel),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
