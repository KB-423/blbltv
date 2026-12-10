import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('nested TvLazyColumn + TvLazyRow materializes beyond-bounds rows on Down', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final verticalState = TvLazyListState();
    final rowStates = List.generate(10, (_) => TvLazyListState());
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
            height: 500,
            child: TvLazyColumn(
              state: verticalState,
              itemCount: 10,
              spacing: 24,
              cacheExtent: 100,
              focusGroupKey: 'parity.shelves',
              memoryKey: 'parity.shelves',
              focusAlignment: TvLazyFocusAlignment.pivot,
              pivotFraction: 0.28,
              itemBuilder: (context, rowIndex) {
                return SizedBox(
                  height: 220,
                  child: TvLazyRow(
                    state: rowStates[rowIndex],
                    focusGroupKey: 'parity.row.$rowIndex',
                    memoryKey: 'parity.row.$rowIndex',
                    itemCount: 5,
                    spacing: 16,
                    focusAlignment: TvLazyFocusAlignment.pivot,
                    itemBuilder: (context, colIndex) {
                      return TvClickableSurface(
                        focusNode: rowIndex == 0 && colIndex == 0 ? firstNode : null,
                        stableKey: 'parity.$rowIndex.$colIndex',
                        child: SizedBox(
                          width: 160,
                          height: 200,
                          child: Text('R${rowIndex}C$colIndex'),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    firstNode.requestFocus();
    await tester.pumpAndSettle();
    expect(TvFocusRuntime.current?.currentTargetKey, 'parity.0.0');

    // Press Down 6 times to traverse well beyond initial viewport + cacheExtent
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }

    expect(verticalState.pixels, greaterThan(600));
    expect(TvFocusRuntime.current?.currentTargetKey?.startsWith('parity.6.'), isTrue);
  });

  testWidgets('TvLazyColumn renders header and footer widgets', (tester) async {
    final state = TvLazyListState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: TvFocusRoot.wrap(),
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: TvLazyColumn(
              state: state,
              itemCount: 2,
              header: const Text('ColumnHeader'),
              footer: const Text('ColumnFooter'),
              itemBuilder: (_, index) => SizedBox(height: 60, child: Text('Item $index')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ColumnHeader'), findsOneWidget);
    expect(find.text('Item 0'), findsOneWidget);
    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('ColumnFooter'), findsOneWidget);
  });

  testWidgets('TvTabRow enters on currently selectedIndex tab and survives parent rebuild', (
    tester,
  ) async {
    final belowNode = FocusNode(debugLabel: 'below.btn');
    addTearDown(belowNode.dispose);

    var rebuildCounter = 0;
    late StateSetter setHostState;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: TvFocusRoot.wrap(),
        home: StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TvTabRow(
                    stableKey: 'parity.tabs',
                    selectedIndex: 2,
                    tabs: const [
                      TvTabData(label: 'Tab0'),
                      TvTabData(label: 'Tab1'),
                      TvTabData(label: 'Tab2'),
                      TvTabData(label: 'Tab3'),
                    ],
                    onTabSelected: (_) {},
                  ),
                  const SizedBox(height: 24),
                  TvClickableSurface(
                    focusNode: belowNode,
                    stableKey: 'below.btn',
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text('Below $rebuildCounter'),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    belowNode.requestFocus();
    await tester.pumpAndSettle();

    // Trigger parent rebuild — group registration must stay stable
    setHostState(() => rebuildCounter++);
    await tester.pumpAndSettle();
    expect(TvFocusRuntime.current?.currentTargetKey, 'below.btn');

    // Press Up into TvTabRow — must enter on selectedIndex == 2 (Tab2)
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(TvFocusRuntime.current?.currentTargetKey, 'parity.tabs.Tab2');
  });

  testWidgets(
    'nested TvLazyColumn + TvLazyRow restores focus across rows after deep horizontal scroll without losing focus',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final columnState = TvLazyListState(estimatedItemExtent: 220);
      final rowStates = List.generate(4, (_) => TvLazyListState(estimatedItemExtent: 236));
      addTearDown(() {
        columnState.dispose();
        for (final s in rowStates) {
          s.dispose();
        }
      });

      final firstNode = FocusNode(debugLabel: 'stress.row0.card0');
      addTearDown(firstNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvLazyColumn(
              state: columnState,
              focusGroupKey: 'stress.col',
              memoryKey: 'stress.col',
              spacing: 16,
              itemCount: 4,
              focusAlignment: TvLazyFocusAlignment.pivot,
              pivotFraction: 0.25,
              itemBuilder: (context, rowIndex) {
                return SizedBox(
                  height: 204,
                  child: TvLazyRow(
                    state: rowStates[rowIndex],
                    focusGroupKey: 'stress.row.$rowIndex',
                    memoryKey: 'stress.row.$rowIndex',
                    spacing: 16,
                    cacheExtent: 120,
                    itemCount: 18,
                    focusAlignment: TvLazyFocusAlignment.pivot,
                    pivotFraction: 0.2,
                    itemBuilder: (context, colIndex) {
                      return SizedBox(
                        width: 220,
                        child: TvClickableSurface(
                          focusNode: (rowIndex == 0 && colIndex == 0) ? firstNode : null,
                          stableKey: 'stress.r$rowIndex.c$colIndex',
                          child: Center(child: Text('R$rowIndex-C$colIndex')),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );

      firstNode.requestFocus();
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'stress.r0.c0');

      // Row 0: move right 7 times (card 0 scrolls off-screen)
      for (var i = 0; i < 7; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      }
      expect(TvFocusRuntime.current?.currentTargetKey, 'stress.r0.c7');

      // Move Down into Row 1 -> enters Row 1 at card 0
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'stress.r1.c0');

      // Row 1: move right 5 times
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      }
      expect(TvFocusRuntime.current?.currentTargetKey, 'stress.r1.c5');

      // Press Up from Row 1 card 5 -> MUST NOT lose focus and MUST restore Row 0 card 7!
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'stress.r0.c7');

      // Press Down again -> MUST restore Row 1 card 5!
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'stress.r1.c5');
    },
  );
}
