import 'dart:ui' as ui show BoxHeightStyle, BoxWidthStyle;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show TextMagnifier;

import '../state/pure_state.dart';
import '../state/state_mixins.dart';
import '../state/state_scope.dart';
import '../utils/redacted_text_controller.dart';

/// Builds a text-field surface around the supplied [editableText] widget.
typedef PureTextFieldBuilder = Widget Function(BuildContext context, PureTextFieldState value, Widget editableText);

/// Immutable view passed to [PureTextField.builder].
class PureTextFieldState extends PureState {
  /// Creates an immutable snapshot of text-field state.
  PureTextFieldState({required super.states, required this.text, required this.hasText, required this.isReadOnly});

  /// The current text value.
  final String text;

  /// Whether the text field has text content.
  final bool hasText;

  /// Whether the text field is read-only.
  final bool isReadOnly;

  /// Returns the nearest [PureTextFieldState] provided by [PureStateScope].
  static PureTextFieldState of(BuildContext context) => PureState.of(context);

  /// Returns the nearest [PureTextFieldState] if one is available.
  static PureTextFieldState? maybeOf(BuildContext context) => PureState.maybeOf(context);

  /// Returns the [WidgetStatesController] from the nearest scope.
  static WidgetStatesController controllerOf(BuildContext context) =>
      PureState.controllerOf<PureTextFieldState>(context);

  /// Returns the [WidgetStatesController] from the nearest scope, if any.
  static WidgetStatesController? maybeControllerOf(BuildContext context) =>
      PureState.maybeControllerOf<PureTextFieldState>(context);

  /// Whether the text field is empty.
  bool get isEmpty => !hasText;

  @override
  List<Object?> get props => [...super.props, text, hasText, isReadOnly];
}

/// Headless, builder-first text input built on [EditableText].
///
/// Caret shape, selection color, and cursor offset follow the platform unless
/// overridden. Use [builder] to decorate the editable child, [selectionControls]
/// to draw selection handles, and [contextMenuBuilder] to supply an editing menu.
///
/// ```dart
/// import 'package:flutter/widgets.dart';
/// import 'package:pure_widgets/pure_widgets.dart';
///
/// Widget emailField(TextEditingController controller) => PureTextField(
///   controller: controller,
///   keyboardType: TextInputType.emailAddress,
///   semanticLabel: 'Email',
///   builder: (context, state, editableText) => DecoratedBox(
///     decoration: BoxDecoration(border: Border.all()),
///     child: editableText,
///   ),
/// );
/// ```
class PureTextField extends StatefulWidget {
  /// Creates a headless text field backed by [EditableText].
  const PureTextField({
    required this.builder,
    super.key,
    this.groupId = EditableText, // Keeps parity with EditableText default.
    this.controller,
    this.focusNode,
    this.undoController,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.readOnly = false,
    this.showCursor,
    this.autofocus = false,
    this.obscuringCharacter = '•',
    this.obscureText = false,
    this.autocorrect = true,
    SmartDashesType? smartDashesType,
    SmartQuotesType? smartQuotesType,
    this.enableSuggestions = true,
    this.maxLines = 1,
    this.minLines,
    this.expands = false,
    this.maxLength,
    this.maxLengthEnforcement,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onAppPrivateCommand,
    this.inputFormatters,
    this.enabled = true,
    this.error = false,
    this.cursorWidth = 2.0,
    this.cursorHeight,
    this.cursorRadius,
    this.cursorOpacityAnimates,
    this.cursorColor, // override adaptive color if needed
    this.selectionHeightStyle = ui.BoxHeightStyle.tight,
    this.selectionWidthStyle = ui.BoxWidthStyle.tight,
    this.keyboardAppearance,
    this.scrollPadding = const EdgeInsets.all(20.0),
    this.dragStartBehavior = DragStartBehavior.start,
    this.enableInteractiveSelection = true,
    this.selectionControls,
    this.onTap, // prefer this name for a field tap
    this.onTapAlwaysCalled = false,
    this.onTapChange,
    this.onTapOutside,
    this.scrollController,
    this.scrollPhysics,
    this.autofillHints = const <String>[],
    this.contentInsertionConfiguration,
    this.clipBehavior = Clip.hardEdge,
    this.restorationId,
    this.onTapUpOutside,
    this.stylusHandwritingEnabled = true,
    this.enableIMEPersonalizedLearning = true,
    this.contextMenuBuilder,
    this.canRequestFocus = true,
    this.spellCheckConfiguration,
    this.magnifierConfiguration,
    this.onHoverChange,
    this.onFocusChange,
    this.onPressChange,
    this.style,
    this.ignorePointers,
    this.semanticLabel,
    this.semanticHint,
    this.semanticErrorText,
    this.strutStyle,
    this.excludeSemantics = false,
  }) : assert(obscuringCharacter.length == 1, 'obscuringCharacter must be a single character'),
       smartDashesType = smartDashesType ?? (obscureText ? SmartDashesType.disabled : SmartDashesType.enabled),
       smartQuotesType = smartQuotesType ?? (obscureText ? SmartQuotesType.disabled : SmartQuotesType.enabled),
       assert(maxLines == null || maxLines > 0, 'maxLines must be positive'),
       assert(minLines == null || minLines > 0, 'minLines must be positive'),
       assert(
         (maxLines == null) || (minLines == null) || (maxLines >= minLines),
         "minLines can't be greater than maxLines",
       ),
       assert(
         !expands || (maxLines == null && minLines == null),
         'minLines and maxLines must be null when expands is true.',
       ),
       assert(!obscureText || maxLines == 1, 'Obscured fields cannot be multiline.'),
       assert(maxLength == null || maxLength > 0, 'maxLength must be positive');

  /// The magnifier configuration for this field.
  ///
  /// If null, uses [TextMagnifier.adaptiveMagnifierConfiguration]: a Material
  /// lens on Android, a Cupertino lens on iOS, and no lens elsewhere. Pass
  /// [TextMagnifierConfiguration.disabled] to opt out on every platform.
  final TextMagnifierConfiguration? magnifierConfiguration;

  /// The controller for the text being edited.
  ///
  /// If null, the field owns a restorable controller. Removing a supplied
  /// controller copies its last editing value into the new internal controller.
  /// The caller owns and disposes any supplied controller.
  final TextEditingController? controller;

  /// The focus node for this widget.
  ///
  /// If null, the field owns its focus node. The caller owns and disposes a
  /// supplied node. The field restores the node's original ability to request
  /// focus when the node is replaced or the field is disposed.
  final FocusNode? focusNode;

  /// The undo/redo controller.
  final UndoHistoryController? undoController;

  /// The kind of keyboard to display for this field.
  final TextInputType? keyboardType;

  /// The action button to display on the platform keyboard.
  final TextInputAction? textInputAction;

  /// The automatic capitalization strategy for entered text.
  final TextCapitalization textCapitalization;

  /// How text is aligned horizontally within the field.
  final TextAlign textAlign;

  /// The direction used to interpret and render the text.
  final TextDirection? textDirection;

  /// Whether the field is read-only.
  final bool readOnly;

  /// Whether to show the cursor.
  final bool? showCursor;

  /// Whether the field requests focus when first built.
  final bool autofocus;

  /// The character used for obscuring text.
  final String obscuringCharacter;

  /// Whether to obscure text (for example, passwords).
  ///
  /// Masks every character, including the most recent one, in the rendered
  /// text and the accessible value. The [builder] still
  /// receives the plaintext in [PureTextFieldState.text]. A controller owned by
  /// the field omits its text from debug output, but a plain
  /// [TextEditingController] supplied as [controller] prints its text in
  /// [toString] and in widget dumps.
  final bool obscureText;

  /// Whether to enable autocorrect.
  final bool autocorrect;

  /// The smart dashes type.
  final SmartDashesType smartDashesType;

  /// The smart quotes type.
  final SmartQuotesType smartQuotesType;

  /// Whether to enable suggestions.
  final bool enableSuggestions;

  /// The maximum number of lines.
  final int? maxLines;

  /// The minimum number of lines.
  final int? minLines;

  /// Whether the field expands vertically.
  final bool expands;

  /// The maximum character length.
  final int? maxLength;

  /// How to enforce the maximum length.
  final MaxLengthEnforcement? maxLengthEnforcement;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Called when editing is complete.
  final VoidCallback? onEditingComplete;

  /// Called when the form is submitted.
  final ValueChanged<String>? onSubmitted;

  /// Called for app private commands.
  final AppPrivateCommandCallback? onAppPrivateCommand;

  /// The input formatters to apply.
  final List<TextInputFormatter>? inputFormatters;

  /// Whether the field is enabled.
  final bool enabled;

  /// Whether the field has an error.
  final bool error;

  /// The width of the text cursor.
  final double cursorWidth;

  /// The cursor height, or null to derive it from the text style.
  final double? cursorHeight;

  /// The radius used to round the cursor corners.
  final Radius? cursorRadius;

  /// Whether cursor opacity changes are animated.
  final bool? cursorOpacityAnimates;

  /// The cursor color.
  ///
  /// If null, uses the ambient [DefaultSelectionStyle.cursorColor] before the
  /// platform fallback. Cursor and ambient selection colors are passed through
  /// unchanged. Resolve a `CupertinoDynamicColor` before supplying it here or
  /// through [DefaultSelectionStyle].
  final Color? cursorColor;

  /// How selection highlights align vertically with text boxes.
  final ui.BoxHeightStyle selectionHeightStyle;

  /// How selection highlights align horizontally with text boxes.
  final ui.BoxWidthStyle selectionWidthStyle;

  /// The appearance of the iOS software keyboard.
  ///
  /// If null, follows [MediaQuery.platformBrightnessOf].
  final Brightness? keyboardAppearance;

  /// Padding kept visible when scrolling the field into view.
  final EdgeInsets scrollPadding;

  /// When drag gestures begin for scrolling and text selection.
  final DragStartBehavior dragStartBehavior;

  /// The controller for the field's scroll position.
  final ScrollController? scrollController;

  /// The physics used by the field's scrollable content.
  final ScrollPhysics? scrollPhysics;

  /// Clipping behavior for the underlying [EditableText].
  final Clip clipBehavior;

  /// Whether users can select, cut, copy, and paste text.
  final bool enableInteractiveSelection;

  /// The controls that draw text-selection handles.
  ///
  /// A null value draws no handles but keeps the selection overlay available
  /// for a caller's [contextMenuBuilder] and [magnifierConfiguration]. With
  /// [enableInteractiveSelection] off, controls are not installed.
  ///
  /// For styled handles, pass a control such as
  /// `materialTextSelectionHandleControls` from `package:material_ui/material_ui.dart`
  /// under a matching Material theme, or `cupertinoTextSelectionHandleControls`
  /// under a Cupertino theme. Legacy controls that do not mix in
  /// [TextSelectionHandleControls] build their own toolbar instead of using
  /// [contextMenuBuilder].
  final TextSelectionControls? selectionControls;

  /// Builds the context menu shown for text-selection actions.
  ///
  /// If null, the default handle-less controls do not provide a Flutter menu.
  /// On the web, Flutter uses the browser menu unless the application disables
  /// it through [BrowserContextMenu].
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// Called when the field is tapped.
  final GestureTapCallback? onTap;

  /// Whether [onTap] runs for every tap instead of only the first tap series.
  final bool onTapAlwaysCalled;

  /// Called when the field's pressed state changes.
  final ValueChanged<bool>? onTapChange;

  /// Called for a pointer-down event outside the field's tap region.
  final TapRegionCallback? onTapOutside;

  /// Called for a pointer-up event outside the field's tap region.
  final TapRegionUpCallback? onTapUpOutside;

  /// Called when the pointer enters or leaves the field.
  final ValueChanged<bool>? onHoverChange;

  /// Called when the field's aggregate pressed state changes.
  final ValueChanged<bool>? onPressChange;

  /// Hints that identify the field for platform autofill services.
  final Iterable<String>? autofillHints;

  /// Configures insertion of rich content from an input method.
  final ContentInsertionConfiguration? contentInsertionConfiguration;

  /// Whether the field can request focus.
  final bool canRequestFocus;

  /// Called when focus changes.
  final ValueChanged<bool>? onFocusChange;

  /// The identifier used to save and restore the field's internal state.
  final String? restorationId;

  /// Whether stylus handwriting input is enabled.
  final bool stylusHandwritingEnabled;

  /// Whether the IME may use entered text for personalized learning.
  final bool enableIMEPersonalizedLearning;

  /// The spell-check configuration, or null to disable spell check.
  final SpellCheckConfiguration? spellCheckConfiguration;

  /// Grouping for IME (matches [EditableText]).
  final Object groupId;

  /// Text style override (else derives from [DefaultTextStyle]).
  final TextStyle? style;

  /// The strut style used to lay out the text.
  final StrutStyle? strutStyle;

  /// Whether the field and its builder subtree ignore pointer hit testing.
  ///
  /// Defaults to ignoring pointers while disabled. Keyboard focus, text input,
  /// and accessibility actions are not blocked by this flag.
  final bool? ignorePointers;

  /// Builds the visual wrapper around the editable child.
  ///
  /// The child carries the field's semantics. Controls added alongside it
  /// in the builder can expose their own accessibility actions.
  final PureTextFieldBuilder builder;

  /// The accessibility label for the field.
  final String? semanticLabel;

  /// The accessibility hint that describes how to use the field.
  final String? semanticHint;

  /// The accessibility announcement for the current validation error.
  final String? semanticErrorText;

  /// Whether to exclude this widget from the semantic tree.
  ///
  /// When true, the field and the builder's subtree are hidden from
  /// accessibility services. Keyboard focus and text editing still work.
  ///
  /// This does not exclude a separate context-menu overlay. The caller controls
  /// that menu's semantics, for example with an [ExcludeSemantics] wrapper.
  final bool excludeSemantics;

  @override
  State<PureTextField> createState() => _PureTextFieldState();
}

class _PureTextFieldState extends State<PureTextField>
    with RestorationMixin, WidgetStatesMixin<PureTextField>, FocusNodeMixin<PureTextField>
    implements TextSelectionGestureDetectorBuilderDelegate, AutofillClient {
  static const Color _neutralBgCursor = Color(0xFFBDBDBD);
  static const int _iOSHorizontalOffset = -2;

  // The recognizers can be replaced without remounting the caller's subtree.
  final _fieldContentKey = GlobalKey();

  @override
  GlobalKey<EditableTextState> editableTextKey = GlobalKey<EditableTextState>();

  @override
  FocusNode? get widgetProvidedNode => widget.focusNode;

  @override
  ValueChanged<bool>? get onFocusChange => _handleFocusChange;

  @override
  void initState() {
    super.initState();
    _selectionGestureDetectorBuilder = _PureSelectionGestureDetectorBuilder(state: this);

    if (widget.controller == null) {
      _createLocalController();
    }

    _setCanRequestFocus(widget.canRequestFocus && widget.enabled);
    if (widget.controller != null) {
      _updateAttachedController(widget.controller);
    } else if (_controller != null && !restorePending) {
      _updateAttachedController(_controller!.value);
    }
  }

  bool _canRequestFocusFor(NavigationMode? mode) {
    switch (mode) {
      case NavigationMode.directional:
        return widget.canRequestFocus;
      case NavigationMode.traditional:
      case null:
        return widget.canRequestFocus && widget.enabled;
    }
  }

  void _createLocalController([TextEditingValue value = TextEditingValue.empty]) {
    assert(_controller == null, 'local controller already created');
    _controller = RestorableRedactedTextEditingController(value);
    if (!restorePending) {
      registerForRestoration(_controller!, 'controller');
    }
  }

  void _updateAttachedController(TextEditingController? newController) {
    _detachControllerListener?.call();
    _detachControllerListener = null;

    if (newController != null) {
      newController.addListener(_handleControllerChanged);
      _detachControllerListener = () {
        newController.removeListener(_handleControllerChanged);
      };
    }
  }

  void _requestKeyboard() => _editableText?.requestKeyboard();

  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
  }

  void _handleFocusChange(bool focused) {
    updateFocusState(focused, widget.onFocusChange);
  }

  var _pressEpoch = 0;

  void _handlePressChange(bool pressed) {
    if (isPressed == pressed) {
      return;
    }
    _pressEpoch++;
    updatePressState(pressed, (value) {
      widget.onTapChange?.call(value);
      widget.onPressChange?.call(value);
    });
  }

  void _handlePressReset() {
    if (!isPressed) {
      return;
    }
    final epoch = ++_pressEpoch;
    updatePressState(false, null);

    final tapCallback = widget.onTapChange;
    final pressCallback = widget.onPressChange;
    if (tapCallback == null && pressCallback == null) {
      return;
    }

    // Tap tracking also resets while a removed field unmounts. Report that
    // release after the tree unlocks, unless a new press has superseded it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pressEpoch != epoch || isPressed) {
        return;
      }
      tapCallback?.call(false);
      pressCallback?.call(false);
    });
  }

  void _releasePressIfPointerGesturesDisabled() {
    if (_handlesPointerGestures || !isPressed) {
      return;
    }
    final epoch = _pressEpoch;
    final tapCallback = widget.onTapChange;
    final pressCallback = widget.onPressChange;
    releasePressWhenDisabled(
      disabled: () => !_handlesPointerGestures,
      onPressChange: tapCallback == null && pressCallback == null
          ? null
          : (pressed) {
              if (_pressEpoch == epoch) {
                tapCallback?.call(pressed);
                pressCallback?.call(pressed);
              }
            },
    );
  }

  bool _shouldShowSelectionHandles(SelectionChangedCause? cause) {
    // A secondary mouse click can show the menu without showing touch handles.
    if (!_selectionGestureDetectorBuilder.shouldShowSelectionToolbar ||
        !_selectionGestureDetectorBuilder.shouldShowSelectionHandles) {
      return false;
    }
    if (cause == SelectionChangedCause.keyboard) {
      return false;
    }
    if (!widget.enabled) {
      return false;
    }
    if (widget.readOnly && _effectiveController.selection.isCollapsed) {
      return false;
    }
    switch (cause) {
      case SelectionChangedCause.longPress:
      case SelectionChangedCause.stylusHandwriting:
        return true;
      case SelectionChangedCause.doubleTap:
      case SelectionChangedCause.drag:
      case SelectionChangedCause.forcePress:
      case SelectionChangedCause.toolbar:
      case SelectionChangedCause.keyboard:
      case SelectionChangedCause.tap:
      case null:
        break;
    }

    return _effectiveController.text.isNotEmpty;
  }

  void _updateSelectionHandles(SelectionChangedCause? cause) {
    final willShow = _shouldShowSelectionHandles(cause);
    if (willShow != _showSelectionHandles) {
      setState(() => _showSelectionHandles = willShow);
    }
  }

  void _handleSelectionChanged(TextSelection selection, SelectionChangedCause? cause) {
    _updateSelectionHandles(cause);

    if (cause == SelectionChangedCause.longPress) {
      _editableText?.bringIntoView(selection.extent);
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        if (cause == SelectionChangedCause.drag) {
          _editableText?.hideToolbar();
        }
        break;
      case TargetPlatform.iOS:
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
        break;
    }
  }

  void _handleSelectionHandleTapped() {
    if (_effectiveController.selection.isCollapsed) {
      _editableText?.toggleToolbar();
    }
  }

  bool _pointerInside = false;
  bool _reportedHover = false;

  static bool _allowsPointerGestures(PureTextField field) => field.enabled && field.ignorePointers != true;

  bool get _handlesPointerGestures => _allowsPointerGestures(widget);

  bool get _hovered => _pointerInside && _handlesPointerGestures;

  void _reportHoverChange(bool hovered) {
    if (mounted && _reportedHover != hovered) {
      _reportedHover = hovered;
      widget.onHoverChange?.call(hovered);
    }
  }

  void _handleMouseEnter(PointerEnterEvent _) {
    _pointerInside = true;
    updateHoverState(_hovered, _reportHoverChange);
  }

  void _handleMouseExit(PointerExitEvent _) {
    _pointerInside = false;
    updateHoverState(false, _reportHoverChange);
  }

  void _syncHoverState() {
    if (updateHoverState(_hovered, null)) {
      // Only report the final hover transition after the tree unlocks.
      WidgetsBinding.instance.addPostFrameCallback((_) => _reportHoverChange(isHovered));
    }
  }

  @override
  void initializeWidgetStates() {
    updateDisabledState(!widget.enabled);
    updateErrorState(widget.error);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navMode = MediaQuery.maybeNavigationModeOf(context);
    _setCanRequestFocus(_canRequestFocusFor(_navMode));
  }

  @override
  void didUpdateWidget(PureTextField oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Android applies password flags and learning preferences only on
    // TextInput.setClient. A live EditableText sends just updateConfig.
    if (oldWidget.obscureText != widget.obscureText) {
      editableTextKey = GlobalKey<EditableTextState>();
      final node = effectiveFocusNode;
      if (node.hasPrimaryFocus && widget.enabled && !widget.readOnly) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(node, effectiveFocusNode) && node.hasPrimaryFocus) {
            _editableText?.requestKeyboard();
          }
        });
      }
    }

    _releasePressIfPointerGesturesDisabled();
    if (!_handlesPointerGestures && _allowsPointerGestures(oldWidget)) {
      // A pointer-up still follows the hit path from its pointer-down, even
      // if hit testing was blocked in between. Retire the old recognizers.
      _selectionGestureDetectorBuilder._endOwnedFloatingCursor();
      _selectionGestureDetectorBuilder = _PureSelectionGestureDetectorBuilder(state: this);
      _editableText?.hideMagnifier();
    }
    _syncHoverState();

    if (widget.controller == null && oldWidget.controller != null) {
      _createLocalController(oldWidget.controller!.value);
    } else if (widget.controller != null && oldWidget.controller == null) {
      _controller!.value.removeListener(_handleControllerChanged);
      unregisterFromRestoration(_controller!);
      _controller!.dispose();
      _controller = null;
    }

    final TextEditingController? nextController = widget.controller ?? (!restorePending ? _controller?.value : null);
    _updateAttachedController(nextController);

    _setCanRequestFocus(_canRequestFocusFor(_navMode));

    if (effectiveFocusNode.hasFocus && widget.readOnly != oldWidget.readOnly && widget.enabled) {
      final willShow = _shouldShowSelectionHandles(SelectionChangedCause.longPress);
      if (willShow != _showSelectionHandles) {
        _showSelectionHandles = willShow;
      }
    }
  }

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    if (_controller != null) {
      registerForRestoration(_controller!, 'controller');
      _updateAttachedController(_controller!.value);
    }
  }

  @override
  void dispose() {
    _restoreExternalNode();
    _detachControllerListener?.call();
    _detachControllerListener = null;
    _controller?.dispose();
    super.dispose();
  }

  @override
  void autofill(TextEditingValue newEditingValue) => _editableText?.autofill(newEditingValue);

  RestorableTextEditingController? _controller;

  VoidCallback? _detachControllerListener;

  TextEditingController get _effectiveController => widget.controller ?? _controller!.value;

  // A caller-owned node gets its canRequestFocus mutated below; snapshot the
  // original so it can be restored on dispose or node swap — a reusable
  // external node must not keep this widget's setting after it is gone.
  FocusNode? _restoreNode;
  bool _restoreCanRequestFocus = true;

  void _setCanRequestFocus(bool value) {
    final external = widget.focusNode;
    if (!identical(external, _restoreNode)) {
      _restoreExternalNode();
      if (external != null) {
        _restoreNode = external;
        _restoreCanRequestFocus = external.canRequestFocus;
      }
    }
    effectiveFocusNode.canRequestFocus = value;
  }

  void _restoreExternalNode() {
    final node = _restoreNode;
    if (node != null) {
      node.canRequestFocus = _restoreCanRequestFocus;
      _restoreNode = null;
    }
  }

  MaxLengthEnforcement get _effectiveMaxLengthEnforcement =>
      widget.maxLengthEnforcement ??
      LengthLimitingTextInputFormatter.getDefaultMaxLengthEnforcement(defaultTargetPlatform);

  late _PureSelectionGestureDetectorBuilder _selectionGestureDetectorBuilder;

  bool _showSelectionHandles = false;

  NavigationMode? _navMode;

  @override
  late bool forcePressEnabled;

  @override
  bool get selectionEnabled => _handlesPointerGestures && widget.enableInteractiveSelection;

  EditableTextState? get _editableText => editableTextKey.currentState;

  @override
  String get autofillId {
    // Return empty string if EditableText hasn't built yet.
    // This can happen during the first frame before the child widget builds.
    final editableText = _editableText;
    if (editableText == null) {
      return '';
    }
    return editableText.autofillId;
  }

  @override
  TextInputConfiguration get textInputConfiguration {
    final editableText = _editableText;
    // Return a minimal configuration if EditableText hasn't built yet.
    if (editableText == null) {
      return const TextInputConfiguration();
    }

    final List<String>? hints = widget.autofillHints?.toList(growable: false);
    final AutofillConfiguration ac = hints != null
        ? AutofillConfiguration(
            uniqueIdentifier: autofillId,
            autofillHints: hints,
            currentEditingValue: _effectiveController.value,
          )
        : AutofillConfiguration.disabled;

    return editableText.textInputConfiguration.copyWith(autofillConfiguration: ac);
  }

  @override
  String? get restorationId => widget.restorationId;

  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasDirectionality(context), 'PureTextField requires a Directionality ancestor');

    final Brightness keyboardAppearance = widget.keyboardAppearance ?? MediaQuery.platformBrightnessOf(context);

    final controller = _effectiveController;
    final focusNode = effectiveFocusNode;

    final formatters = <TextInputFormatter>[
      ...?widget.inputFormatters,
      if (widget.maxLength != null)
        LengthLimitingTextInputFormatter(widget.maxLength, maxLengthEnforcement: _effectiveMaxLengthEnforcement),
    ];

    final SpellCheckConfiguration effectiveSpellCheck =
        widget.spellCheckConfiguration ?? const SpellCheckConfiguration.disabled();

    final DefaultSelectionStyle selectionStyle = DefaultSelectionStyle.of(context);
    final _PlatformDefaults p = _PlatformDefaults.resolve(
      context: context,
      cursorColorOverride: widget.cursorColor ?? selectionStyle.cursorColor,
      selectionColorOverride: selectionStyle.selectionColor,
      cursorRadiusOverride: widget.cursorRadius,
      cursorOpacityAnimatesOverride: widget.cursorOpacityAnimates,
    );
    forcePressEnabled = p.forcePressEnabled;

    final TextSelectionControls? controls = widget.enableInteractiveSelection
        ? (widget.selectionControls ?? _NoHandleSelectionControls.instance)
        : null;

    final TextMagnifierConfiguration magnifier =
        widget.magnifierConfiguration ?? TextMagnifier.adaptiveMagnifierConfiguration;

    Widget editable = Builder(
      builder: (context) {
        final TextStyle textStyle = widget.style ?? DefaultTextStyle.of(context).style;

        final createEditor = widget.obscureText ? _PasswordEditable.new : EditableText.new;
        return createEditor(
          key: editableTextKey,
          controller: controller,
          focusNode: focusNode,
          readOnly: widget.readOnly || !widget.enabled,
          obscuringCharacter: widget.obscuringCharacter,
          obscureText: widget.obscureText,
          autocorrect: widget.autocorrect,
          smartDashesType: widget.smartDashesType,
          smartQuotesType: widget.smartQuotesType,
          enableSuggestions: widget.enableSuggestions,
          style: textStyle,
          strutStyle: widget.strutStyle,
          cursorColor: p.cursorColor,
          backgroundCursorColor: _neutralBgCursor,
          textAlign: widget.textAlign,
          textDirection: widget.textDirection,
          maxLines: widget.maxLines,
          minLines: widget.minLines,
          expands: widget.expands,
          autofocus: widget.autofocus,
          showCursor: widget.showCursor,
          showSelectionHandles: _showSelectionHandles,
          selectionColor: focusNode.hasFocus ? p.selectionColor : null,
          selectionControls: controls,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          onChanged: widget.onChanged,
          onEditingComplete: widget.onEditingComplete,
          onSubmitted: widget.onSubmitted,
          onAppPrivateCommand: widget.onAppPrivateCommand,
          onSelectionChanged: _handleSelectionChanged,
          onSelectionHandleTapped: _handleSelectionHandleTapped,
          groupId: widget.groupId,
          onTapOutside: widget.onTapOutside,
          onTapUpOutside: widget.onTapUpOutside,
          inputFormatters: formatters,
          rendererIgnoresPointer: true,
          cursorWidth: widget.cursorWidth,
          cursorHeight: widget.cursorHeight,
          cursorRadius: p.cursorRadius,
          cursorOpacityAnimates: p.cursorOpacityAnimates,
          cursorOffset: p.cursorOffset,
          paintCursorAboveText: p.paintCursorAboveText,
          selectionHeightStyle: widget.selectionHeightStyle,
          selectionWidthStyle: widget.selectionWidthStyle,
          scrollPadding: widget.scrollPadding,
          keyboardAppearance: keyboardAppearance,
          dragStartBehavior: widget.dragStartBehavior,
          enableInteractiveSelection: widget.enableInteractiveSelection,
          scrollController: widget.scrollController,
          scrollPhysics: widget.scrollPhysics,
          autofillClient: this,
          clipBehavior: widget.clipBehavior,
          restorationId: widget.restorationId == null ? null : '${widget.restorationId!}.editable',
          stylusHandwritingEnabled: widget.stylusHandwritingEnabled,
          enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
          contentInsertionConfiguration: widget.contentInsertionConfiguration,
          contextMenuBuilder: widget.contextMenuBuilder,
          spellCheckConfiguration: effectiveSpellCheck,
          magnifierConfiguration: magnifier,
          undoController: widget.undoController,
        );
      },
    );

    editable = TextFieldTapRegion(
      groupId: widget.groupId,
      child: ExcludeSemantics(
        // RenderEditable exposes focusability and cursor movement even in
        // read-only mode. The outer field owns the disabled semantics instead.
        excluding: !widget.enabled,
        child: RepaintBoundary(
          child: UnmanagedRestorationScope(bucket: bucket, child: editable),
        ),
      ),
    );

    void semanticTap() {
      widget.onTap?.call();
      if (!widget.readOnly) {
        final c = controller;
        if (!c.selection.isValid) {
          c.selection = TextSelection.collapsed(offset: c.text.length);
        }
        _requestKeyboard();
      }
    }

    String? semanticHint() {
      final errorText = widget.error ? widget.semanticErrorText : null;
      if (widget.semanticHint == null || widget.semanticHint!.isEmpty) {
        return errorText;
      }
      if (errorText == null || errorText.isEmpty) {
        return widget.semanticHint;
      }

      return '${widget.semanticHint}\n$errorText';
    }

    // An enabled password uses EditableText's masked value. Supply the same
    // masked value here when descendant semantics are excluded on disable.
    final semanticValue = switch ((widget.obscureText, widget.enabled)) {
      (false, _) => controller.text,
      (true, true) => null,
      (true, false) => widget.obscuringCharacter * controller.text.length,
    };

    // Merge only the editor and its field metadata. Controls supplied by the
    // builder, such as a clear button, keep their own semantic actions.
    editable = MergeSemantics(
      child: Semantics(
        container: true,
        textField: true,
        enabled: widget.enabled,
        liveRegion: widget.error && widget.semanticErrorText != null,
        readOnly: widget.readOnly || !widget.enabled,
        focusable: widget.enabled,
        focused: widget.enabled ? focusNode.hasFocus : null,
        obscured: widget.obscureText,
        multiline: widget.maxLines != 1,
        maxValueLength: widget.maxLength,
        currentValueLength: controller.text.length,
        label: widget.semanticLabel,
        value: semanticValue,
        hint: semanticHint(),
        onFocus: widget.enabled && focusNode.canRequestFocus ? focusNode.requestFocus : null,
        onTap: (widget.enabled && !widget.readOnly) ? semanticTap : null,
        child: editable,
      ),
    );

    final textFieldState = PureTextFieldState(
      states: {...widgetStates, if (focusNode.hasFocus) WidgetState.focused},
      text: controller.text,
      hasText: controller.text.isNotEmpty,
      isReadOnly: widget.readOnly,
    );

    final Widget content = PureStateScopeBuilder(
      value: textFieldState,
      key: _fieldContentKey,
      child: editable,
      builder: (context, value, child) => widget.builder(context, value, child!),
    );

    final Widget detector = _selectionGestureDetectorBuilder.buildGestureDetector(
      key: ObjectKey(_selectionGestureDetectorBuilder),
      behavior: HitTestBehavior.translucent,
      child: content,
    );

    return ExcludeSemantics(
      excluding: widget.excludeSemantics,
      child: _IgnorePointerHitTest(
        ignoring: widget.ignorePointers ?? !widget.enabled,
        child: MouseRegion(
          onEnter: _handleMouseEnter,
          onExit: _handleMouseExit,
          opaque: widget.enabled,
          cursor: widget.enabled ? SystemMouseCursors.text : MouseCursor.defer,
          child: detector,
        ),
      ),
    );
  }
}

// Flutter can reveal a character even with a hidden cursor when an edit
// is rejected by a formatter. Keep the SDK's resolved style and selection
// offsets, but only pass mask characters to the renderer.
class _PasswordEditable extends EditableText {
  _PasswordEditable({
    required super.controller,
    required super.focusNode,
    required super.style,
    required super.cursorColor,
    required super.backgroundCursorColor,
    super.key,
    super.readOnly,
    super.obscuringCharacter,
    super.obscureText,
    super.autocorrect,
    super.smartDashesType,
    super.smartQuotesType,
    super.enableSuggestions,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.maxLines,
    super.minLines,
    super.expands,
    super.autofocus,
    super.showCursor,
    super.showSelectionHandles,
    super.selectionColor,
    super.selectionControls,
    super.keyboardType,
    super.textInputAction,
    super.textCapitalization,
    super.onChanged,
    super.onEditingComplete,
    super.onSubmitted,
    super.onAppPrivateCommand,
    super.onSelectionChanged,
    super.onSelectionHandleTapped,
    super.groupId,
    super.onTapOutside,
    super.onTapUpOutside,
    super.inputFormatters,
    super.rendererIgnoresPointer,
    super.cursorWidth,
    super.cursorHeight,
    super.cursorRadius,
    super.cursorOpacityAnimates,
    super.cursorOffset,
    super.paintCursorAboveText,
    super.selectionHeightStyle,
    super.selectionWidthStyle,
    super.scrollPadding,
    super.keyboardAppearance,
    super.dragStartBehavior,
    super.enableInteractiveSelection,
    super.scrollController,
    super.scrollPhysics,
    super.autofillClient,
    super.clipBehavior,
    super.restorationId,
    super.stylusHandwritingEnabled,
    super.enableIMEPersonalizedLearning,
    super.contentInsertionConfiguration,
    super.contextMenuBuilder,
    super.spellCheckConfiguration,
    super.magnifierConfiguration,
    super.undoController,
  });

  @override
  EditableTextState createState() => _PasswordEditableState();
}

class _PasswordEditableState extends EditableTextState {
  @override
  TextSpan buildTextSpan() =>
      TextSpan(style: super.buildTextSpan().style, text: widget.obscuringCharacter * widget.controller.text.length);
}

class _PureSelectionGestureDetectorBuilder extends TextSelectionGestureDetectorBuilder {
  _PureSelectionGestureDetectorBuilder({required _PureTextFieldState state}) : _state = state, super(delegate: state);
  final _PureTextFieldState _state;
  EditableTextState? _longPressFloatingCursor;

  bool get _active => identical(_state._selectionGestureDetectorBuilder, this) && _state._handlesPointerGestures;

  @override
  void onUserTap() {
    if (!_active) {
      return;
    }
    _state.widget.onTap?.call();

    if (!_state.widget.readOnly) {
      final c = _state._effectiveController;
      if (!c.selection.isValid) {
        c.selection = TextSelection.collapsed(offset: c.text.length);
      }
      _state._requestKeyboard();
    }
  }

  @override
  void onTapDown(TapDragDownDetails details) {
    if (!_active) {
      return;
    }
    super.onTapDown(details);
    _state._handlePressChange(true);
  }

  @override
  void onSecondaryTapDown(TapDownDetails details) {
    if (!_active) {
      return;
    }
    super.onSecondaryTapDown(details);
    // A secondary click need not change the selection. Still refresh handles
    // after the SDK records the new pointer kind.
    _state._updateSelectionHandles(SelectionChangedCause.tap);
  }

  @override
  void onTapTrackReset() {
    super.onTapTrackReset();
    if (!_active) {
      return;
    }
    _state._handlePressReset();
  }

  @override
  void onForcePressStart(ForcePressDetails details) {
    if (!_active) {
      return;
    }
    super.onForcePressStart(details);
  }

  @override
  void onForcePressEnd(ForcePressDetails details) {
    if (!_active) {
      return;
    }
    super.onForcePressEnd(details);
  }

  @override
  void onDoubleTapDown(TapDragDownDetails details) {
    if (!_active) {
      return;
    }
    super.onDoubleTapDown(details);
    _state._handlePressChange(false);
  }

  @override
  void onTripleTapDown(TapDragDownDetails details) {
    if (!_active) {
      return;
    }
    super.onTripleTapDown(details);
    _state._handlePressChange(false);
  }

  @override
  void onDragSelectionStart(TapDragStartDetails details) {
    if (!_active) {
      return;
    }
    super.onDragSelectionStart(details);
    _state._handlePressChange(false);
  }

  @override
  void onSingleTapUp(TapDragUpDetails details) {
    if (!_active) {
      return;
    }
    super.onSingleTapUp(details);
    _state._handlePressChange(false);
  }

  @override
  void onSingleTapCancel() {
    super.onSingleTapCancel();
    if (!_active) {
      return;
    }
    _state._handlePressChange(false);
  }

  @override
  void onSingleLongTapStart(LongPressStartDetails details) {
    if (!_active) {
      return;
    }
    final editor = _state._editableText;
    final trackStart =
        defaultTargetPlatform == TargetPlatform.iOS && editor != null && !editor.renderEditable.floatingCursorOn;
    super.onSingleLongTapStart(details);
    if (trackStart && editor.renderEditable.floatingCursorOn) {
      _longPressFloatingCursor = editor;
    }
  }

  void _endOwnedFloatingCursor() {
    final editor = _longPressFloatingCursor;
    _longPressFloatingCursor = null;
    // Disposing an accepted long press does not deliver End. Finish the
    // cursor this gesture started without touching a cursor owned by the IME.
    if (editor != null && editor.mounted && editor.renderEditable.floatingCursorOn) {
      editor.updateFloatingCursor(RawFloatingCursorPoint(state: FloatingCursorDragState.End));
    }
  }

  @override
  void onSingleLongTapCancel() {
    _longPressFloatingCursor = null;
    super.onSingleLongTapCancel();
  }

  @override
  void onSingleLongTapEnd(LongPressEndDetails details) {
    _longPressFloatingCursor = null;
    if (!_active) {
      // Tear down the magnifier without opening the context menu.
      super.onSingleLongTapCancel();
      return;
    }
    super.onSingleLongTapEnd(details);
  }

  @override
  bool get onUserTapAlwaysCalled => _state.widget.onTapAlwaysCalled;
}

// IgnorePointer also removes accessibility actions. This boundary only
// suppresses pointer hit testing; the field controls its semantics separately.
class _IgnorePointerHitTest extends SingleChildRenderObjectWidget {
  const _IgnorePointerHitTest({required this.ignoring, required super.child});

  final bool ignoring;

  @override
  _RenderIgnorePointerHitTest createRenderObject(BuildContext context) => _RenderIgnorePointerHitTest(ignoring);

  @override
  void updateRenderObject(BuildContext context, _RenderIgnorePointerHitTest renderObject) {
    renderObject.ignoring = ignoring;
  }
}

class _RenderIgnorePointerHitTest extends RenderProxyBox {
  _RenderIgnorePointerHitTest(this.ignoring);

  bool ignoring;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !ignoring && super.hitTest(result, position: position);
}

// Keep the selection overlay without painting handles. The mixin lets the
// caller's contextMenuBuilder supply the menu instead of legacy buildToolbar.
class _NoHandleSelectionControls extends TextSelectionControls with TextSelectionHandleControls {
  static final instance = _NoHandleSelectionControls();

  @override
  Size getHandleSize(double textLineHeight) => Size.zero;

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) => const SizedBox.shrink();

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) => Offset.zero;
}

class _PlatformDefaults {
  const _PlatformDefaults({
    required this.forcePressEnabled,
    required this.paintCursorAboveText,
    required this.cursorOpacityAnimates,
    required this.cursorColor,
    required this.selectionColor,
    this.cursorRadius,
    this.cursorOffset,
  });

  factory _PlatformDefaults.resolve({
    required BuildContext context,
    Color? cursorColorOverride,
    Color? selectionColorOverride,
    Radius? cursorRadiusOverride,
    bool? cursorOpacityAnimatesOverride,
  }) {
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return _PlatformDefaults(
          forcePressEnabled: true,
          paintCursorAboveText: true,
          cursorOpacityAnimates: cursorOpacityAnimatesOverride ?? true,
          cursorColor: cursorColorOverride ?? const Color(0xFF007AFF),
          selectionColor: selectionColorOverride ?? const Color(0x66007AFF), // ~40% alpha
          cursorRadius: cursorRadiusOverride ?? const Radius.circular(2),
          cursorOffset: Offset(_PureTextFieldState._iOSHorizontalOffset / MediaQuery.devicePixelRatioOf(context), 0),
        );
      case TargetPlatform.macOS:
        return _PlatformDefaults(
          forcePressEnabled: false,
          paintCursorAboveText: true,
          cursorOpacityAnimates: cursorOpacityAnimatesOverride ?? false,
          cursorColor: cursorColorOverride ?? const Color(0xFF007AFF),
          selectionColor: selectionColorOverride ?? const Color(0x66007AFF),
          cursorRadius: cursorRadiusOverride ?? const Radius.circular(2),
          cursorOffset: Offset(_PureTextFieldState._iOSHorizontalOffset / MediaQuery.devicePixelRatioOf(context), 0),
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return _PlatformDefaults(
          forcePressEnabled: false,
          paintCursorAboveText: false,
          cursorOpacityAnimates: cursorOpacityAnimatesOverride ?? false,
          cursorColor: cursorColorOverride ?? _androidBlue,
          selectionColor: selectionColorOverride ?? _androidBlue.withValues(alpha: 0.40),
          cursorRadius: cursorRadiusOverride,
        );
    }
  }

  final bool forcePressEnabled;
  final bool paintCursorAboveText;
  final bool cursorOpacityAnimates;
  final Color cursorColor;
  final Color selectionColor;
  final Radius? cursorRadius;
  final Offset? cursorOffset;

  static const Color _androidBlue = Color(0xFF2196F3);
}
