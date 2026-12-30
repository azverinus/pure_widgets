import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

/// A synthetic secret. It must never show up outside the owner's callbacks and
/// controller. No other text in these tests contains it.
const _sentinel = '7391';

class _Seen {
  PurePinFieldState? field;
  PurePinFieldState? inheritedField;
  PureTextFieldState? editor;
  final slots = <int, PurePinFieldSlotState>{};
  final inheritedSlots = <int, PurePinFieldSlotState>{};
}

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Builder(
    builder: (context) => MediaQuery.fromView(
      view: View.of(context),
      child: Overlay.wrap(child: Center(child: child)),
    ),
  ),
);

Widget _pin(
  _Seen seen, {
  bool otp = false,
  int length = 6,
  TextEditingController? controller,
  String? initialValue,
  FocusNode? focusNode,
  bool enabled = true,
  bool showSystemKeyboard = true,
  RegExp? allowedCharacters,
  TextInputType? keyboardType,
  Iterable<String>? autofillHints,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onCompleted,
}) {
  Widget builder(BuildContext context, PurePinFieldState state, List<Widget> slots) {
    if (!otp) {
      expect(context.findAncestorWidgetOfExactType<PureTextField>(), isNull);
    }
    seen.field = state;

    return Builder(
      builder: (context) {
        seen
          ..inheritedField = PurePinFieldState.of(context)
          ..editor = PureTextFieldState.of(context);

        return Row(mainAxisSize: MainAxisSize.min, children: slots);
      },
    );
  }

  Widget slotBuilder(BuildContext context, PurePinFieldSlotState state) {
    if (!otp) {
      expect(context.findAncestorWidgetOfExactType<PureTextField>(), isNull);
    }
    seen.slots[state.index] = state;

    return Builder(
      builder: (context) {
        seen.inheritedSlots[state.index] = PurePinFieldSlotState.of(context);

        return SizedBox(width: 40, height: 48, child: Text(state.isFilled ? (state.character ?? '•') : '_'));
      },
    );
  }

  return otp
      ? PurePinField.otp(
          initialValue: initialValue,
          length: length,
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          enabled: enabled,
          showSystemKeyboard: showSystemKeyboard,
          onChanged: onChanged,
          onCompleted: onCompleted,
          builder: builder,
          slotBuilder: slotBuilder,
        )
      : PurePinField(
          initialValue: initialValue,
          length: length,
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          enabled: enabled,
          showSystemKeyboard: showSystemKeyboard,
          allowedCharacters: allowedCharacters,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          onChanged: onChanged,
          onCompleted: onCompleted,
          builder: builder,
          slotBuilder: slotBuilder,
        );
}

final _editor = find.semantics.byPredicate(
  (node) => !node.isMergedIntoParent && node.getSemanticsData().flagsCollection.isTextField,
);

/// The configuration most recently sent to the platform input method.
Map<String, dynamic> _inputConfiguration(WidgetTester tester) {
  for (final call in tester.testTextInput.log.reversed) {
    if (call.method == 'TextInput.updateConfig') {
      return (call.arguments as Map<Object?, Object?>).cast();
    }
    if (call.method == 'TextInput.setClient') {
      return ((call.arguments as List<Object?>)[1]! as Map<Object?, Object?>).cast();
    }
  }
  fail('No text input configuration was sent.');
}

/// Everything a debug dump of the running app prints.
String _debugOutput(WidgetTester tester) => [
  tester.binding.rootElement!.toStringDeep(),
  for (final view in tester.binding.renderViews) ...[
    view.toStringDeep(),
    view.owner!.semanticsOwner!.rootSemanticsNode!.toStringDeep(),
  ],
].join('\n');

void _expectSecretPresentation(_Seen seen, {required int filled}) {
  for (final state in [seen.field!, seen.inheritedField!]) {
    expect(state.value, isNull);
    expect(state.filledLength, filled);
    expect(state.props, isNot(contains(_sentinel)));
    expect('$state', isNot(contains(_sentinel)));
  }
  for (final slots in [seen.slots, seen.inheritedSlots]) {
    expect(slots.values.map((slot) => slot.character), everyElement(isNull));
    expect(slots.values.where((slot) => slot.isFilled), hasLength(filled));
  }
  expect(seen.editor!.text, '•' * filled);
  expect(seen.editor!.hasText, filled > 0);
}

void main() {
  for (final otp in [false, true]) {
    test('rejects two text sources without exposing the initial value (otp: $otp)', () {
      final controller = TextEditingController(text: 'not digits');
      addTearDown(controller.dispose);
      expect(
        () => _pin(_Seen(), otp: otp, controller: controller, initialValue: _sentinel),
        throwsA(isA<ArgumentError>().having((error) => error.toString(), 'message', isNot(contains(_sentinel)))),
      );
      expect(controller.text, 'not digits');
    });

    test('rejects an empty slot range (otp: $otp)', () {
      expect(() => _pin(_Seen(), otp: otp, length: 0), throwsArgumentError);
    });
  }

  group('PurePinField secret', () {
    for (final switchAfterChange in [false, true]) {
      testWidgets('switching to OTP drops pending PIN callbacks (changed: $switchAfterChange)', (tester) async {
        final otp = ValueNotifier(false);
        final controller = TextEditingController();
        addTearDown(otp.dispose);
        addTearDown(controller.dispose);
        final received = <String>[];
        await tester.pumpWidget(
          _host(
            ValueListenableBuilder<bool>(
              valueListenable: otp,
              builder: (context, isOtp, child) => _pin(
                _Seen(),
                otp: isOtp,
                length: _sentinel.length,
                controller: controller,
                onChanged: isOtp ? received.add : (_) => otp.value = true,
                onCompleted: received.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        controller.text = _sentinel;
        if (!switchAfterChange) {
          otp.value = true;
        }
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(find.bySubtype<EditableText>()).obscureText, isFalse);
        expect(received, isEmpty);
      });
    }

    for (final switchAfterChange in [false, true]) {
      testWidgets('switching from OTP keeps pending callbacks (changed: $switchAfterChange)', (tester) async {
        final otp = ValueNotifier(true);
        final controller = TextEditingController();
        addTearDown(otp.dispose);
        addTearDown(controller.dispose);
        final events = <String>[];
        await tester.pumpWidget(
          _host(
            ValueListenableBuilder<bool>(
              valueListenable: otp,
              builder: (context, isOtp, child) => _pin(
                _Seen(),
                otp: isOtp,
                length: _sentinel.length,
                controller: controller,
                onChanged: (value) {
                  events.add('changed:$value');
                  otp.value = false;
                },
                onCompleted: (value) => events.add('completed:$value'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        controller.text = _sentinel;
        if (!switchAfterChange) {
          otp.value = false;
        }
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(find.bySubtype<EditableText>()).obscureText, isTrue);
        expect(events, ['changed:$_sentinel', 'completed:$_sentinel']);
      });
    }

    testWidgets('gives builders and descendants occupancy, the active slot and status only', (tester) async {
      final seen = _Seen();
      final callbacks = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          _pin(
            seen,
            controller: controller,
            onChanged: (value) => callbacks.add('changed:$value'),
            onCompleted: (value) => callbacks.add('completed:$value'),
          ),
        ),
      );
      await tester.pump();

      tester.testTextInput.enterText(_sentinel);
      await tester.pumpAndSettle();
      _expectSecretPresentation(seen, filled: 4);
      expect(seen.field!.activeIndex, 4);
      expect(seen.slots[4]!.isActive, isTrue);
      expect(find.text('•'), findsNWidgets(4));
      expect(find.text('_'), findsNWidgets(2));

      // The owner still reads the value.
      expect(controller.text, _sentinel);
      tester.testTextInput.enterText('${_sentinel}28');
      await tester.pumpAndSettle();
      expect(callbacks, ['changed:$_sentinel', 'changed:${_sentinel}28', 'completed:${_sentinel}28']);
      expect(seen.field!.isComplete, isTrue);
    });

    for (final enabled in [true, false]) {
      testWidgets('masks the accessible value (enabled: $enabled)', (tester) async {
        final controller = TextEditingController(text: _sentinel);
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(_pin(_Seen(), controller: controller, enabled: enabled)));
        await tester.pumpAndSettle();

        final data = _editor.evaluate().single.getSemanticsData();
        expect(data.value, '••••');
        expect(data.flagsCollection.isObscured, isTrue);
        if (enabled) {
          tester.semantics.performAction(_editor, SemanticsAction.setText, args: '28');
          await tester.pumpAndSettle();
          expect(controller.text, '28');
          expect(_editor.evaluate().single.getSemanticsData().value, '••');
        }
      });
    }

    testWidgets('configures the input method for a secret', (tester) async {
      await tester.pumpWidget(_host(_pin(_Seen())));
      await tester.pump();

      final configuration = _inputConfiguration(tester);
      expect(configuration['obscureText'], isTrue);
      expect(configuration['autocorrect'], isFalse);
      expect(configuration['enableSuggestions'], isFalse);
      expect(configuration['enableIMEPersonalizedLearning'], isFalse);
      expect(configuration['smartDashesType'], '${SmartDashesType.disabled.index}');
      expect(configuration['smartQuotesType'], '${SmartQuotesType.disabled.index}');
      expect(configuration['autofill'], isNull);
      // Android ignores obscureText for number keyboards. Only this flag
      // selects its numeric password input type.
      expect(configuration['inputType'], const TextInputType.numberWithOptions(password: true).toJson());
    });

    testWidgets('keeps a requested number keyboard secret and other types as given', (tester) async {
      await tester.pumpWidget(
        _host(_pin(_Seen(), keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true))),
      );
      await tester.pump();
      expect(
        _inputConfiguration(tester)['inputType'],
        const TextInputType.numberWithOptions(signed: true, decimal: true, password: true).toJson(),
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(_pin(_Seen(), allowedCharacters: RegExp('[a-z]'))));
      await tester.pump();
      expect(_inputConfiguration(tester)['inputType'], TextInputType.text.toJson());
    });

    testWidgets('never asks for a one-time code but keeps other hints', (tester) async {
      await tester.pumpWidget(_host(_pin(_Seen(), autofillHints: const [AutofillHints.oneTimeCode])));
      await tester.pump();
      expect(_inputConfiguration(tester)['autofill'], isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _host(_pin(_Seen(), autofillHints: const [AutofillHints.oneTimeCode, AutofillHints.password])),
      );
      await tester.pump();
      final autofill = _inputConfiguration(tester)['autofill'] as Map<Object?, Object?>;
      expect(autofill['hints'], [AutofillHints.password]);
    });

    testWidgets('keeps the value out of debug output, even as it is typed', (tester) async {
      // Mobile platforms can reveal the last typed character of a password.
      tester.platformDispatcher.brieflyShowPasswordTestValue = true;
      addTearDown(tester.platformDispatcher.resetBrieflyShowPassword);
      await tester.pumpWidget(_host(_pin(_Seen(), allowedCharacters: RegExp('[α-ω]'))));
      await tester.pump();

      // Greek letters occur nowhere else in the dump, so one is enough to fail.
      for (final text in ['λ', 'λψ', 'λψξ']) {
        tester.testTextInput.enterText(text);
        await tester.pump();
        expect(_debugOutput(tester), isNot(matches(RegExp('[α-ω]'))));
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}));

    testWidgets('rejecting an edit in the middle keeps the original character masked', (tester) async {
      tester.platformDispatcher.brieflyShowPasswordTestValue = true;
      addTearDown(tester.platformDispatcher.resetBrieflyShowPassword);
      final controller = TextEditingController(text: 'λψ');
      addTearDown(controller.dispose);
      final seen = _Seen();
      Widget app() => _host(_pin(seen, controller: controller, allowedCharacters: RegExp('[α-ω]')));
      await tester.pumpWidget(app());
      await tester.pump();
      controller.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: 'λ0ψ', selection: TextSelection.collapsed(offset: 2)),
      );
      await tester.pumpWidget(app());
      expect(controller.text, 'λψ');
      expect(tester.binding.renderViews.first.toStringDeep(), isNot(matches(RegExp('[α-ω]'))));
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('keeps the value out of a failing callback report', (tester) async {
      await tester.pumpWidget(_host(_pin(_Seen(), onChanged: (_) => throw StateError('owner failure'))));
      await tester.pump();
      final reports = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reports.add;
      tester.testTextInput.enterText(_sentinel);
      await tester.pump();
      FlutterError.onError = previous;

      expect(reports, hasLength(1));
      expect(reports.single.exception, isStateError);
      expect(reports.single.toString(), isNot(contains(_sentinel)));
    });

    testWidgets('a custom keypad fills slots without exposing the value', (tester) async {
      final seen = _Seen();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(_pin(seen, controller: controller, showSystemKeyboard: false)));
      await tester.pump();

      controller.text = _sentinel;
      await tester.pumpAndSettle();
      _expectSecretPresentation(seen, filled: 4);
      expect(_editor.evaluate().single.getSemanticsData().value, '••••');
    });
  });

  group('PurePinField.otp', () {
    testWidgets('shows digits and asks for one-time-code autofill', (tester) async {
      final seen = _Seen();
      await tester.pumpWidget(_host(_pin(seen, otp: true)));
      await tester.pump();
      tester.testTextInput.enterText(_sentinel);
      await tester.pumpAndSettle();

      expect(seen.field!.value, _sentinel);
      expect([for (var i = 0; i < 6; i++) seen.slots[i]!.character], ['7', '3', '9', '1', null, null]);
      expect(_editor.evaluate().single.getSemanticsData().value, _sentinel);
      final configuration = _inputConfiguration(tester);
      expect(configuration['obscureText'], isFalse);
      expect(configuration['inputType'], TextInputType.number.toJson());
      expect((configuration['autofill'] as Map<Object?, Object?>)['hints'], [AutofillHints.oneTimeCode]);
    });

    testWidgets('keeps an internally owned value out of debug controller output', (tester) async {
      await tester.pumpWidget(_host(_pin(_Seen(), otp: true)));
      await tester.pump();
      tester.testTextInput.enterText(_sentinel);
      await tester.pump();

      expect('${tester.widget<EditableText>(find.byType(EditableText)).controller}', isNot(contains(_sentinel)));
    });
  });

  testWidgets('switching modes drops plaintext and keeps the value, focus and callbacks', (tester) async {
    final seen = _Seen();
    final otp = ValueNotifier(true);
    final focusNode = FocusNode();
    addTearDown(otp.dispose);
    addTearDown(focusNode.dispose);
    final changes = <String>[];
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder<bool>(
          valueListenable: otp,
          builder: (context, value, child) => _pin(seen, otp: value, focusNode: focusNode, onChanged: changes.add),
        ),
      ),
    );
    await tester.pump();
    tester.testTextInput.enterText(_sentinel);
    await tester.pumpAndSettle();
    expect(seen.field!.value, _sentinel);

    // Android only applies the keyboard configuration on setClient.
    tester.testTextInput.log.clear();
    otp.value = false;
    await tester.pump(); // The first secret frame must already be clean.
    _expectSecretPresentation(seen, filled: 4);
    expect(find.text('•'), findsNWidgets(4));
    expect(_editor.evaluate().single.getSemanticsData().value, '••••');
    expect(_debugOutput(tester), isNot(contains(_sentinel)));
    expect(tester.testTextInput.log.map((call) => call.method), contains('TextInput.setClient'));
    final secret = tester.testTextInput.setClientArgs!;
    expect(secret['inputType'], const TextInputType.numberWithOptions(password: true).toJson());
    expect(secret['obscureText'], isTrue);
    expect(secret['enableIMEPersonalizedLearning'], isFalse);
    expect(secret['autofill'], isNull);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(focusNode.hasPrimaryFocus, isTrue);

    tester.testTextInput.log.clear();
    otp.value = true;
    await tester.pump();
    expect(seen.field!.value, _sentinel);
    expect(tester.testTextInput.log.map((call) => call.method), contains('TextInput.setClient'));
    expect(tester.testTextInput.setClientArgs!['obscureText'], isFalse);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(focusNode.hasPrimaryFocus, isTrue);
    expect(changes, [_sentinel]);
  });

  group('PureTextField password diagnostics', () {
    testWidgets('never renders the last typed password character', (tester) async {
      tester.platformDispatcher.brieflyShowPasswordTestValue = true;
      addTearDown(tester.platformDispatcher.resetBrieflyShowPassword);
      final changes = <String>[];
      await tester.pumpWidget(
        _host(
          PureTextField(
            autofocus: true,
            obscureText: true,
            obscuringCharacter: '*',
            onChanged: changes.add,
            builder: (context, state, editable) => editable,
          ),
        ),
      );
      await tester.pump();
      for (final text in ['λ', 'λψ', 'λψξ']) {
        tester.testTextInput.enterText(text);
        await tester.pump();
        expect(changes.last, text);
        expect(_debugOutput(tester), isNot(matches(RegExp('[α-ω]'))));
        expect(_editor.evaluate().single.getSemanticsData().value, '*' * text.length);
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('keeps an internally owned password out of debug output', (tester) async {
      PureTextFieldState? state;
      await tester.pumpWidget(
        _host(
          PureTextField(
            obscureText: true,
            autofocus: true,
            builder: (context, value, editableText) {
              state = value;

              return editableText;
            },
          ),
        ),
      );
      await tester.pump();
      tester.testTextInput.enterText(_sentinel);
      await tester.pump();

      expect(state!.text, _sentinel, reason: 'The owner reads a password through its state.');
      expect('$state', isNot(contains(_sentinel)));
      expect(_debugOutput(tester), isNot(contains(_sentinel)));
    });

    testWidgets('keeps redaction after giving up a caller controller and after restoration', (tester) async {
      final controller = TextEditingController(text: _sentinel);
      addTearDown(controller.dispose);
      final supplied = ValueNotifier<TextEditingController?>(controller);
      addTearDown(supplied.dispose);
      await tester.pumpWidget(
        RootRestorationScope(
          restorationId: 'root',
          child: _host(
            ValueListenableBuilder<TextEditingController?>(
              valueListenable: supplied,
              builder: (context, value, child) => PureTextField(
                controller: value,
                restorationId: 'password',
                obscureText: true,
                builder: (context, value, editableText) => editableText,
              ),
            ),
          ),
        ),
      );
      supplied.value = null;
      await tester.pump();
      TextEditingController current() => tester.widget<EditableText>(find.bySubtype<EditableText>()).controller;
      expect(current().text, _sentinel);
      expect(_debugOutput(tester), isNot(contains(_sentinel)));

      // Mount without the caller's controller so restoration owns the value.
      final data = await tester.getRestorationData();
      await tester.restoreFrom(data);
      await tester.pump();
      expect(current().text, _sentinel);
      expect(_debugOutput(tester), isNot(contains(_sentinel)));
    }, skip: kIsWeb); // Restoration is a native platform service.
  });
}
