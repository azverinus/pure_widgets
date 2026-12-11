import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../utils/intents.dart';
import '../utils/reduced_motion.dart';

/// Provides accessibility semantics for unstyled dialog content.
///
/// When [modal] is true, hides preceding semantics in the same semantic
/// container and marks the dialog as a named route for screen readers. To
/// display the dialog on a route with a modal barrier, use [PureDialog.show]
/// or [PureDialog.showAlert].
class PureDialog extends StatelessWidget {
  /// Creates a semantic wrapper for dialog [child].
  const PureDialog({
    required this.child,
    super.key,
    this.modal = true,
    this.semanticLabel,
    this.excludeSemantics = false,
    this.semanticsRole = SemanticsRole.dialog,
  }) : assert(
         semanticsRole == SemanticsRole.dialog || semanticsRole == SemanticsRole.alertDialog,
         'PureDialog only supports dialog and alertDialog semantics roles.',
       );

  /// The dialog content.
  final Widget child;

  /// Whether to block preceding semantics and expose a named route.
  final bool modal;

  /// The label announced by accessibility services.
  final String? semanticLabel;

  /// Whether to exclude this widget from the semantic tree.
  ///
  /// When true, the widget and its children are hidden from accessibility services.
  final bool excludeSemantics;

  /// The dialog role exposed to accessibility services.
  ///
  /// Use [SemanticsRole.alertDialog] only for urgent or destructive
  /// confirmations that require the user's immediate attention.
  final SemanticsRole semanticsRole;

  /// Displays a headless dialog without default styling.
  ///
  /// The [builder] controls the dialog's appearance. Supply [barrierColor]
  /// for the scrim and a localized [barrierLabel] for an accessible dismissal
  /// action when [barrierDismissible] is true.
  ///
  /// When focus is in the dialog, inner Escape handlers take precedence.
  /// Escape that reaches the dialog calls [Navigator.maybePop] regardless of
  /// [barrierDismissible]. A [PopScope] can veto the dismissal. The route
  /// requests focus by default, and Tab traversal loops within it.
  ///
  /// A [PageRoute] in a nested [Navigator] installs its own [DismissIntent]
  /// action. An [EditableText] uses Escape to close its selection toolbar if
  /// visible; otherwise it delegates to the nearest enclosing action. If the
  /// nested route's action is disabled, the editor still consumes Escape and
  /// the dialog stays open. To forward dismissal, wrap the nested page
  /// content in [Actions] with a [DismissIntent] action that calls
  /// [Actions.maybeInvoke] with the dialog [builder]'s context and the intent.
  /// This runs the dialog's dismissal action, which still honors [PopScope].
  ///
  /// [transitionDuration] times the entrance. [reverseTransitionDuration]
  /// times the exit and defaults to [transitionDuration]. Use a zero duration
  /// to skip either transition. [transitionBuilder] defaults to a fade.
  ///
  /// The route reads [MediaQueryData.disableAnimations] and
  /// [MediaQueryData.reduceMotion] from [context] on open and from the route's
  /// environment on dismissal. A request at either point skips the exit
  /// transition. A request on open also skips the entrance transition. Both
  /// transitions include the barrier fade.
  ///
  /// Delegates to [showRawDialog] and customizes the in-app route. If the SDK
  /// displays a native dialog window instead, route-specific barrier, focus,
  /// keyboard, and transition behavior does not apply.
  ///
  /// Returns the value passed to [Navigator.pop], or `null` when dismissed
  /// without a result.
  ///
  /// Example:
  /// ```dart
  /// final result = await PureDialog.show<String>(
  ///   context: context,
  ///   barrierColor: const Color(0x8A000000),
  ///   barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  ///   builder: (context) => PureDialog(
  ///     semanticLabel: 'Confirmation Dialog',
  ///     child: YourCustomContent(),
  ///   ),
  /// );
  /// ```
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required Color barrierColor,
    bool barrierDismissible = true,
    String? barrierLabel,
    bool useRootNavigator = true,
    RouteSettings? routeSettings,
    Offset? anchorPoint,
    Duration transitionDuration = const Duration(milliseconds: 400),
    Duration? reverseTransitionDuration,
    RouteTransitionsBuilder? transitionBuilder,
    bool requestFocus = true,
    TraversalEdgeBehavior? traversalEdgeBehavior,
  }) {
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    final CapturedThemes themes = InheritedTheme.capture(from: context, to: navigator.context);

    return showRawDialog<T>(
      context: context,
      useRootNavigator: useRootNavigator,
      routeSettings: routeSettings,
      builder: builder,
      routeBuilder: (context, builder) => _PureDialogRoute<T>(
        reducedMotion: reducedMotionOf(context),
        reverseTransitionDuration: reverseTransitionDuration,
        // Keep modal dialog semantics from blocking the barrier's dismiss
        // node when the page is visible on the first frame.
        pageBuilder: (routeContext, _, _) =>
            themes.wrap(Semantics(container: true, child: FocusTraversalGroup(child: builder(routeContext)))),
        barrierDismissible: barrierDismissible,
        barrierColor: barrierColor,
        barrierLabel: barrierLabel,
        transitionDuration: transitionDuration,
        transitionBuilder: transitionBuilder,
        settings: routeSettings,
        requestFocus: requestFocus,
        anchorPoint: anchorPoint,
        traversalEdgeBehavior: traversalEdgeBehavior ?? TraversalEdgeBehavior.closedLoop,
      ),
    );
  }

  /// Displays an urgent modal alert dialog without default styling.
  ///
  /// The [builder] returns only the visual contents. This helper adds the
  /// single [PureDialog] semantics wrapper, requires a non-empty
  /// caller-localized [semanticLabel], and keeps outside-barrier dismissal
  /// disabled by default. On an in-app route, Escape that reaches the alert
  /// and platform Back cancel with a `null` result unless a [PopScope] vetoes
  /// the pop. See [PureDialog.show] for how inner Escape handlers affect
  /// dismissal. Enabling [barrierDismissible] also requires a non-empty
  /// localized [barrierLabel]. Consumers remain responsible for an explicit
  /// safe cancel action.
  ///
  /// Like [PureDialog.show], the route honors reduced motion and defaults
  /// [reverseTransitionDuration] to [transitionDuration]. Native dialog
  /// windows have the same limitations as [PureDialog.show].
  ///
  /// If [initialFocusNode] is attached and focusable within the dialog, it
  /// receives focus when the route first becomes current. Otherwise the route
  /// honors a descendant autofocus request or focuses the first traversable
  /// descendant. The caller owns the node and must dispose it. For
  /// irreversible work, prefer the least destructive action; long structured
  /// content may instead use a non-action focus target near its beginning.
  static Future<T?> showAlert<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required Color barrierColor,
    required String semanticLabel,
    String? barrierLabel,
    bool barrierDismissible = false,
    bool useRootNavigator = true,
    RouteSettings? routeSettings,
    Offset? anchorPoint,
    Duration transitionDuration = const Duration(milliseconds: 400),
    Duration? reverseTransitionDuration,
    RouteTransitionsBuilder? transitionBuilder,
    FocusNode? initialFocusNode,
  }) {
    if (semanticLabel.trim().isEmpty) {
      throw ArgumentError.value(
        semanticLabel,
        'semanticLabel',
        'Alert dialogs require a non-empty localized semantic label.',
      );
    }
    if (barrierDismissible && (barrierLabel == null || barrierLabel.trim().isEmpty)) {
      throw ArgumentError.value(
        barrierLabel,
        'barrierLabel',
        'Dismissible alert barriers require a non-empty localized label.',
      );
    }

    return show<T>(
      context: context,
      barrierColor: barrierColor,
      barrierLabel: barrierLabel,
      barrierDismissible: barrierDismissible,
      useRootNavigator: useRootNavigator,
      routeSettings: routeSettings,
      anchorPoint: anchorPoint,
      transitionDuration: transitionDuration,
      reverseTransitionDuration: reverseTransitionDuration,
      transitionBuilder: transitionBuilder,
      builder: (context) => PureDialog(
        semanticsRole: SemanticsRole.alertDialog,
        semanticLabel: semanticLabel,
        child: _PureAlertDialogFocus(initialFocusNode: initialFocusNode, child: builder(context)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget dialog = excludeSemantics
        ? ExcludeSemantics(child: child)
        : Semantics(
            role: semanticsRole,
            container: true,
            explicitChildNodes: true,
            scopesRoute: modal,
            namesRoute: modal,
            label: semanticLabel,
            child: child,
          );

    if (modal && !excludeSemantics) {
      dialog = BlockSemantics(child: dialog);
    }

    return dialog;
  }
}

class _PureDialogRoute<T> extends RawDialogRoute<T> {
  _PureDialogRoute({
    required this._reducedMotion,
    required this._reverseTransitionDuration,
    required super.pageBuilder,
    required super.barrierDismissible,
    required super.barrierColor,
    required super.barrierLabel,
    required super.transitionDuration,
    required super.transitionBuilder,
    required super.settings,
    required super.requestFocus,
    required super.anchorPoint,
    required super.traversalEdgeBehavior,
  });

  bool _reducedMotion;
  final Duration? _reverseTransitionDuration;

  @override
  Duration get transitionDuration => _reducedMotion ? Duration.zero : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _reducedMotion ? Duration.zero : _reverseTransitionDuration ?? super.transitionDuration;

  // Put keyboard handling directly under the route scope, even when a custom
  // transition adds another focus scope around the page.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _DialogKeyboardDismissal(
    route: this,
    child: super.buildTransitions(context, animation, secondaryAnimation, child),
  );

  @override
  bool didPop(T? result) {
    final context = subtreeContext;
    if (!willHandlePopInternally && context != null && !_reducedMotion && reducedMotionOf(context)) {
      _reducedMotion = true;
      // The controller's durations were set when the route was installed.
      controller!.reverseDuration = Duration.zero;
    }
    return super.didPop(result);
  }
}

class _DialogKeyboardDismissal extends StatefulWidget {
  const _DialogKeyboardDismissal({required this.route, required this.child});

  final ModalRoute<Object?> route;
  final Widget child;

  @override
  State<_DialogKeyboardDismissal> createState() => _DialogKeyboardDismissalState();
}

class _DialogKeyboardDismissalState extends State<_DialogKeyboardDismissal> {
  static const _escape = SingleActivator(LogicalKeyboardKey.escape);

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addLateKeyEventHandler(_handleRouteScopeKey);
    if (widget.route.requestFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) => scheduleMicrotask(_ensureInitialFocus));
    }
  }

  void _ensureInitialFocus() {
    if (!mounted || !widget.route.isCurrent) {
      return;
    }
    // A route covered before its first build can still autofocus a child.
    // Wait for those requests to settle, then repair focus only within this
    // navigator. Do not override a focused descendant or an independent navigator.
    final scope = FocusScope.of(context, createDependency: false);
    final focusedContext = primaryFocus?.context;
    if (!scope.hasFocus &&
        focusedContext != null &&
        focusedContext.mounted &&
        Navigator.maybeOf(focusedContext) == widget.route.navigator) {
      scope.requestFocus();
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeLateKeyEventHandler(_handleRouteScopeKey);
    super.dispose();
  }

  void _dismiss() {
    if (widget.route.isCurrent) {
      unawaited(widget.route.navigator!.maybePop());
    }
  }

  KeyEventResult _handleRouteScopeKey(KeyEvent event) {
    // With no focused descendants, the SDK's route scope itself has focus.
    // It sits above the dialog's shortcuts. Match that exact scope, never
    // focus in another route, navigator, or view.
    if (!_escape.accepts(event, HardwareKeyboard.instance) ||
        !widget.route.isCurrent ||
        primaryFocus != FocusScope.of(context, createDependency: false)) {
      return KeyEventResult.ignored;
    }

    _dismiss();
    return KeyEventResult.handled;
  }

  KeyEventResult _handleNestedPageKey(FocusNode _, KeyEvent event) {
    if (!_escape.accepts(event, HardwareKeyboard.instance) || !widget.route.isCurrent) {
      return KeyEventResult.ignored;
    }
    final focused = primaryFocus;
    final focusedContext = focused?.context;
    if (focused == null || focusedContext == null || ModalRoute.of(focusedContext) is! PageRoute<Object?>) {
      return KeyEventResult.ignored;
    }
    // A plain nested page shadows the dialog's DismissIntent with Flutter's
    // disabled route action. Handle Escape after the normal shortcut and
    // descendant handlers, but don't reach across an intervening popup.
    final scope = FocusScope.of(context, createDependency: false);
    for (final ancestor in focused.ancestors.whereType<FocusScopeNode>()) {
      if (ancestor == scope) {
        _dismiss();
        return KeyEventResult.handled;
      }
      final ancestorContext = ancestor.context;
      if (ancestorContext != null && ModalRoute.of(ancestorContext) is PopupRoute<Object?>) {
        break;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    includeSemantics: false,
    onKeyEvent: _handleNestedPageKey,
    child: Shortcuts(
      shortcuts: PureIntentActions.dialog.shortcuts,
      child: Actions(
        actions: PureIntentActions.dialog.actions(onDismiss: _dismiss),
        child: widget.child,
      ),
    ),
  );
}

class _PureAlertDialogFocus extends StatefulWidget {
  const _PureAlertDialogFocus({required this.initialFocusNode, required this.child});

  final FocusNode? initialFocusNode;
  final Widget child;

  @override
  State<_PureAlertDialogFocus> createState() => _PureAlertDialogFocusState();
}

class _PureAlertDialogFocusState extends State<_PureAlertDialogFocus> {
  bool _resolved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A covered alert may build before it first becomes current. Resolve
    // its initial focus only when it can actually take focus.
    if (ModalRoute.isCurrentOf(context) == true && !_resolved) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_resolved && ModalRoute.of(context)?.isCurrent == true) {
          _resolveFocus();
        }
      });
    }
  }

  void _resolveFocus() {
    _resolved = true;
    final scope = FocusScope.of(context, createDependency: false);
    bool canFocusInside(FocusNode? node) =>
        node != null && (node.context?.mounted ?? false) && node.canRequestFocus && node.ancestors.contains(scope);

    final focusNode = widget.initialFocusNode;
    if (canFocusInside(focusNode)) {
      focusNode!.requestFocus();
      return;
    }

    final firstFocus = FocusTraversalGroup.maybeOf(context)?.findFirstFocus(scope, ignoreCurrentFocus: true);
    if (canFocusInside(firstFocus)) {
      scope.autofocus(firstFocus!);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
