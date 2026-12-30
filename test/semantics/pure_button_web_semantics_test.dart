@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:ui' show SemanticsAction;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

@JS('document.querySelector')
external _Element? _querySelector(String selector);

extension type _Element(JSObject _) implements JSObject {
  external String? getAttribute(String name);
}

void main() {
  ui_web.TestEnvironment.setUp(
    const ui_web.TestEnvironment(
      ignorePlatformMessages: true,
      forceTestFonts: true,
      disableFontFallbacks: true,
      defaultToTestUrlStrategy: true,
    ),
  );
  testWidgets('button DOM tracks enabled on the first frame', (tester) async {
    tester.platformDispatcher.semanticsEnabledTestValue = false;
    for (final enabled in [true, false, true]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: PureButton(enabled: enabled, onPressed: () {}, child: const Text('Save')),
          ),
        ),
      );
      final button = _querySelector('flt-semantics[role="button"]')!;
      expect(button.getAttribute('aria-disabled') == 'true', !enabled);
      // Flutter web can retain tabindex after removing the focus action.
      // Check the framework action separately from the DOM's disabled state.
      final data = tester.getSemantics(find.text('Save')).getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), enabled);
      expect(data.hasAction(SemanticsAction.focus), enabled);
    }
  });
}
