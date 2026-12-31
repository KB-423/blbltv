import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../player/presentation/feed/tv_feed_stream_screen.dart';
import '../providers/popular_player_provider.dart';
import '../providers/popular_provider.dart';
import '../widgets/tv_popular_rail.dart';

/// TV 全站热门专区全屏视频流屏幕（复用统一 [TvFeedStreamScreen]，仅注入热门数据源、TOP 导轨与 HUD 样式）
class TvPopularScreen extends StatelessWidget {
  const TvPopularScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TvFeedStreamScreen(
      videosProvider: popularFeedProvider.select((s) => s.videos),
      isFeedLoadingProvider: popularFeedProvider.select((s) => s.isLoading),
      feedErrorProvider: popularFeedProvider.select((s) => s.error),
      playerProvider: popularPlayerProvider,
      currentIndexProvider: popularCurrentIndexProvider,
      readPlayerNotifier: (ref) => ref.read(popularPlayerProvider.notifier),
      readRefresh: (ref) => ref.read(popularFeedProvider.notifier).refresh,
      focusDebugLabel: 'PopularScreenPlayerFocus',
      logTag: 'TvPopularScreen',
      loadingMessage: '正在拉取全站热门榜单...',
      pureFocusKey: 'popular_pure_focus',
      ugcPlayerKey: 'popular_ugc_player',
      railKey: 'popular_rail',
      channelHudKey: 'popular_channel_hud',
      channelHudDuration: const Duration(milliseconds: 2200),
      channelHudLeftOffset: -8,
      rail: const TvPopularRail(),
      channelHudBuilder: (context, current, currentIndex, isPlaying) =>
          _PopularChannelHud(
        current: current,
        currentIndex: currentIndex,
        isPlaying: isPlaying,
      ),
    );
  }
}

class _PopularChannelHud extends StatelessWidget {
  const _PopularChannelHud({
    required this.current,
    required this.currentIndex,
    required this.isPlaying,
  });

  final VideoItemModel current;
  final int currentIndex;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final rank = currentIndex >= 0 ? currentIndex + 1 : 1;
    return AnimatedContainer(
      duration: resolveTvMotion(context, tokens.motionFast),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 18, 11),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised.withValues(alpha: 0.94),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline),
        boxShadow: [
          BoxShadow(
            color: tokens.shadow.withValues(alpha: 0.68),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: rank <= 3
                  ? tokens.accent.withValues(alpha: 0.18)
                  : tokens.glass,
              borderRadius: tokens.cardRadius,
            ),
            child: Text(
              'TOP $rank',
              style: TextStyle(
                color: rank <= 3 ? tokens.accent : tokens.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Icon(
            isPlaying ? Icons.play_arrow_rounded : Icons.pause_rounded,
            size: 20,
            color: tokens.textSecondary,
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${(current.owner?.name.isNotEmpty == true ? current.owner!.name : "UP主")} · ${Formatters.formatCount(current.stat?.view)}播放',
                  style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
