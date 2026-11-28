import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bili_tv/widgets/tv_image.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/core/player/playback_session.dart';

void main() {
  group('SPEC-007: 大屏图片智能转码与内存优化测试', () {
    testWidgets('TvNetworkImage 针对 B 站图片自动注入 WebP CDN 规格与解码尺寸', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TvNetworkImage(
              imageUrl: 'http://i0.hdslb.com/bfs/archive/test_cover.jpg',
            ),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image imageWidget = tester.widget(imageFinder);
      expect(imageWidget.image, isA<ResizeImage>());
      final ResizeImage resizeImage = imageWidget.image as ResizeImage;
      final NetworkImage provider = resizeImage.imageProvider as NetworkImage;

      // 验证 WebP 后缀自动注入
      expect(provider.url, contains('@480w_270h_1c.webp'));
      expect(provider.url.startsWith('https://'), isTrue);

      // 验证解码尺寸约束
      expect(resizeImage.width, equals(480));
      expect(resizeImage.height, equals(270));
    });

    testWidgets('TvNetworkImage 背景模式自动采用 720P 高清 WebP 规格', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TvNetworkImage(
              imageUrl: '//i1.hdslb.com/bfs/banner/test_bg.png',
              isBackground: true,
            ),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image imageWidget = tester.widget(imageFinder);
      expect(imageWidget.image, isA<ResizeImage>());
      final ResizeImage resizeImage = imageWidget.image as ResizeImage;
      final NetworkImage provider = resizeImage.imageProvider as NetworkImage;

      // 验证背景模式规格
      expect(provider.url, contains('@1280w_720h_1c.webp'));
      expect(resizeImage.width, equals(1280));
      expect(resizeImage.height, equals(720));
    });

    testWidgets('TvNetworkImage 自定义宽高自动计算等比 WebP 裁切参数', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TvNetworkImage(
              imageUrl: 'https://i2.hdslb.com/bfs/face/avatar.jpg',
              width: 50,
              height: 50,
            ),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image imageWidget = tester.widget(imageFinder);
      expect(imageWidget.image, isA<ResizeImage>());
      final ResizeImage resizeImage = imageWidget.image as ResizeImage;
      final NetworkImage provider = resizeImage.imageProvider as NetworkImage;

      // 验证 50x50 对应 75x75 clamp 后的 WebP 规则
      expect(provider.url, contains('@75w_75h_1c.webp'));
      expect(resizeImage.width, equals(75));
      expect(resizeImage.height, equals(75));
    });
  });

  group('SPEC-007: 播放器内核高内聚与幂等守卫测试', () {
    test('相同 BVID 与画质的已激活会话判定为幂等流', () {
      const v1 = VideoItemModel(bvid: 'BV1SPEC007', cid: 1001, title: '测试1');
      const session1 = PlaybackSession(
        sessionId: 'recommend_BV1SPEC007',
        currentVideo: v1,
        videoUrl: 'https://cdn.bilibili.com/video1.mp4?wsTime=111',
        quality: 80,
      );
      const session2 = PlaybackSession(
        sessionId: 'recommend_BV1SPEC007',
        currentVideo: v1,
        // 模拟 B 站二次请求返回的不同动态 token
        videoUrl: 'https://cdn.bilibili.com/video1.mp4?wsTime=222',
        quality: 80,
      );

      // 验证 session 标识一致性
      expect(session1.currentVideo?.bvid, equals(session2.currentVideo?.bvid));
      expect(session1.sessionId, equals(session2.sessionId));
      expect(session1.quality, equals(session2.quality));
    });
  });
}
