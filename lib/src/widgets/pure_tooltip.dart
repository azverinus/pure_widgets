import 'dart:async';

import 'package:flutter/gestures.dart' show LongPressGestureRecognizer, PointerDeviceKind, TapGestureRecognizer;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../overlay/positioning.dart';
import '../utils/merge_pure_button_semantics.dart';
import '../utils/reduced_motion.dart';

const _defaultAnimationStyle = AnimationStyle(
  curve: Curves.fastOutSlowIn,
  duration: Duration(milliseconds: 150),
  reverseDuration: Duration(milliseconds: 75),
);

/// Provides tooltip behavior without visual styling.
///
/// [RawTooltip] supplies the overlay, animation, hoverable content, and
/// accessibility announcement. [overlayBuilder] supplies the appearance.
///
/// On top of the SDK primitive this adds:
///
/// - **Escape dismissal** (WCAG 2.1 §1.4.13) — pressing Escape dismisses the visible
///   tooltip while leaving focus in place.
/// - **Open on keyboard focus** (WCAG 2.1 §1.4.13) — focusing the trigger
///   shows the tooltip immediately. Hover or focus can hold it open.
/// - **Controlled open** via [open] and [onOpenChanged].
/// - **Collision-aware positioning** — [positioning] can flip and shift the
///   overlay to fit around the trigger.
///
/// Only one uncontrolled tooltip is visible at a time. A new hover, focus,
/// touch, or imperative activation replaces the previous tooltip. A
/// controlled tooltip follows its owner's [open] value, including while
/// another tooltip is visible.
///
/// A tooltip with a caller-supplied fade.
/// ```dart
/// PureTooltip(
///   semanticLabel: 'Add to favorites',
///   overlayBuilder: (context, animation) => FadeTransition(
///     opacity: animation,
///     child: const Text('Add to favorites'),
///   ),
///   child: const Text('Favorite'),
/// )
/// ```
///
/// See [PurePopover] for anchored, click-triggered overlays.
class PureTooltip extends StatefulWidget {
  /// Creates a headless tooltip.
  const PureTooltip({
    required this.child,
    required this.overlayBuilder,
    super.key,
    this.open,
    this.onOpenChanged,
    this.tooltipKey,
    this.isFocusVisible,
    this.hoverDelay = Duration.zero,
    this.touchDelay = const Duration(milliseconds: 1500),
    this.dismissDelay = const Duration(milliseconds: 100),
    this.skipDelayDuration = const Duration(milliseconds: 300),
    this.enableTapToDismiss = true,
    this.triggerMode = TooltipTriggerMode.longPress,
    this.enableFeedback = true,
    this.onTriggered,
    this.animationStyle = _defaultAnimationStyle,
    this.positioning = const OverlayPositionConfig(side: OverlaySide.top, alignment: OverlayAlignment.center),
    this.semanticLabel,
    this.excludeSemantics = false,
    this.excludeOverlaySemantics,
  });

  /// The widget that triggers the tooltip.
  final Widget child;

  /// Builds the tooltip content. The [Animation] drives the show/hide
  /// transition and can be passed to [FadeTransition] or [ScaleTransition].
  final TooltipComponentBuilder overlayBuilder;

  /// Whether the tooltip is open when controlled, or null when uncontrolled.
  ///
  /// When non-null, the tooltip follows this value and user input — hover,
  /// touch, focus, Escape, outside taps — only requests changes through
  /// [onOpenChanged]; the SDK primitive's own show/hide triggers are
  /// suppressed. When null, the tooltip manages its own visibility.
  final bool? open;

  /// Reports tooltip visibility after the frame when [open] is null.
  ///
  /// In controlled mode this instead requests a change to [open]. The tooltip
  /// stays in the state its owner supplies.
  final ValueChanged<bool>? onOpenChanged;

  /// A key for showing an uncontrolled tooltip imperatively with
  /// [RawTooltipState.ensureTooltipVisible]. Ignored when [open] is set.
  final GlobalKey<RawTooltipState>? tooltipKey;

  /// Whether newly acquired focus should show and hold the tooltip open.
  ///
  /// For example, pass a predicate that returns true for keyboard navigation
  /// and false for focus restored after a pointer press. Defaults to true
  /// and does not affect hover or touch.
  final ValueGetter<bool>? isFocusVisible;

  /// The delay before the tooltip is shown when hovering with a mouse.
  ///
  /// Defaults to [Duration.zero] (shown immediately on hover).
  final Duration hoverDelay;

  /// The duration the tooltip remains visible after a touch trigger ends.
  ///
  /// Does not affect mouse pointer devices. Defaults to 1500 milliseconds.
  final Duration touchDelay;

  /// The delay before the tooltip is hidden after the mouse exits.
  ///
  /// Defaults to 100 milliseconds.
  final Duration dismissDelay;

  /// Time after the last uncontrolled tooltip closes during which neighboring
  /// uncontrolled tooltips open on hover without waiting for [hoverDelay].
  ///
  /// Hover also skips the delay while another tooltip is open. Use
  /// [Duration.zero] to restore the full delay as soon as all tooltips close.
  final Duration skipDelayDuration;

  /// Whether the tooltip can be dismissed by tapping elsewhere.
  final bool enableTapToDismiss;

  /// How touch events should trigger the tooltip. Does not affect mouse hover.
  ///
  /// Defaults to [TooltipTriggerMode.longPress]. When [open] is null, change
  /// the mode after any in-progress touch gesture finishes. The SDK owns
  /// recognition of that gesture.
  final TooltipTriggerMode triggerMode;

  /// Whether haptic/acoustic feedback is provided on touch trigger.
  final bool enableFeedback;

  /// Called when the tooltip is triggered by tap or long press.
  ///
  /// Not called for mouse hover triggers.
  final TooltipTriggeredCallback? onTriggered;

  /// The animation style for the tooltip show/hide transition.
  ///
  /// Missing durations default to 150 ms for opening and 75 ms for closing.
  /// The reverse curve defaults to the flipped opening curve. The tooltip
  /// uses zero durations when reduced motion is requested or when passed
  /// [AnimationStyle.noAnimation].
  final AnimationStyle animationStyle;

  /// Side, alignment, offset, and collision configuration for the overlay.
  ///
  /// Defaults to centered above the trigger. Collision handling flips to the
  /// opposite side when the preferred side does not fit, then shifts along the
  /// cross axis. Read the resolved placement inside [overlayBuilder] with
  /// [OverlayPlacement.of]. It updates on the frame after layout.
  final OverlayPositionConfig positioning;

  /// The semantic tooltip text attached to the trigger.
  ///
  /// When null (or when [excludeSemantics] is true) no tooltip semantic text
  /// is exposed.
  final String? semanticLabel;

  /// Whether to hide the trigger and overlay subtrees from the semantics tree.
  final bool excludeSemantics;

  /// Whether to hide the visual overlay subtree from the semantics tree.
  ///
  /// When null, the overlay is excluded only when a non-empty [semanticLabel]
  /// is exposed on the trigger — avoiding a double announcement. Set this to
  /// true to always exclude the overlay or false to always include
  /// independently meaningful custom content.
  ///
  /// [excludeSemantics] takes precedence and hides the entire tooltip.
  final bool? excludeOverlaySemantics;

  /// Dismisses every tooltip currently shown on screen.
  ///
  /// Requests a close from any visible controlled tooltip. Returns true if
  /// at least one tooltip was dismissed or received a close request.
  static bool dismissAll() => _PureTooltipState.dismissAll();

  @override
  State<PureTooltip> createState() => _PureTooltipState();
}

class _PureTooltipState extends State<PureTooltip> {
  static final _mountedTooltips = <_PureTooltipState>{};
  static _PureTooltipState? _active;
  static final _warm = ValueNotifier<bool>(false);
  static Timer? _coolDown;

  final _internalTooltipKey = GlobalKey<RawTooltipState>();
  final _controlledTooltipKey = GlobalKey<RawTooltipState>();
  final _anchorChildKey = GlobalKey();
  final _triggerKey = GlobalKey();
  final _tapRegionGroupId = Object();
  final _superseded = ValueNotifier<bool>(false);
  static const _controlledDismissDelay = Duration(days: 365);

  AnimationController? _controller;
  bool _announcedControlledOpen = false;
  bool _restoringAcceptedOpen = false;
  bool _rawOpen = false;
  bool _visible = false;
  bool _focusWithin = false;
  final _triggerDevices = <int>{};
  final _contentDevices = <int>{};
  Timer? _blurTimer;
  Timer? _hoverTimer;
  Timer? _touchTimer;
  LongPressGestureRecognizer? _longPressRecognizer;
  int? _heldLongPressPointer;
  TapGestureRecognizer? _tapRecognizer;

  TooltipPositionDelegate? _delegate;
  OverlayPositionConfig? _delegateConfig;
  TextDirection? _delegateDirection;
  late OverlayPlacement _placement = _preferredPlacement(widget.positioning);
  OverlayPlacement? _pendingPlacement;
  bool _placementScheduled = false;

  bool get _controlled => widget.open != null;
  bool get _hovered => _triggerDevices.isNotEmpty || _contentDevices.isNotEmpty;
  GlobalKey<RawTooltipState> get _tooltipKey =>
      _controlled ? _controlledTooltipKey : widget.tooltipKey ?? _internalTooltipKey;

  String? get _semanticLabel =>
      widget.excludeSemantics || widget.semanticLabel?.trim().isEmpty == true ? null : widget.semanticLabel;

  @override
  void initState() {
    super.initState();
    _checkDelays();
    if (_mountedTooltips.isEmpty) {
      HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    }
    _mountedTooltips.add(this);
    _warm.addListener(_warmthChanged);
    if (widget.open == true) {
      _applyOwnerStateAfterFrame();
    }
  }

  @override
  void didUpdateWidget(covariant PureTooltip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkDelays();
    if (widget.positioning.side != oldWidget.positioning.side ||
        widget.positioning.alignment != oldWidget.positioning.alignment) {
      _placement = _preferredPlacement(widget.positioning);
      _pendingPlacement = null;
    }
    final changedOwner = _controlled != (oldWidget.open != null);
    if (changedOwner || widget.triggerMode != oldWidget.triggerMode) {
      _disposeControlledRecognizers();
    }
    if (changedOwner) {
      if (identical(_active, this)) {
        _active = null;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateWarmth(oldWidget.skipDelayDuration));
    }
    if (widget.open != oldWidget.open) {
      _announcedControlledOpen = changedOwner && widget.open == true && _visible;
      _restoringAcceptedOpen = !_controlled && oldWidget.open == true;
      if (oldWidget.open == null || widget.open != true) {
        _cancelInteractionTimers();
      }
      if (_controlled) {
        _applyOwnerStateAfterFrame();
      } else if (_restoringAcceptedOpen) {
        _restoreAcceptedOpen();
      }
    }
  }

  void _checkDelays() {
    assert(!widget.hoverDelay.isNegative, 'hoverDelay must not be negative');
    assert(!widget.touchDelay.isNegative, 'touchDelay must not be negative');
    assert(!widget.dismissDelay.isNegative, 'dismissDelay must not be negative');
    assert(!widget.skipDelayDuration.isNegative, 'skipDelayDuration must not be negative');
  }

  @override
  void dispose() {
    _cancelInteractionTimers();
    _disposeControlledRecognizers();
    _mountedTooltips.remove(this);
    _warm.removeListener(_warmthChanged);
    if (identical(_active, this)) {
      _active = null;
    }
    if (_mountedTooltips.isEmpty) {
      HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
      _updateWarmth(Duration.zero);
    } else if (_visible && !_controlled) {
      final skipDelay = widget.skipDelayDuration;
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateWarmth(skipDelay));
    }
    _superseded.dispose();
    super.dispose();
  }

  static bool _handleHardwareKey(KeyEvent event) {
    if ((event is KeyDownEvent || event is KeyRepeatEvent) && event.logicalKey == LogicalKeyboardKey.escape) {
      final visibleUncontrolled = _mountedTooltips.any((tooltip) => tooltip._visible && !tooltip._controlled);
      _active = null;
      if (!visibleUncontrolled) {
        _mountedTooltips
            .where((tooltip) => tooltip._visible && tooltip.widget.open == true)
            .lastOrNull
            ?._requestOpen(false);
      }
    }
    // RawTooltip consumes Escape only while shown and performs dismissal
    // before other focus handlers (including enclosing overlay shortcuts).
    return false;
  }

  static bool dismissAll() {
    final owners = _mountedTooltips.where((tooltip) => tooltip._visible && tooltip.widget.open == true).toList();
    _active = null;
    for (final tooltip in owners) {
      tooltip._requestOpen(false);
    }
    return RawTooltip.dismissAllToolTips() || owners.isNotEmpty;
  }

  void _warmthChanged() {
    if (!_controlled && widget.hoverDelay > Duration.zero) {
      setState(() {});
    }
  }

  static void _updateWarmth(Duration skipDelay) {
    if (_mountedTooltips.any((tooltip) => tooltip._visible && !tooltip._controlled)) {
      _coolDown?.cancel();
      _coolDown = null;
      _warm.value = true;
    } else if (_mountedTooltips.isEmpty || skipDelay == Duration.zero) {
      _coolDown?.cancel();
      _coolDown = null;
      _warm.value = false;
    } else if (_warm.value) {
      _coolDown ??= Timer(skipDelay, () {
        _coolDown = null;
        _warm.value = false;
      });
    }
  }

  void _show() => _tooltipKey.currentState?.ensureTooltipVisible();

  void _dismiss() {
    final controller = _controller;
    if (controller == null || !controller.isForwardOrCompleted) {
      return;
    }
    // The SDK exposes no per-instance dismissal. Cancel its pending timer
    // through ensureTooltipVisible before reversing the live animation.
    _show();
    controller.reverse();
  }

  void _applyOwnerStateAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyOwnerState());
  }

  // SDK recognizers and pending timers belong to the trigger mode that created
  // them. A separate RawTooltip state isolates them when ownership changes.
  // Carry over the accepted visibility without sending synthetic close/open
  // notifications while the SDK anchors are replaced.
  void _restoreAcceptedOpen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_restoringAcceptedOpen) {
        return;
      }
      _activate(dismissOtherRawTooltips: false);
      _show();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _restoringAcceptedOpen) {
          setState(() => _restoringAcceptedOpen = false);
          _syncVisibility();
        }
      });
    });
  }

  void _applyOwnerState() {
    if (!mounted) {
      return;
    }
    if (widget.open == true) {
      _show();
    } else if (widget.open == false) {
      _dismiss();
    }
  }

  void _requestOpen(bool value) {
    if (_controlled && widget.open != value) {
      widget.onOpenChanged?.call(value);
    }
  }

  void _activate({required bool dismissOtherRawTooltips}) {
    _active = this;
    _superseded.value = false;
    for (final other in _mountedTooltips) {
      if (identical(other, this) || other._controlled || !other._rawOpen) {
        continue;
      }
      other
        .._superseded.value = true
        .._syncVisibility()
        .._dismiss();
    }
    // The SDK handles this for hover. For keyboard and touch activation it
    // also closes an open tooltip from outside this package.
    if (dismissOtherRawTooltips && !_rawOpen) {
      RawTooltip.dismissAllToolTips();
    }
    _syncVisibility();
  }

  void _claim() {
    _active = this;
    if (!_mountedTooltips.any((other) => !identical(other, this) && !other._controlled && other._rawOpen)) {
      _superseded.value = false;
      return;
    }
    // Imperative shows can be discovered during layout. Stay hidden until
    // the frame ends and the previous tooltip can safely rebuild.
    _superseded.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_controlled && _rawOpen && identical(_active, this)) {
        _activate(dismissOtherRawTooltips: true);
      }
    });
  }

  void _handleRawStatus(AnimationStatus status) {
    final open = !status.isDismissed;
    final reopened = open && (!_rawOpen || status == AnimationStatus.forward);
    _rawOpen = open;
    if (!open) {
      _contentDevices.clear();
      _superseded.value = false;
    }
    if (_controlled) {
      if (open && widget.open == true && !_announcedControlledOpen) {
        _announcedControlledOpen = true;
        if (_semanticLabel case final label?) {
          unawaited(SemanticsService.tooltip(label));
        }
      }
      if (widget.open == true && (status == AnimationStatus.reverse || !open)) {
        // Escape and a neighboring SDK tooltip can dismiss all SDK overlays.
        // A controlled owner's accepted state still wins before the next frame.
        scheduleMicrotask(_applyOwnerState);
      } else if (widget.open == false && status.isForwardOrCompleted) {
        scheduleMicrotask(_applyOwnerState);
      }
    } else if (reopened && !identical(_active, this)) {
      _claim();
    }
    _syncVisibility();
  }

  void _overlayDetached() {
    _controller = null;
    if (mounted) {
      _handleRawStatus(AnimationStatus.dismissed);
    }
  }

  void _syncVisibility() {
    final visible = _rawOpen && (_controlled || !_superseded.value);
    if (_restoringAcceptedOpen && !visible) {
      return;
    }
    if (_visible == visible) {
      return;
    }
    _visible = visible;
    final notify = !_controlled;
    final skipDelay = widget.skipDelayDuration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (notify && mounted && !_controlled) {
        widget.onOpenChanged?.call(visible);
      }
      if (notify) {
        _updateWarmth(skipDelay);
      }
    });
  }

  void _handleFocusChange(bool focused) {
    final holds = focused && (widget.isFocusVisible?.call() ?? true);
    if (holds == _focusWithin) {
      return;
    }
    _focusWithin = holds;
    if (holds) {
      _blurTimer?.cancel();
      _touchTimer?.cancel();
      if (_controlled) {
        _requestOpen(true);
      } else {
        _activate(dismissOtherRawTooltips: true);
        _show();
      }
    } else {
      _closeWhenInactive();
    }
  }

  void _closeWhenInactive({bool closedByRawTooltip = false}) {
    _blurTimer?.cancel();
    if (closedByRawTooltip && !_controlled) {
      // RawTooltip can schedule its own dismissal after our MouseRegion exits.
      // Cancel it once both sets of hover handlers have run if focus holds us.
      scheduleMicrotask(() {
        if (!mounted || _controlled) {
          return;
        }
        if (_focusWithin && identical(_active, this)) {
          _show();
        } else if (widget.dismissDelay == Duration.zero && !_hovered) {
          _dismiss();
        }
      });
      return;
    }
    void close() {
      if (!mounted || _focusWithin || _hovered || _heldLongPressPointer != null) {
        return;
      }
      if (_controlled) {
        _requestOpen(false);
      } else if (_visible) {
        _dismiss();
      }
    }

    if (widget.dismissDelay == Duration.zero) {
      scheduleMicrotask(close);
    } else {
      _blurTimer = Timer(widget.dismissDelay, close);
    }
  }

  void _handleTriggerEnter(PointerEnterEvent event) {
    _triggerDevices.add(event.device);
    if (!_controlled) {
      _activate(dismissOtherRawTooltips: false);
      return;
    }
    _blurTimer?.cancel();
    _touchTimer?.cancel();
    if (widget.hoverDelay == Duration.zero) {
      _requestOpen(true);
    } else {
      _hoverTimer?.cancel();
      _hoverTimer = Timer(widget.hoverDelay, () => _requestOpen(true));
    }
  }

  void _handleTriggerExit(PointerExitEvent event) {
    _triggerDevices.remove(event.device);
    if (_triggerDevices.isNotEmpty) {
      return;
    }
    _hoverTimer?.cancel();
    _closeWhenInactive(closedByRawTooltip: true);
  }

  void _handleContentEnter(PointerEnterEvent event) {
    _contentDevices.add(event.device);
    _blurTimer?.cancel();
    _touchTimer?.cancel();
  }

  void _handleContentExit(PointerExitEvent event) {
    _contentDevices.remove(event.device);
    if (_contentDevices.isEmpty) {
      _closeWhenInactive(closedByRawTooltip: true);
      if (widget.open == true) {
        scheduleMicrotask(_applyOwnerState);
      }
    }
  }

  void _cancelInteractionTimers() {
    _blurTimer?.cancel();
    _hoverTimer?.cancel();
    _touchTimer?.cancel();
  }

  void _disposeControlledRecognizers() {
    _longPressRecognizer?.dispose();
    _longPressRecognizer = null;
    _heldLongPressPointer = null;
    _tapRecognizer?.dispose();
    _tapRecognizer = null;
  }

  static const _touchDevices = {
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.stylus,
    PointerDeviceKind.touch,
    PointerDeviceKind.unknown,
    PointerDeviceKind.trackpad,
  };

  void _handleControlledPointerDown(PointerDownEvent event) {
    switch (widget.triggerMode) {
      case TooltipTriggerMode.manual:
        break;
      case TooltipTriggerMode.longPress:
        (_longPressRecognizer ??= LongPressGestureRecognizer(debugOwner: this, supportedDevices: _touchDevices))
          ..onLongPress = _handleControlledLongPress
          ..onLongPressUp = _finishControlledLongPress
          ..addPointer(event);
      case TooltipTriggerMode.tap:
        (_tapRecognizer ??= TapGestureRecognizer(debugOwner: this, supportedDevices: _touchDevices))
          ..onTap = () {
            _handleControlledTrigger();
            _startTouchDelay();
          }
          ..addPointer(event);
    }
  }

  void _handleControlledLongPress() {
    _heldLongPressPointer = _longPressRecognizer?.primaryPointer;
    _handleControlledTrigger();
  }

  void _handleControlledPointerCancel(PointerCancelEvent event) {
    if (event.pointer == _heldLongPressPointer) {
      _finishControlledLongPress();
    }
  }

  void _finishControlledLongPress() {
    _heldLongPressPointer = null;
    _startTouchDelay();
  }

  void _handleControlledTrigger() {
    if (!_controlled) {
      return;
    }
    _touchTimer?.cancel();
    if (widget.enableFeedback) {
      if (widget.triggerMode == TooltipTriggerMode.longPress) {
        Feedback.forLongPress(context);
      } else {
        Feedback.forTap(context);
      }
    }
    widget.onTriggered?.call();
    _requestOpen(true);
  }

  void _startTouchDelay() {
    if (!_controlled) {
      return;
    }
    _touchTimer?.cancel();
    void requestClose() {
      if (mounted && !_hovered && !_focusWithin) {
        _requestOpen(false);
      }
    }

    if (widget.touchDelay == Duration.zero) {
      // Give a synchronous owner callback its build before the close request.
      WidgetsBinding.instance.addPostFrameCallback((_) => requestClose());
    } else {
      _touchTimer = Timer(widget.touchDelay, requestClose);
    }
  }

  static OverlayPlacement _preferredPlacement(OverlayPositionConfig config) => OverlayPlacement(
    side: config.side,
    alignment: config.alignment,
    offset: Offset.zero,
    wasFlipped: false,
    wasShifted: false,
  );

  TooltipPositionDelegate _positionDelegate(TextDirection direction) {
    if (_delegate == null || _delegateConfig != widget.positioning || _delegateDirection != direction) {
      final positioning = widget.positioning;
      _delegateConfig = positioning;
      _delegateDirection = direction;
      _delegate = (context) {
        final placement = resolveOverlayPlacement(
          targetRect: Rect.fromCenter(
            center: context.target,
            width: context.targetSize.width,
            height: context.targetSize.height,
          ),
          overlaySize: context.tooltipSize,
          boundsSize: context.overlaySize,
          positioning: positioning,
          textDirection: direction,
        );
        _reportPlacement(placement);
        return placement.offset;
      };
    }
    return _delegate!;
  }

  void _reportPlacement(OverlayPlacement placement) {
    _pendingPlacement = placement;
    if (_placementScheduled || placement == _placement) {
      return;
    }
    _placementScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final next = _pendingPlacement;
      _pendingPlacement = null;
      _placementScheduled = false;
      if (mounted && next != null && next != _placement) {
        setState(() => _placement = next);
      }
    });
  }

  AnimationStyle _animationStyle(BuildContext context) {
    final reduceMotion = reducedMotionOf(context);
    final style = widget.animationStyle;
    final curve = style.curve ?? _defaultAnimationStyle.curve!;
    return _defaultAnimationStyle.copyWith(
      curve: curve,
      reverseCurve: style.reverseCurve ?? curve.flipped,
      duration: reduceMotion ? Duration.zero : style.duration,
      reverseDuration: reduceMotion ? Duration.zero : style.reverseDuration,
    );
  }

  Duration get _rawDismissDelay {
    if (_controlled) {
      return _controlledDismissDelay;
    }
    // Zero would close a no-animation tooltip synchronously on SDK pointer
    // exit, before our microtask can cancel dismissal when focus still holds.
    return widget.dismissDelay == Duration.zero ? const Duration(microseconds: 1) : widget.dismissDelay;
  }

  Widget _buildTooltip(BuildContext context, Animation<double> animation) {
    if (animation case CurvedAnimation(parent: final AnimationController controller)) {
      _controller = controller;
    }
    final content = OverlayPlacementScope(
      placement: _placement,
      child: _TooltipOverlay(
        animation: animation,
        onStatusChanged: _handleRawStatus,
        onDetached: _overlayDetached,
        child: ValueListenableBuilder<bool>(
          valueListenable: _superseded,
          builder: (context, superseded, _) {
            if (superseded && !_controlled) {
              return const SizedBox.shrink();
            }
            return MouseRegion(
              opaque: false,
              onEnter: _handleContentEnter,
              onExit: _handleContentExit,
              child: MergePureButtonSemantics(
                enabled: false,
                child: Builder(
                  builder: (context) {
                    Widget result = ExcludeSemantics(
                      excluding: widget.excludeSemantics || (widget.excludeOverlaySemantics ?? _semanticLabel != null),
                      child: widget.overlayBuilder(context, animation),
                    );
                    if (_controlled && widget.enableTapToDismiss) {
                      result = TapRegion(
                        groupId: _tapRegionGroupId,
                        onTapOutside: (_) => _requestOpen(false),
                        child: result,
                      );
                    }
                    return result;
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
    // OverlayPortal annotates the full-view overlay as a traversal child.
    // Give the sort key to that node so the trigger is read before the panel.
    Object? traversalParent;
    _anchorChildKey.currentContext?.visitAncestorElements((element) {
      final ancestor = element.widget;
      if (ancestor is Semantics && ancestor.properties.traversalParentIdentifier != null) {
        traversalParent = ancestor.properties.traversalParentIdentifier;
        return false;
      }
      return ancestor is! OverlayPortal;
    });
    return traversalParent == null
        ? content
        : Semantics(traversalChildIdentifier: traversalParent, sortKey: const OrdinalSortKey(1), child: content);
  }

  @override
  Widget build(BuildContext context) {
    final label = _semanticLabel;
    final parentOwnsTrigger = MergePureButtonSemantics.isRequested(context);
    final ownsTrigger = label != null && !parentOwnsTrigger;
    // Controlled openings are announced as the owner accepts them. In a
    // handoff the accepted open state has already been announced.
    final suppressRawAnnouncement = _controlled || (_restoringAcceptedOpen && _visible);
    final trigger = Semantics(
      container: ownsTrigger,
      tooltip: ownsTrigger || suppressRawAnnouncement ? label : null,
      sortKey: ownsTrigger ? const OrdinalSortKey(0) : null,
      child: MergePureButtonSemantics(
        enabled: ownsTrigger || parentOwnsTrigger,
        child: ExcludeSemantics(
          excluding: widget.excludeSemantics,
          child: KeyedSubtree(key: _triggerKey, child: widget.child),
        ),
      ),
    );
    Widget result = RawTooltip(
      key: _tooltipKey,
      semanticsTooltip: suppressRawAnnouncement ? null : label,
      tooltipBuilder: _buildTooltip,
      hoverDelay: _warm.value ? Duration.zero : widget.hoverDelay,
      touchDelay: widget.touchDelay,
      dismissDelay: _rawDismissDelay,
      enableTapToDismiss: !_controlled && widget.enableTapToDismiss,
      triggerMode: _controlled ? TooltipTriggerMode.manual : widget.triggerMode,
      enableFeedback: widget.enableFeedback,
      onTriggered: () {
        _activate(dismissOtherRawTooltips: true);
        widget.onTriggered?.call();
      },
      animationStyle: _animationStyle(context),
      positionDelegate: _positionDelegate(Directionality.of(context)),
      child: KeyedSubtree(key: _anchorChildKey, child: _controlled ? const SizedBox.expand() : trigger),
    );
    if (_controlled) {
      // RawTooltip skips hoverDelay when replacing another tooltip. Keep its
      // anchor at the trigger's bounds but out of the pointer hit-test path.
      result = Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handleControlledPointerDown,
        onPointerCancel: _handleControlledPointerCancel,
        child: TapRegion(
          groupId: _tapRegionGroupId,
          behavior: HitTestBehavior.translucent,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(child: IgnorePointer(child: result)),
              trigger,
            ],
          ),
        ),
      );
    }
    return _TooltipPortalSemantics(
      boundary: !parentOwnsTrigger,
      stripTooltip: ownsTrigger,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: _handleFocusChange,
        child: MouseRegion(opaque: false, onEnter: _handleTriggerEnter, onExit: _handleTriggerExit, child: result),
      ),
    );
  }
}

/// Keeps the SDK tooltip's traversal anchor separate from the trigger node.
/// The SDK uses the label for the opening announcement, and the trigger node
/// exposes it in the tree.
class _TooltipPortalSemantics extends SingleChildRenderObjectWidget {
  const _TooltipPortalSemantics({required this.boundary, required this.stripTooltip, required super.child});

  final bool boundary;
  final bool stripTooltip;

  @override
  _RenderTooltipPortalSemantics createRenderObject(BuildContext context) =>
      _RenderTooltipPortalSemantics(boundary, stripTooltip);

  @override
  void updateRenderObject(BuildContext context, _RenderTooltipPortalSemantics renderObject) {
    renderObject.updateConfig(boundary, stripTooltip);
  }
}

class _RenderTooltipPortalSemantics extends RenderProxyBox {
  _RenderTooltipPortalSemantics(this._boundary, this._stripTooltip);

  bool _boundary;
  bool _stripTooltip;

  void updateConfig(bool boundary, bool stripTooltip) {
    if (boundary == _boundary && stripTooltip == _stripTooltip) {
      return;
    }
    _boundary = boundary;
    _stripTooltip = stripTooltip;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = _boundary;
    if (!_boundary) {
      config.childConfigurationsDelegate = _separatePortalAnchors;
    }
  }

  ChildSemanticsConfigurationsResult _separatePortalAnchors(List<SemanticsConfiguration> children) {
    final result = ChildSemanticsConfigurationsResultBuilder();
    for (final child in children) {
      if (child.traversalParentIdentifier case final identifier?) {
        // The trigger can belong to an enclosing control. The portal must
        // keep its own ID even when that control has a portal of its own.
        result
          ..markAsSiblingMergeGroup([SemanticsConfiguration()..traversalParentIdentifier = identifier])
          ..markAsMergeUp(child.copy()..traversalParentIdentifier = null);
      } else {
        result.markAsMergeUp(child);
      }
    }
    return result.build();
  }

  @override
  void assembleSemanticsNode(SemanticsNode node, SemanticsConfiguration config, Iterable<SemanticsNode> children) {
    super.assembleSemanticsNode(node, _stripTooltip ? (config.copy()..tooltip = '') : config, children);
  }
}

class _TooltipOverlay extends StatefulWidget {
  const _TooltipOverlay({
    required this.animation,
    required this.onStatusChanged,
    required this.onDetached,
    required this.child,
  });

  final Animation<double> animation;
  final ValueChanged<AnimationStatus> onStatusChanged;
  final VoidCallback onDetached;
  final Widget child;

  @override
  State<_TooltipOverlay> createState() => _TooltipOverlayState();
}

class _TooltipOverlayState extends State<_TooltipOverlay> {
  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(widget.onStatusChanged);
    widget.onStatusChanged(widget.animation.status);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(widget.onStatusChanged);
    widget.onDetached();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
