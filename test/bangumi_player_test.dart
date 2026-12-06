import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/models/video/play_url_model.dart';
import 'package:bili_tv/features/bangumi/data/models/bangumi_episode_model.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_provider.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_state.dart';
import 'package:bili_tv/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart';

class _FakeBangumiPlayerNotifier extends BangumiPlayerNotifier {
  int changedEpIndex = -1;
  int changedQn = 0;
  bool audioStopped = false;

  _FakeBangumiPlayerNotifier(super.seasonId);

  @override
  BangumiPlayerState build() {
    return const BangumiPlayerState(
      seasonId: 1001,
      seasonTitle: '葬送的芙莉莲',
      currentEpIndex: 0,
      isLoading: false,
      isPlaying: true,
      showControls: true,
      duration: Duration(minutes: 24),
      position: Duration(minutes: 3),
      currentQn: 80,
      qualities: [
        VideoQualityItem(qn: 80, desc: '1080P 高清'),
        VideoQualityItem(qn: 64, desc: '720P 高清'),
      ],
      episodes: [
        BangumiEpisodeModel(
          id: 1,
          bvid: 'BVep1',
          cid: 1001,
          title: '第1话',
          longTitle: '冒险的终点',
          duration: 1440,
        ),
        BangumiEpisodeModel(
          id: 2,
          bvid: 'BVep2',
          cid: 1002,
          title: '第2话',
          longTitle: '这不是真正的魔法',
          duration: 1440,
        ),
      ],
    );
  }

  @override
  void pauseAndStopAudio() {
    audioStopped = true;
  }

  @override
  void openEpisodeDrawer() {
    state = state.copyWith(showEpisodeDrawer: true, showControls: true);
  }

  @override
  void closeEpisodeDrawer() {
    state = state.copyWith(showEpisodeDrawer: false);
  }

  @override
  void openQualityPanel() {
    state = state.copyWith(showQualityPanel: true, showControls: true);
  }

  @override
  void closeQualityPanel() {
    state = state.copyWith(showQualityPanel: false);
  }

  @override
  Future<void> changeEpisode(int index) async {
    changedEpIndex = index;
    state = state.copyWith(currentEpIndex: index, showEpisodeDrawer: false);
  }

  @override
  Future<void> changeQuality(int targetQn) async {
    changedQn = targetQn;
    state = state.copyWith(currentQn: targetQn, showQualityPanel: false);
  }
}

void main() {
  testWidgets(
    'TvBangumiPlayerScreen renders episodes, drawer and quality panel',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      final fakeNotifier = _FakeBangumiPlayerNotifier(1001);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            bangumiPlayerProvider(1001).overrideWith(() => fakeNotifier),
          ],
          child: MaterialApp(
            builder: (context, child) =>
                TvFocusRoot.wrap()(context, child ?? const SizedBox.shrink()),
            home: const TvBangumiPlayerScreen(seasonId: 1001),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        Colors.transparent,
      );

      // 验证标题与当前话数渲染（统一由 TvPgcPlayer 呈现）
      expect(find.textContaining('葬送的芙莉莲'), findsWidgets);
      expect(find.textContaining('第1话'), findsWidgets);

      // 打开右侧选集选项栈并点击第2话
      await tester.tap(find.text('合集'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.textContaining('第2话'), findsWidgets);

      await tester.tap(find.textContaining('第2话').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(fakeNotifier.changedEpIndex, 1);

      // 选集切完后会保留右侧栈或自动返回控制浮层；直接打开画质选项栈
      if (find.text('1080P 高清').evaluate().isEmpty) {
        TvBackDispatcher.instance.handleTopBack();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 280));
      }
      await tester.tap(find.text('1080P 高清'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.text('720P 高清'), findsOneWidget);

      await tester.tap(find.text('720P 高清'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(fakeNotifier.changedQn, 64);

      // 验证 StorageService 番剧集数与进度记忆
      await storageService.saveBangumiProgress(1001, epId: 2, seconds: 185);
      final saved = storageService.getBangumiProgress(1001);
      expect(saved, isNotNull);
      expect(saved!.$1, 2);
      expect(saved.$2, 185);
    },
  );
}
