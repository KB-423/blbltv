import 'dart:ui' show Tristate;

import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SPEC-015 TvFocusRuntime v2', () {
    test('空间寻焦优先同轴候选并保持结果确定', () {
      const current = Rect.fromLTWH(0, 0, 100, 50);
      const candidates = [
        TvFocusCandidate(
          stableKey: 'B',
          rect: Rect.fromLTWH(140, 0, 100, 50),
          payload: 'B',
        ),
        TvFocusCandidate(
          stableKey: 'A',
          rect: Rect.fromLTWH(140, 0, 100, 50),
          payload: 'A',
        ),
        TvFocusCandidate(
          stableKey: 'C',
          rect: Rect.fromLTWH(120, 180, 100, 50),
          payload: 'C',
        ),
      ];

      final result = TvFocusSpatialResolver.findInDirection(
        currentRect: current,
        direction: TraversalDirection.right,
        candidates: candidates,
      );

      expect(result?.stableKey, 'A');
    });

    test('空间评分相同时 focusOrder 优先于 stableKey', () {
      const current = Rect.fromLTWH(0, 0, 100, 50);
      const candidates = [
        TvFocusCandidate(
          stableKey: 'A',
          rect: Rect.fromLTWH(120, 0, 100, 50),
          payload: 'A',
          sortOrder: 9,
        ),
        TvFocusCandidate(
          stableKey: 'Z',
          rect: Rect.fromLTWH(120, 0, 100, 50),
          payload: 'Z',
          sortOrder: 1,
        ),
      ];

      final result = TvFocusSpatialResolver.findInDirection(
        currentRect: current,
        direction: TraversalDirection.right,
        candidates: candidates,
      );

      expect(result?.stableKey, 'Z');
    });

    testWidgets('Requester 请求已挂载 Target 返回 success', (tester) async {
      final requester = TvFocusRequester();

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusable(
              stableKey: 'requester.target',
              requester: requester,
              autofocus: true,
              child: const SizedBox(width: 120, height: 60),
            ),
          ),
        ),
      );
      await tester.pump();

      final request = requester.requestFocus();
      await tester.pump();
      await tester.pump();
      final result = await request;

      expect(result.status, TvFocusResultStatus.success);
      expect(requester.attachedNode?.hasPrimaryFocus, isTrue);
    });

    testWidgets('复合 Group 以子 Group 候选进入声明的 entry', (tester) async {
      final top = FocusNode(debugLabel: 'top');
      final innerFirst = FocusNode(debugLabel: 'inner.first');
      final innerEntry = FocusNode(debugLabel: 'inner.entry');
      addTearDown(top.dispose);
      addTearDown(innerFirst.dispose);
      addTearDown(innerEntry.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusGroup(
              stableKey: 'outer',
              horizontalEdge: TvEdgeBehavior.stop,
              child: Column(
                children: [
                  TvFocusable(
                    focusNode: top,
                    autofocus: true,
                    child: const SizedBox(width: 200, height: 60),
                  ),
                  TvFocusGroup(
                    stableKey: 'inner',
                    enter: TvEnterBehavior.entry,
                    child: Column(
                      children: [
                        TvFocusable(
                          focusNode: innerFirst,
                          child: const SizedBox(width: 200, height: 60),
                        ),
                        TvFocusable(
                          focusNode: innerEntry,
                          isEntry: true,
                          child: const SizedBox(width: 200, height: 60),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(innerEntry.hasFocus, isTrue);
      expect(innerFirst.hasFocus, isFalse);
    });

    testWidgets('KeyUp 不产生第二次焦点移动', (tester) async {
      final first = FocusNode(debugLabel: 'key.first');
      final second = FocusNode(debugLabel: 'key.second');
      final third = FocusNode(debugLabel: 'key.third');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      addTearDown(third.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusGroup(
              horizontalEdge: TvEdgeBehavior.stop,
              child: Column(
                children: [
                  TvFocusable(
                    focusNode: first,
                    autofocus: true,
                    child: const SizedBox(width: 200, height: 50),
                  ),
                  TvFocusable(
                    focusNode: second,
                    child: const SizedBox(width: 200, height: 50),
                  ),
                  TvFocusable(
                    focusNode: third,
                    child: const SizedBox(width: 200, height: 50),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(second.hasFocus, isTrue);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(second.hasFocus, isTrue);
      expect(third.hasFocus, isFalse);
    });

    testWidgets('非活动 Scope 的 Requester 请求返回 blocked', (tester) async {
      final hiddenRequester = TvFocusRequester();

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                TvFocusScope(
                  stableKey: 'active.scope',
                  child: TvFocusable(
                    stableKey: 'active.target',
                    autofocus: true,
                    child: const SizedBox(width: 120, height: 50),
                  ),
                ),
                TvFocusScope(
                  stableKey: 'inactive.scope',
                  active: false,
                  child: TvFocusable(
                    stableKey: 'inactive.target',
                    requester: hiddenRequester,
                    child: const SizedBox(width: 120, height: 50),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final request = hiddenRequester.requestFocus();
      await tester.pump();
      await tester.pump();
      final result = await request;

      expect(result.status, TvFocusResultStatus.blocked);
    });

    testWidgets('模态 Scope 捕获焦点，关闭后恢复 Origin Target', (tester) async {
      late StateSetter setHostState;
      final baseFirst = FocusNode(debugLabel: 'base.first');
      final baseOrigin = FocusNode(debugLabel: 'base.origin');
      final modalButton = FocusNode(debugLabel: 'modal.button');
      var showModal = false;
      addTearDown(baseFirst.dispose);
      addTearDown(baseOrigin.dispose);
      addTearDown(modalButton.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Scaffold(
                body: Stack(
                  children: [
                    TvFocusScope(
                      stableKey: 'route.base',
                      child: TvFocusGroup(
                        stableKey: 'base.group',
                        horizontalEdge: TvEdgeBehavior.stop,
                        child: Column(
                          children: [
                            TvFocusable(
                              focusNode: baseFirst,
                              autofocus: true,
                              child: const SizedBox(width: 200, height: 50),
                            ),
                            TvFocusable(
                              stableKey: 'base.origin',
                              focusNode: baseOrigin,
                              child: const SizedBox(width: 200, height: 50),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showModal)
                      TvFocusScope(
                        stableKey: 'modal.quality',
                        modal: true,
                        capturesFocus: true,
                        child: TvFocusGroup(
                          stableKey: 'modal.group',
                          horizontalEdge: TvEdgeBehavior.stop,
                          verticalEdge: TvEdgeBehavior.stop,
                          child: TvFocusable(
                            stableKey: 'modal.button',
                            focusNode: modalButton,
                            autofocus: true,
                            child: const SizedBox(width: 160, height: 50),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(baseOrigin.hasFocus, isTrue);

      setHostState(() => showModal = true);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(TvFocusRuntime.current?.activeScopeKey, 'modal.quality');
      expect(
        TvFocusRuntime.current?.registeredGroupCount,
        greaterThanOrEqualTo(2),
      );
      expect(
        TvFocusRuntime.current?.registeredTargetCount,
        greaterThanOrEqualTo(3),
      );
      expect(modalButton.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(modalButton.hasFocus, isTrue);

      final backgroundRequest = TvFocusRequester()
        ..attachNodeForTest(baseOrigin);
      final blocked = backgroundRequest.requestFocus();
      await tester.pump();
      await tester.pump();
      expect((await blocked).status, TvFocusResultStatus.blocked);

      setHostState(() => showModal = false);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(baseOrigin.hasFocus, isTrue);
      expect(modalButton.hasFocus, isFalse);
    });

    testWidgets('隐藏 Scope 的 BackHandler 不截获活动 Scope 返回', (tester) async {
      var activeHandled = 0;
      var hiddenHandled = 0;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                TvFocusScope(
                  stableKey: 'back.active',
                  child: TvBackHandler(
                    enabled: true,
                    onBack: () => activeHandled++,
                    child: TvFocusable(
                      stableKey: 'back.active.target',
                      autofocus: true,
                      child: const SizedBox(width: 100, height: 50),
                    ),
                  ),
                ),
                TvFocusScope(
                  stableKey: 'back.hidden',
                  active: false,
                  child: TvBackHandler(
                    enabled: true,
                    onBack: () => hiddenHandled++,
                    child: const SizedBox(width: 100, height: 50),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      expect(activeHandled, 1);
      expect(hiddenHandled, 0);
    });

    testWidgets('长按 Select 只触发一次 LongSelect', (tester) async {
      var selectCount = 0;
      var longCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusable(
              stableKey: 'long.select',
              autofocus: true,
              onSelect: () => selectCount++,
              onLongSelect: () => longCount++,
              child: const SizedBox(width: 100, height: 50),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump(const Duration(milliseconds: 550));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pump();

      expect(longCount, 1);
      expect(selectCount, 0);
    });

    testWidgets('Target 显式方向属性优先于默认空间寻焦', (tester) async {
      final origin = FocusNode(debugLabel: 'explicit.origin');
      final normalRight = FocusNode(debugLabel: 'explicit.right');
      final redirected = FocusNode(debugLabel: 'explicit.down.target');
      final redirectRequester = TvFocusRequester();
      addTearDown(origin.dispose);
      addTearDown(normalRight.dispose);
      addTearDown(redirected.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusGroup(
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.stop,
              child: Column(
                children: [
                  Row(
                    children: [
                      TvFocusable(
                        focusNode: origin,
                        autofocus: true,
                        focusProperties: {
                          TraversalDirection.right: TvFocusRedirect.to(
                            redirectRequester,
                          ),
                        },
                        child: const SizedBox(width: 100, height: 50),
                      ),
                      TvFocusable(
                        focusNode: normalRight,
                        child: const SizedBox(width: 100, height: 50),
                      ),
                    ],
                  ),
                  TvFocusable(
                    focusNode: redirected,
                    requester: redirectRequester,
                    child: const SizedBox(width: 100, height: 50),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(redirected.hasFocus, isTrue);
      expect(normalRight.hasFocus, isFalse);
    });

    testWidgets('禁用 Target 被方向寻焦跳过', (tester) async {
      final first = FocusNode(debugLabel: 'disabled.first');
      final disabled = FocusNode(debugLabel: 'disabled.middle');
      final third = FocusNode(debugLabel: 'disabled.third');
      addTearDown(first.dispose);
      addTearDown(disabled.dispose);
      addTearDown(third.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusGroup(
              verticalEdge: TvEdgeBehavior.stop,
              child: Column(
                children: [
                  TvFocusable(
                    focusNode: first,
                    autofocus: true,
                    child: const SizedBox(width: 100, height: 50),
                  ),
                  TvFocusable(
                    focusNode: disabled,
                    enabled: false,
                    child: const SizedBox(width: 100, height: 50),
                  ),
                  TvFocusable(
                    focusNode: third,
                    child: const SizedBox(width: 100, height: 50),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(third.hasFocus, isTrue);
      expect(disabled.hasFocus, isFalse);
    });

    testWidgets('whenAvailable 在挂载窗口耗尽后返回 timeout', (tester) async {
      final requester = TvFocusRequester();
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );
      await tester.pump();

      final request = requester.requestFocus(
        timing: TvFocusRequestTiming.whenAvailable,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final result = await request;

      expect(result.status, TvFocusResultStatus.timeout);
    });

    testWidgets('路由覆盖后背景 Scope 请求 blocked，出栈后恢复宿主焦点', (tester) async {
      final homeRequester = TvFocusRequester();
      final playerRequester = TvFocusRequester();
      final navigatorKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          builder: TvFocusRoot.wrap(),
          home: TvRouteFocusScope(
            stableKey: 'route.home',
            child: Scaffold(
              body: TvFocusable(
                stableKey: 'home.origin',
                requester: homeRequester,
                autofocus: true,
                child: const SizedBox(width: 100, height: 50),
              ),
            ),
          ),
          routes: {
            '/player': (_) => TvRouteFocusScope(
              stableKey: 'route.player',
              child: Scaffold(
                body: TvFocusable(
                  stableKey: 'player.canvas',
                  requester: playerRequester,
                  autofocus: true,
                  child: const SizedBox(width: 100, height: 50),
                ),
              ),
            ),
          },
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(homeRequester.attachedNode?.hasPrimaryFocus, isTrue);

      navigatorKey.currentState!.pushNamed('/player');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump();

      expect(playerRequester.attachedNode?.hasPrimaryFocus, isTrue);
      final blocked = homeRequester.requestFocus();
      await tester.pump();
      await tester.pump();
      expect((await blocked).status, TvFocusResultStatus.blocked);

      navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump();

      expect(TvFocusRuntime.current?.activeScopeKey, 'route.home');
      expect(homeRequester.attachedNode, isNotNull);
      expect(homeRequester.attachedNode?.hasPrimaryFocus, isTrue);
    });

    testWidgets('Group exit.cancel 保持当前焦点', (tester) async {
      final node = FocusNode(debugLabel: 'exit.cancel');
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusGroup(
              directionalExits: const {
                TraversalDirection.down: TvFocusRedirect.cancel(),
              },
              child: TvFocusable(
                focusNode: node,
                autofocus: true,
                child: const SizedBox(width: 100, height: 50),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(node.hasPrimaryFocus, isTrue);
    });

    testWidgets('Group onEnter 可重定向到指定 Target', (tester) async {
      final top = FocusNode(debugLabel: 'enter.top');
      final defaultEntry = FocusNode(debugLabel: 'enter.default');
      final redirected = FocusNode(debugLabel: 'enter.redirected');
      final requester = TvFocusRequester();
      addTearDown(top.dispose);
      addTearDown(defaultEntry.dispose);
      addTearDown(redirected.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusGroup(
              stableKey: 'enter.outer',
              horizontalEdge: TvEdgeBehavior.stop,
              child: Column(
                children: [
                  TvFocusable(
                    focusNode: top,
                    autofocus: true,
                    child: const SizedBox(width: 200, height: 50),
                  ),
                  TvFocusGroup(
                    stableKey: 'enter.inner',
                    onEnter: (_) => TvFocusRedirect.to(requester),
                    child: Column(
                      children: [
                        TvFocusable(
                          focusNode: defaultEntry,
                          child: const SizedBox(width: 200, height: 50),
                        ),
                        TvFocusable(
                          focusNode: redirected,
                          requester: requester,
                          child: const SizedBox(width: 200, height: 50),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(redirected.hasFocus, isTrue);
      expect(defaultEntry.hasFocus, isFalse);
    });

    testWidgets('新焦点请求使旧的 afterFrame 请求返回 coalesced', (tester) async {
      final firstRequester = TvFocusRequester();
      final secondRequester = TvFocusRequester();

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                TvFocusable(
                  stableKey: 'coalesce.first',
                  requester: firstRequester,
                  child: const SizedBox(width: 100, height: 50),
                ),
                TvFocusable(
                  stableKey: 'coalesce.second',
                  requester: secondRequester,
                  child: const SizedBox(width: 100, height: 50),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final first = firstRequester.requestFocus(
        timing: TvFocusRequestTiming.afterFrame,
      );
      final second = secondRequester.requestFocus();
      await tester.pump();
      await tester.pump();

      expect((await first).status, TvFocusResultStatus.coalesced);
      expect((await second).status, TvFocusResultStatus.success);
      expect(secondRequester.attachedNode?.hasPrimaryFocus, isTrue);
    });

    testWidgets('Target 卸载后 Runtime 注册表回到基线', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const Scaffold(
            body: TvFocusable(
              stableKey: 'cleanup.target',
              autofocus: true,
              child: SizedBox(width: 100, height: 50),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(TvFocusRuntime.current?.registeredTargetCount, 1);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(TvFocusRuntime.current?.registeredTargetCount, 0);
    });

    testWidgets('TvFocusable 暴露焦点、按钮和点击语义', (tester) async {
      final semantics = tester.ensureSemantics();
      var selected = 0;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusable(
              stableKey: 'semantics.target',
              semanticLabel: '继续播放',
              autofocus: true,
              onSelect: () => selected++,
              child: const SizedBox(width: 100, height: 50),
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.byType(TvFocusable));
      expect(node.label, '继续播放');
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isFocused, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      tester.semantics.tap(find.semantics.byLabel('继续播放'));
      await tester.pump();
      expect(selected, 1);
      semantics.dispose();
    });

    testWidgets('Runtime 诊断快照包含活动 Scope、Target 与 Group', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusScope(
              stableKey: 'diagnostics.scope',
              child: TvFocusGroup(
                stableKey: 'diagnostics.group',
                child: TvFocusable(
                  stableKey: 'diagnostics.target',
                  autofocus: true,
                  child: const SizedBox(width: 100, height: 50),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final snapshot = TvFocusRuntime.current!.diagnosticsSnapshot;
      expect(snapshot.activeScopeKey, 'diagnostics.scope');
      expect(snapshot.currentTargetKey, 'diagnostics.target');
      expect(snapshot.currentGroupKey, 'diagnostics.group');
      expect(snapshot.registeredTargetCount, 1);
    });

    testWidgets('预测返回结果区分处理器、原生出栈与路由根接管', (tester) async {
      var handled = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvFocusScope(
              stableKey: 'predictive.scope',
              child: TvBackHandler(
                enabled: true,
                onBack: () => handled++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final prediction = TvBackDispatcher.instance.predictBack(
        ownerScopeKey: 'predictive.scope',
        allowNativePopWhenUnhandled: false,
        hasUnhandledBack: true,
      );
      expect(prediction.resolution, TvBackResolution.handledByHandler);
      expect(prediction.willHandle, isTrue);

      final native = TvBackDispatcher.instance.predictBack(
        ownerScopeKey: 'no.handler.scope',
      );
      expect(native.resolution, TvBackResolution.nativePop);

      final root = TvBackDispatcher.instance.predictBack(
        ownerScopeKey: 'no.handler.scope',
        allowNativePopWhenUnhandled: false,
        hasUnhandledBack: true,
      );
      expect(root.resolution, TvBackResolution.routeRoot);
    });
  });
}

extension on TvFocusRequester {
  void attachNodeForTest(FocusNode node) {
    attachNode(node, token: this, stableKey: 'test.external');
  }
}
