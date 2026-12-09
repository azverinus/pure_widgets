import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';
import 'package:pure_widgets/pure_widgets.dart';

typedef StateScopeWidgetBuilder<T extends PureState> = Widget Function(ValueWidgetBuilder<T> builder);

@isTest
void testStateScopeBuilder<T extends PureState>(String description, StateScopeWidgetBuilder<T> builder) =>
    testWidgets(description, (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: builder((context, state, _) {
            // Verify that the scope provides a working controller
            final controller = PureStateScope.controllerOf<T>(context);
            expect(controller.value, isA<Set<WidgetState>>());
            return const SizedBox();
          }),
        ),
      );
    });
