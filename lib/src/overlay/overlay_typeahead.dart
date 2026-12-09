import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../utils/focus_in_view.dart';

class _TypeaheadEntry {
  _TypeaheadEntry(this.label, this.focusNode);

  final String label; // normalized to lowercase
  final FocusNode focusNode;
}

/// Wires WAI-ARIA style type-to-focus into an overlay panel.
///
/// Printable characters typed while focus is inside this panel accumulate into
/// a buffer that resets after [timeout]; focus moves to the first item, in
/// layout order, whose label starts with the buffer (case-insensitive), and
/// the item is scrolled into view. Repeating the same first letter cycles
/// through the items sharing it. Items register through [TypeaheadItem]; the
/// menu and select panels install this widget around their content.
///
/// Place it inside the panel's `AnchoredOverlay`. Only keys typed while focus
/// is inside [child] take part, and only those that nothing in the focus tree
/// handled, so shortcuts, Enter and arrow keys keep their meaning, and so do
/// chords with Control, Meta or Alt (AltGr characters still type). Keys typed
/// into a text field in the panel are left to the field, and items of a nested
/// panel stay out of this one.
///
/// Space extends a search that is under way, so "new f" reaches "New Folder";
/// with no search under way, or once it has timed out, Space activates the
/// focused item as usual.
///
/// Only items that are built take part: an item a lazy list has not built yet
/// is not registered, so typing cannot reach it until it scrolls into the
/// built range.
class OverlayTypeahead extends StatefulWidget {
  /// Creates a typeahead container around a panel subtree.
  const OverlayTypeahead({required this.child, super.key, this.timeout = const Duration(seconds: 1)});

  /// The panel content containing [TypeaheadItem]s.
  final Widget child;

  /// Idle time after which the typed buffer resets.
  final Duration timeout;

  @override
  State<OverlayTypeahead> createState() => _OverlayTypeaheadState();
}

class _OverlayTypeaheadState extends State<OverlayTypeahead> {
  final Set<_TypeaheadEntry> _entries = {};
  // Has focus while focus is anywhere in the child: typing on an unrelated
  // widget in the same scope is not this typeahead's.
  final FocusNode _subtree = FocusNode(debugLabel: 'OverlayTypeahead', canRequestFocus: false, skipTraversal: true);
  Timer? _resetTimer;
  String _buffer = '';

  void _register(_TypeaheadEntry entry) => _entries.add(entry);

  void _unregister(_TypeaheadEntry entry) => _entries.remove(entry);

  /// The focus scope of the panel this typeahead serves.
  FocusScopeNode get _scope => FocusScope.of(context, createDependency: false);

  @override
  void initState() {
    super.initState();
    // Late: only keys the focus tree left unhandled reach typeahead, so a
    // shortcut or an item's own key binding always wins.
    FocusManager.instance.addLateKeyEventHandler(_handleKey);
    // Early: Space during a search must reach typeahead before the focused
    // item's activation binding.
    FocusManager.instance.addEarlyKeyEventHandler(_handleSpace);
  }

  @override
  void dispose() {
    FocusManager.instance.removeLateKeyEventHandler(_handleKey);
    FocusManager.instance.removeEarlyKeyEventHandler(_handleSpace);
    _resetTimer?.cancel();
    _subtree.dispose();
    super.dispose();
  }

  /// Whether a key typed now belongs to this typeahead: focus is inside
  /// [OverlayTypeahead.child] or on a node that encloses it (such as the
  /// panel's container), directly in this panel's scope (a nested panel has
  /// its own scope and its own typeahead), and not in a text field.
  bool get _ownsFocus {
    final primary = FocusManager.instance.primaryFocus;
    if (!mounted || primary == null || primary.nearestScope != _scope) {
      return false;
    }
    if (!_subtree.hasFocus && !_subtree.ancestors.contains(primary)) {
      return false;
    }

    return primary.context?.findAncestorStateOfType<EditableTextState>() == null;
  }

  void _restartTimer() {
    _resetTimer?.cancel();
    _resetTimer = Timer(widget.timeout, () => _buffer = '');
  }

  KeyEventResult _handleSpace(KeyEvent event) {
    if (_buffer.isEmpty || event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.space || !_ownsFocus) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed || keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    // A held Space neither activates nor grows the search.
    if (event is KeyDownEvent) {
      _restartTimer();
      _buffer += ' ';
      _moveTo(_buffer, restart: false);
    }

    return KeyEventResult.handled;
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (event is KeyUpEvent || !_ownsFocus) {
      return KeyEventResult.ignored;
    }
    final character = event.character;
    // Whitespace and control characters stay with activation and shortcuts.
    if (character == null || character.trim().isEmpty) {
      return KeyEventResult.ignored;
    }
    // Control and Alt together are AltGr on Windows, which types characters.
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed || keyboard.isControlPressed != keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }

    final typed = character.toLowerCase();
    _restartTimer();

    // Same-letter repetition cycles instead of narrowing ("ccc" walks the
    // c-items rather than looking for a literal "ccc").
    final cycling = _buffer.isNotEmpty && typed.length == 1 && _buffer.split('').every((c) => c == typed);
    _buffer = cycling ? typed : _buffer + typed;

    return _moveTo(_buffer, restart: !cycling) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// The registered items that can take focus, in layout order: top to
  /// bottom, then in reading order.
  List<_TypeaheadEntry> _ordered() {
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    return [
      for (final entry in _entries)
        if (entry.focusNode.context?.mounted ?? false) entry,
    ]..sort((a, b) {
      final ra = a.focusNode.rect;
      final rb = b.focusNode.rect;
      final byTop = ra.top.compareTo(rb.top);
      if (byTop != 0) {
        return byTop;
      }

      return rtl ? rb.right.compareTo(ra.right) : ra.left.compareTo(rb.left);
    });
  }

  bool _moveTo(String query, {required bool restart}) {
    final entries = _ordered();
    if (entries.isEmpty) {
      return false;
    }
    final current = entries.indexWhere((entry) => entry.focusNode.hasFocus);
    // A grown buffer keeps the current match; a fresh or repeated letter
    // advances past the currently focused item (WAI-ARIA menu pattern).
    final skipCurrent = !restart || (query.length == 1 && current >= 0 && entries[current].label.startsWith(query));
    final start = current < 0 ? 0 : (skipCurrent ? current + 1 : current);
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[(start + i) % entries.length];
      if (entry.focusNode.canRequestFocus && entry.label.startsWith(query)) {
        requestFocusInView(entry.focusNode);

        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _subtree,
    includeSemantics: false,
    child: _TypeaheadRegistry(state: this, child: widget.child),
  );
}

class _TypeaheadRegistry extends InheritedWidget {
  const _TypeaheadRegistry({required this.state, required super.child});

  final _OverlayTypeaheadState state;

  @override
  bool updateShouldNotify(_TypeaheadRegistry oldWidget) => state != oldWidget.state;
}

/// Registers one focusable item with the enclosing [OverlayTypeahead].
///
/// Typeahead moves focus to the item through its [FocusNode]: [focusNode]
/// when the owner supplies one (for example to open a panel focused on this
/// item), otherwise a node this widget creates and disposes. [builder] always
/// receives that node and must hand it to the item's focus owner.
///
/// The item registers only with an [OverlayTypeahead] in the same panel (focus
/// scope), and only with a non-empty [label].
class TypeaheadItem extends StatefulWidget {
  /// Creates a typeahead registration around one item.
  const TypeaheadItem({required this.builder, super.key, this.label, this.focusNode});

  /// The matchable label; null or empty leaves the item unmatchable.
  final String? label;

  /// The owner's node for this item; it is used in place of a node of this
  /// widget's own. The owner keeps and disposes it.
  final FocusNode? focusNode;

  /// Builds the item, wiring the [FocusNode] into its focus owner.
  final Widget Function(BuildContext context, FocusNode focusNode) builder;

  @override
  State<TypeaheadItem> createState() => _TypeaheadItemState();
}

class _TypeaheadItemState extends State<TypeaheadItem> {
  FocusNode? _ownNode;
  // The registry this item can register with, and the one it did.
  _OverlayTypeaheadState? _registry;
  _OverlayTypeaheadState? _registeredWith;
  _TypeaheadEntry? _entry;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'TypeaheadItem'));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final registry = context.dependOnInheritedWidgetOfExactType<_TypeaheadRegistry>()?.state;
    // A nested panel inside this one has its own focus scope: its items must
    // not answer the outer panel's typing.
    final samePanel =
        registry != null &&
        FocusScope.of(context, createDependency: false) == FocusScope.of(registry.context, createDependency: false);
    _registry = samePanel ? registry : null;
    _sync();
  }

  @override
  void didUpdateWidget(covariant TypeaheadItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.label != oldWidget.label || widget.focusNode != oldWidget.focusNode) {
      _sync();
    }
  }

  void _sync() {
    final label = widget.label?.toLowerCase();
    final registry = _registry;
    final wanted = registry != null && label != null && label.isNotEmpty;
    final entry = _entry;
    // Registration order does not matter (typeahead orders by layout), so
    // keep an unchanged entry instead of re-adding it on every dependency
    // change.
    if (wanted &&
        entry != null &&
        identical(_registeredWith, registry) &&
        identical(entry.focusNode, _node) &&
        entry.label == label) {
      return;
    }
    _unregister();
    if (wanted) {
      final newEntry = _entry = _TypeaheadEntry(label, _node);
      registry._register(newEntry);
      _registeredWith = registry;
    }
  }

  void _unregister() {
    final entry = _entry;
    if (entry != null) {
      _registeredWith?._unregister(entry);
    }
    _entry = null;
    _registeredWith = null;
  }

  @override
  void dispose() {
    _unregister();
    _ownNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _node);
}
