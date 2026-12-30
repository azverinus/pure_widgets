import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/state/state_mixins.dart';

class _DragHost extends StatefulWidget {
  const _DragHost({required this.onStateReady});

  final ValueChanged<_DragHostState> onStateReady;

  @override
  State<_DragHost> createState() => _DragHostState();
}

class _DragHostState extends State<_DragHost> with WidgetStatesMixin<_DragHost> {
  // Public forwarders: the update* members are @protected on the mixin.
  bool setDrag(bool value, ValueChanged<bool>? onDragChanged) => updateDragState(value, onDragChanged);

  bool setError(bool value) => updateErrorState(value);

  @override
  Widget build(BuildContext context) {
    widget.onStateReady(this);

    return const SizedBox.shrink();
  }
}

void main() {
  group('WidgetStatesMixin drag state', () {
    testWidgets('updateDragState sets and clears WidgetState.dragged', (tester) async {
      late _DragHostState state;
      await tester.pumpWidget(_DragHost(onStateReady: (s) => state = s));

      expect(state.isDragged, isFalse);

      expect(state.setDrag(true, null), isTrue);
      expect(state.isDragged, isTrue);
      expect(state.widgetStates, contains(WidgetState.dragged));

      expect(state.setDrag(false, null), isTrue);
      expect(state.isDragged, isFalse);
      expect(state.widgetStates, isNot(contains(WidgetState.dragged)));
    });

    testWidgets('updateDragState fires callback only on actual change', (tester) async {
      late _DragHostState state;
      await tester.pumpWidget(_DragHost(onStateReady: (s) => state = s));

      final changes = <bool>[];
      state
        ..setDrag(true, changes.add)
        ..setDrag(true, changes.add) // no-op, already dragged
        ..setDrag(false, changes.add)
        ..setDrag(false, changes.add); // no-op, already cleared

      expect(changes, [true, false]);
    });

    testWidgets('isError reflects updateErrorState', (tester) async {
      late _DragHostState state;
      await tester.pumpWidget(_DragHost(onStateReady: (s) => state = s));

      expect(state.isError, isFalse);
      state.setError(true);
      expect(state.isError, isTrue);
      expect(state.widgetStates, contains(WidgetState.error));
      state.setError(false);
      expect(state.isError, isFalse);
    });
  });
}
