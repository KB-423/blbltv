import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/dynamics/data/models/dynamic_comment_model.dart';
import 'package:bili_tv/features/dynamics/data/models/dynamic_feed_model.dart';
import 'package:bili_tv/features/dynamics/presentation/providers/dynamic_detail_provider.dart';
import 'package:bili_tv/features/dynamics/presentation/screens/tv_dynamic_detail_screen.dart';

class _FakeDynamicDetailNotifier extends DynamicDetailNotifier {
  DynamicCommentSort? lastSortedTo;

  _FakeDynamicDetailNotifier(super.dynamicId);

  @override
  DynamicDetailState build() => const DynamicDetailState();

  @override
  Future<void> initialize(DynamicFeedItem? initialItem) async {
    state = DynamicDetailState(
      item: initialItem,
      sort: DynamicCommentSort.hot,
      totalComments: 12,
      isEnd: true,
      comments: const [
        DynamicCommentItem(
          rpid: 'c1',
          uname: '热评网友',
          message: '这张构图真棒！',
          likeCount: 520,
          replyCount: 5,
          isTop: true,
          subReplies: [
            DynamicCommentItem(rpid: 's1', uname: '回复甲', message: '确实绝了'),
            DynamicCommentItem(rpid: 's2', uname: '回复乙', message: '求原图'),
          ],
        ),
      ],
    );
  }

  @override
  Future<void> switchSort(DynamicCommentSort sort) async {
    lastSortedTo = sort;
    state = state.copyWith(
      sort: sort,
      comments: [
        DynamicCommentItem(
          rpid: 'latest-1',
          uname: '最新网友',
          message: sort == DynamicCommentSort.latest ? '刚刚路过' : '这张构图真棒！',
          likeCount: 2,
        ),
      ],
    );
  }
}

void main() {
  testWidgets(
    'TvDynamicDetailScreen renders full text, gallery, read-only comments, sort toggle, and lightbox navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const sampleItem = DynamicFeedItem(
        id: 'dyn-detail-1',
        type: 'DYNAMIC_TYPE_DRAW',
        kind: DynamicCardKind.image,
        author: DynamicAuthor(mid: 77, name: '摄影师UP', pubTime: '1 小时前'),
        topic: '风景摄影',
        description: '周末去海边拍的一组照片，完整正文在这里展示不截断。',
        commentIdStr: '888999',
        commentType: 11,
        likeCount: 1200,
        forwardCount: 80,
        commentCount: 12,
        images: [
          DynamicImage(url: 'https://example.com/1.jpg'),
          DynamicImage(url: 'https://example.com/2.jpg'),
          DynamicImage(url: 'https://example.com/3.jpg'),
        ],
      );

      final fakeNotifier = _FakeDynamicDetailNotifier('dyn-detail-1');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dynamicDetailProvider('dyn-detail-1').overrideWith(() => fakeNotifier),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvDynamicDetailScreen(
              dynamicId: 'dyn-detail-1',
              initialItem: sampleItem,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      // 1. 左侧正文与图片画廊可见；右侧只读评论与内联子回复可见；无回复输入框/回复按钮
      expect(find.textContaining('完整正文在这里展示不截断'), findsOneWidget);
      expect(find.text('图片 (3)'), findsOneWidget);
      expect(find.text('热评网友'), findsOneWidget);
      expect(find.textContaining('确实绝了'), findsOneWidget);
      expect(find.textContaining('共 5 条回复'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('回复'), findsNothing);

      // 2. Right 从左侧正文切到右侧评论区；Left 切回左侧
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(
        TvFocusRuntime.current?.currentTargetKey,
        anyOf(
          equals('dynamic.comment.c1'),
          equals('dynamic.comment.sort.hot'),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(TvFocusRuntime.current?.currentTargetKey, 'dynamic.detail.body');

      // 3. 切换「最新」排序
      await tester.tap(find.text('最新'));
      await tester.pump();
      expect(fakeNotifier.lastSortedTo, DynamicCommentSort.latest);
      expect(find.text('最新网友'), findsOneWidget);

      // 4. 在第 1 张图按 OK 打开全屏看图模态路由，Right 切到第 2 张，Back 关闭
      TvFocusRuntime.current?.focusTargetByKey('dynamic.detail.img.0');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));

      expect(find.byType(TvDynamicImageLightbox), findsOneWidget);
      expect(find.textContaining('1 / 3'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.textContaining('2 / 3'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byType(TvDynamicImageLightbox), findsNothing);
    },
  );
}
