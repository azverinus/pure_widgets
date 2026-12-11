import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/pure_widgets.dart';

class _State extends PureState {
  _State({required super.states});
}

class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with WidgetStatesMixin<_Host>, FocusNodeMixin<_Host> {
  @override
  FocusNode? get widgetProvidedNode => null;

  @override
  Widget build(BuildContext context) => PureStateScope<_State>(
    value: _State(states: widgetStates),
    child: PureFocusableDetector(
      focusNode: effectiveFocusNode,
      child: ConditionalBuilder(
        condition: PlatformResolver.resolve(fallback: true),
        builder: (child) => HitTestableContainer(child: child),
        child: const SizedBox(),
      ),
    ),
  );
}

void main() {
  testWidgets('the barrel exports the foundation', (tester) async {
    await tester.pumpWidget(const _Host());

    expect(find.byType(PureFocusableDetector), findsOneWidget);
    expect(find.byType(HitTestableContainer), findsOneWidget);
  });

  test('the barrel exports the public overlay API', () {
    // Compile-time check: each name resolves through the barrel alone.
    // OverlayItem, OverlayScope, OverlayStateMixin, handleCloseRequested and
    // OverlayPlacementScope stay internal (ticket 12).
    expect(<Type>[
      AnchoredOverlay,
      OverlayTriggerScope,
      OverlayTypeahead,
      TypeaheadItem,
      OverlayPositioner,
      OverlayPositionConfig,
      OverlayPlacement,
      OverlaySide,
      OverlayAlignment,
    ], hasLength(9));
    expect(resolveOverlayPlacement, isA<Function>());
    expect(clampOverlayPosition, isA<Function>());
  });

  test('the barrel exports PurePopover, its state and the trigger merge scope', () {
    expect(<Type>[PurePopover, PurePopoverState, MergePureButtonSemantics], hasLength(3));
  });

  test('the barrel exports PureDialog without shadowing the SDK dialog function', () {
    expect(PureDialog.show, isA<Function>());
    expect(PureDialog.showAlert, isA<Function>());
    expect(showRawDialog, isA<Function>());
  });

  test('the barrel exports PureMenu, its items, submenu and states', () {
    expect(<Type>[
      PureMenu,
      PureMenuState,
      PureMenuItem,
      PureMenuItemState,
      PureMenuCheckboxItem,
      PureMenuRadioGroup,
      PureMenuRadioItem,
      PureMenuSubmenu,
    ], hasLength(8));
  });
}
