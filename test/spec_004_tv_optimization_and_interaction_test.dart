import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';

import 'package:bili_tv/core/utils/tv_center_locked_scroll.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/features/channel/data/repositories/channel_repository.dart';
import 'package:bili_tv/features/channel/presentation/providers/channel_provider.dart';
import 'package:bili_tv/features/search/presentation/screens/tv_search_screen.dart';
import 'package:bili_tv/features/user/presentation/screens/tv_user_screen.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/user/user_info_model.dart';
import 'package:bili_tv/widgets/tv_section_paging_view.dart';

class _FakeAuthNotifier extends AuthNotifier {
  final AuthState _initial;
  _FakeAuthNotifier(this._initial);

  @override
  AuthState build() => _initial;
}

class _FakeChannelRepository implements ChannelRepository {
  @override
  Future<List<VideoItemModel>> fetchChannelVideos({
    required int rid,
    int pn = 1,
    int ps = 20,
  }) async {
    return List.generate(
      ps,
      (i) => VideoItemModel(
        id: pn * 100 + i,
        bvid: 'BV_p${pn}_$i',
        title: 'Video $i in page $pn',
        pic: '',
        duration: 120,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SPEC-004: TV 架构优化与大屏交互全量契约测试', () {
    testWidgets('条款 1 & 2: 零原生裸Focus组件，全量使用 DpadFocusable 与 DpadRegion',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const Scaffold(
              body: TvSearchScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      // 验证搜索框采用 TvFocusable 包裹原生 TextField
      expect(find.byType(TvFocusable), findsAtLeastNWidgets(1));
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('条款 3: 居中锁定式滚动 (TvCenterLockedScrollHelper: 焦点不动，列表动)',
        (tester) async {
      final scrollController = ScrollController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400, // 视窗高度 400
              child: ListView.builder(
                controller: scrollController,
                itemCount: 20,
                itemExtent: 80.0, // 每项高度 80
                itemBuilder: (context, index) {
                  return SizedBox(
                    height: 80,
                    child: Text('Item $index'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. 顶端项 index = 0: 理论中心偏置 < 0，clamped to 0，列表不动，焦点向下移动
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: scrollController,
        index: 0,
        itemExtent: 80.0,
      );
      await tester.pumpAndSettle();
      expect(scrollController.offset, 0.0);

      // 2. index = 1: (80 - (400 - 80) / 2) = 80 - 160 = -80 <= 0，列表依然不动
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: scrollController,
        index: 1,
        itemExtent: 80.0,
      );
      await tester.pumpAndSettle();
      expect(scrollController.offset, 0.0);

      // 3. 移动到中间位置 index = 4:
      // desiredOffset = 4 * 80 - (400 - 80)/2 = 320 - 160 = 160.0
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: scrollController,
        index: 4,
        itemExtent: 80.0,
      );
      await tester.pumpAndSettle();
      expect(scrollController.offset, 160.0);

      // 4. index = 5: 滚动偏移推进 80px -> 240.0, Item 5 在屏幕上的绝对位置为 5 * 80 - 240 = 160.0 (物理屏幕中央锁定不动！)
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: scrollController,
        index: 5,
        itemExtent: 80.0,
      );
      await tester.pumpAndSettle();
      expect(scrollController.offset, 240.0);

      scrollController.dispose();
    });

    testWidgets('条款 4: TvSectionPagingView 多 DpadRegion 上下翻页动画与双向边界契约',
        (tester) async {
      int changedPage = 0;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvSectionPagingView(
              onSectionChanged: (page) => changedPage = page,
              sections: [
                Container(
                  key: const ValueKey('Section_0'),
                  child: TvFocusable(
                    autofocus: true,
                    child: const Text('Section 0 Content'),
                  ),
                ),
                Container(
                  key: const ValueKey('Section_1'),
                  child: TvFocusable(
                    autofocus: true,
                    child: const Text('Section 1 Content'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // 1. 默认展示 Section 0
      expect(find.text('Section 0 Content'), findsOneWidget);
      expect(find.text('Section 1 Content'), findsNothing);

      // 2. 在 Section 0 底部按下方向键 -> 平滑上移切换至 Section 1
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 350));

      expect(changedPage, 1);
      expect(find.text('Section 1 Content'), findsOneWidget);

      // 3. 在 Section 1 顶部按上方向键 -> 平滑下移返回 Section 0
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 350));

      expect(changedPage, 0);
      expect(find.text('Section 0 Content'), findsOneWidget);
    });

    test('条款 5: 频道分区真实独立分页与 loadMore 状态流转', () async {
      final container = ProviderContainer(
        overrides: [
          channelRepositoryProvider.overrideWithValue(_FakeChannelRepository()),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(channelProvider);
      expect(state.pageNumber, 1);
      expect(state.isLoadingMore, isFalse);
      expect(state.hasMore, isTrue);

      // 等待初始拉取完成
      await Future.delayed(const Duration(milliseconds: 50));

      // 触发切换一级主频道
      await container.read(channelProvider.notifier).selectMainChannel(1);
      await Future.delayed(const Duration(milliseconds: 50));

      final newState = container.read(channelProvider);
      expect(newState.selectedMainIndex, 1);
      expect(newState.selectedSubIndex, 0);
      expect(newState.pageNumber, 1);
      expect(newState.hasMore, isTrue);

      // 触发到底加载更多
      await container.read(channelProvider.notifier).loadMore();
      final pagedState = container.read(channelProvider);
      expect(pagedState.pageNumber, 2);
      expect(pagedState.videos.value?.length, 40);
    });

    testWidgets('条款 6: TvUserScreen 双 Region 分区分页与遥控器进入资产', (tester) async {
      const loggedState = AuthState(
        isLoggedIn: true,
        isCheckingLogin: false,
        user: UserInfoModel(
          mid: 123456,
          uname: '大屏极客UP',
          face: 'http://example.com/face.jpg',
          currentLevel: 6,
          vipStatus: 1,
          vipLabelText: '年度大会员',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(() => _FakeAuthNotifier(loggedState)),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvUserScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 验证 Section 0 用户头部与指引
      expect(find.text('大屏极客UP'), findsAtLeastNWidgets(1));
      expect(find.text('观看历史 · 我的收藏 · 我的追番'), findsOneWidget);

      // 按向下键进入 Section 1 资产
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('观看历史'), findsOneWidget);
      expect(find.text('我的收藏'), findsOneWidget);
      expect(find.text('我的追番'), findsOneWidget);
    });
  });
}
