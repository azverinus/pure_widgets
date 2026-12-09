import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Central namespace for Pure Widgets intent helpers. Access widget-specific helpers
/// via namespaces such as `PureIntentActions.button.shortcuts` and
/// `PureIntentActions.button.actions(...)`. Each helper returns the concrete
/// types expected for that widget to keep usage strongly typed and predictable.
///
/// This class is not intended to be instantiated or extended; use the static
/// members to access the helpers.
abstract final class PureIntentActions {
  /// Intent bindings for button activation.
  static const PureButtonIntentActions button = PureButtonIntentActions();

  /// Intent bindings for Link activation.
  static const PureLinkIntentActions link = PureLinkIntentActions();

  /// Intent bindings for checkbox activation.
  static const PureCheckboxIntentActions checkbox = PureCheckboxIntentActions();

  /// Intent bindings for binary toggle activation.
  static const PureToggleIntentActions toggle = PureToggleIntentActions();

  /// Intent bindings for accordion item activation.
  static const PureAccordionIntentActions accordion = PureAccordionIntentActions();

  /// Intent bindings for tab activation and navigation.
  static const PureTabIntentActions tab = PureTabIntentActions();

  /// Intent bindings for menu dismissal and navigation.
  static const PureMenuIntentActions menu = PureMenuIntentActions();

  /// Intent bindings for menu-bar traversal.
  static const PureMenubarIntentActions menubar = PureMenubarIntentActions();

  /// Intent bindings for select dismissal and navigation.
  static const PureSelectIntentActions select = PureSelectIntentActions();

  /// Intent bindings for dialog dismissal.
  static const PureDialogIntentActions dialog = PureDialogIntentActions();
}

// Intent helpers for button and activation-based widgets

class PureButtonIntentActions {
  const PureButtonIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _buttonShortcuts;

  /// The [shortcuts] without key repeats: a held key activates once. Repeats
  /// are consumed here, so they do not reach an enclosing activation shortcut
  /// (such as `WidgetsApp`'s) that would invoke [actions] again.
  Map<ShortcutActivator, Intent> get nonRepeatingShortcuts => _buttonShortcutsNoRepeat;

  Map<Type, Action<Intent>> actions({required VoidCallback onPressed}) => <Type, Action<Intent>>{
    ..._activation(onPressed),
    _KeyRepeatIntent: DoNothingAction(),
  };
}

class PureLinkIntentActions {
  const PureLinkIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _linkShortcuts;

  Map<Type, Action<Intent>> actions({required VoidCallback onPressed}) => <Type, Action<Intent>>{
    _LinkActivateIntent: CallbackAction<_LinkActivateIntent>(onInvoke: (_) => onPressed()),
  };
}

class PureCheckboxIntentActions {
  const PureCheckboxIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _buttonShortcuts;

  Map<Type, Action<Intent>> actions({required VoidCallback onToggle}) => _activation(onToggle);
}

class PureToggleIntentActions {
  const PureToggleIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _buttonShortcuts;

  Map<Type, Action<Intent>> actions({required VoidCallback onToggle}) => _activation(onToggle);
}

class PureAccordionIntentActions {
  const PureAccordionIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _buttonShortcuts;

  Map<Type, Action<Intent>> actions({required VoidCallback onToggle}) => _activation(onToggle);
}

// Intent helpers for tab widgets

class PureTabIntentActions {
  const PureTabIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _tabShortcuts;

  Map<Type, Action<Intent>> actions({
    required VoidCallback onActivate,
    required ValueChanged<TraversalDirection> onDirectionalFocus,
    VoidCallback? onFirstFocus,
    VoidCallback? onLastFocus,
  }) {
    final map = _activation(onActivate);
    map[DirectionalFocusIntent] = CallbackAction<DirectionalFocusIntent>(
      onInvoke: (intent) => onDirectionalFocus(intent.direction),
    );

    if (onFirstFocus != null) {
      map[_FirstFocusIntent] = CallbackAction<_FirstFocusIntent>(onInvoke: (_) => onFirstFocus());
    }

    if (onLastFocus != null) {
      map[_LastFocusIntent] = CallbackAction<_LastFocusIntent>(onInvoke: (_) => onLastFocus());
    }

    return map;
  }
}

// Intent helpers for menu and overlay collection widgets

class PureMenuIntentActions {
  const PureMenuIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _menuShortcuts;

  Map<Type, Action<Intent>> actions({
    required VoidCallback onDismiss,
    required VoidCallback onFirstFocus,
    required VoidCallback onLastFocus,
  }) => <Type, Action<Intent>>{
    DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => onDismiss()),
    NextFocusIntent: NextFocusAction(),
    PreviousFocusIntent: PreviousFocusAction(),
    _FirstFocusIntent: CallbackAction<_FirstFocusIntent>(onInvoke: (_) => onFirstFocus()),
    _LastFocusIntent: CallbackAction<_LastFocusIntent>(onInvoke: (_) => onLastFocus()),
  };
}

// Intent helpers for menu bars

class PureMenubarIntentActions {
  const PureMenubarIntentActions();

  /// Left/Right (reading-direction aware) and Home/End move between bar
  /// triggers.
  Map<ShortcutActivator, Intent> barShortcuts(TextDirection direction) {
    final ltr = direction == TextDirection.ltr;

    return <ShortcutActivator, Intent>{
      SingleActivator(ltr ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft): const _MenubarNextIntent(),
      SingleActivator(ltr ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight):
          const _MenubarPreviousIntent(),
      const SingleActivator(LogicalKeyboardKey.home): const _FirstFocusIntent(),
      const SingleActivator(LogicalKeyboardKey.end): const _LastFocusIntent(),
    };
  }

  /// Up/Down on a bar trigger opens that menu.
  Map<ShortcutActivator, Intent> get triggerShortcuts => _menubarTriggerShortcuts;

  /// Actions for [barShortcuts].
  Map<Type, Action<Intent>> barActions({
    required VoidCallback onNext,
    required VoidCallback onPrevious,
    required VoidCallback onFirst,
    required VoidCallback onLast,
  }) => <Type, Action<Intent>>{
    _MenubarNextIntent: CallbackAction<_MenubarNextIntent>(onInvoke: (_) => onNext()),
    _MenubarPreviousIntent: CallbackAction<_MenubarPreviousIntent>(onInvoke: (_) => onPrevious()),
    _FirstFocusIntent: CallbackAction<_FirstFocusIntent>(onInvoke: (_) => onFirst()),
    _LastFocusIntent: CallbackAction<_LastFocusIntent>(onInvoke: (_) => onLast()),
  };

  /// Actions for [triggerShortcuts].
  Map<Type, Action<Intent>> triggerActions({required VoidCallback onOpen}) => <Type, Action<Intent>>{
    _OpenOverlayIntent: CallbackAction<_OpenOverlayIntent>(onInvoke: (_) => onOpen()),
  };
}

// Intent helpers for select and combobox widgets

class PureSelectIntentActions {
  const PureSelectIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _selectShortcuts;

  /// Without [onDismiss], Escape on the trigger passes to an enclosing
  /// dismiss action (a dialog or popover around a closed select).
  Map<Type, Action<Intent>> actions({
    VoidCallback? onDismiss,
    VoidCallback? onOpenOverlay,
    VoidCallback? onPageUp,
    VoidCallback? onPageDown,
  }) {
    final map = <Type, Action<Intent>>{
      if (onDismiss != null) DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => onDismiss()),
    };

    if (onOpenOverlay != null) {
      map[_OpenOverlayIntent] = CallbackAction<_OpenOverlayIntent>(onInvoke: (_) => onOpenOverlay());
    }

    if (onPageUp != null) {
      map[_PageUpIntent] = CallbackAction<_PageUpIntent>(onInvoke: (_) => onPageUp());
    }

    if (onPageDown != null) {
      map[_PageDownIntent] = CallbackAction<_PageDownIntent>(onInvoke: (_) => onPageDown());
    }

    return map;
  }
}

// Intent helpers for dialog widgets

class PureDialogIntentActions {
  const PureDialogIntentActions();

  Map<ShortcutActivator, Intent> get shortcuts => _dialogShortcuts;

  Map<Type, Action<Intent>> actions({required VoidCallback onDismiss}) => {
    DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => onDismiss()),
  };
}

// Shared shortcut definitions and helper functions

const Map<ShortcutActivator, Intent> _buttonShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter): ButtonActivateIntent(),
};

const Map<ShortcutActivator, Intent> _buttonShortcutsNoRepeat = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.space, includeRepeats: false): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): ButtonActivateIntent(),
  _KeyRepeatActivator(LogicalKeyboardKey.enter): _KeyRepeatIntent(),
  _KeyRepeatActivator(LogicalKeyboardKey.space): _KeyRepeatIntent(),
  _KeyRepeatActivator(LogicalKeyboardKey.numpadEnter): _KeyRepeatIntent(),
};

/// Matches only the key-repeat events of [trigger].
class _KeyRepeatActivator extends ShortcutActivator {
  const _KeyRepeatActivator(this.trigger);

  final LogicalKeyboardKey trigger;

  @override
  Iterable<LogicalKeyboardKey> get triggers => <LogicalKeyboardKey>[trigger];

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) => event is KeyRepeatEvent && event.logicalKey == trigger;

  @override
  String debugDescribeKeys() => 'repeat of ${trigger.debugName}';
}

/// A key repeat the button consumes without acting.
class _KeyRepeatIntent extends Intent {
  const _KeyRepeatIntent();
}

const Map<ShortcutActivator, Intent> _linkShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): _LinkActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): _LinkActivateIntent(),
};

const Map<ShortcutActivator, Intent> _tabShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter): ButtonActivateIntent(),
  SingleActivator(LogicalKeyboardKey.arrowLeft): DirectionalFocusIntent(TraversalDirection.left),
  SingleActivator(LogicalKeyboardKey.arrowRight): DirectionalFocusIntent(TraversalDirection.right),
  SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(TraversalDirection.up),
  SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(TraversalDirection.down),
  SingleActivator(LogicalKeyboardKey.home): _FirstFocusIntent(),
  SingleActivator(LogicalKeyboardKey.end): _LastFocusIntent(),
};

const Map<ShortcutActivator, Intent> _menuShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
  SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
  SingleActivator(LogicalKeyboardKey.home): _FirstFocusIntent(),
  SingleActivator(LogicalKeyboardKey.end): _LastFocusIntent(),
};

const Map<ShortcutActivator, Intent> _selectShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
  SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
  SingleActivator(LogicalKeyboardKey.pageUp): _PageUpIntent(),
  SingleActivator(LogicalKeyboardKey.pageDown): _PageDownIntent(),
  SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): _OpenOverlayIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): DismissIntent(),
};

const Map<ShortcutActivator, Intent> _menubarTriggerShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.arrowDown): _OpenOverlayIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp): _OpenOverlayIntent(),
};

const Map<ShortcutActivator, Intent> _dialogShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
};

Map<Type, Action<Intent>> _activation(VoidCallback handler) => <Type, Action<Intent>>{
  ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => handler()),
  ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => handler()),
};

// Custom intent definitions for keyboard navigation

/// Intent: activate a Link without inheriting Button/Space behavior.
class _LinkActivateIntent extends Intent {
  const _LinkActivateIntent();
}

/// Intent: Move focus to first item in a collection.
class _FirstFocusIntent extends Intent {
  const _FirstFocusIntent();
}

/// Intent: Move focus to last item in a collection.
class _LastFocusIntent extends Intent {
  const _LastFocusIntent();
}

/// Intent: Move focus by page up (large jump backward).
class _PageUpIntent extends Intent {
  const _PageUpIntent();
}

/// Intent: Move focus by page down (large jump forward).
class _PageDownIntent extends Intent {
  const _PageDownIntent();
}

/// Intent: move to the next menu-bar trigger.
class _MenubarNextIntent extends Intent {
  const _MenubarNextIntent();
}

/// Intent: move to the previous menu-bar trigger.
class _MenubarPreviousIntent extends Intent {
  const _MenubarPreviousIntent();
}

/// Intent: Open overlay/dropdown.
class _OpenOverlayIntent extends Intent {
  const _OpenOverlayIntent();
}
