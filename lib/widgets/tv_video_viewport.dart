import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../core/player/global_player_manager.dart';
import 'tv_hdr_switching_overlay.dart';

/// 统一跨平台视频渲染视窗组件。
///
/// - 标准 SDR 模式 (`isHdrSurfaceActive == false`)：使用原有 `media_kit_video` [Video] 组件渲染，不启用原生 SurfaceView。
/// - 硬件 HDR 模式 (`isHdrSurfaceActive == true`)：Android 端渲染透明打洞以透出底层原生 HDR SurfaceView（`vo=mediacodec_embed`）。
/// - 切换过渡期间 (`isHdrSwitching == true`)：覆盖纯黑底色「HDR 切换中」斜向扫描线变彩动效遮罩。
class TvVideoViewport extends ConsumerStatefulWidget {
  final VideoController? controller;
  final BoxFit fit;

  const TvVideoViewport({
    super.key,
    this.controller,
    this.fit = BoxFit.contain,
  });

  @override
  ConsumerState<TvVideoViewport> createState() => _TvVideoViewportState();
}

class _TvVideoViewportState extends ConsumerState<TvVideoViewport> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(globalPlayerManagerProvider.notifier).updateSurfaceFit(widget.fit);
      }
    });
  }

  @override
  void didUpdateWidget(TvVideoViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fit != widget.fit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(globalPlayerManagerProvider.notifier).updateSurfaceFit(widget.fit);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hdrState = ref.watch(
      globalPlayerManagerProvider.select(
        (s) => (s.isHdrSurfaceActive, s.isHdrSwitching, s.hdrSwitchingLabel),
      ),
    );
    final bool isHdrSurfaceActive = hdrState.$1;
    final bool isHdrSwitching = hdrState.$2;
    final String hdrSwitchingLabel = hdrState.$3;

    final bool useNativeHolePunch = Platform.isAndroid && isHdrSurfaceActive;

    final kernelController =
        ref.read(globalPlayerManagerProvider.notifier).videoController;
    final effectiveController = widget.controller ?? kernelController;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (useNativeHolePunch)
          const SizedBox.expand()
        else if (effectiveController != null)
          Video(
            controller: effectiveController,
            controls: NoVideoControls,
            fit: widget.fit,
          )
        else
          const ColoredBox(color: Colors.black),
        Positioned.fill(
          child: TvHdrSwitchingOverlay(
            visible: isHdrSwitching,
            label: hdrSwitchingLabel,
          ),
        ),
      ],
    );
  }
}
