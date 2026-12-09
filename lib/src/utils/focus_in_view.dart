import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Focuses [node], then scrolls the scrollables that contain it just far
/// enough to show it with [revealInView].
void requestFocusInView(FocusNode node) {
  node.requestFocus();
  final context = node.context;
  if (context != null && context.mounted) {
    revealInView(context);
  }
}

/// Scrolls the [Scrollable]s that contain [context]'s render object just far
/// enough to show it, leaving it where it is when it is already visible.
///
/// Each scrollable, innermost first, scrolls the least distance that brings
/// the object's rect fully into view, in either direction and for reversed
/// scrollables too. The rect is carried outward with each scroll, so an outer scrollable reveals
/// where the object ends up after the inner one has moved.
///
/// A [Scrollable] is found through the widget tree, but its position picks the
/// viewport through the render tree. Overlay content is built under its
/// anchor's scrollables yet rendered in the [Overlay], so a scrollable that
/// does not render the object ends the walk.
void revealInView(BuildContext context) {
  final target = context.findRenderObject();
  if (target == null || !target.attached) {
    return;
  }

  // The rect to reveal, in [object]'s coordinates.
  var object = target;
  var rect = target.paintBounds;
  var scrollable = Scrollable.maybeOf(context);
  while (scrollable != null && _renders(scrollable, target)) {
    final viewport = RenderAbstractViewport.maybeOf(object);
    final box = scrollable.context.findRenderObject();
    if (viewport == null || box == null) {
      return;
    }
    final position = scrollable.position;
    double reveal(double alignment) => viewport
        .getOffsetToReveal(object, alignment, rect: rect, axis: position.axis)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    final atStart = reveal(0);
    final atEnd = reveal(1);
    final pixels = position.pixels;
    final direction = position.axisDirection;
    final reversed = direction == AxisDirection.up || direction == AxisDirection.left;
    // Scroll no further than needed. The order of min and max picks the
    // edge that wins when the rect is larger than the viewport.
    final scrolled = reversed ? math.max(atEnd, math.min(atStart, pixels)) : math.min(atStart, math.max(atEnd, pixels));
    // Carry the rect into the scrollable's coordinates as painted before the
    // jump, then move it with the content. Some viewports apply a jump to
    // their paint transform at once (SingleChildScrollView), others only at
    // the next layout (slivers), so the transform must be read first.
    final painted = MatrixUtils.transformRect(object.getTransformTo(box), rect);
    if (scrolled != pixels) {
      position.jumpTo(scrolled);
    }
    final delta = position.pixels - pixels;
    rect = painted.shift(switch (direction) {
      AxisDirection.down => Offset(0, -delta),
      AxisDirection.up => Offset(0, delta),
      AxisDirection.right => Offset(-delta, 0),
      AxisDirection.left => Offset(delta, 0),
    });
    object = box;
    scrollable = Scrollable.maybeOf(scrollable.context);
  }
}

bool _renders(ScrollableState scrollable, RenderObject object) {
  final viewport = scrollable.context.findRenderObject();
  for (RenderObject? node = object.parent; node != null; node = node.parent) {
    if (identical(node, viewport)) {
      return true;
    }
  }

  return false;
}
