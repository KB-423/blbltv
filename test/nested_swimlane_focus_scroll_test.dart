import 'package:bili_tv/core/theme/tv_design_system.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'nested TvLazyRow inside TvLazyColumn scrolls outer column when returning up on non-first card',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final verticalState = TvLazyListState();
      final rowStates = List.generate(4, (_) => TvLazyListState());
      final firstNode = FocusNode(debugLabel: 'card.0.0');
      addTearDown(() {
        firstNode.dispose();
        verticalState.dispose();
        for (final s in rowStates) {
          s.dispose();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: SizedBox(
              width: 1280,
              height: 600,
              child: TvLazyColumn(
                state: verticalState,
                itemCount: 4,
                spacing: 24,
                focusGroupKey: 'test.shelves',
                memoryKey: 'test.shelves',
                itemBuilder: (context, rowIndex) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 36, child: Text('Row $rowIndex')),
                      SizedBox(
                        height: 268,
                        child: TvLazyRow(
                          state: rowStates[rowIndex],
                          focusGroupKey: 'test.row.$rowIndex',
                          memoryKey: 'test.row.$rowIndex',
                          itemCount: 6,
                          spacing: 16,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          itemBuilder: (context, colIndex) {
                            return TvFocusable(
                              focusNode: rowIndex == 0 && colIndex == 0
                                  ? firstNode
                                  : null,
                              stableKey: 'card.$rowIndex.$colIndex',
                              autofocus: rowIndex == 0 && colIndex == 0,
                              child: SizedBox(
                                width: 166,
                                height: 268,
                                child: Text('R${rowIndex}C$colIndex'),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      firstNode.requestFocus();
      await tester.pumpAndSettle();

      // Move right to 2nd card (col 1) in Row 0
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'card.0.1');

      // Move down to Row 1 and Row 2 so vertical list scrolls significantly down
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      final scrolledDownOffset = verticalState.pixels;
      expect(scrolledDownOffset, greaterThan(150));

      // Move up to Row 1 and back to Row 0 (still on non-first card!)
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      // Focus is restored to card.0.1 AND outer vertical column scrolled back immediately
      expect(TvFocusRuntime.current?.currentTargetKey, 'card.0.1');
      expect(verticalState.pixels, lessThan(20));
    },
  );
}
