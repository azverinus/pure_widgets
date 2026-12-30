import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../state/focusable_detector.dart';
import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/intents.dart';
import '../utils/merge_pure_button_semantics.dart';

/// Immutable view passed to [PureButton.builder].
class PureButtonState extends PureState {
  /// Creates an immutable snapshot of button interaction [states].
  PureButtonState({required super.states});

  /// Returns the nearest [PureButtonState] provided by [PureStateScope].
  static PureButtonState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureButtonState], if available.
  static PureButtonState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest state scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) => PureState.flagsOf<PureButtonState>(context);

  /// Returns the nearest state scope's flags, if available.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PureButtonState>(context);

  @override
  List<Object?> get props => [...super.props];
}

/// A headless button without visuals that provides interaction states.
///
/// The [builder] receives a [PureButtonState] with interaction states.
/// A standalone button owns its accessibility actions and keyboard focus in
/// one semantics node, unless [excludeSemantics] is true.
///
/// Enter, Numpad Enter and Space activate the button: they call [onPressed],
/// or [onLongPress] when [onPressed] is null, so a long-press-only button
/// stays usable from the keyboard. A held key repeats [onPressed] (as Material
/// buttons do) but fires the [onLongPress] fallback once per key press. The
/// fallback is keyboard-only: assistive technologies get the long-press
/// semantics action, as with Material buttons. The same holds for Select and
/// Game Button A on platforms where `WidgetsApp` binds them to activation.
///
/// Supply [child], [builder], or both. The builder receives the original
/// child, or `null` if omitted. Use one button for a single action; place
/// independent actions beside it, not inside it.
///
/// See also:
/// - [GestureDetector], for direct gesture handling without button semantics.
class PureButton extends StatefulWidget {
  /// Creates a headless button.
  const PureButton({
    super.key,
    this.child,
    this.onPressed,
    this.onLongPress,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChanged,
    this.onHoverChanged,
    this.onPressChanged,
    this.builder,
    this.focusOnPress = false,
    this.tooltip,
    this.semanticLabel,
    this.semanticHint,
    this.excludeSemantics = false,
  }) : assert(child != null || builder != null, 'Either child or builder must be provided');

  /// The button content.
  final Widget? child;

  /// Called when the button is tapped.
  final VoidCallback? onPressed;

  /// Called when the button is long-pressed.
  final VoidCallback? onLongPress;

  /// Called when focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Called when hover changes.
  final ValueChanged<bool>? onHoverChanged;

  /// Called when the pressed state changes.
  ///
  /// When the button stops being interactive while pressed, the pressed state
  /// clears at once and `false` is reported after the frame.
  final ValueChanged<bool>? onPressChanged;

  /// Builds the button using the current [PureButtonState].
  final ValueWidgetBuilder<PureButtonState>? builder;

  /// Whether the button is enabled.
  ///
  /// The button is interactive only when enabled and at least one of
  /// [onPressed] or [onLongPress] is non-null; otherwise it reports
  /// [WidgetState.disabled], like a Material button without callbacks.
  final bool enabled;

  /// The mouse cursor when enabled.
  final MouseCursor mouseCursor;

  /// Whether to provide haptic feedback on interactions.
  final bool enableFeedback;

  /// The focus node for the button.
  final FocusNode? focusNode;

  /// Whether to autofocus.
  final bool autofocus;

  /// Whether to request focus when pressed.
  final bool focusOnPress;

  /// Tooltip text for accessibility.
  final String? tooltip;

  /// Semantic label for the button.
  ///
  /// When non-null, replaces all descendant semantics, including the text of
  /// [child] and the actions of any nested control. Place an independent
  /// action, such as a chip's remove button, beside this button.
  final String? semanticLabel;

  /// Additional context announced with the button's accessible name.
  ///
  /// Lives on the same Semantics node as the button role, label, enabled
  /// state, and tap/long-press actions. Do not wrap the button in another
  /// Semantics node just to attach a hint.
  final String? semanticHint;

  /// Whether to exclude this widget from the semantic tree.
  ///
  /// When true, the widget and its children are hidden from accessibility services.
  final bool excludeSemantics;

  @override
  State<PureButton> createState() => _PureButtonState();
}

class _PureButtonState extends State<PureButton> with WidgetStatesMixin<PureButton>, FocusNodeMixin<PureButton> {
  Timer? _keyboardPressTimer;
  bool _tapCancelPending = false;
  // A long press the recognizer accepted and has not ended yet. Its
  // callbacks stay wired until it ends, even if onLongPress goes away.
  bool _longPressActive = false;

  bool get _hasPressAction => widget.onPressed != null;

  bool get _hasLongPressAction => widget.onLongPress != null;

  bool get _isInteractive => widget.enabled && (_hasPressAction || _hasLongPressAction);

  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  void _cleanupKeyboardTimer() {
    _keyboardPressTimer?.cancel();
    _keyboardPressTimer = null;
  }

  /// Keyboard activation prefers tap, falling back to long-press so a
  /// long-press-only button stays keyboard-accessible instead of being
  /// focusable but inert.
  void _handleKeyboardActivation() {
    if (!widget.enabled) {
      return;
    }

    // A pointer press in progress owns the pressed state; no flash over it.
    final pointerPressed = isPressed && _keyboardPressTimer == null;

    if (_hasPressAction) {
      if (widget.enableFeedback) {
        Feedback.forTap(context);
      }
      widget.onPressed!();
    } else if (_hasLongPressAction) {
      if (widget.enableFeedback) {
        Feedback.forLongPress(context);
      }
      widget.onLongPress!();
    } else {
      return;
    }

    if (pointerPressed) {
      return;
    }

    updatePressState(true, widget.onPressChanged);

    _cleanupKeyboardTimer();
    _keyboardPressTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) {
        updatePressState(false, widget.onPressChanged);
      }
      _keyboardPressTimer = null;
    });
  }

  void _handleTap() {
    if (!widget.enabled || widget.onPressed == null) {
      return;
    }

    if (widget.enableFeedback) {
      Feedback.forTap(context);
    }
    widget.onPressed!();
  }

  void _handleLongPress() {
    if (!widget.enabled) {
      return;
    }

    if (widget.enableFeedback && widget.onLongPress != null) {
      Feedback.forLongPress(context);
    }

    widget.onLongPress?.call();
  }

  void _onPressStart(TapDownDetails details) {
    if (widget.focusOnPress) {
      requestEffectiveFocus();
    }
    // A keyboard flash still running would clear this press under the finger.
    _cleanupKeyboardTimer();
    updatePressState(true, widget.onPressChanged);
  }

  void _onPressEnd() {
    updatePressState(false, widget.onPressChanged);
  }

  void _onTapCancel() {
    if (!_hasLongPressAction) {
      _onPressEnd();

      return;
    }
    // When the long press wins the arena, the tap is cancelled right before
    // onLongPressStart in the same call. Release only if no long press
    // follows, so the pressed state does not blink off and on.
    _tapCancelPending = true;
    scheduleMicrotask(() {
      if (!_tapCancelPending) {
        return;
      }
      _tapCancelPending = false;
      if (mounted) {
        _onPressEnd();
      }
    });
  }

  void _onLongPressStart(LongPressStartDetails details) {
    _tapCancelPending = false;
    _longPressActive = true;
    _cleanupKeyboardTimer();
    updatePressState(true, widget.onPressChanged);
  }

  void _onLongPressEnd() {
    _endLongPress();
    _onPressEnd();
  }

  void _endLongPress() {
    if (!_longPressActive) {
      return;
    }
    _longPressActive = false;
    if (mounted) {
      // Drops the long-press recognizer if onLongPress went away meanwhile.
      setState(() {});
    }
  }

  // An accepted long press gets no callback when the pointer is cancelled
  // (the system took the touch): release the press here.
  void _onPointerCancel(PointerCancelEvent event) {
    _tapCancelPending = false;
    _endLongPress();
    if (_keyboardPressTimer == null) {
      _onPressEnd();
    }
  }

  @override
  void initializeWidgetStates() {
    updateDisabledState(!_isInteractive);
  }

  @override
  void didUpdateWidget(covariant PureButton oldWidget) {
    super.didUpdateWidget(oldWidget);

    final wasInteractive = oldWidget.enabled && (oldWidget.onPressed != null || oldWidget.onLongPress != null);

    if (wasInteractive != _isInteractive) {
      updateDisabledState(!_isInteractive);

      if (!_isInteractive) {
        _cleanupKeyboardTimer();
        _longPressActive = false;
        releasePressWhenDisabled(disabled: () => !_isInteractive, onPressChanged: widget.onPressChanged);
      }
    }
  }

  @override
  void dispose() {
    _cleanupKeyboardTimer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonState = PureButtonState(states: widgetStates);

    // The long-press recognizer joins the arena only when there is a long
    // press to handle; otherwise it would swallow a slow tap.
    final longPressable = _isInteractive && (_hasLongPressAction || _longPressActive);
    final gestureDetector = GestureDetector(
      onTapDown: _isInteractive ? _onPressStart : null,
      onTapUp: _isInteractive ? (_) => _onPressEnd() : null,
      onTap: _isInteractive ? _handleTap : null,
      onTapCancel: _isInteractive ? _onTapCancel : null,
      onLongPress: longPressable ? _handleLongPress : null,
      onLongPressStart: longPressable ? _onLongPressStart : null,
      onLongPressEnd: longPressable ? (_) => _onLongPressEnd() : null,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: PureStateScopeBuilder(value: buttonState, builder: widget.builder, child: widget.child),
    );
    final pointerTracker = Listener(onPointerCancel: _isInteractive ? _onPointerCancel : null, child: gestureDetector);

    final focusable = PureFocusableDetector(
      enabled: _isInteractive,
      autofocus: widget.autofocus,
      onFocusChanged: (focused) {
        updateFocusState(focused, widget.onFocusChanged);
      },
      onHoverChanged: (hovered) {
        updateHoverState(hovered, widget.onHoverChanged);
      },
      focusNode: effectiveFocusNode,
      mouseCursor: _isInteractive ? widget.mouseCursor : SystemMouseCursors.basic,
      shortcuts: _hasPressAction ? PureIntentActions.button.shortcuts : PureIntentActions.button.nonRepeatingShortcuts,
      actions: PureIntentActions.button.actions(onPressed: _handleKeyboardActivation),
      child: ExcludeSemantics(excluding: widget.semanticLabel != null, child: pointerTracker),
    );

    // The button node wraps the focus detector so the role, actions and focus
    // share one node. Under an enclosing [MergePureButtonSemantics] scope the
    // node merges into the trigger's node instead of being a boundary.
    return ExcludeSemantics(
      excluding: widget.excludeSemantics,
      child: Semantics(
        container: !MergePureButtonSemantics.isRequested(context),
        enabled: _isInteractive,
        button: true,
        label: widget.semanticLabel,
        hint: widget.semanticHint,
        tooltip: widget.tooltip,
        onTap: _isInteractive && _hasPressAction ? _handleTap : null,
        onLongPress: _isInteractive && _hasLongPressAction ? _handleLongPress : null,
        child: focusable,
      ),
    );
  }
}
