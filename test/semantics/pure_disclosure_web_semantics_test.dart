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
  external String? getAttribute(String name);
  external String? get textContent;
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
  for (final initiallyExpanded in [false, true]) {
    testWidgets('links the web button to a delayed fade panel (initially expanded: $initiallyExpanded)', (
      tester,
    ) async {
      // Let the widget test own its semantics handle, not the engine.
      tester.platformDispatcher.semanticsEnabledTestValue = false;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: PureDisclosure(
              defaultExpanded: initiallyExpanded,
              semanticLabel: 'Disclosure trigger',
              panel: const Text('Panel content'),
              transitionBuilder: (context, animation, child) => FadeTransition(opacity: animation, child: child),
              animationStyle: const AnimationStyle(duration: Duration(milliseconds: 500), curve: Interval(0.7, 1)),
              child: const Text('Trigger'),
            ),
          ),
        ),
      );

      _Element trigger() => _querySelector('flt-semantics[role="button"][aria-expanded]')!;
      _Element? target(String? id) => _querySelector('[id="$id"][flt-semantics-identifier]');

      if (!initiallyExpanded) {
        expect(trigger().getAttribute('aria-controls'), isNull);
        await tester.tap(find.text('Trigger'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value, 0);
        expect(target(trigger().getAttribute('aria-controls'))?.textContent, isEmpty);
        await tester.pumpAndSettle();
      }

      expect(trigger().getAttribute('aria-expanded'), 'true');
      final targetId = trigger().getAttribute('aria-controls');
      expect(targetId, isNotNull);
      expect(target(targetId)?.textContent, 'Panel content');

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(trigger().getAttribute('aria-expanded'), 'false');
      expect(trigger().getAttribute('aria-controls'), isNull);
      expect(target(targetId), isNull);
    });
  }
}
