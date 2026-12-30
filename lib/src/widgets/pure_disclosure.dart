import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/widgets.dart';

import '../state/collapsible_panel.dart';
import '../state/focusable_detector.dart';
import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/intents.dart';
import '../utils/reduced_motion.dart';

/// Builds a transition around a disclosure panel.
///
/// The [animation] runs from zero to one while the panel opens and from one to
/// zero while it closes. The real panel remains mounted until the closing
/// animation is dismissed.
typedef PureDisclosureTransitionBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Widget child,
);

/// Immutable view passed to [PureDisclosure.builder] and
/// [PureDisclosure.itemBuilder].
class PureDisclosureState extends PureState {
  /// Creates an immutable disclosure state snapshot.
  PureDisclosureState({required super.states, required this.isExpanded});

  /// Whether the disclosure panel is expanded.
  final bool isExpanded;

  /// Returns the nearest [PureDisclosureState] provided by
  /// [PureStateScope].
  static PureDisclosureState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureDisclosureState], if available.
  static PureDisclosureState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest state scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) =>
      PureState.flagsOf<PureDisclosureState>(context);

  /// Returns the nearest state scope's flags, if available.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PureDisclosureState>(context);

  @override
  List<Object?> get props => [...super.props, isExpanded];
}

/// A headless disclosure button controlling one content panel.
///
/// When [expanded] is null, the disclosure owns its expansion state and starts
/// from [defaultExpanded]. When [expanded] is non-null, activation requests a
/// new value through [onExpandedChanged] and the owner remains the source of
/// truth.
///
/// The [builder] decorates the optional static [child]. The [itemBuilder]
/// decorates the complete trigger-and-panel item without changing the trigger
/// hit target. Put independent controls in the [panel], not the trigger.
///
/// When closing a focused panel and moving focus to another [FocusScope],
/// call [FocusNode.requestFocus] on the destination after the closing frame
/// using [WidgetsBinding.addPostFrameCallback]. A request during the rebuild
/// can be superseded by Flutter when it removes focus from the panel.
///
/// ```dart
/// import 'package:flutter/widgets.dart';
/// import 'package:pure_widgets/pure_widgets.dart';
///
/// const details = PureDisclosure(
///   child: Text('Show details'),
///   panel: Text('Order details'),
/// );
/// ```
class PureDisclosure extends StatefulWidget {
  /// Creates a headless disclosure.
  const PureDisclosure({
    required this.panel,
    super.key,
    this.child,
    this.builder,
    this.itemBuilder,
    this.expanded,
    this.defaultExpanded = false,
    this.onExpandedChanged,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChanged,
    this.onHoverChanged,
    this.onPressChanged,
    this.semanticLabel,
    this.semanticHint,
    this.excludeSemantics = false,
    this.transitionBuilder,
    this.animationStyle = const AnimationStyle(
      curve: Curves.ease,
      duration: Duration(milliseconds: 200),
      reverseDuration: Duration(milliseconds: 200),
    ),
  }) : assert(child != null || builder != null, 'Either child or builder must be provided.');

  /// Static content supplied to [builder], or used directly as the trigger.
  final Widget? child;

  /// Builds the trigger using the current [PureDisclosureState].
  final ValueWidgetBuilder<PureDisclosureState>? builder;

  /// Content controlled by the disclosure trigger.
  final Widget panel;

  /// Builds a presentation wrapper around the assembled trigger and panel.
  ///
  /// The callback context is below the disclosure state scope. The supplied
  /// child must remain in the returned subtree to preserve behavior.
  final ValueWidgetBuilder<PureDisclosureState>? itemBuilder;

  /// Whether the panel is expanded when controlled, or null when uncontrolled.
  final bool? expanded;

  /// Initial expansion for an uncontrolled disclosure.
  ///
  /// Changes after initialization are ignored.
  final bool defaultExpanded;

  /// Called once with the new value requested by trigger activation.
  ///
  /// In controlled mode the panel changes only when [expanded] changes, and a
  /// null callback makes the trigger read-only. In uncontrolled mode the
  /// disclosure updates its value before notifying this callback.
  final ValueChanged<bool>? onExpandedChanged;

  /// Whether disclosure-trigger interaction is enabled.
  ///
  /// Disabling the trigger does not disable controls in an expanded [panel].
  final bool enabled;

  /// Mouse cursor used while the trigger is interactive.
  final MouseCursor mouseCursor;

  /// Whether activation provides platform feedback.
  final bool enableFeedback;

  /// Focus node associated with the trigger.
  final FocusNode? focusNode;

  /// Whether the trigger requests focus when first built.
  final bool autofocus;

  /// Called when trigger focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Called when trigger hover changes.
  final ValueChanged<bool>? onHoverChanged;

  /// Called when trigger press state changes.
  final ValueChanged<bool>? onPressChanged;

  /// Accessible name that replaces trigger-descendant semantics when non-empty.
  final String? semanticLabel;

  /// Additional context announced with the trigger's accessible name.
  final String? semanticHint;

  /// Whether to hide the trigger and panel from the semantics tree.
  ///
  /// This does not change pointer or keyboard behavior.
  final bool excludeSemantics;

  /// Optional transition applied to the panel.
  ///
  /// Without a transition builder, expansion and collapse are immediate.
  /// They are also immediate when [MediaQueryData.disableAnimations] or
  /// [MediaQueryData.reduceMotion] is set. A running transition snaps to its
  /// end when either setting takes effect.
  final PureDisclosureTransitionBuilder? transitionBuilder;

  /// Curves and durations used by [transitionBuilder].
  final AnimationStyle animationStyle;

  @override
  State<PureDisclosure> createState() => _PureDisclosureState();
}

class _PureDisclosureState extends State<PureDisclosure>
    with
        WidgetStatesMixin<PureDisclosure>,
        FocusNodeMixin<PureDisclosure>,
        SingleTickerProviderStateMixin<PureDisclosure> {
  static int _nextPanelSemanticsIdentifier = 0;

  Timer? _keyboardPressTimer;
  late String _panelSemanticsIdentifier = _newPanelSemanticsIdentifier();
  final GlobalKey? _webTriggerSubtreeKey = kIsWeb ? GlobalKey() : null;
  late final AnimationController _animationController;
  late CurvedAnimation _animation;
  late bool _uncontrolledExpanded;
  late bool _panelMounted;
  late bool _panelSemanticsReady;
  int _webTriggerSemanticsGeneration = 0;
  bool _animationsDisabled = false;
  int _transitionGeneration = 0;

  bool get _isControlled => widget.expanded != null;

  bool get _isExpanded => widget.expanded ?? _uncontrolledExpanded;

  bool get _isInteractive => widget.enabled && (!_isControlled || widget.onExpandedChanged != null);

  bool get _shouldAnimate =>
      widget.transitionBuilder != null && widget.animationStyle != AnimationStyle.noAnimation && !_animationsDisabled;

  static String _newPanelSemanticsIdentifier() => 'pure-disclosure-panel-${_nextPanelSemanticsIdentifier++}';

  Duration get _forwardDuration => widget.animationStyle.duration ?? const Duration(milliseconds: 200);

  Duration get _reverseDuration => widget.animationStyle.reverseDuration ?? const Duration(milliseconds: 200);

  Curve get _forwardCurve => widget.animationStyle.curve ?? Curves.ease;

  Curve get _reverseCurve => widget.animationStyle.reverseCurve ?? _forwardCurve.flipped;

  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  @override
  void initializeWidgetStates() {
    updateDisabledState(!_isInteractive);
    updateSelectedState(_isExpanded, null);
  }

  @override
  void initState() {
    // WidgetStatesMixin initializes state from _isExpanded in super.initState.
    _uncontrolledExpanded = widget.defaultExpanded;
    _panelMounted = _isExpanded;
    _panelSemanticsReady = _isExpanded;
    super.initState();
    _animationController = AnimationController(
      value: _isExpanded ? 1 : 0,
      duration: _forwardDuration,
      reverseDuration: _reverseDuration,
      vsync: this,
    );
    _animation = _createAnimation();
  }

  CurvedAnimation _createAnimation() =>
      CurvedAnimation(parent: _animationController, curve: _forwardCurve, reverseCurve: _reverseCurve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // View's MediaQuery publishes both platform accessibility flags, so no
    // separate binding observer is needed.
    final animationsDisabled = reducedMotionOf(context);
    if (_animationsDisabled == animationsDisabled) {
      return;
    }
    _animationsDisabled = animationsDisabled;
    if (_animationsDisabled) {
      _applyExpansion();
    }
  }

  @override
  void didUpdateWidget(covariant PureDisclosure oldWidget) {
    final oldExpanded = oldWidget.expanded ?? _uncontrolledExpanded;

    if (oldWidget.expanded != null && !_isControlled) {
      _uncontrolledExpanded = oldExpanded;
    }
    // The mixin derives selected and disabled states from the new value.
    super.didUpdateWidget(oldWidget);

    if (widget.animationStyle != oldWidget.animationStyle) {
      _animationController
        ..duration = _forwardDuration
        ..reverseDuration = _reverseDuration;
      _animation.dispose();
      _animation = _createAnimation();
    }

    if (!_isInteractive) {
      _cleanupKeyboardPress();
      releasePressWhenDisabled(disabled: () => !_isInteractive, onPressChanged: widget.onPressChanged);
    }

    if (oldExpanded != _isExpanded) {
      _refreshPanelSemanticsRelationship();
    }
    if (oldExpanded != _isExpanded ||
        oldWidget.transitionBuilder != widget.transitionBuilder ||
        oldWidget.animationStyle != widget.animationStyle) {
      _applyExpansion();
    }
  }

  void _cleanupKeyboardPress() {
    _keyboardPressTimer?.cancel();
    _keyboardPressTimer = null;
  }

  void _requestToggle() {
    if (!_isInteractive) {
      return;
    }
    final nextExpanded = !_isExpanded;

    if (!_isControlled) {
      _uncontrolledExpanded = nextExpanded;
      _refreshPanelSemanticsRelationship();
      updateSelectedState(nextExpanded, null);
      _applyExpansion();
    }

    widget.onExpandedChanged?.call(nextExpanded);
  }

  void _refreshPanelSemanticsRelationship() {
    if (!kIsWeb) {
      _panelSemanticsReady = _isExpanded;
      return;
    }

    _panelSemanticsReady = false;
    if (!_isExpanded) {
      return;
    }
    _panelSemanticsIdentifier = _newPanelSemanticsIdentifier();
    _scheduleWebPanelSemanticsRelationship();
  }

  void _scheduleWebPanelSemanticsRelationship() {
    // Flutter web resolves controlsNodes to a DOM node ID when the semantics
    // update arrives, so wait until the remounted panel has registered itself.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isExpanded || _panelSemanticsReady) {
        return;
      }
      setState(() {
        // Recreate the trigger semantics boundary because Flutter web does
        // not re-resolve controlsNodes there after its target remounts.
        _webTriggerSemanticsGeneration += 1;
        _panelSemanticsReady = true;
      });
    });
  }

  void _handleTap() {
    if (!_isInteractive) {
      return;
    }
    if (widget.enableFeedback) {
      Feedback.forTap(context);
    }
    _requestToggle();
  }

  void _handleKeyboardActivation() {
    if (!_isInteractive) {
      return;
    }
    _handleTap();
    // A pointer press owns the visual state; keyboard activation still works.
    if (isPressed && _keyboardPressTimer == null) {
      return;
    }
    _cleanupKeyboardPress();
    _keyboardPressTimer = Timer(const Duration(milliseconds: 100), () {
      _keyboardPressTimer = null;
      updatePressState(false, widget.onPressChanged);
    });
    updatePressState(true, widget.onPressChanged);
  }

  void _startPointerPress(TapDownDetails _) {
    _cleanupKeyboardPress();
    updatePressState(true, widget.onPressChanged);
  }

  void _applyExpansion() {
    final generation = ++_transitionGeneration;
    if (!_shouldAnimate) {
      _animationController
        ..stop()
        ..value = _isExpanded ? 1 : 0;
      _panelMounted = _isExpanded;

      return;
    }

    if (_isExpanded) {
      _panelMounted = true;
      _animationController.forward();

      return;
    }

    unawaited(_reverseAndUnmount(generation));
  }

  Future<void> _reverseAndUnmount(int generation) async {
    try {
      // orCancel: a plain TickerFuture never completes when a reopen cancels
      // the reverse, leaving this chain pending forever.
      await _animationController.reverse().orCancel;
    } on TickerCanceled {
      return; // superseded by a reopen
    }
    if (!mounted || generation != _transitionGeneration || _isExpanded) {
      return;
    }
    setState(() => _panelMounted = false);
  }

  Widget _buildPanel(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    identifier: _panelSemanticsIdentifier,
    // Keep the relationship target registered even if the transition hides
    // its child's semantics (for example, a fade at zero opacity).
    child: widget.transitionBuilder?.call(context, _animation, widget.panel) ?? widget.panel,
  );

  @override
  void deactivate() {
    super.deactivate();
    _cleanupKeyboardPress();
    // The state mixin defers the release callback until after the tree unlocks.
    updatePressState(false, widget.onPressChanged);
  }

  @override
  void dispose() {
    _cleanupKeyboardPress();
    _animation.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disclosureState = PureDisclosureState(states: widgetStates, isExpanded: _isExpanded);

    final scopedItem = PureStateScope<PureDisclosureState>(
      value: disclosureState,
      child: Builder(
        builder: (context) {
          final trigger = widget.builder?.call(context, disclosureState, widget.child) ?? widget.child!;
          final semanticLabel = widget.semanticLabel;
          final hasReplacementLabel = semanticLabel?.trim().isNotEmpty ?? false;
          final triggerContent = GestureDetector(
            onTapDown: _isInteractive ? _startPointerPress : null,
            onTapUp: _isInteractive ? (_) => updatePressState(false, widget.onPressChanged) : null,
            onTap: _isInteractive ? _handleTap : null,
            onTapCancel: _isInteractive ? () => updatePressState(false, widget.onPressChanged) : null,
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            // Only replace the trigger content's semantics, not the focus
            // action and focused state contributed by the detector.
            child: ExcludeSemantics(excluding: hasReplacementLabel, child: trigger),
          );

          final focusableTrigger = PureFocusableDetector(
            key: _webTriggerSubtreeKey,
            enabled: _isInteractive,
            autofocus: widget.autofocus,
            onFocusChanged: (focused) => updateFocusState(focused, widget.onFocusChanged),
            onHoverChanged: (hovered) => updateHoverState(hovered, widget.onHoverChanged),
            focusNode: effectiveFocusNode,
            mouseCursor: _isInteractive ? widget.mouseCursor : SystemMouseCursors.basic,
            shortcuts: PureIntentActions.button.shortcuts,
            actions: PureIntentActions.button.actions(onPressed: _handleKeyboardActivation),
            child: triggerContent,
          );

          final semanticTrigger = Semantics(
            key: kIsWeb ? ValueKey(_webTriggerSemanticsGeneration) : null,
            container: true,
            enabled: _isInteractive,
            button: true,
            expanded: _isExpanded,
            controlsNodes: _isExpanded && _panelSemanticsReady ? {_panelSemanticsIdentifier} : null,
            label: hasReplacementLabel ? semanticLabel : null,
            hint: widget.semanticHint,
            onTap: _isInteractive ? _handleTap : null,
            child: focusableTrigger,
          );

          final assembledItem = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              semanticTrigger,
              CollapsiblePanel(
                expanded: _isExpanded,
                triggerFocusNode: _isInteractive ? effectiveFocusNode : null,
                child: _panelMounted ? _buildPanel(context) : const SizedBox.shrink(),
              ),
            ],
          );
          final itemBuilder = widget.itemBuilder;

          return itemBuilder == null ? assembledItem : itemBuilder(context, disclosureState, assembledItem);
        },
      ),
    );

    return ExcludeSemantics(excluding: widget.excludeSemantics, child: scopedItem);
  }
}
