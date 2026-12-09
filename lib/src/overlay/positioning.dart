import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The preferred side of an anchor on which to place an overlay.
enum OverlaySide {
  /// Place the overlay above the anchor.
  top,

  /// Place the overlay to the right of the anchor.
  right,

  /// Place the overlay below the anchor.
  bottom,

  /// Place the overlay to the left of the anchor.
  left,

  /// Place the overlay beside the anchor's logical start edge: left in
  /// left-to-right text, right in right-to-left text.
  ///
  /// Resolved through [TextDirection]; [OverlayPlacement.side] reports the
  /// physical side.
  start,

  /// Place the overlay beside the anchor's logical end edge: right in
  /// left-to-right text, left in right-to-left text.
  ///
  /// Resolved through [TextDirection]; [OverlayPlacement.side] reports the
  /// physical side.
  end,
}

/// The cross-axis alignment of an overlay relative to its anchor.
enum OverlayAlignment {
  /// Align the logical start edges.
  start,

  /// Center the overlay on the anchor's cross axis.
  center,

  /// Align the logical end edges.
  end,
}

/// Configuration for Radix-shaped anchored-overlay positioning.
@immutable
class OverlayPositionConfig {
  /// Creates overlay positioning configuration.
  const OverlayPositionConfig({
    this.side = OverlaySide.bottom,
    this.alignment = OverlayAlignment.start,
    this.sideOffset = 0,
    this.alignmentOffset = 0,
    this.collisionPadding = EdgeInsets.zero,
    this.avoidCollisions = true,
    this.minimumAvailableHeight = 48,
  }) : assert(sideOffset > double.negativeInfinity, 'sideOffset must be finite'),
       assert(sideOffset < double.infinity, 'sideOffset must be finite'),
       assert(alignmentOffset > double.negativeInfinity, 'alignmentOffset must be finite'),
       assert(alignmentOffset < double.infinity, 'alignmentOffset must be finite'),
       assert(minimumAvailableHeight >= 0, 'minimumAvailableHeight must not be negative'),
       assert(minimumAvailableHeight < double.infinity, 'minimumAvailableHeight must be finite');

  /// The preferred side of the anchor.
  final OverlaySide side;

  /// The overlay's cross-axis alignment relative to the anchor.
  ///
  /// For top and bottom placements, start and end follow [TextDirection].
  /// For left, right, start and end placements, start is top and end is
  /// bottom.
  final OverlayAlignment alignment;

  /// Distance between the anchor and overlay along the main axis.
  final double sideOffset;

  /// Additional cross-axis offset after [alignment] is applied.
  ///
  /// For top and bottom placements, positive values move toward logical end.
  /// For left and right placements, positive values move downward.
  final double alignmentOffset;

  /// Insets from the available overlay bounds used for collision handling.
  ///
  /// Must not be negative: negative padding lets the overlay leave its bounds.
  final EdgeInsets collisionPadding;

  /// Whether the overlay may flip and shift to remain within available bounds.
  final bool avoidCollisions;

  /// Minimum useful height beside an anchor before a constrained panel may
  /// overlap it instead.
  ///
  /// Used only when [OverlayPositioner.constrainToAvailableSpace] and
  /// [avoidCollisions] are true, for top or bottom placements. The default of
  /// 48 logical pixels reserves room for a typical interactive row. Increase
  /// this for larger rows or panel padding; it is a placement threshold, not a
  /// minimum child size. A panel that fits beside the anchor stays there.
  /// Set to zero to always cap at the available side height, including zero.
  /// The default is a policy, not a guarantee for arbitrary row sizes or
  /// padding; callers must choose a threshold that suits their content.
  final double minimumAvailableHeight;

  /// Returns a copy with the supplied positioning controls replaced.
  OverlayPositionConfig copyWith({
    OverlaySide? side,
    OverlayAlignment? alignment,
    double? sideOffset,
    double? alignmentOffset,
    EdgeInsets? collisionPadding,
    bool? avoidCollisions,
    double? minimumAvailableHeight,
  }) => OverlayPositionConfig(
    side: side ?? this.side,
    alignment: alignment ?? this.alignment,
    sideOffset: sideOffset ?? this.sideOffset,
    alignmentOffset: alignmentOffset ?? this.alignmentOffset,
    collisionPadding: collisionPadding ?? this.collisionPadding,
    avoidCollisions: avoidCollisions ?? this.avoidCollisions,
    minimumAvailableHeight: minimumAvailableHeight ?? this.minimumAvailableHeight,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OverlayPositionConfig &&
          side == other.side &&
          alignment == other.alignment &&
          sideOffset == other.sideOffset &&
          alignmentOffset == other.alignmentOffset &&
          collisionPadding == other.collisionPadding &&
          avoidCollisions == other.avoidCollisions &&
          minimumAvailableHeight == other.minimumAvailableHeight;

  @override
  int get hashCode => Object.hash(
    side,
    alignment,
    sideOffset,
    alignmentOffset,
    collisionPadding,
    avoidCollisions,
    minimumAvailableHeight,
  );
}

/// The overlay placement after collision handling.
@immutable
class OverlayPlacement {
  /// Creates a placement.
  const OverlayPlacement({
    required this.side,
    required this.alignment,
    required this.offset,
    required this.wasFlipped,
    required this.wasShifted,
    this.isResolved = true,
  });

  /// The physical side on which the overlay was ultimately placed: top,
  /// right, bottom or left, never [OverlaySide.start] or [OverlaySide.end].
  final OverlaySide side;

  /// The requested cross-axis alignment.
  final OverlayAlignment alignment;

  /// The resolved top-left offset in the overlay's coordinate space.
  final Offset offset;

  /// Whether collision handling selected the opposite of the preferred side.
  final bool wasFlipped;

  /// Whether collision handling shifted the overlay within the viewport.
  final bool wasShifted;

  /// Whether layout produced this placement.
  ///
  /// False for the placement [OverlayPositioner] exposes before its first
  /// layout, and again after its requested side or alignment changes: [side]
  /// is then the requested physical side and [offset] is [Offset.zero].
  /// Descendants that animate from the side can wait for a resolved placement
  /// instead of starting from a guess.
  final bool isResolved;

  /// Returns the resolved placement that most tightly encloses [context].
  ///
  /// Placement resolves during layout, after descendants have built. On the
  /// first frame, and on the frame a flip or shift first happens, descendants
  /// see the previous placement (initially the requested side) and rebuild
  /// one frame later with the resolved one; [isResolved] tells them apart.
  ///
  /// Throws a [FlutterError] when [context] is not inside an
  /// [OverlayPositioner]; use [maybeOf] where that is expected.
  static OverlayPlacement of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<OverlayPlacementScope>();
    if (scope == null) {
      throw FlutterError.fromParts([
        ErrorSummary('OverlayPlacement.of() called outside an overlay.'),
        ErrorDescription('No OverlayPositioner encloses the given context.'),
        ErrorHint('Use OverlayPlacement.maybeOf() where the context may be outside an overlay.'),
      ]);
    }

    return scope.placement;
  }

  /// Returns the nearest resolved placement, if one exists.
  static OverlayPlacement? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OverlayPlacementScope>()?.placement;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OverlayPlacement &&
          side == other.side &&
          alignment == other.alignment &&
          offset == other.offset &&
          wasFlipped == other.wasFlipped &&
          wasShifted == other.wasShifted &&
          isResolved == other.isResolved;

  @override
  int get hashCode => Object.hash(side, alignment, offset, wasFlipped, wasShifted, isResolved);
}

/// Internal inherited bridge used by overlay adapters that do their own
/// positioning while Flutter owns the overlay portal.
///
/// Hidden from the package barrel; descendants read it through
/// [OverlayPlacement.of].
class OverlayPlacementScope extends InheritedWidget {
  /// Exposes [placement] to [child]'s overlay descendants.
  const OverlayPlacementScope({super.key, required this.placement, required super.child});

  /// The resolved placement exposed to descendants.
  final OverlayPlacement placement;

  @override
  bool updateShouldNotify(OverlayPlacementScope oldWidget) => placement != oldWidget.placement;
}

/// Positions an overlay relative to an anchor rectangle.
///
/// Descendants read the resolved side through [OverlayPlacement.of]; it
/// trails layout by one frame when collision handling changes it.
class OverlayPositioner extends StatefulWidget {
  /// Creates a positioner for [child] relative to [targetRect].
  const OverlayPositioner({
    required this.targetRect,
    required this.child,
    super.key,
    this.positioning = const OverlayPositionConfig(),
    this.constrainToAvailableSpace = false,
    this.onPlacementChanged,
  });

  /// The anchor rectangle in the overlay's coordinate space.
  final Rect targetRect;

  /// Side, alignment, offset, and collision configuration for the overlay.
  final OverlayPositionConfig positioning;

  /// Whether to fit the child into the space its placement can use.
  ///
  /// By default the child may be as large as the whole overlay, so a panel
  /// taller than the space beside the anchor is shifted over the anchor.
  ///
  /// Height: when true, a child placed above or below the anchor is laid out
  /// no taller than the space on that side, after
  /// [OverlayPositionConfig.sideOffset] and
  /// [OverlayPositionConfig.collisionPadding], so a scrollable panel scrolls
  /// there instead. With collision avoidance the larger side bounds the
  /// layout; the panel stays on the preferred side when it fits there,
  /// otherwise it flips. If neither side has
  /// [OverlayPositionConfig.minimumAvailableHeight] of room, the
  /// collision-padded overlay height is used instead so the panel remains
  /// usable; it may then overlap the anchor. Placements beside the anchor
  /// (left, right, start, end) are laid out no taller than the overlay height,
  /// less the vertical [OverlayPositionConfig.collisionPadding] when collisions
  /// are avoided, because shifting already keeps them beside the anchor.
  ///
  /// Width: when true with collision avoidance, every placement is also laid
  /// out no wider than the collision-padded overlay width, because shifting
  /// cannot fit a wider child; scrollable content then scrolls horizontally.
  /// Without collision avoidance, width is not capped.
  ///
  /// Content that cannot scroll overflows the capped size.
  final bool constrainToAvailableSpace;

  /// Called after layout when the resolved placement changes.
  final ValueChanged<OverlayPlacement>? onPlacementChanged;

  /// The overlay content to position.
  ///
  /// Descendants can read the current resolved result with
  /// [OverlayPlacement.of].
  final Widget child;

  @override
  State<OverlayPositioner> createState() => _OverlayPositionerState();
}

class _OverlayPositionerState extends State<OverlayPositioner> {
  /// The placement descendants see; null until the first build, and again
  /// after the requested side or alignment changes.
  OverlayPlacement? _placement;
  OverlayPlacement? _pendingPlacement;
  bool _hasReportedPlacement = false;

  static OverlayPlacement _initialPlacement(OverlayPositionConfig config, TextDirection textDirection) =>
      OverlayPlacement(
        side: _physicalSide(config.side, textDirection),
        alignment: config.alignment,
        offset: Offset.zero,
        wasFlipped: false,
        wasShifted: false,
        isResolved: false,
      );

  @override
  void didUpdateWidget(covariant OverlayPositioner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.positioning.side != oldWidget.positioning.side ||
        widget.positioning.alignment != oldWidget.positioning.alignment) {
      // Start over: the next layout reports the new placement even when it
      // lands on an offset or side seen before.
      _placement = null;
      _pendingPlacement = null;
      _hasReportedPlacement = false;
    }
  }

  void _reportPlacement(OverlayPlacement placement) {
    if (_hasReportedPlacement && placement == _placement) {
      // A later layout in the same frame came back to the committed
      // placement: drop whatever an earlier one queued.
      _pendingPlacement = null;
      return;
    }
    if (placement == _pendingPlacement) {
      return;
    }
    _pendingPlacement = placement;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final next = _pendingPlacement;
      _pendingPlacement = null;
      if (next == null) {
        return;
      }
      final isFirstReport = !_hasReportedPlacement;
      _hasReportedPlacement = true;
      final changed = next != _placement;
      if (changed) {
        setState(() => _placement = next);
      }
      if (!isFirstReport && !changed) {
        return;
      }
      widget.onPlacementChanged?.call(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    final placement = _placement ??= _initialPlacement(widget.positioning, textDirection);

    return CustomSingleChildLayout(
      delegate: _OverlayPositionerDelegate(
        targetRect: widget.targetRect,
        positioning: widget.positioning,
        constrainToAvailableSpace: widget.constrainToAvailableSpace,
        textDirection: textDirection,
        onPlacement: _reportPlacement,
      ),
      child: OverlayPlacementScope(placement: placement, child: widget.child),
    );
  }
}

class _OverlayPositionerDelegate extends SingleChildLayoutDelegate {
  const _OverlayPositionerDelegate({
    required this.targetRect,
    required this.positioning,
    required this.constrainToAvailableSpace,
    required this.textDirection,
    required this.onPlacement,
  });

  final Rect targetRect;
  final OverlayPositionConfig positioning;
  final bool constrainToAvailableSpace;
  final TextDirection textDirection;
  final ValueChanged<OverlayPlacement> onPlacement;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    var loose = constraints.loosen();
    if (!constrainToAvailableSpace) {
      return loose;
    }

    final boundsHeight = loose.maxHeight;
    if (positioning.avoidCollisions) {
      // Shifting cannot fit a child wider than the collision-padded viewport.
      // Bound the layout itself so scrollable content can honor those edges.
      // Shifting cannot fit a panel taller than the padded bounds either, on
      // any side.
      loose = loose.copyWith(
        maxWidth: math.max(0, loose.maxWidth - positioning.collisionPadding.horizontal),
        maxHeight: math.max(0, loose.maxHeight - positioning.collisionPadding.vertical),
      );
    }
    final available = _availableHeight(targetRect, boundsHeight, positioning);
    // A sliver beside a stretched anchor may leave no scroll viewport after
    // panel padding. Allow overlap below the caller's usable-height threshold.
    if (positioning.avoidCollisions && available < positioning.minimumAvailableHeight) {
      return loose;
    }
    return loose.copyWith(maxHeight: math.min(loose.maxHeight, available));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final placement = resolveOverlayPlacement(
      targetRect: targetRect,
      overlaySize: childSize,
      boundsSize: size,
      positioning: positioning,
      textDirection: textDirection,
    );
    onPlacement(placement);

    return placement.offset;
  }

  @override
  bool shouldRelayout(_OverlayPositionerDelegate oldDelegate) =>
      targetRect != oldDelegate.targetRect ||
      positioning != oldDelegate.positioning ||
      constrainToAvailableSpace != oldDelegate.constrainToAvailableSpace ||
      textDirection != oldDelegate.textDirection ||
      onPlacement != oldDelegate.onPlacement;
}

/// The tallest an overlay can be above or below [targetRect] without leaving
/// the space beside it, or infinity for a placement beside it.
///
/// Measured like [resolveOverlayPlacement] places the overlay: past
/// [OverlayPositionConfig.sideOffset] and inside
/// [OverlayPositionConfig.collisionPadding]. The overlay is laid out before it
/// is placed, so with collision avoidance the larger side bounds the layout;
/// the panel stays on the preferred side when it fits there, otherwise it
/// flips.
double _availableHeight(Rect targetRect, double boundsHeight, OverlayPositionConfig positioning) {
  final padding = positioning.collisionPadding;
  final below = boundsHeight - padding.bottom - targetRect.bottom - positioning.sideOffset;
  final above = targetRect.top - positioning.sideOffset - padding.top;
  final available = switch (positioning.side) {
    OverlaySide.bottom => positioning.avoidCollisions ? math.max(below, above) : below,
    OverlaySide.top => positioning.avoidCollisions ? math.max(above, below) : above,
    OverlaySide.left || OverlaySide.right || OverlaySide.start || OverlaySide.end => double.infinity,
  };

  return math.max(0, available);
}

/// Resolves an anchored overlay position, including collision flip and shift.
///
/// [OverlaySide.start] and [OverlaySide.end] resolve to a physical side
/// through [textDirection]; the result's side is always physical.
OverlayPlacement resolveOverlayPlacement({
  required Rect targetRect,
  required Size overlaySize,
  required Size boundsSize,
  required OverlayPositionConfig positioning,
  required TextDirection textDirection,
}) {
  final preferredSide = _physicalSide(positioning.side, textDirection);
  final preferredOffset = _positionForSide(
    side: preferredSide,
    alignment: positioning.alignment,
    targetRect: targetRect,
    overlaySize: overlaySize,
    sideOffset: positioning.sideOffset,
    alignmentOffset: positioning.alignmentOffset,
    textDirection: textDirection,
  );

  if (!positioning.avoidCollisions) {
    return OverlayPlacement(
      side: preferredSide,
      alignment: positioning.alignment,
      offset: preferredOffset,
      wasFlipped: false,
      wasShifted: false,
    );
  }

  final bounds = _collisionBounds(boundsSize, overlaySize, positioning.collisionPadding, textDirection);
  final oppositeSide = _opposite(preferredSide);
  final oppositeOffset = _positionForSide(
    side: oppositeSide,
    alignment: positioning.alignment,
    targetRect: targetRect,
    overlaySize: overlaySize,
    sideOffset: positioning.sideOffset,
    alignmentOffset: positioning.alignmentOffset,
    textDirection: textDirection,
  );
  final preferredOverflow = _mainAxisOverflow(preferredSide, preferredOffset, bounds);
  final oppositeOverflow = _mainAxisOverflow(oppositeSide, oppositeOffset, bounds);
  final shouldFlip = preferredOverflow > 0 && oppositeOverflow < preferredOverflow;
  final resolvedSide = shouldFlip ? oppositeSide : preferredSide;
  final unshiftedOffset = shouldFlip ? oppositeOffset : preferredOffset;
  final shiftedOffset = Offset(
    unshiftedOffset.dx.clamp(bounds.minX, bounds.maxX),
    unshiftedOffset.dy.clamp(bounds.minY, bounds.maxY),
  );

  return OverlayPlacement(
    side: resolvedSide,
    alignment: positioning.alignment,
    offset: shiftedOffset,
    wasFlipped: shouldFlip,
    wasShifted: shiftedOffset != unshiftedOffset,
  );
}

/// Maps [OverlaySide.start] and [OverlaySide.end] to left or right.
OverlaySide _physicalSide(OverlaySide side, TextDirection textDirection) => switch (side) {
  OverlaySide.start => textDirection == TextDirection.ltr ? OverlaySide.left : OverlaySide.right,
  OverlaySide.end => textDirection == TextDirection.ltr ? OverlaySide.right : OverlaySide.left,
  _ => side,
};

/// Only called with physical sides, after [_physicalSide].
Offset _positionForSide({
  required OverlaySide side,
  required OverlayAlignment alignment,
  required Rect targetRect,
  required Size overlaySize,
  required double sideOffset,
  required double alignmentOffset,
  required TextDirection textDirection,
}) {
  final isHorizontalPlacement = side == OverlaySide.top || side == OverlaySide.bottom;
  final crossPosition = isHorizontalPlacement
      ? _horizontalAlignmentPosition(alignment, targetRect, overlaySize.width, textDirection) +
            alignmentOffset * (textDirection == TextDirection.ltr ? 1 : -1)
      : _verticalAlignmentPosition(alignment, targetRect, overlaySize.height) + alignmentOffset;

  return switch (side) {
    OverlaySide.top => Offset(crossPosition, targetRect.top - overlaySize.height - sideOffset),
    OverlaySide.right => Offset(targetRect.right + sideOffset, crossPosition),
    OverlaySide.bottom => Offset(crossPosition, targetRect.bottom + sideOffset),
    OverlaySide.left ||
    OverlaySide.start ||
    OverlaySide.end => Offset(targetRect.left - overlaySize.width - sideOffset, crossPosition),
  };
}

double _horizontalAlignmentPosition(
  OverlayAlignment alignment,
  Rect targetRect,
  double overlayWidth,
  TextDirection textDirection,
) {
  final start = textDirection == TextDirection.ltr ? targetRect.left : targetRect.right - overlayWidth;
  final end = textDirection == TextDirection.ltr ? targetRect.right - overlayWidth : targetRect.left;

  return switch (alignment) {
    OverlayAlignment.start => start,
    OverlayAlignment.center => targetRect.center.dx - overlayWidth / 2,
    OverlayAlignment.end => end,
  };
}

double _verticalAlignmentPosition(OverlayAlignment alignment, Rect targetRect, double overlayHeight) =>
    switch (alignment) {
      OverlayAlignment.start => targetRect.top,
      OverlayAlignment.center => targetRect.center.dy - overlayHeight / 2,
      OverlayAlignment.end => targetRect.bottom - overlayHeight,
    };

OverlaySide _opposite(OverlaySide side) => switch (side) {
  OverlaySide.top => OverlaySide.bottom,
  OverlaySide.right => OverlaySide.left,
  OverlaySide.bottom => OverlaySide.top,
  OverlaySide.left => OverlaySide.right,
  OverlaySide.start => OverlaySide.end,
  OverlaySide.end => OverlaySide.start,
};

({double minX, double maxX, double minY, double maxY}) _collisionBounds(
  Size boundsSize,
  Size overlaySize,
  EdgeInsets padding,
  TextDirection textDirection,
) {
  final minY = padding.top;
  final maxX = boundsSize.width - padding.right - overlaySize.width;
  // An overlay wider than the padded bounds cannot fit: pin its start edge,
  // so the start of left-to-right or right-to-left content stays visible.
  if (maxX < padding.left && textDirection == TextDirection.rtl) {
    return (
      minX: maxX,
      maxX: maxX,
      minY: minY,
      maxY: math.max(minY, boundsSize.height - padding.bottom - overlaySize.height),
    );
  }
  final minX = padding.left;

  return (
    minX: minX,
    maxX: math.max(minX, maxX),
    minY: minY,
    maxY: math.max(minY, boundsSize.height - padding.bottom - overlaySize.height),
  );
}

double _mainAxisOverflow(
  OverlaySide side,
  Offset offset,
  ({double minX, double maxX, double minY, double maxY}) bounds,
) => switch (side) {
  OverlaySide.top => math.max(0, bounds.minY - offset.dy),
  OverlaySide.right => math.max(0, offset.dx - bounds.maxX),
  OverlaySide.bottom => math.max(0, offset.dy - bounds.maxY),
  OverlaySide.left || OverlaySide.start || OverlaySide.end => math.max(0, bounds.minX - offset.dx),
};

/// Clamps an overlay's top-left position to its available layout bounds.
///
/// Retained as a low-level utility for callers that already have a physical
/// offset. New anchored overlays should use [resolveOverlayPlacement].
Offset clampOverlayPosition(Offset overlayTopLeft, {required Size overlaySize, required Size boundsSize}) {
  final maxX = math.max(0.0, boundsSize.width - overlaySize.width);
  final maxY = math.max(0.0, boundsSize.height - overlaySize.height);

  return Offset(overlayTopLeft.dx.clamp(0.0, maxX), overlayTopLeft.dy.clamp(0.0, maxY));
}
