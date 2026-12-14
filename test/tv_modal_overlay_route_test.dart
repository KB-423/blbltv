import 'package:bili_tv/core/danmaku/danmaku_settings_provider.dart';
import 'package:bili_tv/core/theme/tv_theme.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/models/video/play_url_model.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_control_overlay.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_right_option_stack.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ExternalHardwareProbe extends StatefulWidget {
  final VoidCallback onExternalMenuConsumed;
  final Widget child;

  const _ExternalHardwareProbe({
    required this.onExternalMenuConsumed,
    required this.child,
  });

  @override
  State<_ExternalHardwareProbe> createState() => _ExternalHardwareProbeState();
}

class _ExternalHardwareProbeState extends State<_ExternalHardwareProbe> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      widget.onExternalMenuConsumed();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TvUgcPlayerData sampleData({bool isPlaying = false}) {
    return TvUgcPlayerData(
      bvid: 'BV1MODAL0001',
      cid: 1001,
      title: '透明模态路由隔离测试视频',
      author: '测试UP',
      onlineCount: '1234人在看',
      isPlaying: isPlaying,
      position: const Duration(seconds: 15),
      duration: const Duration(minutes: 5),
      currentQn: 80,
      qualities: const [
        VideoQualityItem(qn: 80, desc: '1080P 高清'),
        VideoQualityItem(qn: 64, desc: '720P 高清'),
      ],
      cdnLines: const [
        TvUgcCdnLine(label: '主线路', url: 'https://cdn1.example.com'),
        TvUgcCdnLine(label: '备用线路', url: 'https://cdn2.example.com'),
      ],
    );
  }

  TvUgcPlayerActions sampleActions({
    required ValueChanged<int> onSeek,
  }) {
    return TvUgcPlayerActions(
      onPlay: () {},
      onPause: () {},
      onSeekTo: (_) {},
      onSeekBySeconds: onSeek,
      onSelectQuality: (_) {},
      onSelectSpeed: (_) {},
      onSelectPlayMode: (_) {},
      onSelectVideo: (_) {},
    );
  }

  Widget wrapHost({
    required Widget child,
  }) {
    return ProviderScope(
      overrides: [
        danmakuSettingsProvider.overrideWith(DanmakuSettingsNotifier.new),
      ],
      child: MaterialApp(
        theme: TvTheme.darkTheme,
        builder: (context, appChild) => TvFocusRoot(
          child: TvBackRoot(
            allowNativePopWhenUnhandled: false,
            child: appChild ?? const SizedBox.shrink(),
          ),
        ),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets(
    'Right sheet runs as isolated ModalRoute: blocks external keys, pops L2->L1->trigger, and Menu closes internally',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var externalMenuHits = 0;
      var seekCalls = 0;

      await tester.pumpWidget(
        wrapHost(
          child: _ExternalHardwareProbe(
            onExternalMenuConsumed: () => externalMenuHits++,
            child: TvUgcPlayer(
              data: sampleData(isPlaying: false),
              actions: sampleActions(onSeek: (_) => seekCalls++),
              renderVideoViewport: false,
              initialShowControls: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      // 移动到「设置」并打开右侧路由
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 120));
      for (var i = 0; i < 6; i++) {
        if (TvFocusRuntime.current?.currentTargetKey == 'ugc.fn.settings') {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.fn.settings');

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byType(TvUgcRightOptionStack), findsOneWidget);
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.set.playmode');

      // 在右侧路由中按左/右键，不能触发底层 seek 或逃逸焦点
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 80));
      expect(seekCalls, 0);
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.set.playmode');

      // 移动到「弹幕设置」并进入二级子路由 L2
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        TvFocusRuntime.current?.currentTargetKey,
        'ugc.set.danmaku',
        reason:
            'active=${TvFocusRuntime.current?.activeScopeKey} mem=${TvFocusRuntime.current?.memorySnapshot}',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.textContaining('弹幕开关'), findsOneWidget);
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.dm.toggle');

      // 按返回：从 L2 精准退回 L1 的「弹幕设置」
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.textContaining('播放方式'), findsOneWidget);
      expect(
        TvFocusRuntime.current?.currentTargetKey,
        'ugc.set.danmaku',
        reason:
            'active=${TvFocusRuntime.current?.activeScopeKey} mem=${TvFocusRuntime.current?.memorySnapshot}',
      );

      // 再次进入 L2，按菜单键：由路由内部直接关闭右侧内容，绝不触发外部菜单监听
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.dm.toggle');

      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(externalMenuHits, 0);
      expect(find.byType(TvUgcRightOptionStack), findsNothing);
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);
    },
  );

  testWidgets(
    'Share QR dialog opens via TvModalOverlayRoute and closes cleanly on Menu without external leak',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var externalMenuHits = 0;

      await tester.pumpWidget(
        wrapHost(
          child: _ExternalHardwareProbe(
            onExternalMenuConsumed: () => externalMenuHits++,
            child: TvUgcPlayer(
              data: sampleData(isPlaying: false),
              actions: sampleActions(onSeek: (_) {}),
              renderVideoViewport: false,
              initialShowControls: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      // 上移到互动行，移动到「转发」
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 120));
      for (var i = 0; i < 8; i++) {
        if (TvFocusRuntime.current?.currentTargetKey == 'ugc.act.share') {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.act.share');

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byType(TvUgcShareQrDialog), findsOneWidget);
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.share.close');

      // 菜单键由扫码弹窗路由内部消费并关闭
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(externalMenuHits, 0);
      expect(find.byType(TvUgcShareQrDialog), findsNothing);
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);
    },
  );
}
