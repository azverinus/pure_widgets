import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

void main() {
  testWidgets('IME completion reports callbacks once in order without rebuild replay', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final events = <String>[];
    Future<void> pump({required String label}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PureTextField(
            controller: controller,
            semanticLabel: label,
            onChanged: (value) => events.add('changed:$value'),
            onEditingComplete: () => events.add('complete'),
            onSubmitted: (value) => events.add('submitted:$value'),
            builder: (context, state, child) => child,
          ),
        ),
      ),
    );

    await pump(label: 'Editor');
    await tester.enterText(find.byType(EditableText), 'hello');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(events, ['changed:hello', 'complete', 'submitted:hello']);

    await pump(label: 'Updated editor');
    expect(events, ['changed:hello', 'complete', 'submitted:hello']);
    expect(controller.text, 'hello');
  });

  testWidgets(
    'RTL fields retain SDK character navigation and shift selection',
    (tester) async {
      final controller = TextEditingController(text: 'אבג');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: PureTextField(
                controller: controller,
                focusNode: focusNode,
                textDirection: TextDirection.rtl,
                builder: (context, state, child) => child,
              ),
            ),
          ),
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
      controller.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump();

      // EditableText's default character shortcuts use logical text offsets.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(controller.selection, const TextSelection.collapsed(offset: 0));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(controller.selection, const TextSelection.collapsed(offset: 1));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(controller.selection, const TextSelection(baseOffset: 1, extentOffset: 2));
      expect(controller.text, 'אבג');
    },
    variant: TargetPlatformVariant.desktop(),
    // The browser owns caret navigation; synthetic Flutter key events do not
    // perform the DOM text-input default action in widget tests.
    skip: kIsWeb,
  );
}
