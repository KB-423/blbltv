import 'package:flutter/material.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';

import '../../../../models/video/play_url_model.dart';
import 'tv_play_pause_button.dart';
import 'tv_player_header.dart';
import 'tv_progress_bar.dart';
import 'tv_quick_seek_button.dart';

/// TV 播放器通用控制浮层组件
/// 适配模式：
/// 1. 普通视频 (Video): 显示进度条、快进快退、分P选集、画质切换、点赞三连
/// 2. 番剧影视 (Bangumi): 显示进度条、快进快退、集数选集、画质切换、追番
/// 3. 直播流 (Live): 隐藏进度条与快进快退、显示直播标签与线路/清晰度切换
class TvPlayerControls extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? bvid;
  final String? badgeText;
  final Color? badgeColor;
  final String onlineCount;
  final bool isLive;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final Duration? bufferedPosition;
  final int currentQn;
  final List<VideoQualityItem> qualities;
  final bool showDebugOverlay;
  final bool hasEpisodes;
  final bool hasParts;
  final int currentPart;
  final String episodeButtonLabel;
  final bool isLiked;
  final bool? danmakuEnabled;

  // 专用焦点节点
  final FocusNode? playPauseFocusNode;
  final FocusNode? qualityFocusNode;
  final FocusNode? episodeBtnFocusNode;
  final FocusNode? partBtnFocusNode;

  // 交互回调
  final VoidCallback onTogglePlay;
  final VoidCallback onSeekBackward;
  final VoidCallback onSeekForward;
  final VoidCallback? onLongSeekBackward;
  final VoidCallback? onLongSeekForward;
  final VoidCallback onOpenQuality;
  final VoidCallback? onOpenEpisodes;
  final VoidCallback? onOpenPartDrawer;
  final VoidCallback? onToggleLike;
  final VoidCallback? onTriple;
  final VoidCallback? onToggleDanmaku;
  final VoidCallback onToggleDebugOverlay;
  final VoidCallback onBack;
  final VoidCallback? onUserInteraction;
  final VoidCallback? onFocusVideo;

  const TvPlayerControls({
    super.key,
    required this.title,
    this.subtitle,
    this.bvid,
    this.badgeText,
    this.badgeColor,
    this.onlineCount = '',
    this.isLive = false,
    required this.isPlaying,
    required this.position,
    required this.duration,
    this.bufferedPosition,
    required this.currentQn,
    required this.qualities,
    required this.showDebugOverlay,
    this.hasEpisodes = false,
    this.hasParts = false,
    this.currentPart = 1,
    this.episodeButtonLabel = '选集',
    this.isLiked = false,
    this.danmakuEnabled,
    this.playPauseFocusNode,
    this.qualityFocusNode,
    this.episodeBtnFocusNode,
    this.partBtnFocusNode,
    required this.onTogglePlay,
    required this.onSeekBackward,
    required this.onSeekForward,
    this.onLongSeekBackward,
    this.onLongSeekForward,
    required this.onOpenQuality,
    this.onOpenEpisodes,
    this.onOpenPartDrawer,
    this.onToggleLike,
    this.onTriple,
    this.onToggleDanmaku,
    required this.onToggleDebugOverlay,
    required this.onBack,
    this.onUserInteraction,
    this.onFocusVideo,
  });

  String _getCurrentQnDesc() {
    for (final q in qualities) {
      if (q.qn == currentQn) return q.desc;
    }
    return '${currentQn}P';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final String? effectiveSubtitle =
        subtitle ?? (bvid != null && bvid!.isNotEmpty ? bvid : null);
    final bool effectiveHasEpisodes = hasEpisodes || hasParts;
    final String effectiveEpisodeLabel = episodeButtonLabel != '选集'
        ? episodeButtonLabel
        : (hasParts ? '选集 (P$currentPart)' : '选集');
    final FocusNode? effectiveEpisodeFocusNode =
        episodeBtnFocusNode ?? partBtnFocusNode;
    final VoidCallback? effectiveOpenEpisodes =
        onOpenEpisodes ?? onOpenPartDrawer;

    return TvFocusScope(
      stableKey: 'modal.player.controls',
      modal: true,
      capturesFocus: true,
      child: Stack(
        children: [
          // 1. 顶部标题与信息栏
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: TvPlayerHeader(
              title: title,
              subtitle: effectiveSubtitle,
              badgeText: badgeText ?? (isLive ? '直播中' : null),
              badgeColor: badgeColor ?? (isLive ? tokens.danger : null),
              onlineCount: onlineCount,
              onBack: onBack,
            ),
          ),

          // 2. 底部通透影院控制区 (宽幅底缘渐隐 + 发光进度轨 + 浮岛操作胶囊)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsetsDirectional.only(top: 56, bottom: 32),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    tokens.canvas.withValues(alpha: 0.92),
                    tokens.canvas.withValues(alpha: 0.56),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.58, 1.0],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isLive) ...[
                    TvProgressBar(
                      position: position,
                      duration: duration,
                      bufferedPosition: bufferedPosition,
                    ),
                    const SizedBox(height: 18),
                  ],

                  TvFocusGroup(
                    id: TvFocusId.playerControls,
                    horizontalEdge: TvEdgeBehavior.stop,
                    verticalEdge: TvEdgeBehavior.leave,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.pageInset,
                      ),
                      child: Row(
                        children: [
                          // 播放 / 暂停按钮
                          TvPlayPauseButton(
                            focusNode: playPauseFocusNode,
                            autofocus: true,
                            isPlaying: isPlaying,
                            onTogglePlay: () {
                              onUserInteraction?.call();
                              onTogglePlay();
                            },
                          ),

                          // 非直播模式提供快进/快退
                          if (!isLive) ...[
                            const SizedBox(width: 14),
                            TvQuickSeekButton(
                              isForward: false,
                              seconds: 10,
                              onSeek: () {
                                onUserInteraction?.call();
                                onSeekBackward();
                              },
                              onLongSeek: onLongSeekBackward != null
                                  ? () {
                                      onUserInteraction?.call();
                                      onLongSeekBackward!();
                                    }
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            TvQuickSeekButton(
                              isForward: true,
                              seconds: 10,
                              onSeek: () {
                                onUserInteraction?.call();
                                onSeekForward();
                              },
                              onLongSeek: onLongSeekForward != null
                                  ? () {
                                      onUserInteraction?.call();
                                      onLongSeekForward!();
                                    }
                                  : null,
                            ),
                          ],

                          // 选集 / 分 P 按钮 (当存在多集或多 P 时展示)
                          if (effectiveHasEpisodes &&
                              effectiveOpenEpisodes != null) ...[
                            const SizedBox(width: 14),
                            TvButton(
                              stableKey: 'player.controls.episodes',
                              variant: TvButtonVariant.text,
                              focusNode: effectiveEpisodeFocusNode,
                              onClick: () {
                                onUserInteraction?.call();
                                effectiveOpenEpisodes();
                              },
                              leading: const Icon(
                                Icons.format_list_bulleted_rounded,
                                size: 16,
                              ),
                              child: Text(effectiveEpisodeLabel),
                            ),
                          ],

                          const Spacer(),

                          // 弹幕开关按钮 (非直播)
                          if (!isLive && onToggleDanmaku != null) ...[
                            TvButton(
                              stableKey: 'player.controls.danmaku',
                              variant: TvButtonVariant.text,
                              selected: danmakuEnabled ?? true,
                              onClick: () {
                                onUserInteraction?.call();
                                onToggleDanmaku!();
                              },
                              leading: Icon(
                                (danmakuEnabled ?? true)
                                    ? Icons.subtitles_rounded
                                    : Icons.subtitles_off_rounded,
                                size: 16,
                              ),
                              child: Text(
                                (danmakuEnabled ?? true) ? '弹幕: 开' : '弹幕: 关',
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],

                          // 画质选择入口按钮
                          TvButton(
                            stableKey: 'player.controls.quality',
                            variant: TvButtonVariant.text,
                            focusNode: qualityFocusNode,
                            onClick: () {
                              onUserInteraction?.call();
                              onOpenQuality();
                            },
                            leading: const Icon(
                              Icons.high_quality_rounded,
                              size: 16,
                            ),
                            child: Text(_getCurrentQnDesc()),
                          ),

                          // 点赞操作按钮 (非直播)
                          if (!isLive && onToggleLike != null) ...[
                            const SizedBox(width: 12),
                            TvButton(
                              stableKey: 'player.controls.like',
                              variant: TvButtonVariant.text,
                              selected: isLiked,
                              onClick: () {
                                onUserInteraction?.call();
                                onToggleLike!();
                              },
                              onLongClick: onTriple != null
                                  ? () {
                                      onUserInteraction?.call();
                                      onTriple!();
                                    }
                                  : null,
                              leading: Icon(
                                isLiked
                                    ? Icons.thumb_up_rounded
                                    : Icons.thumb_up_outlined,
                                size: 16,
                              ),
                              child: Text(isLiked ? '已点赞' : '点赞 (长按三连)'),
                            ),
                          ],

                          // 极客调试面板开关按钮
                          const SizedBox(width: 12),
                          TvIconButton(
                            stableKey: 'player.controls.debug',
                            outlined: true,
                            onClick: () {
                              onUserInteraction?.call();
                              onToggleDebugOverlay();
                            },
                            icon: const Icon(
                              Icons.bug_report_rounded,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
