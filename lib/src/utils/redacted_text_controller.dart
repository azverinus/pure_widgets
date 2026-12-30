import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A [TextEditingController] whose string representation omits its text.
///
/// The inherited [toString] prints the whole value, and [EditableText] adds its
/// controller to every widget dump, including for obscured fields. Fields that
/// own their controller use this one, because the same controller stays in
/// place when a field starts obscuring its text.
class RedactedTextEditingController extends TextEditingController {
  RedactedTextEditingController({super.text});

  RedactedTextEditingController.fromValue(super.value) : super.fromValue();

  @override
  String toString() => describeIdentity(this);
}

/// Restores a [RedactedTextEditingController].
class RestorableRedactedTextEditingController extends RestorableTextEditingController {
  RestorableRedactedTextEditingController([this._initialValue = TextEditingValue.empty])
    : super.fromValue(_initialValue);

  final TextEditingValue _initialValue;

  @override
  TextEditingController createDefaultValue() => RedactedTextEditingController.fromValue(_initialValue);

  @override
  TextEditingController fromPrimitives(Object? data) => RedactedTextEditingController(text: data! as String);
}
