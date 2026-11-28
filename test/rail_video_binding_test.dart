import 'package:bili_tv/core/player/rail_video_binding.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const videos = [
    VideoItemModel(bvid: 'BV1', title: 'Video 1'),
    VideoItemModel(bvid: 'BV2', title: 'Video 2'),
    VideoItemModel(bvid: 'BV3', title: 'Video 3'),
  ];

  group('RailVideoBinding Tests', () {
    test('resolveIndex locates video by bvid and returns -1 when absent', () {
      expect(
        RailVideoBinding.resolveIndex(videos, videos[1], preferredIndex: 1),
        1,
      );
      // 列表刷新/截断后 preferredIndex 失效，自动按 bvid 重新定位
      expect(
        RailVideoBinding.resolveIndex(videos, videos[2], preferredIndex: 0),
        2,
      );
      // 播放外部视频（不在列表内）返回 -1，绝不残留旧索引
      expect(
        RailVideoBinding.resolveIndex(
          videos,
          const VideoItemModel(bvid: 'BV_OUTSIDE', title: 'External'),
          preferredIndex: 1,
        ),
        -1,
      );
    });

    test('isCardPlaying uses activeVideo.bvid as single source of truth', () {
      const outside = VideoItemModel(bvid: 'BV_OUTSIDE', title: 'External');
      expect(
        RailVideoBinding.isCardPlaying(
          videos[1],
          1,
          activeVideo: outside,
          currentIndex: 1,
        ),
        isFalse,
      );
      expect(
        RailVideoBinding.isCardPlaying(
          videos[2],
          2,
          activeVideo: videos[2],
          currentIndex: 0,
        ),
        isTrue,
      );
    });

    test('formatCounter and next/previousIndex handle in-list and outside videos', () {
      const outside = VideoItemModel(bvid: 'BV_OUTSIDE', title: 'External');

      expect(
        RailVideoBinding.formatCounter(
          videos,
          activeVideo: videos[1],
          currentIndex: 1,
        ),
        '2/3',
      );
      expect(
        RailVideoBinding.formatCounter(
          videos,
          activeVideo: outside,
          currentIndex: -1,
        ),
        '-/3',
      );

      expect(
        RailVideoBinding.previousIndex(
          videos,
          activeVideo: videos[0],
          currentIndex: 0,
        ),
        isNull,
      );
      expect(
        RailVideoBinding.previousIndex(
          videos,
          activeVideo: videos[2],
          currentIndex: 2,
        ),
        1,
      );
      expect(
        RailVideoBinding.nextIndex(
          videos,
          activeVideo: videos[2],
          currentIndex: 2,
        ),
        isNull,
      );
      expect(
        RailVideoBinding.nextIndex(
          videos,
          activeVideo: outside,
          currentIndex: -1,
        ),
        0,
      );
    });
  });
}
