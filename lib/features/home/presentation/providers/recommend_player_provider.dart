import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/rail_video_binding.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../player/presentation/feed/tv_feed_stream_player_notifier.dart';
import 'home_provider.dart';
import 'recommend_player_state.dart';

/// TV 推荐流全屏背景播放器状态机（复用统一 [TvFeedStreamPlayerNotifier]，仅绑定推荐流数据源）
class RecommendPlayerNotifier extends TvFeedStreamPlayerNotifier {
  @override
  String get ownerId => 'recommend';

  @override
  String get logTag => 'RecommendPlayer';

  @override
  List<VideoItemModel> readFeedVideos() => ref.read(homeFeedProvider).videos;

  @override
  bool readHasMoreFeed() => ref.read(homeFeedProvider).hasMore;

  @override
  Future<void> loadMoreFeed() => ref.read(homeFeedProvider.notifier).loadMore();

  @override
  void listenFeedVideos(void Function(List<VideoItemModel> videos) onVideos) {
    ref.listen(homeFeedProvider, (prev, next) => onVideos(next.videos));
  }
}

/// Recommend Player Provider
final recommendPlayerProvider =
    NotifierProvider<RecommendPlayerNotifier, RecommendPlayerState>(
  RecommendPlayerNotifier.new,
);

/// 推荐流当前播放项的只读派生索引（唯一真相：homeFeedProvider.videos + recommendPlayerProvider.currentVideo）
final recommendCurrentIndexProvider = Provider<int>((ref) {
  final videos = ref.watch(homeFeedProvider).videos;
  final currentVideo =
      ref.watch(recommendPlayerProvider.select((s) => s.currentVideo));
  return RailVideoBinding.resolveIndex(videos, currentVideo);
});
