import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'semantics_update_spy.dart';

void main() {
  testWidgets('the spy binding mirrors semantics updates and finds no detached nodes', (tester) async {
    final binding = SemanticsUpdateSpyBinding.instance..resetSemanticsUpdates();
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Semantics(container: true, button: true, label: 'Spy', child: const SizedBox(width: 10, height: 10)),
      ),
    );

    expect(binding.nodes.map((node) => node.label), contains('Spy'));
    expect(binding.detachedNodes, isEmpty);

    handle.dispose();
  });
}
