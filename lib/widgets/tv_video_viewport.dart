import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/player/global_player_manager.dart';
import 'tv_hdr_switching_overlay.dart';

/// 统一视频渲染视窗组件（基于 Android 原生 Media3 + 透明 FlutterView 底层 SurfaceView）。
///
/// - Android 端通过透明打洞透出底层原生 `SurfaceView`，SDR 与 HDR10/HLG/Dolby Vision 统一零拷贝直通；
/// - 非 Android 测试/桌面环境渲染纯黑占位层，避免空白闪烁。
class TvVideoViewport extends ConsumerStatefulWidget {
  final BoxFit fit;

  const TvVideoViewport({
    super.key,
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
        ref
            .read(globalPlayerManagerProvider.notifier)
            .updateSurfaceFit(widget.fit);
      }
    });
  }

  @override
  void didUpdateWidget(TvVideoViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fit != widget.fit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(globalPlayerManagerProvider.notifier)
              .updateSurfaceFit(widget.fit);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hdrState = ref.watch(
      globalPlayerManagerProvider.select(
        (s) => (s.isHdrSwitching, s.hdrSwitchingLabel),
      ),
    );
    final bool isHdrSwitching = hdrState.$1;
    final String hdrSwitchingLabel = hdrState.$2;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (Platform.isAndroid &&
            !GlobalPlayerManager.debugDisableNativeChannel)
          const SizedBox.expand()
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
