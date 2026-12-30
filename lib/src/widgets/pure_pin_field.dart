import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/pure_state.dart';
import '../state/state_scope.dart';
import '../utils/redacted_text_controller.dart';
import '../utils/reduced_motion.dart';
import 'pure_text_field.dart';

/// Visual status of a [PurePinField].
enum PurePinFieldStatus {
  /// Normal input state.
  idle,

  /// Error state: runs the error animation, then clears the input and fires
  /// [PurePinField.onErrorCycleComplete].
  error,

  /// Success state: runs the success animation and freezes the active slot.
  success,
}

/// Builds the assembled pin field around its [slots].
typedef PurePinFieldBuilder = Widget Function(BuildContext context, PurePinFieldState state, List<Widget> slots);

/// Builds one character slot.
typedef PurePinFieldSlotBuilder = Widget Function(BuildContext context, PurePinFieldSlotState state);

/// Immutable view passed to [PurePinField.builder].
class PurePinFieldState extends PureState {
  /// Creates an immutable snapshot of pin-field state.
  PurePinFieldState({
    required super.states,
    required this.value,
    required this.length,
    required this.filledLength,
    required this.activeIndex,
    required this.status,
    required this.isComplete,
    required this.isReadOnly,
    required this.errorAnimationValue,
    required this.successAnimationValue,
  });

  /// The current normalized one-time code, or null for a secret PIN.
  ///
  /// Only [PurePinField.otp] provides it. Read a secret through
  /// [PurePinField.controller] or the field's callbacks instead.
  final String? value;

  /// The total number of slots.
  final int length;

  /// How many slots are filled.
  final int filledLength;

  /// The slot awaiting input, or null when unfocused/complete/animating.
  final int? activeIndex;

  /// The current visual status.
  final PurePinFieldStatus status;

  /// Whether every slot is filled.
  final bool isComplete;

  /// Whether input is read-only (or the system keyboard is suppressed).
  final bool isReadOnly;

  /// The error animation progress (0..1).
  final double errorAnimationValue;

  /// The success animation progress (0..1).
  final double successAnimationValue;

  /// Returns the nearest [PurePinFieldState] provided by [PureStateScope].
  static PurePinFieldState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PurePinFieldState] if available.
  static PurePinFieldState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) =>
      PureState.flagsOf<PurePinFieldState>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PurePinFieldState>(context);

  @override
  List<Object?> get props => [
    ...super.props,
    value,
    length,
    filledLength,
    activeIndex,
    status,
    isComplete,
    isReadOnly,
    errorAnimationValue,
    successAnimationValue,
  ];
}

/// Immutable view passed to [PurePinField.slotBuilder] for one slot.
class PurePinFieldSlotState extends PureState {
  /// Creates an immutable snapshot for the slot at [index].
  PurePinFieldSlotState({
    required super.states,
    required this.index,
    required this.character,
    required this.isFilled,
    required this.isActive,
    required this.status,
  });

  /// The slot position.
  final int index;

  /// The character in this slot, or null when it is empty or holds a secret.
  ///
  /// Only [PurePinField.otp] provides it. Use [isFilled] for occupancy.
  final String? character;

  /// Whether this slot holds a character.
  final bool isFilled;

  /// Whether this slot is awaiting input.
  final bool isActive;

  /// The field's visual status.
  final PurePinFieldStatus status;

  /// Returns the nearest [PurePinFieldSlotState] provided by [PureStateScope].
  static PurePinFieldSlotState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PurePinFieldSlotState] if available.
  static PurePinFieldSlotState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns read-only flags from the nearest scope.
  static ValueListenable<Set<WidgetState>> flagsOf(BuildContext context) =>
      PureState.flagsOf<PurePinFieldSlotState>(context);

  /// Returns read-only flags from the nearest scope, if any.
  static ValueListenable<Set<WidgetState>>? maybeFlagsOf(BuildContext context) =>
      PureState.maybeFlagsOf<PurePinFieldSlotState>(context);

  @override
  List<Object?> get props => [...super.props, index, character, isFilled, isActive, status];
}

/// A headless field for PINs and one-time codes.
///
/// The default constructor is for a secret, such as an unlock PIN. The editor is
/// obscured. The snapshots supplied to [builder], [slotBuilder] and their
/// descendants expose slot occupancy and hide the characters. Use [PurePinField.otp] for a
/// one-time code with visible characters and code autofill.
///
/// ```dart
/// import 'package:flutter/widgets.dart';
/// import 'package:pure_widgets/pure_widgets.dart';
///
/// Widget unlockPin(ValueChanged<String> onCompleted) => PurePinField(
///   length: 4,
///   semanticLabel: 'PIN',
///   onCompleted: onCompleted,
///   builder: (context, state, slots) => Row(children: slots),
///   slotBuilder: (context, slot) => Text(slot.isFilled ? '•' : '_'),
/// );
///
/// Widget smsCode(ValueChanged<String> onCompleted) => PurePinField.otp(
///   length: 6,
///   semanticLabel: 'Code from SMS',
///   onCompleted: onCompleted,
///   builder: (context, state, slots) => Row(children: slots),
///   slotBuilder: (context, slot) => Text(slot.character ?? '_'),
/// );
/// ```
///
/// Masking has limits. The plaintext still reaches the owner through
/// [controller], [onChanged] and [onCompleted], the platform input method and
/// any autofill service, and a [contextMenuBuilder] through its
/// [EditableTextState]. A plain [TextEditingController] prints its text in
/// [toString] and in widget dumps. Omit [controller], or supply a subclass that
/// overrides [toString], to keep the secret out of debug output.
///
/// A hidden [PureTextField] handles keyboard input, autofill, and paste. The
/// [builder] and [slotBuilder] draw the visual representation, which is not
/// exposed to assistive technologies. The editor provides a single text-field
/// node instead; set [semanticLabel] and [semanticHint] on that node.
///
/// Input is normalized against [allowedCharacters] (digits by default) and
/// truncated to [length]. When every slot fills, [onCompleted] fires and,
/// unless [unfocusOnComplete] is false, the field unfocuses.
///
/// Setting [status] to [PurePinFieldStatus.error] runs an error cycle: the
/// error animation plays, the input clears after [errorDisplayDuration], and
/// [onErrorCycleComplete] fires — set [status] back to idle there.
class PurePinField extends StatefulWidget {
  /// Creates a headless field for a secret PIN with [length] slots.
  ///
  /// The editor is obscured, and input-method personalization, suggestions and
  /// autocorrection are off.
  PurePinField({
    required this.length,
    required this.builder,
    required this.slotBuilder,
    super.key,
    this.controller,
    this.focusNode,
    this.initialValue,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.showSystemKeyboard = true,
    this.status = PurePinFieldStatus.idle,
    this.allowedCharacters,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.contextMenuBuilder,
    this.onChanged,
    this.onCompleted,
    this.onErrorCycleComplete,
    this.onTap,
    this.unfocusOnComplete = true,
    this.semanticLabel,
    this.semanticHint,
    this.excludeSemantics = false,
    this.stateAnimationDuration,
    this.errorDisplayDuration,
  }) : _isSecret = true {
    _validateConfiguration();
  }

  /// Creates a headless field for a one-time code with [length] slots.
  ///
  /// Builders receive the characters, assistive technologies read the code, and
  /// [autofillHints] defaults to [AutofillHints.oneTimeCode].
  PurePinField.otp({
    required this.length,
    required this.builder,
    required this.slotBuilder,
    super.key,
    this.controller,
    this.focusNode,
    this.initialValue,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.showSystemKeyboard = true,
    this.status = PurePinFieldStatus.idle,
    this.allowedCharacters,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints = const [AutofillHints.oneTimeCode],
    this.contextMenuBuilder,
    this.onChanged,
    this.onCompleted,
    this.onErrorCycleComplete,
    this.onTap,
    this.unfocusOnComplete = true,
    this.semanticLabel,
    this.semanticHint,
    this.excludeSemantics = false,
    this.stateAnimationDuration,
    this.errorDisplayDuration,
  }) : _isSecret = false {
    _validateConfiguration();
  }

  final bool _isSecret;

  /// The number of character slots, which must be positive.
  final int length;

  /// Builds the assembled field around the prebuilt [slotBuilder] slots.
  final PurePinFieldBuilder builder;

  /// Builds one character slot.
  final PurePinFieldSlotBuilder slotBuilder;

  /// The controller for the underlying text value.
  ///
  /// The caller disposes a supplied controller. Its initial and subsequent
  /// values are normalized in place; initialization and configuration changes
  /// do not report [onChanged] or [onCompleted].
  final TextEditingController? controller;

  /// The focus node for the underlying editor.
  ///
  /// The caller disposes a supplied node.
  final FocusNode? focusNode;

  /// The initial value when [controller] is not provided.
  ///
  /// Supplying both throws an [ArgumentError] before the controller is read.
  final String? initialValue;

  /// Whether the field accepts input.
  final bool enabled;

  /// Whether the field is read-only.
  final bool readOnly;

  /// Whether to focus the field when first built.
  final bool autofocus;

  /// Whether tapping the field opens the system keyboard.
  ///
  /// If false, the editor is read-only and a custom input can write through
  /// [controller].
  final bool showSystemKeyboard;

  /// The visual status driving the error/success cycles.
  final PurePinFieldStatus status;

  /// The characters the field accepts, as a single-character pattern.
  ///
  /// Defaults to digits. Pass e.g. `RegExp('[a-zA-Z0-9]')` for alphanumeric
  /// codes. Non-matching characters are stripped from typed and pasted input.
  /// When set, [keyboardType] defaults to [TextInputType.text] instead of
  /// [TextInputType.number].
  final RegExp? allowedCharacters;

  /// Overrides the keyboard type while the editor is writable.
  ///
  /// For a secret, a number keyboard always requests its password variant.
  final TextInputType? keyboardType;

  /// Overrides the keyboard action button.
  final TextInputAction? textInputAction;

  /// Builds the selection context menu used for actions such as Paste.
  ///
  /// If null, the field draws no menu. The caller supplies its appearance;
  /// the PIN field draws no handles or magnifier. On web the browser menu
  /// takes precedence unless disabled through [BrowserContextMenu].
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// Autofill hints for the hidden field.
  ///
  /// [PurePinField.otp] defaults to [AutofillHints.oneTimeCode], which enables
  /// iOS SMS code autofill. A secret has no hints by default and ignores
  /// [AutofillHints.oneTimeCode].
  final Iterable<String>? autofillHints;

  /// Called with the new normalized input value after the frame.
  final ValueChanged<String>? onChanged;

  /// Called once when a new normalized value fills every slot.
  ///
  /// If [onChanged] is set, completion waits until the end of the following
  /// frame. Replacing the value or removing the field cancels that completion.
  /// Selection changes and repeated writes of the same code do not count.
  /// An exception thrown by [onChanged] does not cancel completion.
  final ValueChanged<String>? onCompleted;

  /// Called after an error cycle has cleared the input.
  ///
  /// An unfocused field does not take focus back when the cycle ends.
  final VoidCallback? onErrorCycleComplete;

  /// Called on tap, before focus handling.
  final VoidCallback? onTap;

  /// Whether the field unfocuses itself when [onCompleted] fires.
  ///
  /// Keep it true for OTP screens that submit immediately; set it false when
  /// the user stays on the field (for example to review before submitting).
  final bool unfocusOnComplete;

  /// Semantic label for the field.
  final String? semanticLabel;

  /// Semantic hint for the field.
  final String? semanticHint;

  /// Whether to exclude the field from semantics.
  ///
  /// Hides the editor's role, value, focus, and editing actions without
  /// changing keyboard focus or input. A separate overlay built by
  /// [contextMenuBuilder] retains its own semantics.
  final bool excludeSemantics;

  /// The duration of the error and success animations.
  ///
  /// The field skips these animations when reduced motion is requested.
  /// [errorDisplayDuration] still applies.
  final Duration? stateAnimationDuration;

  /// How long the error state shows before the input clears.
  final Duration? errorDisplayDuration;

  void _validateConfiguration() {
    if (controller != null && initialValue != null) {
      throw ArgumentError('Provide either controller or initialValue, not both.');
    }
    if (length <= 0) {
      throw ArgumentError.value(length, 'length', 'Must be greater than zero.');
    }
  }

  @override
  State<PurePinField> createState() => _PurePinFieldState();
}

class _PurePinFieldState extends State<PurePinField> with TickerProviderStateMixin {
  static const _defaultStateAnimationDuration = Duration(milliseconds: 160);
  static const _defaultErrorDisplayDuration = Duration(milliseconds: 1120);
  static final _digits = RegExp('[0-9]');

  TextEditingController? _controller;
  FocusNode? _focusNode;
  String _lastReportedValue = '';
  bool _isNormalizing = false;
  bool _showTransientError = false;
  bool _reduceMotion = false;
  Timer? _errorTimer;
  int _errorCycleVersion = 0;
  int _focusRefreshVersion = 0;
  int _completionVersion = 0;

  late final AnimationController _errorController = AnimationController(
    vsync: this,
    duration: widget.stateAnimationDuration ?? _defaultStateAnimationDuration,
  )..addListener(_handleAnimationTick);

  late final AnimationController _successController = AnimationController(
    vsync: this,
    duration: widget.stateAnimationDuration ?? _defaultStateAnimationDuration,
  )..addListener(_handleAnimationTick);

  TextEditingController get _effectiveController => widget.controller ?? _controller!;

  // Keep the fallback alive during a swap so the child can hand off focus.
  FocusNode get _effectiveFocusNode => widget.focusNode ?? (_focusNode ??= FocusNode());

  bool get _isReadOnly => widget.readOnly || !widget.showSystemKeyboard;

  RegExp get _characterPattern => widget.allowedCharacters ?? _digits;

  TextInputType get _keyboardType {
    if (_isReadOnly) {
      return TextInputType.none;
    }
    final type = widget.keyboardType ?? (widget.allowedCharacters == null ? TextInputType.number : TextInputType.text);
    if (!widget._isSecret || type.index != TextInputType.number.index) {
      return type;
    }

    // Android ignores obscureText for number input and needs this flag.
    return TextInputType.numberWithOptions(signed: type.signed, decimal: type.decimal, password: true);
  }

  Iterable<String>? get _autofillHints {
    final hints = widget.autofillHints;
    if (!widget._isSecret || hints == null) {
      return hints;
    }
    final allowed = [
      for (final hint in hints)
        if (hint != AutofillHints.oneTimeCode) hint,
    ];

    // Null disables autofill. An empty list would leave it to heuristics.
    return allowed.isEmpty ? null : allowed;
  }

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? RedactedTextEditingController(text: _normalize(widget.initialValue ?? ''));
    // Seed the first snapshot and callback baseline with normalized text,
    // including when the caller supplies the controller.
    _normalizeControllerAfterBuild();
    _effectiveController.addListener(_handleControllerChanged);

    if (widget.status == PurePinFieldStatus.error) {
      _scheduleErrorState();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (widget.autofocus && widget.enabled) {
        _effectiveFocusNode.requestFocus();
      }
      if (widget.status == PurePinFieldStatus.success) {
        _playAnimation(_successController);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reducedMotionOf(context);
    if (_reduceMotion) {
      for (final controller in [_errorController, _successController]) {
        if (controller.isAnimating) {
          controller.value = 1;
        }
      }
    }
  }

  @override
  void didUpdateWidget(covariant PurePinField oldWidget) {
    super.didUpdateWidget(oldWidget);

    final stateAnimationDuration = widget.stateAnimationDuration ?? _defaultStateAnimationDuration;
    if (_errorController.duration != stateAnimationDuration) {
      _errorController.duration = stateAnimationDuration;
    }
    if (_successController.duration != stateAnimationDuration) {
      _successController.duration = stateAnimationDuration;
    }

    if (oldWidget.focusNode != widget.focusNode ||
        oldWidget.enabled != widget.enabled ||
        oldWidget.readOnly != widget.readOnly ||
        oldWidget.showSystemKeyboard != widget.showSystemKeyboard) {
      _focusRefreshVersion++;
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.length != widget.length ||
        (oldWidget._isSecret && !widget._isSecret)) {
      _completionVersion++;
    }
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _controller)?.removeListener(_handleControllerChanged);

      if (oldWidget.controller == null) {
        _controller?.dispose();
      }

      _controller = widget.controller ?? RedactedTextEditingController.fromValue(oldWidget.controller!.value);

      _normalizeControllerAfterBuild();
      _effectiveController.addListener(_handleControllerChanged);
    } else if (oldWidget.length != widget.length || oldWidget.allowedCharacters != widget.allowedCharacters) {
      _normalizeControllerAfterBuild();
    }

    if (oldWidget.status != widget.status) {
      if (oldWidget.status == PurePinFieldStatus.error) {
        _errorCycleVersion++;
        _errorTimer?.cancel();
        _errorTimer = null;
        _errorController.stop();
        _showTransientError = false;
      }
      if (widget.status == PurePinFieldStatus.error) {
        _scheduleErrorState();
      } else if (widget.status == PurePinFieldStatus.success) {
        _playAnimation(_successController);
      }
    }
  }

  @override
  void dispose() {
    _errorTimer?.cancel();
    _errorController
      ..removeListener(_handleAnimationTick)
      ..dispose();
    _successController
      ..removeListener(_handleAnimationTick)
      ..dispose();
    _effectiveController.removeListener(_handleControllerChanged);
    if (widget.controller == null) {
      _controller?.dispose();
    }
    _focusNode?.dispose();
    super.dispose();
  }

  void _playAnimation(AnimationController controller) {
    if (_reduceMotion) {
      controller.value = 1;
    } else {
      unawaited(controller.forward(from: 0));
    }
  }

  void _handleAnimationTick() {
    if (mounted) {
      setState(() {});
    }
  }

  void _handleTap() {
    widget.onTap?.call();
    if (_effectiveFocusNode.hasFocus) {
      unawaited(_refreshTextInputConnection());

      return;
    }

    final node = _effectiveFocusNode..requestFocus();
    final version = ++_focusRefreshVersion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && version == _focusRefreshVersion && node.hasFocus) {
        _showKeyboard();
      }
    });
  }

  void _scheduleErrorState() {
    final version = ++_errorCycleVersion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || version != _errorCycleVersion) {
        return;
      }
      setState(() {
        _showTransientError = true;
      });
      _playAnimation(_errorController);
      _errorTimer = Timer(widget.errorDisplayDuration ?? _defaultErrorDisplayDuration, () {
        _errorTimer = null;
        _clearInput();
        setState(() {
          _showTransientError = false;
        });
        if (_effectiveFocusNode.hasFocus) {
          unawaited(_refreshTextInputConnection());
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && version == _errorCycleVersion) {
            widget.onErrorCycleComplete?.call();
          }
        });
      });
    });
  }

  void _handleControllerChanged() {
    final controller = _effectiveController;
    final normalized = _normalize(controller.text);
    if (normalized != controller.text) {
      // A caller's listener may keep undoing the correction. Correct once per
      // notification instead of recursing.
      if (_isNormalizing) {
        return;
      }
      _isNormalizing = true;
      try {
        controller.value = TextEditingValue(
          text: normalized,
          selection: TextSelection.collapsed(offset: normalized.length),
        );
      } finally {
        _isNormalizing = false;
      }
    }
    // A listener may have replaced the value during the correction.
    _reportValue(_normalize(controller.text));
  }

  void _reportValue(String value) {
    if (value == _lastReportedValue) {
      return;
    }

    _lastReportedValue = value;
    _notifyChanged(value);
  }

  void _normalizeControllerAfterBuild() {
    final controller = _effectiveController;
    _lastReportedValue = _normalize(controller.text);
    if (controller.text == _lastReportedValue) {
      return;
    }
    // A supplied controller can notify an ancestor. Correct its value only
    // after the tree unlocks; builder snapshots normalize independently.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(controller, _effectiveController)) {
        _handleControllerChanged();
      }
    });
  }

  String _normalize(String value) {
    final pattern = _characterPattern;
    return value.characters.where(pattern.hasMatch).take(widget.length).join();
  }

  void _clearInput() {
    if (_effectiveController.text.isEmpty) {
      return;
    }

    _effectiveController.clear();
  }

  void _notifyChanged(String value) {
    final version = ++_completionVersion;
    final complete = value.characters.length == widget.length;
    final controller = _effectiveController;
    final secret = widget._isSecret;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Never hand a secret to a one-time code callback.
      if (!mounted || !identical(controller, _effectiveController) || (secret && !widget._isSecret)) {
        return;
      }
      final onChanged = widget.onChanged;
      if (onChanged == null) {
        if (complete) {
          _complete(value, version);
        }
        return;
      }
      try {
        onChanged(value);
      } finally {
        if (complete && mounted && version == _completionVersion) {
          // Let the parent remove or reconfigure the field in response to onChanged.
          WidgetsBinding.instance.addPostFrameCallback((_) => _complete(value, version));
          WidgetsBinding.instance.ensureVisualUpdate();
        }
      }
    });
  }

  void _complete(String value, int version) {
    if (!mounted || version != _completionVersion || _normalize(_effectiveController.text) != value) {
      return;
    }
    if (widget.unfocusOnComplete) {
      _effectiveFocusNode.unfocus();
    }
    widget.onCompleted?.call(value);
  }

  void _showKeyboard() {
    if (!widget.enabled || widget.readOnly || !widget.showSystemKeyboard) {
      return;
    }

    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  /// Re-establishes the text-input connection with an unfocus → refocus
  /// bounce, then asks the platform to show the keyboard.
  ///
  /// Needed when the field already has focus but the user dismissed the
  /// keyboard: focus alone won't bring it back, and a bare `TextInput.show`
  /// reopens a stale connection on some platforms. Version-guarded so
  /// overlapping taps keep only the latest bounce.
  Future<void> _refreshTextInputConnection() async {
    if (!widget.enabled || widget.readOnly || !widget.showSystemKeyboard) {
      return;
    }

    final version = ++_focusRefreshVersion;
    final node = _effectiveFocusNode;
    final scope = node.enclosingScope;
    node.unfocus();
    await Future<void>.delayed(Duration.zero);
    if (!mounted ||
        version != _focusRefreshVersion ||
        (!node.hasFocus && FocusManager.instance.primaryFocus != scope)) {
      return;
    }

    node.requestFocus();
    await Future<void>.delayed(Duration.zero);
    if (mounted && version == _focusRefreshVersion && node.hasFocus) {
      _showKeyboard();
    }
  }

  PurePinFieldState _buildFieldState(Set<WidgetState> textFieldStates, String value) {
    final filledLength = value.characters.length;
    final isFocused = _effectiveFocusNode.hasFocus;
    final isSuccess = widget.status == PurePinFieldStatus.success;
    final isComplete = filledLength == widget.length;
    final activeIndex = !isFocused || _showTransientError || isSuccess || isComplete ? null : filledLength;

    return PurePinFieldState(
      states: {...textFieldStates, if (_showTransientError) WidgetState.error, if (isSuccess) WidgetState.selected},
      value: widget._isSecret ? null : value,
      length: widget.length,
      filledLength: filledLength,
      activeIndex: activeIndex,
      status: widget.status,
      isComplete: isComplete,
      isReadOnly: _isReadOnly,
      errorAnimationValue: _errorController.value,
      successAnimationValue: _successController.value,
    );
  }

  PurePinFieldSlotState _buildSlotState(PurePinFieldState fieldState, int index, String? character) {
    final isFilled = index < fieldState.filledLength;
    final isActive = fieldState.activeIndex == index;
    final states = <WidgetState>{...fieldState.states}..remove(WidgetState.focused);

    if (isActive) {
      states.add(WidgetState.focused);
    }

    return PurePinFieldSlotState(
      states: states,
      index: index,
      character: character,
      isFilled: isFilled,
      isActive: isActive,
      status: fieldState.status,
    );
  }

  bool _hovered = false;
  bool _pressed = false;

  Widget _buildVisualField(BuildContext context, Widget? child) {
    final states = <WidgetState>{
      if (!widget.enabled) WidgetState.disabled,
      if (_effectiveFocusNode.hasFocus) WidgetState.focused,
      if (widget.enabled && _hovered) WidgetState.hovered,
      if (widget.enabled && _pressed) WidgetState.pressed,
      if (_showTransientError) WidgetState.error,
    };
    final value = _normalize(_effectiveController.text);
    final fieldState = _buildFieldState(states, value);
    // Only a one-time code hands its characters to the slots.
    final characters = widget._isSecret ? const <String>[] : value.characters.toList(growable: false);
    final slots = List<Widget>.generate(widget.length, (index) {
      final slotState = _buildSlotState(fieldState, index, index < characters.length ? characters[index] : null);

      return PureStateScopeBuilder(
        value: slotState,
        builder: (context, state, child) => widget.slotBuilder(context, state),
      );
    });

    return ExcludeSemantics(
      child: PureStateScope(
        value: PureTextFieldState(
          states: states,
          text: widget._isSecret ? '•' * fieldState.filledLength : value,
          hasText: fieldState.filledLength > 0,
          isReadOnly: _isReadOnly,
        ),
        child: PureStateScopeBuilder(
          value: fieldState,
          builder: (context, state, child) => widget.builder(context, state, slots),
        ),
      ),
    );
  }

  Widget _buildEditor(BuildContext context, PureTextFieldState state, Widget editableText) {
    final accessibleEditor = widget.enabled && _isReadOnly
        ? MergeSemantics(
            child: Semantics(onTap: _handleTap, child: editableText),
          )
        : editableText;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: widget.enabled ? _handleTap : null,
      // Keep painting the menu anchor while the field handles taps.
      child: _NonHitTestableEditor(child: accessibleEditor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editor = DefaultSelectionStyle.merge(
      selectionColor: const Color(0x00000000),
      child: PureTextField(
        controller: _effectiveController,
        focusNode: _effectiveFocusNode,
        enabled: widget.enabled,
        error: _showTransientError,
        readOnly: _isReadOnly,
        autofocus: widget.autofocus,
        keyboardType: _keyboardType,
        textInputAction: widget.textInputAction ?? TextInputAction.done,
        autofillHints: _autofillHints,
        obscureText: widget._isSecret,
        enableIMEPersonalizedLearning: !widget._isSecret,
        contextMenuBuilder: widget.contextMenuBuilder,
        // The slot UI is not part of the editor, so there is nothing to magnify.
        magnifierConfiguration: TextMagnifierConfiguration.disabled,
        enableSuggestions: false,
        autocorrect: false,
        showCursor: false,
        cursorColor: const Color(0x00000000),
        scrollPadding: EdgeInsets.zero,
        style: const TextStyle(color: Color(0x00000000), fontSize: 1, height: 1),
        inputFormatters: [
          FilteringTextInputFormatter.allow(_characterPattern),
          LengthLimitingTextInputFormatter(widget.length),
        ],
        onTap: widget.onTap,
        semanticLabel: widget.semanticLabel,
        semanticHint: widget.semanticHint,
        excludeSemantics: widget.excludeSemantics,
        onHoverChanged: (value) => setState(() => _hovered = value),
        onPressChanged: (value) {
          // A press can be released after the editor has unmounted.
          if (mounted) {
            setState(() => _pressed = value);
          }
        },
        builder: _buildEditor,
      ),
    );

    // Keep the editor and its plaintext scope out of both visual builders'
    // ancestor chains. The slots determine the size of the input surface.
    return TextFieldTapRegion(
      child: Stack(
        alignment: Alignment.center,
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([_effectiveController, _effectiveFocusNode]),
            builder: _buildVisualField,
          ),
          Positioned.fill(child: editor),
        ],
      ),
    );
  }
}

// IgnorePointer would also remove actions from the editor's semantics node.
// Skip only hit testing, leaving the outer detector in charge of gestures.
class _NonHitTestableEditor extends SingleChildRenderObjectWidget {
  const _NonHitTestableEditor({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNonHitTestableEditor();
}

class _RenderNonHitTestableEditor extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}
