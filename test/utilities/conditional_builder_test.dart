import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/utils/conditional_builder.dart';

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int value = 0;

  void setValue(int newValue) {
    setState(() => value = newValue);
  }

  @override
  Widget build(BuildContext context) => Text('$value');
}

void main() {
  group('ConditionalBuilder', () {
    Widget host({required bool condition}) => MaterialApp(
      home: ConditionalBuilder(
        condition: condition,
        builder: (child) => DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFF000000)),
          child: child,
        ),
        child: const _Counter(),
      ),
    );

    testWidgets('applies builder only when condition is true', (tester) async {
      await tester.pumpWidget(host(condition: false));
      expect(find.byType(DecoratedBox), findsNothing);

      await tester.pumpWidget(host(condition: true));
      expect(find.byType(DecoratedBox), findsOneWidget);
    });

    testWidgets('preserves child state when the wrapper toggles', (tester) async {
      await tester.pumpWidget(host(condition: false));

      final state = tester.state<_CounterState>(find.byType(_Counter))..setValue(7);
      await tester.pump();
      expect(find.text('7'), findsOneWidget);

      // Wrap: same element must survive, state intact.
      await tester.pumpWidget(host(condition: true));
      expect(identical(tester.state<_CounterState>(find.byType(_Counter)), state), isTrue);
      expect(find.text('7'), findsOneWidget);

      // Unwrap again: still the same state.
      await tester.pumpWidget(host(condition: false));
      expect(identical(tester.state<_CounterState>(find.byType(_Counter)), state), isTrue);
      expect(find.text('7'), findsOneWidget);
    });
  });
}
