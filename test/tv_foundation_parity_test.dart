import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SPEC-016 TV Foundation Parity', () {
    testWidgets('Modifier 组合与基础布局保持声明式尺寸和视觉顺序', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: TvColumn(
              modifier: const TvModifier.identity(),
              children: [
                TvBox(
                  modifier: TvModifier.padding(EdgeInsets.all(8)),
                  child: DecoratedBox(
                    key: ValueKey('box-chain'),
                    decoration: BoxDecoration(color: Color(0xFF222222)),
                    child: SizedBox(width: 100, height: 50),
                  ),
                ),
                TvSpacer.vertical(12),
                SizedBox(key: ValueKey('layout-tail'), width: 80, height: 20),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(const ValueKey('box-chain'))),
        const Size(100, 50),
      );
      expect(find.byType(TvSpacer), findsOneWidget);
    });

    testWidgets('TvClickable 支持遥控器单击与长按', (tester) async {
      var clicks = 0;
      var longs = 0;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvClickable(
              stableKey: 'foundation.clickable',
              autofocus: true,
              onClick: () => clicks++,
              onLongClick: () => longs++,
              child: const SizedBox(width: 120, height: 60),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(clicks, 1);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump(const Duration(milliseconds: 550));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(longs, 1);
      expect(clicks, 1);
    });

    testWidgets('Selectable 与 Toggleable 由外部唯一状态驱动', (tester) async {
      late StateSetter setHostState;
      var selected = 0;
      var checked = false;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Scaffold(
                body: TvColumn(
                  children: [
                    TvSelectable(
                      stableKey: 'foundation.selectable',
                      selected: selected == 0,
                      autofocus: true,
                      onSelect: () => setState(() => selected = 0),
                      semanticLabel: '已选状态',
                      child: const SizedBox(width: 120, height: 50),
                    ),
                    TvToggleable(
                      stableKey: 'foundation.toggleable',
                      checked: checked,
                      onCheckedChange: (next) => setState(() => checked = next),
                      semanticLabel: '自动播放',
                      child: const SizedBox(width: 120, height: 50),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      expect(selected, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(checked, isTrue);

      setHostState(() => checked = false);
      await tester.pump();
      expect(checked, isFalse);
    });

    testWidgets('LazyColumn 长列表跨视窗滚动后只落焦一个目标', (tester) async {
      final state = TvLazyListState(estimatedItemExtent: 60);
      final nodes = List.generate(
        20,
        (index) => FocusNode(debugLabel: 'lazy.$index'),
      );
      addTearDown(state.dispose);
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 240,
              child: TvLazyColumn(
                state: state,
                focusGroupKey: 'foundation.lazy.column',
                itemCount: nodes.length,
                itemBuilder: (context, index) {
                  return TvClickable(
                    stableKey: 'lazy.item.$index',
                    focusNode: nodes[index],
                    autofocus: index == 0,
                    child: SizedBox(height: 60, child: Text('Item $index')),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      for (var index = 0; index < 6; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 240));

      expect(nodes[6].hasFocus, isTrue);
      expect(nodes.where((node) => node.hasFocus).length, 1);
      expect(state.pixels, greaterThan(0));
    });

    testWidgets('LazyColumn 首项按上键可离开列表进入顶部区域', (tester) async {
      final state = TvLazyListState(estimatedItemExtent: 60);
      final topNode = FocusNode(debugLabel: 'lazy.top.exit');
      final firstNode = FocusNode(debugLabel: 'lazy.first');
      addTearDown(state.dispose);
      addTearDown(topNode.dispose);
      addTearDown(firstNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                TvFocusable(
                  stableKey: 'lazy.top.exit',
                  focusNode: topNode,
                  child: const SizedBox(width: 320, height: 60),
                ),
                Expanded(
                  child: TvLazyColumn(
                    state: state,
                    focusGroupKey: 'foundation.lazy.vertical.exit',
                    itemCount: 5,
                    itemBuilder: (context, index) => TvClickable(
                      stableKey: 'lazy.exit.item.$index',
                      focusNode: index == 0 ? firstNode : null,
                      autofocus: index == 0,
                      child: SizedBox(height: 60, child: Text('Item $index')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(firstNode.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();

      expect(topNode.hasFocus, isTrue);
      expect(firstNode.hasFocus, isFalse);
    });

    testWidgets('LazyListState scrollToItem 可立即定位且取消 token 生效', (tester) async {
      final state = TvLazyListState(estimatedItemExtent: 40);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 200,
              child: TvLazyColumn(
                state: state,
                itemCount: 30,
                itemBuilder: (context, index) =>
                    SizedBox(height: 40, child: Text('$index')),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final scroll = state.scrollToItem(10);
      await tester.pump();
      await tester.pump();
      expect(await scroll, isTrue);
      expect(state.pixels, closeTo(400, 0.1));

      final canceled = state.bringIntoView(20);
      state.cancelPendingRequests();
      await tester.pump();
      expect(await canceled, isFalse);
    });

    testWidgets('LazyVerticalGrid 首行向下移动进入第二行', (tester) async {
      final state = TvLazyListState();
      final nodes = List.generate(
        12,
        (index) => FocusNode(debugLabel: 'grid.$index'),
      );
      addTearDown(state.dispose);
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 400,
              child: TvLazyVerticalGrid(
                state: state,
                itemCount: nodes.length,
                crossAxisCount: 3,
                childAspectRatio: 1.5,
                itemBuilder: (context, index) {
                  return TvClickable(
                    stableKey: 'grid.item.$index',
                    focusNode: nodes[index],
                    autofocus: index == 0,
                    child: Text('Grid $index'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(nodes[3].hasFocus, isTrue);
    });

    testWidgets('LazyVerticalGrid 支持头尾内容并保持首项自动落焦', (tester) async {
      final state = TvLazyListState();
      final firstNode = FocusNode(debugLabel: 'grid.headerFooter.0');
      addTearDown(state.dispose);
      addTearDown(firstNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvLazyVerticalGrid(
              state: state,
              itemCount: 2,
              crossAxisCount: 2,
              header: const Text('搜索结果摘要'),
              footer: const Text('加载状态'),
              itemBuilder: (context, index) {
                return TvClickable(
                  stableKey: 'grid.headerFooter.$index',
                  focusNode: index == 0 ? firstNode : null,
                  autofocus: index == 0,
                  child: Text('结果 $index'),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('搜索结果摘要'), findsOneWidget);
      expect(find.text('加载状态'), findsOneWidget);
      expect(firstNode.hasFocus, isTrue);
    });

    testWidgets('LazyHorizontalGrid 向右移动进入下一列', (tester) async {
      final state = TvLazyListState();
      final nodes = List.generate(
        9,
        (index) => FocusNode(debugLabel: 'hgrid.$index'),
      );
      addTearDown(state.dispose);
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: SizedBox(
              width: 500,
              height: 300,
              child: TvLazyHorizontalGrid(
                state: state,
                itemCount: nodes.length,
                rowCount: 3,
                itemBuilder: (context, index) {
                  return TvClickable(
                    stableKey: 'hgrid.item.$index',
                    focusNode: nodes[index],
                    autofocus: index == 0,
                    child: Text('HGrid $index'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(nodes[3].hasFocus, isTrue);
    });

    testWidgets('TvPager 状态驱动翻页并更新 currentPage', (tester) async {
      final state = TvPagerState();
      addTearDown(state.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvHorizontalPager(
              state: state,
              itemCount: 4,
              itemBuilder: (context, index) =>
                  Center(child: Text('Page $index')),
            ),
          ),
        ),
      );
      await tester.pump();

      final animate = state.animateToPage(2);
      await tester.pumpAndSettle();
      await animate;

      expect(state.currentPage, 2);
      expect(find.text('Page 2'), findsOneWidget);
    });

    testWidgets('TvPager 遥控器横向方向键翻页', (tester) async {
      final state = TvPagerState();
      addTearDown(state.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvHorizontalPager(
              state: state,
              itemCount: 3,
              itemBuilder: (context, index) => TvClickable(
                stableKey: 'pager.page.$index',
                autofocus: index == 0,
                child: Center(child: Text('Arrow Page $index')),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();

      expect(state.currentPage, 1);
      expect(find.text('Arrow Page 1'), findsOneWidget);
    });

    testWidgets('AnimatedVisibility 隐藏后卸载焦点内容', (tester) async {
      late StateSetter setHostState;
      var visible = true;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Scaffold(
                body: TvAnimatedVisibility(
                  visible: visible,
                  child: TvClickable(
                    stableKey: 'animated.visible',
                    autofocus: true,
                    child: const SizedBox(width: 100, height: 50),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(TvClickable), findsOneWidget);

      setHostState(() => visible = false);
      await tester.pumpAndSettle();
      expect(find.byType(TvClickable), findsNothing);
    });
  });
}
