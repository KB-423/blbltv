import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_state.dart';
import 'package:bili_tv/features/live/presentation/providers/live_player_state.dart';
import 'package:bili_tv/features/player/presentation/live/tv_live_player.dart';
import 'package:bili_tv/features/player/presentation/providers/player_state.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_control_overlay.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/models/video/play_url_model.dart';

void main() {
  test('All player states default showControls to false (pure playback on open)', () {
    expect(const PlayerState().showControls, isFalse);
    expect(const BangumiPlayerState().showControls, isFalse);
    expect(const LivePlayerState(roomId: 1).showControls, isFalse);
  });

  testWidgets(
    'TvUgcPlayer starts hidden, starts auto-hide when playback begins, and resets timer on focus navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final isPlaying = ValueNotifier<bool>(false);
      addTearDown(isPlaying.dispose);

      TvUgcPlayerActions makeActions() => TvUgcPlayerActions(
        onPlay: () => isPlaying.value = true,
        onPause: () => isPlaying.value = false,
        onSeekTo: (_) {},
        onSeekBySeconds: (_) {},
        onSelectQuality: (_) {},
        onSelectSpeed: (_) {},
        onSelectPlayMode: (_) {},
        onSelectVideo: (_) {},
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [storageServiceProvider.overrideWithValue(StorageService(prefs))],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: isPlaying,
                builder: (context, playing, _) {
                  return TvUgcPlayer(
                    renderVideoViewport: false,
                    autoLoadCompanion: false,
                    data: TvUgcPlayerData(
                      bvid: 'BVlifecycle1',
                      cid: 101,
                      title: '生命周期测试稿件',
                      isPlaying: playing,
                      isLoading: !playing,
                      position: const Duration(seconds: 30),
                      duration: const Duration(minutes: 5),
                      currentQn: 80,
                      qualities: const [VideoQualityItem(qn: 80, desc: '1080P 高清')],
                    ),
                    actions: makeActions(),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 1. 默认打开不显示浮层
      expect(find.byType(TvUgcControlOverlay), findsNothing);

      // 2. 在加载期（isPlaying=false）按菜单键呼出浮层
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);

      // 3. 播放开始（isPlaying: false -> true），应自动启动 5 秒隐藏定时器
      isPlaying.value = true;
      await tester.pump();

      // 4. 在浮层中持续移动焦点（每 3 秒操作一次，总计 9 秒 > 5 秒），绝不可中途自动隐藏
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 3));
        expect(find.byType(TvUgcControlOverlay), findsOneWidget);
        final key = i.isEven ? LogicalKeyboardKey.arrowDown : LogicalKeyboardKey.arrowUp;
        await tester.sendKeyDownEvent(key);
        await tester.sendKeyUpEvent(key);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);

      // 5. 停止操作 5 秒后，浮层自动关闭并归还焦点给画布
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(TvUgcControlOverlay), findsNothing);
    },
  );

  testWidgets(
    'TvLivePlayer starts hidden, resets auto-hide on focus movement, and auto-hides after 5s idle',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvLivePlayer(
              roomId: 999,
              title: '直播浮层生命周期测试',
              uname: '测试主播',
              onlineCount: '1.2万',
              isPlaying: true,
              isLoading: false,
              isBuffering: false,
              renderVideoViewport: false,
              onTogglePlay: () {},
              onRefreshStream: () {},
              onToggleDebugOverlay: () {},
              onRetry: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      // 默认隐藏
      expect(find.text('直播浮层生命周期测试'), findsNothing);

      // 菜单键呼出
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('直播浮层生命周期测试'), findsOneWidget);

      // 3 秒后左右移动焦点续期，再过 3 秒（总计 6 秒 > 5 秒）仍保持可见
      await tester.pump(const Duration(seconds: 3));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('直播浮层生命周期测试'), findsOneWidget);

      // 再无操作满 5 秒后自动隐藏
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('直播浮层生命周期测试'), findsNothing);
    },
  );
}
