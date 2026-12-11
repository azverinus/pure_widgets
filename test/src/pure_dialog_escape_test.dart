import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/pure_widgets.dart';

void main() {
  Future<BuildContext> pumpHost(WidgetTester tester, {Map<ShortcutActivator, Intent>? shortcuts}) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        shortcuts: shortcuts,
        home: Builder(
          builder: (hostContext) {
            context = hostContext;
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    return context;
  }

  Widget content() => Material(
    type: MaterialType.transparency,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(autofocus: true, onPressed: () {}, child: const Text('Inside')),
          const SizedBox(width: 200, child: TextField()),
        ],
      ),
    ),
  );

  final dialogs = <String, Future<String?> Function(BuildContext)>{
    'PureDialog.show': (context) =>
        PureDialog.show<String>(context: context, barrierColor: Colors.black54, builder: (_) => content()),
    'PureDialog.showAlert(barrierDismissible: true)': (context) => PureDialog.showAlert<String>(
      context: context,
      barrierColor: Colors.black54,
      semanticLabel: 'Alert',
      barrierLabel: 'Dismiss',
      barrierDismissible: true,
      builder: (_) => content(),
    ),
  };

  for (final MapEntry(key: name, value: show) in dialogs.entries) {
    group(name, () {
      testWidgets('Escape from focused content closes with null', (tester) async {
        final context = await pumpHost(tester);
        final result = show(context);
        await tester.pumpAndSettle();
        expect(find.text('Inside'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Inside'), findsNothing);
        expect(await result, isNull);
      });

      // The dialog does not depend on the app's shortcut map.
      testWidgets('Escape closes when app shortcuts omit Escape', (tester) async {
        final context = await pumpHost(tester, shortcuts: const <ShortcutActivator, Intent>{});
        final result = show(context);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Inside'), findsNothing);
        expect(await result, isNull);
      });
    });
  }

  testWidgets('PopScope keeps a dismissible dialog open on Escape', (tester) async {
    final context = await pumpHost(tester);
    final pops = <bool>[];
    final result = PureDialog.show<String>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) =>
          PopScope<String>(canPop: false, onPopInvokedWithResult: (didPop, _) => pops.add(didPop), child: content()),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(pops, [false]);
    expect(find.text('Inside'), findsOneWidget);

    Navigator.of(tester.element(find.text('Inside'))).pop('done');
    await tester.pumpAndSettle();
    expect(await result, 'done');
  });

  testWidgets('Escape closes an open nested PurePopover before dismissing the dialog', (tester) async {
    final context = await pumpHost(tester);
    final result = PureDialog.show<String>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => Material(
        type: MaterialType.transparency,
        child: Center(
          child: PurePopover(
            popoverBuilder: (context, info) => const Text('Popover Panel'),
            child: const Text('Open Popover'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Popover'));
    await tester.pumpAndSettle();
    expect(find.text('Popover Panel'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Popover Panel'), findsNothing);
    expect(find.text('Open Popover'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Open Popover'), findsNothing);
    expect(await result, isNull);
  });
}
