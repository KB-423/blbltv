import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../player/presentation/feed/tv_feed_stream_screen.dart';
import '../providers/home_provider.dart';
import '../providers/recommend_player_provider.dart';
import '../widgets/tv_recommend_rail.dart';

/// TV 沉浸式全屏推荐页（复用统一 [TvFeedStreamScreen]，仅注入推荐数据源、导轨与 HUD 样式）
class TvHomeScreen extends StatelessWidget {
  const TvHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TvFeedStreamScreen(
      videosProvider: homeFeedProvider.select((s) => s.videos),
      isFeedLoadingProvider: homeFeedProvider.select((s) => s.isLoading),
      feedErrorProvider: homeFeedProvider.select((s) => s.error),
      playerProvider: recommendPlayerProvider,
      currentIndexProvider: recommendCurrentIndexProvider,
      readPlayerNotifier: (ref) => ref.read(recommendPlayerProvider.notifier),
      readRefresh: (ref) => ref.read(homeFeedProvider.notifier).refresh,
      focusDebugLabel: 'HomeScreenPlayerFocus',
      logTag: 'TvHomeScreen',
      loadingMessage: '正在为您推荐精彩内容...',
      pureFocusKey: 'home_pure_focus',
      ugcPlayerKey: 'home_ugc_player',
      railKey: 'home_recommend_rail',
      channelHudKey: 'home_channel_hud',
      channelHudDuration: const Duration(milliseconds: 1800),
      rail: const TvRecommendRail(),
      channelHudBuilder: (context, current, currentIndex, isPlaying) =>
          _RecommendChannelHud(current: current, currentIndex: currentIndex),
    );
  }
}

class _RecommendChannelHud extends StatelessWidget {
  const _RecommendChannelHud({
    required this.current,
    required this.currentIndex,
  });

  final VideoItemModel current;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return AnimatedContainer(
      duration: resolveTvMotion(context, tokens.motionFast),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 18, 10),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised.withValues(alpha: 0.90),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline),
        boxShadow: [
          BoxShadow(
            color: tokens.shadow.withValues(alpha: 0.64),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              borderRadius: tokens.cardRadius,
              color: tokens.accent.withValues(alpha: 0.14),
            ),
            child: Icon(Icons.play_arrow_rounded, color: tokens.accent, size: 18),
          ),
          const SizedBox(width: 11),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'CHANNEL ${currentIndex + 1}',
                  style: TextStyle(
                    color: tokens.accentCool,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Icon(
            Icons.keyboard_double_arrow_up_rounded,
            color: tokens.textMuted,
            size: 16,
          ),
          Icon(
            Icons.keyboard_double_arrow_down_rounded,
            color: tokens.textMuted,
            size: 16,
          ),
        ],
      ),
    );
  }
}
