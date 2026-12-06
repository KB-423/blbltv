import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/danmaku/tv_danmaku_overlay.dart';
import '../../../../core/player/global_player_manager.dart';
import '../../../../core/player/playback_session.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_video_viewport.dart';

/// 全局单例视频播放器视窗组件
/// 核心特性：
/// 1. 挂载全局唯一 VideoController，避免反复创建 Surface 产生黑屏与显存暴涨
/// 2. 多租户状态获知：当被其他组件借调或换流时，自动展示「原点快照」或「封面降级兜底」，杜绝黑屏
/// 3. 当视频首帧渲染就绪后，通过 AnimatedOpacity 在 280ms 内平滑隐去快照，丝滑恢复动态播放
class GlobalTvVideoSurface extends ConsumerWidget {
  final String? expectedOwnerId;
  final bool showScrim;

  const GlobalTvVideoSurface({
    super.key,
    this.expectedOwnerId,
    this.showScrim = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = TvDesignSystem.of(context);
    final manager = ref.read(globalPlayerManagerProvider.notifier);
    final activeSession = ref.watch(
      globalPlayerManagerProvider.select((s) => s.activeSession),
    );
    final isFirstFrameRendered = ref.watch(
      globalPlayerManagerProvider.select((s) => s.isFirstFrameRendered),
    );
    final hasError = ref.watch(
      globalPlayerManagerProvider.select((s) => s.error != null),
    );
    final activeOwnerId = ref.watch(
      globalPlayerManagerProvider.select((s) => s.activeOwnerId),
    );
    final kernelSnapshotBytes = ref.watch(
      globalPlayerManagerProvider.select((s) => s.snapshotBytes),
    );
    final pendingCoverUrl = ref.watch(
      globalPlayerManagerProvider.select((s) => s.pendingCoverUrl),
    );
    final isPlaying = ref.watch(
      globalPlayerManagerProvider.select((s) => s.isPlaying),
    );
    final position = ref.watch(
      globalPlayerManagerProvider.select((s) => s.position),
    );
    final playbackSpeed = ref.watch(
      globalPlayerManagerProvider.select((s) => s.speed),
    );

    // 是否应该显示实时视频画面：首帧已渲染 且 没有报错 (且若指定了 expectedOwnerId，需严格匹配 activeOwnerId)
    final bool isLiveVideoReady =
        isFirstFrameRendered &&
        !hasError &&
        (expectedOwnerId == null
            ? activeOwnerId.isNotEmpty
            : activeOwnerId == expectedOwnerId);

    // [SPEC-003] 多租户租约隔离：仅当活跃会话属于当前 expectedOwnerId 时展示 activeSession，
    // 否则获取当前租户的历史缓存会话；严禁 Tab B (如热门) 的封面泄露到 Tab A (如推荐)
    final sessionToShow =
        (expectedOwnerId == null || activeOwnerId == expectedOwnerId)
        ? activeSession
        : manager.getCachedSession(expectedOwnerId!);
    final int activeCid =
        (isLiveVideoReady && !(activeSession?.isLive ?? false))
        ? (activeSession?.currentVideo?.cid ?? 0)
        : 0;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. 底层原生 Media3 硬件加速视频渲染 SurfaceView
        if (manager.hasVideoEngine)
          const TvVideoViewport(fit: BoxFit.cover)
        else
          const ColoredBox(color: Colors.black),

        // 1.5. 实时弹幕层（仅在视频首帧就绪且非直播流时渲染）
        if (activeCid > 0)
          Positioned.fill(
            child: TvDanmakuOverlay(
              cid: activeCid,
              position: position,
              isPlaying: isPlaying,
              playbackSpeed: playbackSpeed,
            ),
          ),

        // 2. 顶层冻结快照 / 封面预览平滑过渡层 (0ms 黑屏与降级兜底)
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: isLiveVideoReady ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: _buildSnapshotOrCover(
              sessionToShow,
              activeOwnerId,
              kernelSnapshotBytes,
              pendingCoverUrl,
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              key: const ValueKey('global.video.surface.scrim'),
              opacity: showScrim ? 1.0 : 0.0,
              duration: resolveTvMotion(context, tokens.motionSlow),
              curve: tokens.exitCurve,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      tokens.canvas.withValues(alpha: 0.68),
                      tokens.canvas.withValues(alpha: 0.18),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.38, 0.72],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSnapshotOrCover(
    PlaybackSession? session,
    String activeOwnerId,
    Uint8List? kernelSnapshotBytes,
    String? pendingCoverUrl,
  ) {
    final bool isOwnerMatch =
        expectedOwnerId == null || activeOwnerId == expectedOwnerId;

    // 优先 0：若有预置的新视频封面预览图 (第 0 毫秒换台即时接管，消除黑屏与停顿)
    if (isOwnerMatch && pendingCoverUrl != null && pendingCoverUrl.isNotEmpty) {
      return TvImage(
        imageUrl: pendingCoverUrl,
        fit: BoxFit.cover,
        isBackground: true,
      );
    }

    if (session == null) {
      return const ColoredBox(color: Colors.black);
    }

    // 优先 1：展示当前会话保存的最后一帧快照数据 (0ms 原点快照)
    final snapshotBytes = isOwnerMatch
        ? (kernelSnapshotBytes ?? session.lastFrameBytes)
        : session.lastFrameBytes;
    if (snapshotBytes != null && snapshotBytes.isNotEmpty) {
      return Image.memory(snapshotBytes, fit: BoxFit.cover);
    }

    // 优先 2：降级展示高清封面预览图 (Cover Image Fallback)
    final cover = session.coverUrl ?? session.currentVideo?.pic;
    if (cover != null && cover.isNotEmpty) {
      return TvImage(imageUrl: cover, fit: BoxFit.cover, isBackground: true);
    }

    // 优先 3：纯色质感黑底
    return const ColoredBox(color: Colors.black);
  }
}
