import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bili_tv/core/theme/tv_design_system.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/core/utils/back_navigation_debounce.dart';

void main() {
  setUp(() {
    BackNavigationDebounce.reset();
  });

  group('TvOverlaySurface', () {
    testWidgets(
      'deactivates TvFocusScope and TvBackHandler on frame 0 when fading out',
      (tester) async {
        final visibleNotifier = ValueNotifier<bool>(true);
        addTearDown(visibleNotifier.dispose);

        var overlayBackCount = 0;
        var rootBackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const [TvDesignSystem.dark],
            ),
            home: TvFocusRoot(
              child: TvBackRoot(
                allowNativePopWhenUnhandled: false,
                onUnhandledBack: () {
                  rootBackCount++;
                  return true;
                },
                child: Scaffold(
                  body: Stack(
                    children: [
                      const TvFocusable(
                        stableKey: 'bg.btn',
                        autofocus: true,
                        child: Text('Bg'),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: visibleNotifier,
                        builder: (_, visible, _) => TvOverlaySurface(
                          visible: visible,
                          scopeKey: 'test.overlay.surface',
                          duration: const Duration(milliseconds: 240),
                          onBack: () {
                            overlayBackCount++;
                            visibleNotifier.value = false;
                          },
                          child: const TvFocusable(
                            stableKey: 'overlay.btn',
                            autofocus: true,
                            child: Text('Overlay Content'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 浮层可见时 Back 由浮层消费
        expect(
          TvFocusRuntime.current?.isScopeActive('test.overlay.surface'),
          isTrue,
        );
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(overlayBackCount, 1);
        expect(rootBackCount, 0);

        // 仅推进 20ms（仍处于 240ms 退场淡出动画中途）：
        // 焦点域必须已立刻失活，且再次按 Back 必须直接落到底层 Root，不得被退场中的浮层吞掉。
        await tester.pump(const Duration(milliseconds: 20));
        expect(
          TvFocusRuntime.current?.isScopeActive('test.overlay.surface'),
          isFalse,
        );
        TvBackDispatcher.instance.resetDebounceForTest();
        BackNavigationDebounce.reset();
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(overlayBackCount, 1);
        expect(rootBackCount, 1);
      },
    );
  });

  group('TvPassiveOverlay', () {
    testWidgets('ignores pointer hits and excludes focus even when invisible', (
      tester,
    ) async {
      var underlyingTapped = false;
      final overlayFocusNode = FocusNode(debugLabel: 'PassiveOverlayFocus');
      addTearDown(overlayFocusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: const [TvDesignSystem.dark],
          ),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: () => underlyingTapped = true,
                    child: const SizedBox(
                      width: 200,
                      height: 80,
                      child: Text('Underlying Button'),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: TvPassiveOverlay(
                    visible: false,
                    child: Focus(
                      focusNode: overlayFocusNode,
                      autofocus: true,
                      child: const ColoredBox(color: Colors.black54),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(overlayFocusNode.hasFocus, isFalse);
      await tester.tap(find.text('Underlying Button'));
      await tester.pump();
      expect(underlyingTapped, isTrue);
    });
  });

  group('TvKeyScope', () {
    testWidgets('ignores system volume keys and covered routes', (
      tester,
    ) async {
      final receivedKeys = <LogicalKeyboardKey>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: const [TvDesignSystem.dark],
          ),
          home: Builder(
            builder: (context) => TvKeyScope(
              onKeyEvent: (event) {
                if (event is KeyDownEvent) {
                  receivedKeys.add(event.logicalKey);
                  return true;
                }
                return false;
              },
              child: Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        TvModalOverlayRoute<void>(
                          scopeKey: 'test.keyscope.modal',
                          builder: (_) => const Center(child: Text('Modal')),
                        ),
                      );
                    },
                    child: const Text('Open Modal'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 系统音量键默认放行不拦截
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeMute);
      expect(receivedKeys, isEmpty);

      // 栈顶活跃时正常接收普通按键
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      expect(receivedKeys, [LogicalKeyboardKey.contextMenu]);

      // 打开模态路由后，被覆盖页面的 TvKeyScope 自动屏蔽按键
      await tester.tap(find.text('Open Modal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      receivedKeys.clear();

      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      expect(receivedKeys, isEmpty);
    });
  });

  group('TvOverscanClip & TvDesignSystem overscan tokens', () {
    test('design tokens provide expected defaults, copyWith, and lerp', () {
      expect(TvDesignSystem.dark.focusOverscanHorizontal, 48.0);
      expect(TvDesignSystem.dark.focusOverscanVertical, 24.0);
      expect(TvDesignSystem.light.focusOverscanHorizontal, 48.0);
      expect(TvDesignSystem.light.focusOverscanVertical, 24.0);

      final custom = TvDesignSystem.dark.copyWith(
        focusOverscanHorizontal: 64.0,
        focusOverscanVertical: 32.0,
      );
      final mid = TvDesignSystem.dark.lerp(custom, 0.5);
      expect(mid.focusOverscanHorizontal, 56.0);
      expect(mid.focusOverscanVertical, 28.0);
    });

    test('TvOverscanRectClipper expands symmetrically horizontally and downward', () {
      const clipper = TvOverscanRectClipper(
        horizontalOverscan: 48.0,
        topOverscan: 4.0,
        bottomOverscan: 24.0,
      );
      final rect = clipper.getClip(const Size(300, 100));
      expect(rect, const Rect.fromLTRB(-48.0, -4.0, 348.0, 124.0));
      expect(
        clipper.shouldReclip(
          const TvOverscanRectClipper(
            horizontalOverscan: 48.0,
            topOverscan: 4.0,
            bottomOverscan: 24.0,
          ),
        ),
        isFalse,
      );
      expect(
        clipper.shouldReclip(
          const TvOverscanRectClipper(
            horizontalOverscan: 20.0,
            topOverscan: 4.0,
            bottomOverscan: 24.0,
          ),
        ),
        isTrue,
      );
    });
  });

  group('TvRightOptionList / TvRightSheetStack / TvRightInfoCard / TvQrDialog', () {
    test('TvRightOptionList.resolveEntryIndex picks single unique autofocus target', () {
      void noop() {}
      expect(TvRightOptionList.resolveEntryIndex(const []), -1);
      expect(
        TvRightOptionList.resolveEntryIndex([
          TvRightOptionItem(stableKey: 'a', label: 'A', onSelect: noop),
          TvRightOptionItem(
            stableKey: 'b',
            label: 'B',
            selected: true,
            onSelect: noop,
          ),
          TvRightOptionItem(
            stableKey: 'c',
            label: 'C',
            selected: true,
            onSelect: noop,
          ),
        ]),
        1,
      );
      expect(
        TvRightOptionList.resolveEntryIndex([
          TvRightOptionItem(stableKey: 'a', label: 'A', onSelect: noop),
          TvRightOptionItem(
            stableKey: 'b',
            label: 'B',
            selected: true,
            onSelect: noop,
          ),
          TvRightOptionItem(
            stableKey: 'c',
            label: 'C',
            autofocus: true,
            onSelect: noop,
          ),
        ]),
        2,
      );
      expect(
        TvRightOptionList.resolveEntryIndex([
          TvRightOptionItem(stableKey: 'a', label: 'A', onSelect: noop),
          TvRightOptionItem(stableKey: 'b', label: 'B', onSelect: noop),
        ]),
        0,
      );
    });

    testWidgets(
      'TvRightSheetStack navigates L1 -> L2 and pops Back L2 -> L1 -> close',
      (tester) async {
        var closeCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const [TvDesignSystem.dark],
            ),
            home: TvFocusRoot(
              child: TvBackRoot(
                allowNativePopWhenUnhandled: false,
                child: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: TvButton(
                        stableKey: 'open.stack',
                        autofocus: true,
                        onClick: () {
                          late final TvModalOverlayRoute<void> route;
                          route = TvRightSheetStack.buildRoute<String>(
                            scopeKey: 'test.sheet',
                            rootScopeKey: 'test.sheet.l1',
                            subPageScopeKey: (sub) => 'test.sheet.l2.$sub',
                            onClose: () {
                              closeCount++;
                              if (route.isActive) route.navigator?.pop();
                            },
                            rootBuilder: (_, entryFocusNode, pushSubPage) =>
                                TvRightOptionList(
                                  groupKey: 'test.sheet.l1.list',
                                  entryFocusNode: entryFocusNode,
                                  items: [
                                    TvRightOptionItem(
                                      stableKey: 'l1.open',
                                      label: '进入二级',
                                      trailingIcon: Icons.chevron_right_rounded,
                                      onSelect: () => pushSubPage('detail'),
                                    ),
                                  ],
                                ),
                            subPageBuilder: (_, sub, entryFocusNode, popSub) =>
                                TvRightOptionList(
                                  groupKey: 'test.sheet.l2.list',
                                  entryFocusNode: entryFocusNode,
                                  items: [
                                    TvRightOptionItem(
                                      stableKey: 'l2.item',
                                      label: '二级项:$sub',
                                      selected: true,
                                      onSelect: popSub,
                                    ),
                                  ],
                                ),
                          );
                          Navigator.of(context).push(route);
                        },
                        child: const Text('打开右侧栈'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('进入二级'), findsOneWidget);

        // 进入 L2
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('二级项:detail'), findsOneWidget);

        // 第 1 次 Back：仅退出 L2 回到 L1，不关闭整个右侧栈
        BackNavigationDebounce.reset();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(closeCount, 0);
        expect(find.text('进入二级'), findsOneWidget);

        // 第 2 次 Back：关闭右侧栈
        BackNavigationDebounce.reset();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(closeCount, 1);
      },
    );

    testWidgets(
      'TvRightInfoCard renders metadata/body and closes via Back or OK',
      (tester) async {
        var closed = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const [TvDesignSystem.dark],
            ),
            home: TvFocusRoot(
              child: Scaffold(
                body: TvRightInfoCard(
                  groupKey: 'test.info.card',
                  title: '测试标题',
                  metadataLines: const ['UP主：测试UP', 'BV号：BV123'],
                  body: '这是一段简介',
                  closeStableKey: 'test.info.close',
                  closeLabel: '关闭详情',
                  onClose: () => closed = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('测试标题'), findsOneWidget);
        expect(find.text('UP主：测试UP'), findsOneWidget);
        expect(find.text('BV号：BV123'), findsOneWidget);
        expect(find.text('这是一段简介'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(closed, isTrue);
      },
    );

    testWidgets('TvQrDialog opens in modal route and closes on Back', (
      tester,
    ) async {
      var closed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: const [TvDesignSystem.dark],
          ),
          home: TvFocusRoot(
            child: TvBackRoot(
              allowNativePopWhenUnhandled: false,
              child: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: TvButton(
                      stableKey: 'open.qr',
                      autofocus: true,
                      onClick: () {
                        late final TvModalOverlayRoute<void> route;
                        route = TvQrDialog.buildRoute(
                          scopeKey: 'test.qr',
                          title: '扫码测试',
                          qrData: 'https://www.bilibili.com',
                          subtitle: '示例标题',
                          onClose: () {
                            closed = true;
                            if (route.isActive) route.navigator?.pop();
                          },
                        );
                        Navigator.of(context).push(route);
                      },
                      child: const Text('打开二维码'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('扫码测试'), findsOneWidget);
      expect(find.text('示例标题'), findsOneWidget);

      BackNavigationDebounce.reset();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(closed, isTrue);
    });
  });

  group('TvSplitFocusLayout', () {
    testWidgets('renders fixed leftWidth layout and flex layout', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TvSplitFocusLayout(
              leftWidth: 200,
              gap: 16,
              left: Text('Left Fixed'),
              right: Text('Right Fluid'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Left Fixed'), findsOneWidget);
      expect(find.text('Right Fluid'), findsOneWidget);

      var fallbackCalled = false;
      final handled = TvSplitFocusLayout.handoffToGroup(
        'non.existent.group',
        direction: TraversalDirection.right,
        fallback: () => fallbackCalled = true,
      );
      expect(handled, isTrue);
      expect(fallbackCalled, isTrue);
    });
  });
}
