import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/rail_video_binding.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../home/presentation/providers/recommend_player_state.dart';
import '../../../player/presentation/feed/tv_feed_stream_player_notifier.dart';
import 'popular_provider.dart';

/// 热门流全屏背景播放器状态机（复用统一 [TvFeedStreamPlayerNotifier]，仅绑定热门流数据源）
class PopularPlayerNotifier extends TvFeedStreamPlayerNotifier {
  @override
  String get ownerId => 'popular';

  @override
  String get logTag => 'PopularPlayer';

  @override
  List<VideoItemModel> readFeedVideos() => ref.read(popularFeedProvider).videos;

  @override
  bool readHasMoreFeed() => ref.read(popularFeedProvider).videos.isNotEmpty;

  @override
  Future<void> loadMoreFeed() =>
      ref.read(popularFeedProvider.notifier).loadMore();

  @override
  void listenFeedVideos(void Function(List<VideoItemModel> videos) onVideos) {
    ref.listen(popularFeedProvider, (prev, next) => onVideos(next.videos));
  }
}

final popularPlayerProvider =
    NotifierProvider<PopularPlayerNotifier, RecommendPlayerState>(
  PopularPlayerNotifier.new,
);

/// 热门流当前播放项的只读派生索引（唯一真相：popularFeedProvider.videos + popularPlayerProvider.currentVideo）
final popularCurrentIndexProvider = Provider<int>((ref) {
  final videos = ref.watch(popularFeedProvider).videos;
  final currentVideo =
      ref.watch(popularPlayerProvider.select((s) => s.currentVideo));
  return RailVideoBinding.resolveIndex(videos, currentVideo);
});
