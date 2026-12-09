import 'package:flutter/widgets.dart';

/// Base class for overlay scope widgets that provide context to their children.
///
/// This class provides the common pattern for InheritedWidget-based scopes
/// used by overlay widgets like PureMenu and PureSelect.
abstract class OverlayScope<T> extends InheritedWidget {
  /// Creates a scope that exposes overlay state to [child].
  const OverlayScope({required super.child, super.key});

  /// Returns the scope of the specified type that most tightly encloses the given [context].
  ///
  /// This method returns null if no scope of the specified type is found.
  @protected
  static S? maybeOf<S extends OverlayScope<Object?>>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType();

  /// Returns the scope of the specified type that most tightly encloses the given [context].
  ///
  /// If no scope is found, this method throws a [FlutterError] with a
  /// descriptive message — in release builds too, never a bare null-cast.
  @protected
  static S of<S extends OverlayScope<Object?>>(
    BuildContext context, {
    required Type scopeConsumer,
    required Type scopeOwner,
  }) {
    final S? result = maybeOf<S>(context);
    if (result == null) {
      throw FlutterError.fromParts([
        ErrorSummary('$scopeConsumer requires a $scopeOwner ancestor.'),
        ErrorDescription(
          'The $scopeConsumer widget must be placed inside the overlayBuilder '
          'callback of a $scopeOwner widget.',
        ),
        ErrorHint(
          'Ensure that $scopeConsumer is only used within:\n'
          '$scopeOwner(\n'
          '  overlayBuilder: (context, info) {\n'
          '    return $scopeConsumer(...); // ✓ Correct usage\n'
          '  },\n'
          ')',
        ),
        context.describeElement('The context used was'),
      ]);
    }

    return result;
  }
}
