import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Compose for TV Focus & Back Framework Tests', () {
    testWidgets('TvFocusGroup isolates horizontal edges and restores memoryKey',
        (tester) async {
      final leftNode0 = FocusNode(debugLabel: 'left_0');
      final leftNode1 = FocusNode(debugLabel: 'left_1');
      final rightNode0 = FocusNode(debugLabel: 'right_0');
      addTearDown(() {
        leftNode0.dispose();
        leftNode1.dispose();
        rightNode0.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Row(
              children: [
                TvFocusGroup(
                  id: TvFocusId.regionChannelMain,
                  memoryKey: 'test.left.group',
                  enter: TvEnterBehavior.restore,
                  horizontalEdge: TvEdgeBehavior.stop,
                  child: Column(
                    children: [
                      TvFocusable(
                        focusNode: leftNode0,
                        autofocus: true,
                        isEntry: true,
                        child: const SizedBox(
                            width: 120, height: 60, child: Text('L0')),
                      ),
                      TvFocusable(
                        focusNode: leftNode1,
                        child: const SizedBox(
                            width: 120, height: 60, child: Text('L1')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 40),
                TvFocusGroup(
                  id: TvFocusId.regionChannelGrid,
                  horizontalEdge: TvEdgeBehavior.stop,
                  child: Column(
                    children: [
                      TvFocusable(
                        focusNode: rightNode0,
                        child: const SizedBox(
                            width: 120, height: 60, child: Text('R0')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(leftNode0.hasFocus, isTrue);

      // 向下移动到 leftNode1
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(leftNode1.hasFocus, isTrue);

      // 向右按方向键应被 horizontalEdge: stop 阻断，不串焦到 rightNode0
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(leftNode1.hasFocus, isTrue);
      expect(rightNode0.hasFocus, isFalse);

      // 命名切走焦点到 rightNode0 区域
      expect(
        TvFocusCoordinator.instance.focusTo(TvFocusId.regionChannelGrid),
        isTrue,
      );
      await tester.pump();
      expect(rightNode0.hasFocus, isTrue);

      // 命名切回 left 区域：应通过 memoryKey 精准恢复到 leftNode1，而非重置回 leftNode0
      expect(
        TvFocusCoordinator.instance.focusTo(TvFocusId.regionChannelMain),
        isTrue,
      );
      await tester.pump();
      expect(leftNode1.hasFocus, isTrue);
    });

    testWidgets(
        'TvFocusCoordinator pushOrigin / popOrigin restores origin node',
        (tester) async {
      final navNode = FocusNode(debugLabel: 'nav_recommend');
      final overlayNode = FocusNode(debugLabel: 'overlay_btn');
      addTearDown(() {
        navNode.dispose();
        overlayNode.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                TvFocusable(
                  id: TvFocusId.navRecommend,
                  focusNode: navNode,
                  autofocus: true,
                  child: const SizedBox(
                      width: 120, height: 50, child: Text('Recommend')),
                ),
                TvFocusable(
                  id: TvFocusId.playerControlsPlayPause,
                  focusNode: overlayNode,
                  child: const SizedBox(
                      width: 120, height: 50, child: Text('PlayPause')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(navNode.hasFocus, isTrue);
      expect(TvFocusCoordinator.instance.isTopNavFocused, isTrue);

      TvFocusCoordinator.instance.pushOrigin();
      expect(
        TvFocusCoordinator.instance.focusTo(TvFocusId.playerControlsPlayPause),
        isTrue,
      );
      await tester.pump();
      expect(overlayNode.hasFocus, isTrue);
      expect(TvFocusCoordinator.instance.isTopNavFocused, isFalse);

      expect(TvFocusCoordinator.instance.popOrigin(), isTrue);
      await tester.pump();
      expect(navNode.hasFocus, isTrue);
      expect(TvFocusCoordinator.instance.isTopNavFocused, isTrue);
    });

    testWidgets(
        'TvBackHandler LIFO priority and TvBackRoot releases native PopScope when disabled',
        (tester) async {
      bool outerHandled = false;
      bool innerHandled = false;
      bool innerEnabled = true;

      await tester.pumpWidget(
        MaterialApp(
          home: TvBackRoot(
            child: TvBackHandler(
              enabled: true,
              onBack: () => outerHandled = true,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return TvBackHandler(
                    enabled: innerEnabled,
                    onBack: () => innerHandled = true,
                    child: Scaffold(
                      body: TextButton(
                        onPressed: () => setState(() => innerEnabled = false),
                        child: const Text('DisableInner'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // 此时栈顶是启用的 inner handler，PopScope.canPop 应为 false
      final popScope1 = tester.widget<PopScope>(
          find.byWidgetPredicate((w) => w is PopScope).first);
      expect(popScope1.canPop, isFalse);

      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      expect(innerHandled, isTrue);
      expect(outerHandled, isFalse);

      // 关闭 inner，此时 outer 仍然启用
      await tester.tap(find.text('DisableInner'));
      await tester.pump();
      TvBackDispatcher.instance.resetDebounceForTest();
      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      expect(outerHandled, isTrue);

      // 仅挂载 TvBackRoot 且无启用 handler 时，PopScope.canPop 必须为 true，允许直接退出
      await tester.pumpWidget(
        const MaterialApp(
          home: TvBackRoot(
            child: TvBackHandler(
              enabled: false,
              onBack: _noop,
              child: Scaffold(body: SizedBox.shrink()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final popScope2 = tester.widget<PopScope>(
          find.byWidgetPredicate((w) => w is PopScope).first);
      expect(popScope2.canPop, isTrue);
    });

    testWidgets(
        'TvFocusGroup verticalEdge: leave bubbles to parent TvFocusGroup while respecting outer stop fence',
        (tester) async {
      final outsideTop = FocusNode(debugLabel: 'outside_top');
      final row1 = FocusNode(debugLabel: 'row_1');
      final row2 = FocusNode(debugLabel: 'row_2');
      final row3 = FocusNode(debugLabel: 'row_3');
      addTearDown(() {
        outsideTop.dispose();
        row1.dispose();
        row2.dispose();
        row3.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                TvFocusable(
                  focusNode: outsideTop,
                  child: const SizedBox(
                      width: 200, height: 40, child: Text('OutsideTop')),
                ),
                TvFocusGroup(
                  horizontalEdge: TvEdgeBehavior.stop,
                  verticalEdge: TvEdgeBehavior.stop,
                  child: Column(
                    children: [
                      TvFocusGroup(
                        horizontalEdge: TvEdgeBehavior.stop,
                        verticalEdge: TvEdgeBehavior.leave,
                        child: TvFocusable(
                          focusNode: row1,
                          child: const SizedBox(
                              width: 200, height: 40, child: Text('Row1')),
                        ),
                      ),
                      TvFocusGroup(
                        horizontalEdge: TvEdgeBehavior.stop,
                        verticalEdge: TvEdgeBehavior.leave,
                        child: TvFocusable(
                          focusNode: row2,
                          autofocus: true,
                          child: const SizedBox(
                              width: 200, height: 40, child: Text('Row2')),
                        ),
                      ),
                      TvFocusGroup(
                        horizontalEdge: TvEdgeBehavior.stop,
                        verticalEdge: TvEdgeBehavior.leave,
                        child: TvFocusable(
                          focusNode: row3,
                          child: const SizedBox(
                              width: 200, height: 40, child: Text('Row3')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(row2.hasFocus, isTrue);

      // 按上键应冒泡跨出 Row2 落到 Row1
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(row1.hasFocus, isTrue);

      // 再按上键应被外层 verticalEdge: stop 拦住，绝不逃逸到 OutsideTop
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(row1.hasFocus, isTrue);
      expect(outsideTop.hasFocus, isFalse);

      // 连续按下键应依次穿透 Row2 -> Row3
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(row2.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(row3.hasFocus, isTrue);
    });
  });
}

void _noop() {}
