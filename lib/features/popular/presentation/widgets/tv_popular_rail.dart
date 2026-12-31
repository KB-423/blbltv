import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';
import '../../../player/presentation/feed/tv_feed_video_rail.dart';
import '../providers/popular_player_provider.dart';
import '../providers/popular_provider.dart';

/// TV 全站热门视频流左侧悬浮导轨（复用统一 [TvFeedVideoRail]，仅配置热门数据源与 TOP 榜单卡片样式）
class TvPopularRail extends StatelessWidget {
  final FocusNode? activeCardFocusNode;

  const TvPopularRail({super.key, this.activeCardFocusNode});

  @override
  Widget build(BuildContext context) {
    return TvFeedVideoRail(
      videosProvider: popularFeedProvider.select((s) => s.videos),
      isLoadingMoreProvider: popularFeedProvider.select((s) => s.isLoadingMore),
      playerProvider: popularPlayerProvider,
      currentIndexProvider: popularCurrentIndexProvider,
      readPlayerNotifier: (ref) => ref.read(popularPlayerProvider.notifier),
      readLoadMore: (ref) => ref.read(popularFeedProvider.notifier).loadMore,
      regionFocusId: TvFocusId.regionPopularRail,
      topNavFocusId: TvFocusId.navPopular,
      regionMemoryKey: 'region.popular.rail',
      listFocusGroupKey: 'popular.list',
      surfaceKey: 'popular.rail.surface',
      cardKeyPrefix: 'popular.card',
      focusDebugPrefix: 'PopularRailCard',
      logTag: 'TvPopularRail',
      itemPitch: 86.0,
      cardPadding: const EdgeInsets.all(6),
      enableColdBootAutofocus: false,
      enableSessionFocusRecovery: false,
      enableLeftToTopNav: true,
      showLoadingMoreSpinner: false,
      activeCardFocusNode: activeCardFocusNode,
      cardContentBuilder: (context, video, index, isPlaying) =>
          _PopularRailCardContent(
        video: video,
        rank: index + 1,
        isPlaying: isPlaying,
      ),
    );
  }
}

class _PopularRailCardContent extends StatelessWidget {
  const _PopularRailCardContent({
    required this.video,
    required this.rank,
    required this.isPlaying,
  });

  final VideoItemModel video;
  final int rank;
  final bool isPlaying;

  Color _rankColor(TvDesignSystem tokens) {
    if (rank == 1) return tokens.warning;
    if (rank == 2) return tokens.textPrimary;
    if (rank == 3) return tokens.accent;
    return tokens.textMuted;
  }

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    final ownerName =
        video.owner?.name.isNotEmpty == true ? video.owner!.name : 'UP主';
    final viewCount = video.stat?.view ?? 0;
    final titleColor = TvInteractiveContent.color(
      context,
      idle: isPlaying ? tokens.accent : tokens.textPrimary,
      focused: tokens.canvas,
      selected: isPlaying ? tokens.accent : tokens.textPrimary,
    );
    final metaColor = TvInteractiveContent.color(
      context,
      idle: tokens.textMuted,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.56),
        tokens.canvas,
      ),
      selected: tokens.textMuted,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: theme.shapes.small,
              child: SizedBox(
                width: 104,
                height: 64,
                child: video.pic.isNotEmpty
                    ? TvImage(imageUrl: video.pic, fit: BoxFit.cover)
                    : ColoredBox(color: tokens.glass),
              ),
            ),
            Positioned(
              left: 5,
              top: 5,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: tokens.canvas.withValues(alpha: 0.84),
                  borderRadius: tokens.pillRadius,
                ),
                child: Text(
                  'TOP $rank',
                  style: TextStyle(
                    color: _rankColor(tokens),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (video.duration > 0)
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: tokens.canvas.withValues(alpha: 0.84),
                    borderRadius: tokens.pillRadius,
                  ),
                  child: Text(
                    Formatters.formatDuration(video.duration),
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 12.5,
                    fontWeight: isPlaying ? FontWeight.w600 : FontWeight.w400,
                    height: 1.25,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ownerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: metaColor, fontSize: 11),
                      ),
                    ),
                    if (viewCount > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        Formatters.formatCount(viewCount),
                        style: TextStyle(color: metaColor, fontSize: 10),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
