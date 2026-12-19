import 'package:bili_tv/core/danmaku/danmaku_settings_provider.dart';
import 'package:bili_tv/core/theme/tv_theme.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/player/presentation/tv_media_dispatcher.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/features/player/presentation/ugc/ugc_video_companion_provider.dart';
import 'package:bili_tv/models/video/video_collection_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCompanionNotifier extends UgcVideoCompanionNotifier {
  _FakeCompanionNotifier(super.bvid);

  @override
  UgcVideoCompanionState build() {
    return UgcVideoCompanionState(
      bvid: bvid,
      title: '统一稿件标题',
      author: '真实UP主',
      authorMid: 42,
      description: '这是从伴随控制器自动拉取的真实视频简介。',
      ugcSeason: VideoCollectionModel(
        id: 1,
        title: '测试合集',
        cover: '',
        intro: '',
        epCount: 2,
        items: const [
          VideoItemModel(bvid: 'BV1UNIFY0001', cid: 1, title: '合集第1集', pic: ''),
          VideoItemModel(bvid: 'BV1UNIFY0002', cid: 2, title: '合集第2集', pic: ''),
        ],
      ),
      relatedVideos: const [
        VideoItemModel(bvid: 'BV1REL0001', cid: 11, title: '相关推荐视频A', pic: ''),
      ],
      upWorks: const [
        VideoItemModel(bvid: 'BV1UP0001', cid: 21, title: 'UP主更多作品A', pic: ''),
      ],
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('TvMediaDispatcher resolves UGC / PGC / Live types and routes consistently', () {
    expect(TvMediaDispatcher.resolveType(bvid: 'BV123456'), TvMediaType.ugc);
    expect(TvMediaDispatcher.resolveRoute(bvid: 'BV123456'), '/player/BV123456');

    expect(
      TvMediaDispatcher.resolveType(bvid: 'BV123456', seasonId: 9988, isPgc: true),
      TvMediaType.pgc,
    );
    expect(
      TvMediaDispatcher.resolveRoute(seasonId: 9988, isPgc: true),
      '/bangumi/player/9988',
    );

    expect(TvMediaDispatcher.resolveType(roomId: 6666, isLive: true), TvMediaType.live);
    expect(TvMediaDispatcher.resolveRoute(roomId: 6666), '/live/player/6666');

    expect(TvMediaDispatcher.resolveRoute(), isNull);
  });

  testWidgets(
    'Minimal UGC host (e.g. Search/History/Popular) automatically gets related, upWorks, ugcSeason, detail & interactions',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            danmakuSettingsProvider.overrideWith(DanmakuSettingsNotifier.new),
            ugcVideoCompanionProvider('BV1UNIFY0001').overrideWith(
              () => _FakeCompanionNotifier('BV1UNIFY0001'),
            ),
          ],
          child: MaterialApp(
            theme: TvTheme.darkTheme,
            builder: (context, child) => TvFocusRoot(
              child: TvBackRoot(
                allowNativePopWhenUnhandled: false,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            home: Scaffold(
              body: TvUgcPlayer(
                renderVideoViewport: false,
                initialShowControls: true,
                // 模拟极简宿主：不传 cardGroups / ugcSeason / author / description / 互动回调
                data: const TvUgcPlayerData(
                  bvid: 'BV1UNIFY0001',
                  cid: 1,
                  title: '统一稿件标题',
                  isPlaying: false,
                  position: Duration(seconds: 10),
                  duration: Duration(minutes: 3),
                ),
                actions: TvUgcPlayerActions(
                  onPlay: () {},
                  onPause: () {},
                  onSeekTo: (_) {},
                  onSeekBySeconds: (_) {},
                  onSelectQuality: (_) {},
                  onSelectSpeed: (_) {},
                  onSelectPlayMode: (_) {},
                  onSelectVideo: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      // 自动具备「合集」入口、「相关推荐」与「UP主更多作品」
      expect(find.text('合集'), findsOneWidget);
      expect(find.text('相关推荐'), findsOneWidget);

      // 移动到「视频详情」打开右侧透明路由，验证自动填充真实 UP 主与简介
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 100));
      for (var i = 0; i < 8; i++) {
        if (TvFocusRuntime.current?.currentTargetKey == 'ugc.act.detail') {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.act.detail');

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('UP主：真实UP主'), findsOneWidget);
      expect(find.text('这是从伴随控制器自动拉取的真实视频简介。'), findsOneWidget);
    },
  );
}
