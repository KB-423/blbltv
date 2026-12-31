import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';
import '../../../player/presentation/feed/tv_feed_video_rail.dart';
import '../providers/home_provider.dart';
import '../providers/recommend_player_provider.dart';

/// 推荐页左侧悬浮视频卡片导轨列表（复用统一 [TvFeedVideoRail]，仅配置推荐数据源与卡片样式）
class TvRecommendRail extends StatelessWidget {
  final FocusNode? activeCardFocusNode;

  const TvRecommendRail({super.key, this.activeCardFocusNode});

  @override
  Widget build(BuildContext context) {
    return TvFeedVideoRail(
      videosProvider: homeFeedProvider.select((s) => s.videos),
      isLoadingMoreProvider: homeFeedProvider.select((s) => s.isLoadingMore),
      playerProvider: recommendPlayerProvider,
      currentIndexProvider: recommendCurrentIndexProvider,
      readPlayerNotifier: (ref) => ref.read(recommendPlayerProvider.notifier),
      readLoadMore: (ref) => ref.read(homeFeedProvider.notifier).loadMore,
      regionFocusId: TvFocusId.regionHomeRail,
      topNavFocusId: TvFocusId.navRecommend,
      regionMemoryKey: 'region.home.rail',
      listFocusGroupKey: 'home.recommend.list',
      surfaceKey: 'home.recommend.rail.surface',
      cardKeyPrefix: 'recommend.card',
      focusDebugPrefix: 'RecommendRailCard',
      logTag: 'TvRecommendRail',
      itemPitch: 98.0,
      cardPadding: const EdgeInsets.all(5),
      enableColdBootAutofocus: true,
      enableSessionFocusRecovery: true,
      enableLeftToTopNav: false,
      showLoadingMoreSpinner: true,
      activeCardFocusNode: activeCardFocusNode,
      cardContentBuilder: (context, video, index, isPlaying) => SizedBox(
        height: 78,
        child: _RecommendRailCardContent(video: video, isPlaying: isPlaying),
      ),
    );
  }
}

class _RecommendRailCardContent extends StatelessWidget {
  const _RecommendRailCardContent({
    required this.video,
    required this.isPlaying,
  });

  final VideoItemModel video;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    final titleColor = TvInteractiveContent.color(
      context,
      idle: isPlaying ? tokens.accentCool : tokens.textPrimary,
      focused: tokens.canvas,
      selected: isPlaying ? tokens.accentCool : tokens.textPrimary,
    );
    final ownerColor = TvInteractiveContent.color(
      context,
      idle: tokens.textSecondary,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.56),
        tokens.canvas,
      ),
      selected: tokens.textSecondary,
    );
    return Row(
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: theme.shapes.small,
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: TvImage(imageUrl: video.pic),
              ),
            ),
            Positioned(
              right: 4,
              bottom: 4,
              child: AnimatedContainer(
                duration: resolveTvMotion(context, tokens.motionFast),
                curve: tokens.enterCurve,
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: tokens.canvas.withValues(alpha: 0.86),
                  borderRadius: tokens.pillRadius,
                ),
                child: Text(
                  isPlaying ? '播放中' : Formatters.formatDuration(video.duration),
                  style: TextStyle(
                    color: isPlaying ? tokens.accentCool : tokens.textPrimary,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                video.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 13,
                  fontWeight: isPlaying ? FontWeight.w700 : FontWeight.w600,
                  height: 1.24,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                video.owner?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: ownerColor, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
