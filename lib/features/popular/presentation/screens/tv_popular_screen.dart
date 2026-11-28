import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/popular_player_provider.dart';
import '../providers/popular_provider.dart';
import '../widgets/tv_popular_rail.dart';

/// TV 全站热门专区全屏视频流屏幕 (与推荐视频流体验统一，零Mock)
/// 核心架构与交互：
/// 1. 底层：全屏硬件加速视频流（由 TvMainShell 统一承载 GlobalTvVideoSurface，默认起播首个视频）
/// 2. 左侧：悬浮热门视频流导轨 (TvPopularRail)，含 TOP 1~3 勋章标识
/// 3. 沉浸：5秒静止或 OK 触发全屏纯享播放，隐藏列表与顶栏
/// 4. 切台：纯享模式下按上下键即时换流切台（保持纯享，零遮挡，仅弹出微型 HUD）
/// 5. 状态：切页离开时通过 pauseAndStopAudio() 冻结快照，切回时 0ms 恢复
class TvPopularScreen extends ConsumerStatefulWidget {
  const TvPopularScreen({super.key});

  @override
  ConsumerState<TvPopularScreen> createState() => _TvPopularScreenState();
}

class _TvPopularScreenState extends ConsumerState<TvPopularScreen> {
  final FocusNode _playerFocusNode =
      FocusNode(debugLabel: 'PopularScreenPlayerFocus');

  bool _showChannelHUD = false;
  Timer? _channelHudTimer;
  PopularPlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(popularPlayerProvider.notifier).resumePlayback();
      }
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      ref.read(popularPlayerProvider.notifier).toggleControls();
      return true;
    }
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playerNotifier = ref.read(popularPlayerProvider.notifier);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _channelHudTimer?.cancel();
    _playerFocusNode.dispose();
    // 切换离开热门页时保存会话快照并切断播放器音频
    _playerNotifier?.pauseAndStopAudio();
    super.dispose();
  }

  void _triggerChannelHUD() {
    _channelHudTimer?.cancel();
    setState(() {
      _showChannelHUD = true;
    });
    _channelHudTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() {
          _showChannelHUD = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final feedState = ref.watch(popularFeedProvider);
    final isPurePlayback = ref.watch(popularPlayerProvider.select((s) => s.isPurePlayback));
    final currentVideo = ref.watch(popularPlayerProvider.select((s) => s.currentVideo));
    final currentIndex = ref.watch(popularCurrentIndexProvider);
    final isPlaying = ref.watch(popularPlayerProvider.select((s) => s.isPlaying));
    final notifier = ref.read(popularPlayerProvider.notifier);

    // 焦点自愈机制 (按状态变化选择性响应，避免 60fps 刷新触发)
    ref.listen(
      popularPlayerProvider.select((s) => s.isPurePlayback),
      (prev, nextPure) {
        final prevPure = prev ?? false;
        // 1. 进入纯享模式，焦点锚定到全屏播放器按键节点
        if (nextPure) {
          if (!prevPure) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _playerFocusNode.canRequestFocus) {
                _playerFocusNode.requestFocus();
              }
            });
          }
        }
      },
    );

    if (feedState.isLoading && feedState.videos.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: TvLoadingView(message: '正在拉取全站热门榜单...'),
      );
    }

    if (feedState.error != null && feedState.videos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: TvErrorView(
          error: feedState.error!,
          onRetry: () => ref.read(popularFeedProvider.notifier).refresh(),
        ),
      );
    }

    final isRailVisible = !isPurePlayback;

    return TvBackHandler(
      enabled: isPurePlayback,
      onBack: notifier.exitPurePlayback,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 纯享模式上下键即时切台按键监听节点
            if (isPurePlayback)
              Positioned.fill(
                key: const ValueKey('popular_pure_focus'),
                child: TvFocusable(
                  focusNode: _playerFocusNode,
                  autofocus: true,
                  enableEffects: false,
                  onSelect: () => notifier.exitPurePlayback(),
                  onDirection: (direction) {
                    if (direction == TraversalDirection.up) {
                      notifier.playPrevious();
                      _triggerChannelHUD();
                      return true;
                    }
                    if (direction == TraversalDirection.down) {
                      notifier.playNext();
                      _triggerChannelHUD();
                      return true;
                    }
                    if (direction == TraversalDirection.left ||
                        direction == TraversalDirection.right) {
                      notifier.exitPurePlayback();
                      return true;
                    }
                    return false;
                  },
                  child: const SizedBox.expand(),
                ),
              ),

            // 2. 上下键切台微型 HUD 指示
            _buildChannelHUD(currentVideo, currentIndex, isPlaying, feedState),

            // 3. 左侧悬浮热门列表导轨 (平滑淡入滑出 + 焦点隔离)
            Positioned(
              key: const ValueKey('popular_rail'),
              left: 0,
              top: 0,
              bottom: 0,
              child: AnimatedSlide(
                offset: isRailVisible ? Offset.zero : const Offset(-1.2, 0),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: isRailVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 260),
                  child: ExcludeFocus(
                    excluding: !isRailVisible,
                    child: const TvPopularRail(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChannelHUD(
    VideoItemModel? currentVideo,
    int currentIndex,
    bool isPlaying,
    PopularState feedState,
  ) {
    final current = currentVideo ??
        (feedState.videos.isNotEmpty &&
                currentIndex >= 0 &&
                currentIndex < feedState.videos.length
            ? feedState.videos[currentIndex]
            : null);

    if (current == null) return const SizedBox.shrink();

    final rank = currentIndex >= 0 ? currentIndex + 1 : 1;

    return Positioned(
      key: const ValueKey('popular_channel_hud'),
      left: 48,
      bottom: 48,
      child: AnimatedOpacity(
        opacity: _showChannelHUD ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 250),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 榜单名次
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: rank <= 3
                      ? const Color(0xFFFF6699)
                      : Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'TOP $rank',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // 播放状态图标
              Icon(
                isPlaying
                    ? Icons.play_arrow_rounded
                    : Icons.pause_rounded,
                size: 20,
                color: Colors.white70,
              ),
              const SizedBox(width: 8),
              // 视频标题与 UP 主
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
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${(current.owner?.name.isNotEmpty == true ? current.owner!.name : "UP主")} · ${Formatters.formatCount(current.stat?.view)}播放',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
