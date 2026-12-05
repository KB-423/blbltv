import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';

void main() {
  testWidgets(
    'TvLazyColumn center alignment keeps the focused item slot fixed',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      final state = TvLazyListState(estimatedItemExtent: 80);
      final nodes = List.generate(
        20,
        (index) => FocusNode(debugLabel: 'LazyCenterItem$index'),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        for (final node in nodes) {
          node.dispose();
        }
        state.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 400,
                child: TvLazyColumn(
                  state: state,
                  focusAlignment: TvLazyFocusAlignment.center,
                  focusGroupKey: 'test.centerLazy',
                  memoryKey: 'test.centerLazy',
                  itemCount: nodes.length,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  itemBuilder: (context, index) {
                    return TvFocusable(
                      focusNode: nodes[index],
                      focusOrder: index.toDouble(),
                      scrollPolicy: TvFocusScrollPolicy.none,
                      onDirection: (direction) {
                        if (direction != TraversalDirection.down) {
                          return false;
                        }
                        final next = index + 1;
                        if (next >= nodes.length) return true;
                        nodes[next].requestFocus();
                        return true;
                      },
                      child: SizedBox(
                        key: ValueKey('lazy-center-item-$index'),
                        height: 80,
                        child: ColoredBox(
                          color: index.isEven
                              ? const Color(0xFF272727)
                              : const Color(0xFF181818),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      nodes[5].requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      final lockedCenter = tester.getCenter(
        find.byKey(const ValueKey('lazy-center-item-5')),
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes[6].hasFocus, isTrue);
      expect(
        tester.getCenter(find.byKey(const ValueKey('lazy-center-item-6'))).dy,
        moreOrLessEquals(lockedCenter.dy, epsilon: 1),
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    },
  );
}
