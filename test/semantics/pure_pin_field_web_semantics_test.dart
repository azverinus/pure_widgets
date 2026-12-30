@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

@JS('document.querySelector')
external _Element? _querySelector(String selector);

extension type _Element(JSObject _) implements JSObject {
  external String get type;
  external String get outerHTML;
}

void main() {
  // Unlike ordinary widget tests, exercise the engine's real semantics DOM.
  ui_web.TestEnvironment.setUp(
    const ui_web.TestEnvironment(
      ignorePlatformMessages: true,
      forceTestFonts: true,
      disableFontFallbacks: true,
      defaultToTestUrlStrategy: true,
    ),
  );

  testWidgets('a secret PIN is a password input in the DOM, also after switching from a one-time code', (tester) async {
    const sentinel = '7391';
    // Let the widget test own its semantics handle, not the engine.
    tester.platformDispatcher.semanticsEnabledTestValue = false;
    final controller = TextEditingController(text: sentinel);
    addTearDown(controller.dispose);
    final otp = ValueNotifier(false);
    addTearDown(otp.dispose);
    Widget builder(BuildContext context, PurePinFieldState state, List<Widget> slots) => Row(children: slots);
    Widget slotBuilder(BuildContext context, PurePinFieldSlotState state) => Text(state.character ?? '•');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Overlay.wrap(
            child: ValueListenableBuilder<bool>(
              valueListenable: otp,
              builder: (context, value, child) => value
                  ? PurePinField.otp(length: 6, controller: controller, builder: builder, slotBuilder: slotBuilder)
                  : PurePinField(length: 6, controller: controller, builder: builder, slotBuilder: slotBuilder),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    _Element input() => _querySelector('input[data-semantics-role="text-field"]')!;
    void expectNoPlaintext() => expect(_querySelector('flt-semantics-host')!.outerHTML, isNot(contains(sentinel)));
    expect(input().type, 'password');
    expectNoPlaintext();

    otp.value = true;
    await tester.pumpAndSettle();
    expect(input().type, 'text');

    otp.value = false;
    await tester.pumpAndSettle();
    expect(input().type, 'password');
    expectNoPlaintext();
  });
}
