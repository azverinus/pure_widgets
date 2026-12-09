import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/state/state_mixins.dart';

/// A control that releases its press whenever it is disabled, the way the
/// widgets call [WidgetStatesMixin.releasePressWhenDisabled] from
/// `didUpdateWidget`.
class _Control extends StatefulWidget {
  const _Control({required this.enabled, this.onPressChange});

  final bool enabled;
  final ValueChanged<bool>? onPressChange;

  @override
  State<_Control> createState() => _ControlState();
}

class _ControlState extends State<_Control> with WidgetStatesMixin<_Control> {
  final List<bool> pressedSeenByBuild = [];

  void press() => updatePressState(true, widget.onPressChange);

  void release(bool Function() disabled) =>
      releasePressWhenDisabled(disabled: disabled, onPressChange: widget.onPressChange);

  @override
  void initializeWidgetStates() => updateDisabledState(!widget.enabled);

  @override
  void didUpdateWidget(_Control oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncWidgetStates();
    releasePressWhenDisabled(disabled: () => !widget.enabled, onPressChange: widget.onPressChange);
  }

  @override
  Widget build(BuildContext context) {
    pressedSeenByBuild.add(isPressed);

    return const SizedBox(width: 10, height: 10);
  }
}

/// A parent that rebuilds through `setState` whenever the press changes, the
/// pattern that breaks a synchronous notification from `didUpdateWidget`.
class _Parent extends StatefulWidget {
  const _Parent({required this.enabled, required this.log});

  final bool enabled;
  final List<bool> log;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _Control(
        enabled: widget.enabled,
        onPressChange: (pressed) {
          widget.log.add(pressed);
          setState(() => _pressed = pressed);
        },
      ),
      Text('pressed: $_pressed', textDirection: TextDirection.ltr),
    ],
  );
}

_ControlState _control(WidgetTester tester) => tester.state<_ControlState>(find.byType(_Control));

void main() {
  group('WidgetStatesMixin.releasePressWhenDisabled', () {
    testWidgets('clears the press in the same build and notifies after the frame', (tester) async {
      final log = <bool>[];
      await tester.pumpWidget(_Parent(enabled: true, log: log));
      _control(tester).press();
      await tester.pump();
      expect(log, [true]);
      expect(find.text('pressed: true'), findsOneWidget);

      await tester.pumpWidget(_Parent(enabled: false, log: log));

      expect(tester.takeException(), isNull);
      expect(_control(tester).isPressed, isFalse);
      expect(_control(tester).pressedSeenByBuild.last, isFalse);
      expect(log, [true, false]);

      await tester.pump();
      expect(find.text('pressed: false'), findsOneWidget);
      expect(log, [true, false]);
    });

    testWidgets('does not notify when the control was not pressed', (tester) async {
      final log = <bool>[];
      await tester.pumpWidget(_Parent(enabled: true, log: log));

      await tester.pumpWidget(_Parent(enabled: false, log: log));
      await tester.pump();

      expect(log, isEmpty);
    });

    testWidgets('does nothing while the control stays enabled', (tester) async {
      final log = <bool>[];
      await tester.pumpWidget(_Parent(enabled: true, log: log));
      _control(tester).press();
      await tester.pump();

      await tester.pumpWidget(_Parent(enabled: true, log: log));
      await tester.pump();

      expect(_control(tester).isPressed, isTrue);
      expect(log, [true]);
    });

    testWidgets('still notifies when the control is enabled again before the frame', (tester) async {
      final log = <bool>[];
      await tester.pumpWidget(_Control(enabled: true, onPressChange: log.add));
      _control(tester).press();
      await tester.pump();

      var disabled = true;
      _control(tester).release(() => disabled);
      expect(_control(tester).isPressed, isFalse);
      disabled = false;
      await tester.pump();

      expect(log, [true, false], reason: 'the press was cleared, so the consumer must hear it');
    });

    testWidgets('skips the notification when the control is pressed again before the frame', (tester) async {
      final log = <bool>[];
      await tester.pumpWidget(_Control(enabled: true, onPressChange: log.add));
      _control(tester).press();
      await tester.pump();

      _control(tester)
        ..release(() => true)
        ..press();
      await tester.pump();

      expect(log, [true, true]);
    });

    testWidgets('skips the notification when the control unmounts before the frame', (tester) async {
      final log = <bool>[];
      await tester.pumpWidget(_Control(enabled: true, onPressChange: log.add));
      _control(tester).press();
      await tester.pump();

      _control(tester).release(() => true);
      await tester.pumpWidget(const SizedBox());

      expect(log, [true]);
    });

    testWidgets('clears the press without a callback', (tester) async {
      await tester.pumpWidget(const _Control(enabled: true));
      _control(tester).press();
      await tester.pump();

      await tester.pumpWidget(const _Control(enabled: false));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(_control(tester).isPressed, isFalse);
    });
  });
}
