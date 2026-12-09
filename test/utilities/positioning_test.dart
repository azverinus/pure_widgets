import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pure_widgets/src/overlay/positioning.dart';

void main() {
  group('OverlayPositionConfig', () {
    test('copyWith preserves omitted fields and replaces every control', () {
      const config = OverlayPositionConfig(
        side: OverlaySide.left,
        alignment: OverlayAlignment.end,
        sideOffset: 8,
        alignmentOffset: -4,
        collisionPadding: EdgeInsets.all(12),
        avoidCollisions: false,
        minimumAvailableHeight: 24,
      );
      expect(config.copyWith(), config);
      expect(
        config.copyWith(collisionPadding: EdgeInsets.zero),
        const OverlayPositionConfig(
          side: OverlaySide.left,
          alignment: OverlayAlignment.end,
          sideOffset: 8,
          alignmentOffset: -4,
          avoidCollisions: false,
          minimumAvailableHeight: 24,
        ),
      );
      expect(
        config.copyWith(
          side: OverlaySide.top,
          alignment: OverlayAlignment.center,
          sideOffset: 0,
          alignmentOffset: 0,
          collisionPadding: EdgeInsets.zero,
          avoidCollisions: true,
          minimumAvailableHeight: 0,
        ),
        const OverlayPositionConfig(
          side: OverlaySide.top,
          alignment: OverlayAlignment.center,
          minimumAvailableHeight: 0,
        ),
      );
      expect(config.minimumAvailableHeight, 24);
      expect(() => config.copyWith(minimumAvailableHeight: -1), throwsAssertionError);
    });

    test('uses Radix-shaped defaults', () {
      const config = OverlayPositionConfig();

      expect(config.side, OverlaySide.bottom);
      expect(config.alignment, OverlayAlignment.start);
      expect(config.sideOffset, 0);
      expect(config.alignmentOffset, 0);
      expect(config.collisionPadding, EdgeInsets.zero);
      expect(config.avoidCollisions, isTrue);
      expect(config.minimumAvailableHeight, 48);
    });

    test('rejects negative and non-finite usable-height thresholds', () {
      for (final invalid in [-1.0, double.negativeInfinity, double.infinity, double.nan]) {
        expect(() => OverlayPositionConfig(minimumAvailableHeight: invalid), throwsAssertionError);
      }
    });

    test('supports all placement controls and value equality', () {
      const first = OverlayPositionConfig(
        side: OverlaySide.left,
        alignment: OverlayAlignment.end,
        sideOffset: 8,
        alignmentOffset: -4,
        collisionPadding: EdgeInsets.all(12),
        avoidCollisions: false,
        minimumAvailableHeight: 24,
      );
      const second = OverlayPositionConfig(
        side: OverlaySide.left,
        alignment: OverlayAlignment.end,
        sideOffset: 8,
        alignmentOffset: -4,
        collisionPadding: EdgeInsets.all(12),
        avoidCollisions: false,
        minimumAvailableHeight: 24,
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(
        const OverlayPositionConfig(minimumAvailableHeight: 24),
        isNot(const OverlayPositionConfig(minimumAvailableHeight: 48)),
      );
    });
  });

  group('resolveOverlayPlacement', () {
    const anchor = Rect.fromLTWH(100, 100, 50, 30);
    const overlaySize = Size(80, 40);
    const boundsSize = Size(400, 300);

    test('places bottom-start in LTR', () {
      final placement = resolveOverlayPlacement(
        targetRect: anchor,
        overlaySize: overlaySize,
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(),
        textDirection: TextDirection.ltr,
      );

      expect(placement.side, OverlaySide.bottom);
      expect(placement.alignment, OverlayAlignment.start);
      expect(placement.offset, const Offset(100, 130));
      expect(placement.wasFlipped, isFalse);
      expect(placement.wasShifted, isFalse);
    });

    test('resolves logical start and alignment offset in RTL', () {
      final placement = resolveOverlayPlacement(
        targetRect: anchor,
        overlaySize: overlaySize,
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(alignmentOffset: 6),
        textDirection: TextDirection.rtl,
      );

      expect(placement.offset, const Offset(64, 130));
    });

    test('applies side and alignment offsets independently', () {
      final placement = resolveOverlayPlacement(
        targetRect: anchor,
        overlaySize: overlaySize,
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(
          side: OverlaySide.right,
          alignment: OverlayAlignment.center,
          sideOffset: 8,
          alignmentOffset: 5,
        ),
        textDirection: TextDirection.ltr,
      );

      expect(placement.offset, const Offset(158, 100));
    });

    test('allows signed side offsets for intentional overlap', () {
      final placement = resolveOverlayPlacement(
        targetRect: anchor,
        overlaySize: overlaySize,
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(sideOffset: -10),
        textDirection: TextDirection.ltr,
      );

      expect(placement.offset, const Offset(100, 120));
    });

    test('flips to the opposite side when it has more room', () {
      final placement = resolveOverlayPlacement(
        targetRect: const Rect.fromLTWH(100, 270, 50, 20),
        overlaySize: const Size(80, 60),
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(sideOffset: 4, collisionPadding: EdgeInsets.all(8)),
        textDirection: TextDirection.ltr,
      );

      expect(placement.side, OverlaySide.top);
      expect(placement.offset, const Offset(100, 206));
      expect(placement.wasFlipped, isTrue);
      expect(placement.wasShifted, isFalse);
    });

    test('shifts the cross axis inside collision padding', () {
      final placement = resolveOverlayPlacement(
        targetRect: const Rect.fromLTWH(380, 100, 20, 20),
        overlaySize: const Size(100, 40),
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(12)),
        textDirection: TextDirection.ltr,
      );

      expect(placement.side, OverlaySide.bottom);
      expect(placement.offset, const Offset(288, 120));
      expect(placement.wasShifted, isTrue);
    });

    test('leaves overflowing placement untouched when collisions are disabled', () {
      final placement = resolveOverlayPlacement(
        targetRect: const Rect.fromLTWH(390, 280, 10, 10),
        overlaySize: const Size(100, 40),
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(avoidCollisions: false),
        textDirection: TextDirection.ltr,
      );

      expect(placement.side, OverlaySide.bottom);
      expect(placement.offset, const Offset(390, 290));
      expect(placement.wasFlipped, isFalse);
      expect(placement.wasShifted, isFalse);
    });

    test('pins an oversized overlay to the padded origin', () {
      final placement = resolveOverlayPlacement(
        targetRect: anchor,
        overlaySize: const Size(500, 400),
        boundsSize: boundsSize,
        positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
        textDirection: TextDirection.ltr,
      );

      expect(placement.offset, const Offset(8, 8));
      expect(placement.wasShifted, isTrue);
    });
  });

  group('OverlayPositioner', () {
    const childKey = Key('overlay-child');

    Widget buildHarness({
      Rect targetRect = const Rect.fromLTWH(100, 100, 50, 30),
      OverlayPositionConfig positioning = const OverlayPositionConfig(),
      bool constrainToAvailableSpace = false,
      TextDirection textDirection = TextDirection.ltr,
      ValueChanged<OverlayPlacement>? onPlacementChanged,
      Widget? child,
    }) => MaterialApp(
      home: Directionality(
        textDirection: textDirection,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 300,
            child: OverlayPositioner(
              targetRect: targetRect,
              positioning: positioning,
              constrainToAvailableSpace: constrainToAvailableSpace,
              onPlacementChanged: onPlacementChanged,
              child:
                  child ??
                  Builder(
                    builder: (context) => SizedBox(
                      key: childKey,
                      width: 80,
                      height: 40,
                      child: Text(OverlayPlacement.of(context).side.name),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );

    testWidgets('positions the child and exposes the resolved placement', (tester) async {
      OverlayPlacement? reported;
      await tester.pumpWidget(buildHarness(onPlacementChanged: (value) => reported = value));
      await tester.pump();

      expect(tester.getTopLeft(find.byKey(childKey)), const Offset(100, 130));
      expect(find.text('bottom'), findsOneWidget);
      expect(reported?.side, OverlaySide.bottom);
    });

    testWidgets('reports a flipped placement for arrow positioning', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          targetRect: const Rect.fromLTWH(100, 270, 50, 20),
          positioning: const OverlayPositionConfig(sideOffset: 4, collisionPadding: EdgeInsets.all(8)),
        ),
      );
      await tester.pump();

      expect(find.text('top'), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(childKey)), const Offset(100, 226));
    });

    testWidgets('reports an initial placement even when its offset is zero', (tester) async {
      OverlayPlacement? reported;
      await tester.pumpWidget(
        buildHarness(targetRect: const Rect.fromLTWH(0, -40, 80, 40), onPlacementChanged: (value) => reported = value),
      );
      await tester.pump();

      expect(tester.getTopLeft(find.byKey(childKey)), Offset.zero);
      expect(reported?.offset, Offset.zero);
    });

    testWidgets('relayouts when the anchor changes', (tester) async {
      await tester.pumpWidget(buildHarness());
      final initial = tester.getTopLeft(find.byKey(childKey));

      await tester.pumpWidget(buildHarness(targetRect: const Rect.fromLTWH(200, 120, 50, 30)));

      expect(tester.getTopLeft(find.byKey(childKey)), isNot(initial));
    });

    testWidgets('loosens child constraints', (tester) async {
      BoxConstraints? childConstraints;
      await tester.pumpWidget(
        buildHarness(
          child: LayoutBuilder(
            builder: (context, constraints) {
              childConstraints = constraints;
              return const SizedBox(width: 80, height: 40);
            },
          ),
        ),
      );

      expect(childConstraints?.minWidth, 0);
      expect(childConstraints?.minHeight, 0);
      expect(childConstraints?.maxWidth, 400);
      expect(childConstraints?.maxHeight, 300);
    });

    testWidgets('constrained collision bounds limit width before shifting', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          constrainToAvailableSpace: true,
          positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.fromLTRB(11, 13, 23, 17)),
          child: const SizedBox(key: childKey, width: 400, height: 300),
        ),
      );
      final rect = tester.getRect(find.byKey(childKey));
      expect(rect.left, greaterThanOrEqualTo(11));
      expect(rect.right, lessThanOrEqualTo(377));
      expect(rect.width, 366);
      expect(rect.top, greaterThanOrEqualTo(13));
      expect(rect.bottom, lessThanOrEqualTo(283));
    });

    group('width cap', () {
      Future<BoxConstraints?> widthConstraints(
        WidgetTester tester, {
        Rect targetRect = const Rect.fromLTWH(100, 100, 50, 30),
        OverlayPositionConfig positioning = const OverlayPositionConfig(collisionPadding: EdgeInsets.all(20)),
        TextDirection textDirection = TextDirection.ltr,
      }) async {
        BoxConstraints? constraints;
        await tester.pumpWidget(
          buildHarness(
            targetRect: targetRect,
            constrainToAvailableSpace: true,
            positioning: positioning,
            textDirection: textDirection,
            child: LayoutBuilder(
              builder: (context, value) {
                constraints = value;
                return const SizedBox(key: childKey, width: 400, height: 40);
              },
            ),
          ),
        );
        return constraints;
      }

      testWidgets('does not cap width without collision avoidance', (tester) async {
        final constraints = await widthConstraints(
          tester,
          positioning: const OverlayPositionConfig(avoidCollisions: false, collisionPadding: EdgeInsets.all(20)),
        );
        expect(constraints?.maxWidth, 400);
      });

      for (final side in [OverlaySide.left, OverlaySide.right]) {
        testWidgets('caps width for a ${side.name} placement', (tester) async {
          final constraints = await widthConstraints(
            tester,
            positioning: OverlayPositionConfig(side: side, collisionPadding: const EdgeInsets.all(20)),
          );
          expect(constraints?.maxWidth, 360);
          expect(constraints?.maxHeight, 260, reason: 'height is capped to the padded bounds only');
        });
      }

      testWidgets('caps width the same way in right-to-left layouts', (tester) async {
        final constraints = await widthConstraints(tester, textDirection: TextDirection.rtl);
        expect(constraints?.maxWidth, 360);
        final rect = tester.getRect(find.byKey(childKey));
        expect(rect.left, greaterThanOrEqualTo(20));
        expect(rect.right, lessThanOrEqualTo(380));
      });

      testWidgets('a trigger wider than the padded viewport still bounds it', (tester) async {
        final constraints = await widthConstraints(tester, targetRect: const Rect.fromLTWH(5, 100, 390, 30));
        expect(constraints?.maxWidth, 360);
        final rect = tester.getRect(find.byKey(childKey));
        expect(rect.width, 360);
        expect(rect.left, greaterThanOrEqualTo(20));
        expect(rect.right, lessThanOrEqualTo(380));
      });
    });

    group('constrainToAvailableSpace', () {
      // Taller than the 300 high overlay, like a long list that scrolls.
      Widget scrollingPanel({double itemHeight = 40, int items = 20}) => SingleChildScrollView(
        key: childKey,
        child: Column(children: [for (var i = 0; i < items; i++) SizedBox(width: 80, height: itemHeight)]),
      );

      Future<void> pumpPanel(
        WidgetTester tester, {
        required Rect targetRect,
        OverlayPositionConfig positioning = const OverlayPositionConfig(),
        TextDirection textDirection = TextDirection.ltr,
        Widget? panel,
        ValueChanged<OverlayPlacement>? onPlacementChanged,
      }) async {
        await tester.pumpWidget(
          buildHarness(
            targetRect: targetRect,
            positioning: positioning,
            constrainToAvailableSpace: true,
            textDirection: textDirection,
            onPlacementChanged: onPlacementChanged,
            child: panel ?? scrollingPanel(),
          ),
        );
        await tester.pump();
      }

      Rect panelRect(WidgetTester tester) => tester.getRect(find.byKey(childKey));

      testWidgets('overlaps below the usable-height threshold, not at it', (tester) async {
        for (final gap in [47.0, 48.0]) {
          await pumpPanel(tester, targetRect: Rect.fromLTWH(100, gap, 50, 300 - 2 * gap));
          expect(panelRect(tester).height, gap < 48 ? 300 : gap);
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('caller threshold changes layout and zero keeps positive gaps', (tester) async {
        for (final threshold in [64.0, 0.0]) {
          await pumpPanel(
            tester,
            targetRect: const Rect.fromLTWH(100, 48, 50, 204),
            positioning: OverlayPositionConfig(minimumAvailableHeight: threshold),
          );
          expect(panelRect(tester).height, threshold == 0 ? 48 : 300);
        }
      });

      testWidgets('zero threshold restores strict capping at zero headroom on update', (tester) async {
        for (final threshold in [48.0, 0.0, 48.0]) {
          await pumpPanel(
            tester,
            targetRect: const Rect.fromLTWH(100, 0, 50, 300),
            positioning: OverlayPositionConfig(minimumAvailableHeight: threshold),
          );
          expect(panelRect(tester).height, threshold == 0 ? 0 : 300);
        }
      });

      testWidgets('a small panel still fits beside an anchor below the threshold', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 16, 50, 268),
          panel: const SizedBox(key: childKey, width: 80, height: 8),
        );
        expect(panelRect(tester), const Rect.fromLTWH(100, 284, 80, 8));
      });

      testWidgets('fallback keeps asymmetric collision padding clear', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 0, 50, 300),
          positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.fromLTRB(0, 20, 0, 30)),
        );
        expect(panelRect(tester), const Rect.fromLTWH(100, 20, 80, 250));
      });

      testWidgets('fallback with excessive collision padding never has negative height', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 0, 50, 300),
          positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(160)),
        );
        expect(panelRect(tester).height, 0);
        expect(tester.takeException(), isNull);
      });

      testWidgets('usable-height policy does not change explicit no-collision placement', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 16, 50, 268),
          positioning: const OverlayPositionConfig(avoidCollisions: false),
        );
        expect(panelRect(tester), const Rect.fromLTWH(100, 284, 80, 16));
      });

      testWidgets('a full-height anchor keeps a constrained panel usable', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 0, 50, 300),
          positioning: const OverlayPositionConfig(sideOffset: 6),
        );
        final rect = panelRect(tester);
        expect(rect.height, 300);
        expect(rect.top, 0);
        expect(rect.bottom, 300);
        expect(tester.takeException(), isNull);
      });

      testWidgets('follows the option as it is turned on and off', (tester) async {
        double panelHeight() => tester.getSize(find.byKey(childKey)).height;
        Future<void> pump({required bool constrain}) async {
          await tester.pumpWidget(
            buildHarness(
              positioning: const OverlayPositionConfig(sideOffset: 6),
              constrainToAvailableSpace: constrain,
              child: scrollingPanel(),
            ),
          );
          await tester.pump();
        }

        await pump(constrain: false);
        expect(panelHeight(), 300);
        await pump(constrain: true);
        expect(panelHeight(), 164);
        await pump(constrain: false);
        expect(panelHeight(), 300);
      });

      testWidgets('fits a tall panel between the anchor and the edge', (tester) async {
        const target = Rect.fromLTWH(100, 100, 50, 30);
        await pumpPanel(tester, targetRect: target, positioning: const OverlayPositionConfig(sideOffset: 6));

        expect(panelRect(tester), const Rect.fromLTWH(100, 136, 80, 164));
        expect(panelRect(tester).overlaps(target), isFalse);
      });

      testWidgets('flips above and fits when there is more room above', (tester) async {
        OverlayPlacement? placement;
        const target = Rect.fromLTWH(100, 200, 50, 30);
        await pumpPanel(
          tester,
          targetRect: target,
          positioning: const OverlayPositionConfig(sideOffset: 6),
          onPlacementChanged: (value) => placement = value,
        );

        expect(panelRect(tester), const Rect.fromLTWH(100, 0, 80, 194));
        expect(placement?.side, OverlaySide.top);
        expect(placement?.wasFlipped, isTrue);
      });

      testWidgets('stays on a preferred top side with more room', (tester) async {
        OverlayPlacement? placement;
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 200, 50, 30),
          positioning: const OverlayPositionConfig(side: OverlaySide.top, sideOffset: 6),
          onPlacementChanged: (value) => placement = value,
        );

        expect(panelRect(tester), const Rect.fromLTWH(100, 0, 80, 194));
        expect(placement?.wasFlipped, isFalse);
      });

      testWidgets('keeps the collision padding clear', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 100, 50, 30),
          positioning: const OverlayPositionConfig(sideOffset: 4, collisionPadding: EdgeInsets.fromLTRB(0, 10, 0, 12)),
        );

        expect(panelRect(tester), const Rect.fromLTWH(100, 134, 80, 154));
      });

      testWidgets('leaves a panel that fits unchanged', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 100, 50, 30),
          panel: const SizedBox(key: childKey, width: 80, height: 40),
        );

        expect(panelRect(tester), const Rect.fromLTWH(100, 130, 80, 40));
      });

      testWidgets('does not shrink a panel that fits on the other side', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 200, 50, 30),
          panel: const SizedBox(key: childKey, width: 80, height: 120),
        );

        expect(panelRect(tester), const Rect.fromLTWH(100, 80, 80, 120));
      });

      testWidgets('measures the preferred side when collisions are not avoided', (tester) async {
        OverlayPlacement? placement;
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 240, 50, 30),
          positioning: const OverlayPositionConfig(avoidCollisions: false),
          onPlacementChanged: (value) => placement = value,
        );

        expect(panelRect(tester), const Rect.fromLTWH(100, 270, 80, 30));
        expect(placement?.side, OverlaySide.bottom);
      });

      testWidgets('never lays the child out with a negative height', (tester) async {
        BoxConstraints? constraints;
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 290, 50, 20),
          positioning: const OverlayPositionConfig(sideOffset: 5, avoidCollisions: false),
          panel: LayoutBuilder(
            builder: (context, value) {
              constraints = value;
              return const SizedBox(width: 80, height: 40);
            },
          ),
        );

        expect(constraints?.maxHeight, 0);
      });

      testWidgets('does not cap a placement beside the anchor', (tester) async {
        BoxConstraints? constraints;
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 100, 50, 30),
          positioning: const OverlayPositionConfig(
            side: OverlaySide.right,
            minimumAvailableHeight: 1000,
            collisionPadding: EdgeInsets.all(20),
          ),
          panel: LayoutBuilder(
            builder: (context, value) {
              constraints = value;
              return const SizedBox(width: 80, height: 40);
            },
          ),
        );

        // Shifting cannot fit a lateral panel taller than the padded bounds.
        expect(constraints?.maxHeight, 260);
      });

      testWidgets('fits the same height in right-to-left layouts', (tester) async {
        await pumpPanel(
          tester,
          targetRect: const Rect.fromLTWH(100, 100, 50, 30),
          positioning: const OverlayPositionConfig(sideOffset: 6),
          textDirection: TextDirection.rtl,
        );

        expect(panelRect(tester), const Rect.fromLTWH(70, 136, 80, 164));
      });
    });
  });

  test('clampOverlayPosition pins oversized content to the origin', () {
    expect(
      clampOverlayPosition(const Offset(40, 30), overlaySize: const Size(500, 400), boundsSize: const Size(400, 300)),
      Offset.zero,
    );
  });

  // Ours, from the ticket 12 review: the cases upstream's suite leaves out.
  group('placement matrix', () {
    const anchor = Rect.fromLTWH(100, 100, 50, 30);
    const overlaySize = Size(80, 40);
    const boundsSize = Size(400, 300);

    OverlayPlacement place(
      OverlayPositionConfig positioning, {
      TextDirection textDirection = TextDirection.ltr,
      Rect targetRect = anchor,
      Size bounds = boundsSize,
      Size size = overlaySize,
    }) => resolveOverlayPlacement(
      targetRect: targetRect,
      overlaySize: size,
      boundsSize: bounds,
      positioning: positioning,
      textDirection: textDirection,
    );

    test('bottom end aligns the logical end edges in both directions', () {
      const config = OverlayPositionConfig(alignment: OverlayAlignment.end);
      expect(place(config).offset, const Offset(70, 130));
      expect(place(config, textDirection: TextDirection.rtl).offset, const Offset(100, 130));
    });

    test('a positive alignment offset moves toward the logical end', () {
      const config = OverlayPositionConfig(alignment: OverlayAlignment.end, alignmentOffset: 4);
      expect(place(config).offset, const Offset(74, 130));
      expect(place(config, textDirection: TextDirection.rtl).offset, const Offset(96, 130));
    });

    test('top and bottom center on the anchor', () {
      expect(place(const OverlayPositionConfig(alignment: OverlayAlignment.center)).offset, const Offset(85, 130));
      expect(
        place(const OverlayPositionConfig(side: OverlaySide.top, alignment: OverlayAlignment.center)).offset,
        const Offset(85, 60),
      );
    });

    test('lateral sides align vertically and ignore the reading direction', () {
      for (final direction in TextDirection.values) {
        expect(
          place(const OverlayPositionConfig(side: OverlaySide.right), textDirection: direction).offset,
          const Offset(150, 100),
        );
        expect(
          place(
            const OverlayPositionConfig(side: OverlaySide.right, alignment: OverlayAlignment.end),
            textDirection: direction,
          ).offset,
          const Offset(150, 90),
        );
        expect(
          place(
            const OverlayPositionConfig(
              side: OverlaySide.left,
              alignment: OverlayAlignment.center,
              alignmentOffset: -5,
            ),
            textDirection: direction,
          ).offset,
          const Offset(20, 90),
        );
      }
    });

    test('flips right to left when the left has more room', () {
      final placement = place(
        const OverlayPositionConfig(side: OverlaySide.right),
        targetRect: const Rect.fromLTWH(360, 100, 30, 30),
      );
      expect(placement.side, OverlaySide.left);
      expect(placement.offset, const Offset(280, 100));
      expect(placement.wasFlipped, isTrue);
    });

    test('flips left to right when the right has more room', () {
      final placement = place(
        const OverlayPositionConfig(side: OverlaySide.left),
        targetRect: const Rect.fromLTWH(10, 100, 30, 30),
      );
      expect(placement.side, OverlaySide.right);
      expect(placement.offset, const Offset(40, 100));
      expect(placement.wasFlipped, isTrue);
    });

    test('does not flip toward a side with even less room', () {
      final placement = place(
        const OverlayPositionConfig(),
        targetRect: const Rect.fromLTWH(100, 10, 50, 70),
        bounds: const Size(400, 100),
      );
      expect(placement.side, OverlaySide.bottom);
      expect(placement.wasFlipped, isFalse);
    });
  });

  testWidgets('OverlayPositioner reports a new side after didUpdateWidget', (tester) async {
    final reported = <OverlaySide>[];
    Widget build(OverlaySide side) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 300,
          child: OverlayPositioner(
            targetRect: const Rect.fromLTWH(100, 100, 50, 30),
            positioning: OverlayPositionConfig(side: side),
            onPlacementChanged: (placement) => reported.add(placement.side),
            child: Builder(
              builder: (context) =>
                  SizedBox(width: 80, height: 40, child: Text(OverlayPlacement.of(context).side.name)),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(build(OverlaySide.bottom));
    await tester.pump();
    await tester.pumpWidget(build(OverlaySide.right));
    await tester.pump();
    expect(reported, [OverlaySide.bottom, OverlaySide.right]);
    expect(find.text('right'), findsOneWidget);
    expect(tester.getTopLeft(find.text('right')), const Offset(150, 100));
  });

  group('review 1 fixes', () {
    testWidgets('a constrained lateral panel keeps the vertical collision padding clear', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 300,
              child: OverlayPositioner(
                targetRect: const Rect.fromLTWH(20, 100, 40, 40),
                positioning: const OverlayPositionConfig(side: OverlaySide.right, collisionPadding: EdgeInsets.all(16)),
                constrainToAvailableSpace: true,
                // A scrollable list takes all the height it is offered.
                child: SizedBox(
                  key: const Key('panel'),
                  width: 100,
                  child: ListView(children: const [SizedBox(height: 2000)]),
                ),
              ),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byKey(const Key('panel')));
      expect(rect.top, greaterThanOrEqualTo(16));
      expect(rect.bottom, lessThanOrEqualTo(300 - 16), reason: 'bottom collision padding must stay clear');
    });

    test('an oversized overlay keeps its start edge on screen in RTL', () {
      final placement = resolveOverlayPlacement(
        targetRect: const Rect.fromLTWH(300, 100, 80, 20),
        overlaySize: const Size(500, 50),
        boundsSize: const Size(400, 400),
        positioning: const OverlayPositionConfig(collisionPadding: EdgeInsets.all(8)),
        textDirection: TextDirection.rtl,
      );
      expect(placement.offset.dx + 500, 392, reason: 'the right (start) edge is clipped: ${placement.offset}');
      expect(placement.wasShifted, isTrue);
    });

    testWidgets('OverlayPositioner reports a new side that resolves to a zero offset', (tester) async {
      final reports = <OverlayPlacement>[];
      Widget build(OverlaySide side) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 400,
            child: OverlayPositioner(
              targetRect: const Rect.fromLTWH(0, 100, 50, 20),
              positioning: OverlayPositionConfig(side: side),
              onPlacementChanged: reports.add,
              child: const SizedBox(width: 50, height: 100),
            ),
          ),
        ),
      );
      await tester.pumpWidget(build(OverlaySide.bottom));
      await tester.pump();
      expect(reports.single.side, OverlaySide.bottom);

      // Top of a 100 px panel above an anchor at y=100 is offset (0, 0).
      await tester.pumpWidget(build(OverlaySide.top));
      await tester.pump();
      await tester.pump();
      expect(reports.last.side, OverlaySide.top, reason: 'onPlacementChanged never saw the top placement');
    });

    testWidgets('a placement that a second layout in the same frame undoes is not committed', (tester) async {
      final reports = <OverlaySide>[];
      final layout = ValueNotifier<bool>(false);
      addTearDown(layout.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder<bool>(
              valueListenable: layout,
              builder: (context, twice, _) => _DoubleLayout(
                twice: twice,
                child: OverlayPositioner(
                  targetRect: const Rect.fromLTWH(0, 100, 50, 20),
                  onPlacementChanged: (placement) => reports.add(placement.side),
                  child: Builder(
                    builder: (context) => SizedBox(
                      width: 50,
                      height: 100,
                      child: Text(OverlayPlacement.of(context).side.name, textDirection: TextDirection.ltr),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(reports, [OverlaySide.bottom]);

      // First layout in a short box flips to the top, the second in the full
      // box resolves back to the committed bottom placement.
      layout.value = true;
      await tester.pump();
      await tester.pump();
      expect(reports, [OverlaySide.bottom]);
      expect(find.text('bottom'), findsOneWidget);
    });

    testWidgets('OverlayPlacement.of outside a positioner throws a FlutterError', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      );
      expect(() => OverlayPlacement.of(context), throwsFlutterError);
      expect(OverlayPlacement.maybeOf(context), isNull);
    });
  });

  group('logical sides', () {
    const anchor = Rect.fromLTWH(100, 100, 50, 30);
    const overlaySize = Size(80, 40);
    const boundsSize = Size(400, 300);

    OverlayPlacement resolve(OverlaySide side, TextDirection direction, {Rect target = anchor}) =>
        resolveOverlayPlacement(
          targetRect: target,
          overlaySize: overlaySize,
          boundsSize: boundsSize,
          positioning: OverlayPositionConfig(side: side),
          textDirection: direction,
        );

    test('start and end resolve to physical sides by reading direction', () {
      expect(resolve(OverlaySide.end, TextDirection.ltr).side, OverlaySide.right);
      expect(resolve(OverlaySide.end, TextDirection.ltr).offset, const Offset(150, 100));
      expect(resolve(OverlaySide.end, TextDirection.rtl).side, OverlaySide.left);
      expect(resolve(OverlaySide.end, TextDirection.rtl).offset, const Offset(20, 100));
      expect(resolve(OverlaySide.start, TextDirection.ltr).side, OverlaySide.left);
      expect(resolve(OverlaySide.start, TextDirection.rtl).side, OverlaySide.right);
    });

    test('a logical side flips to the opposite physical side', () {
      final placement = resolve(OverlaySide.end, TextDirection.ltr, target: const Rect.fromLTWH(340, 100, 50, 30));
      expect(placement.side, OverlaySide.left);
      expect(placement.wasFlipped, isTrue);
    });

    testWidgets('OverlayPositioner exposes the physical side from the first frame', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 300,
              child: OverlayPositioner(
                targetRect: anchor,
                positioning: const OverlayPositionConfig(side: OverlaySide.end),
                child: Builder(
                  builder: (context) =>
                      SizedBox(width: 80, height: 40, child: Text(OverlayPlacement.of(context).side.name)),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('left'), findsOneWidget);
      expect(tester.getTopLeft(find.byType(Text)), const Offset(20, 100));
    });

    testWidgets('constrainToAvailableSpace treats logical sides as lateral', (tester) async {
      BoxConstraints? constraints;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 300,
              child: OverlayPositioner(
                targetRect: anchor,
                positioning: const OverlayPositionConfig(side: OverlaySide.start, collisionPadding: EdgeInsets.all(20)),
                constrainToAvailableSpace: true,
                child: LayoutBuilder(
                  builder: (context, value) {
                    constraints = value;
                    return const SizedBox(width: 80, height: 40);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      expect(constraints?.maxHeight, 260);
    });
  });

  group('isResolved', () {
    test('placements from resolveOverlayPlacement are resolved', () {
      final placement = resolveOverlayPlacement(
        targetRect: const Rect.fromLTWH(100, 100, 50, 30),
        overlaySize: const Size(80, 40),
        boundsSize: const Size(400, 300),
        positioning: const OverlayPositionConfig(),
        textDirection: TextDirection.ltr,
      );
      expect(placement.isResolved, isTrue);
    });

    testWidgets('descendants see an unresolved placement until layout resolves it', (tester) async {
      final seen = <bool>[];
      Widget build(OverlaySide side) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 300,
            child: OverlayPositioner(
              targetRect: const Rect.fromLTWH(100, 100, 50, 30),
              positioning: OverlayPositionConfig(side: side),
              child: Builder(
                builder: (context) {
                  seen.add(OverlayPlacement.of(context).isResolved);
                  return const SizedBox(width: 80, height: 40);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(build(OverlaySide.bottom));
      expect(seen, [false]);
      await tester.pump();
      expect(seen, [false, true]);

      // A new side starts unresolved again.
      await tester.pumpWidget(build(OverlaySide.top));
      await tester.pump();
      expect(seen, [false, true, false, true]);
    });

    test('isResolved takes part in equality', () {
      const a = OverlayPlacement(
        side: OverlaySide.bottom,
        alignment: OverlayAlignment.start,
        offset: Offset.zero,
        wasFlipped: false,
        wasShifted: false,
      );
      const b = OverlayPlacement(
        side: OverlaySide.bottom,
        alignment: OverlayAlignment.start,
        offset: Offset.zero,
        wasFlipped: false,
        wasShifted: false,
        isResolved: false,
      );
      expect(a.isResolved, isTrue);
      expect(a, isNot(b));
      expect(a.hashCode, isNot(b.hashCode));
    });
  });
}

/// Lays its child out twice per frame while [twice] is true: first in a box
/// too short for a panel below the anchor, then in the full box.
class _DoubleLayout extends SingleChildRenderObjectWidget {
  const _DoubleLayout({required this.twice, required super.child});

  final bool twice;

  @override
  _RenderDoubleLayout createRenderObject(BuildContext context) => _RenderDoubleLayout(twice);

  @override
  void updateRenderObject(BuildContext context, _RenderDoubleLayout renderObject) => renderObject.twice = twice;
}

class _RenderDoubleLayout extends RenderProxyBox {
  _RenderDoubleLayout(this._twice);

  bool _twice;

  bool get twice => _twice;

  set twice(bool value) {
    if (value != _twice) {
      _twice = value;
      markNeedsLayout();
    }
  }

  @override
  void performLayout() {
    const full = BoxConstraints.tightFor(width: 400, height: 400);
    if (_twice) {
      child!.layout(const BoxConstraints.tightFor(width: 400, height: 200));
    }
    child!.layout(full);
    size = full.biggest;
  }
}
