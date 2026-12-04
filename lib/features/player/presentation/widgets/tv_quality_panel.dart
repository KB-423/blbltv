import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/services/codec_capability_service.dart';
import '../../../../core/services/display_capability_service.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../models/video/play_url_model.dart';
import '../../../user/presentation/providers/auth_provider.dart';

/// TV 遥控器大屏画质选择面板
/// 支持：
/// - 记住用户手动选择的最高画质偏好
/// - 识别未登录 / 需大会员画质权限并置灰提示
/// - 识别设备 HDR / 杜比视界支持能力，不支持则置灰提示
/// - 独立 FocusScope 挂载即精准落焦当前画质，上下键顺畅移动，左/返回键退出
class TvQualityPanel extends ConsumerStatefulWidget {
  final List<VideoQualityItem> qualities;
  final int currentQn;
  final ValueChanged<int> onSelectQuality;
  final VoidCallback onClose;

  const TvQualityPanel({
    super.key,
    required this.qualities,
    required this.currentQn,
    required this.onSelectQuality,
    required this.onClose,
  });

  @override
  ConsumerState<TvQualityPanel> createState() => _TvQualityPanelState();
}

class _TvQualityPanelState extends ConsumerState<TvQualityPanel> {
  String? _hintMessage;
  Timer? _hintTimer;
  final Map<int, FocusNode> _qualityFocusNodes = {};
  final FocusNode _panelFocusNode = FocusNode(debugLabel: 'TvQualityPanelRoot');
  final TvLazyListState _qualityListState = TvLazyListState(
    estimatedItemExtent: 62,
  );

  @override
  void initState() {
    super.initState();
    _initFocusNodes();
    // 首帧确保焦点强制赋予当前选中的画质项
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusCurrentQuality();
    });
  }

  void _initFocusNodes() {
    for (final q in widget.qualities) {
      _qualityFocusNodes[q.qn] = FocusNode(debugLabel: 'QualityItem_${q.qn}');
    }
  }

  void _focusCurrentQuality() {
    final targetNode =
        _qualityFocusNodes[widget.currentQn] ??
        _qualityFocusNodes.values.firstOrNull;
    targetNode?.requestFocus();
  }

  @override
  void didUpdateWidget(TvQualityPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.qualities != widget.qualities) {
      for (final q in widget.qualities) {
        _qualityFocusNodes.putIfAbsent(
          q.qn,
          () => FocusNode(debugLabel: 'QualityItem_${q.qn}'),
        );
      }
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _panelFocusNode.dispose();
    _qualityListState.dispose();
    for (final node in _qualityFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _showNotice(String msg) {
    _hintTimer?.cancel();
    setState(() {
      _hintMessage = msg;
    });
    _hintTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _hintMessage = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final authState = ref.watch(authProvider);
    final displayCapability = ref.watch(displayCapabilityProvider);
    final codecCapability = ref.watch(codecCapabilityProvider);

    final bool isLoggedIn = authState.isLoggedIn && authState.user != null;
    final bool isVip = authState.user?.vipStatus == 1;

    return TvFocusScope(
      stableKey: 'modal.player.quality',
      modal: true,
      capturesFocus: true,
      child: TvFocusGroup(
        id: TvFocusId.playerQualityPanel,
        enter: TvEnterBehavior.restore,
        horizontalEdge: TvEdgeBehavior.stop,
        onEdge: (direction) {
          if (direction == TraversalDirection.left) {
            widget.onClose();
          }
        },
        child: Container(
          width: 360,
          height: double.infinity,
          decoration: BoxDecoration(
            color: tokens.surfaceRaised.withValues(alpha: 0.96),
            border: BorderDirectional(
              start: BorderSide(color: tokens.hairline),
            ),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(24, 32, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 面板标题与关闭按钮
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '画质选择',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TvIconButton(
                    stableKey: 'player.quality.close',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    outlined: true,
                    onClick: widget.onClose,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '使用遥控器上下键选择，按确定键切换',
                style: TextStyle(color: tokens.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),

              // 权限 / 设备不可用提示横幅
              if (_hintMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.warning.withValues(alpha: 0.14),
                    borderRadius: tokens.cardRadius,
                    border: Border.all(color: tokens.warning),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: tokens.warning,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _hintMessage!,
                          style: TextStyle(
                            color: tokens.warning,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // 画质列表
              Expanded(
                child: TvFocusGroup(
                  verticalEdge: TvEdgeBehavior.stop,
                  horizontalEdge: TvEdgeBehavior.stop,
                  onEdge: (direction) {
                    // 当在画质列表内按左键触碰边缘时，顺畅退出面板并交接回控制栏
                    if (direction == TraversalDirection.left) {
                      widget.onClose();
                    }
                  },
                  child: TvLazyColumn(
                    state: _qualityListState,
                    focusGroupKey: 'player.quality.list',
                    memoryKey: 'player.quality.list',
                    itemCount: widget.qualities.length,
                    spacing: 10,
                    itemBuilder: (context, index) {
                      final item = widget.qualities[index];
                      final isCurrent = item.qn == widget.currentQn;
                      final focusNode = _qualityFocusNodes[item.qn];

                      // 0. 设备硬件硬解支持判断 (8K 或超吞吐极限的 4K 120fps 等)
                      final bool is8kItem = item.qn == 127;
                      final bool isHwSupportedByMedia =
                          item.isHardwareSupported &&
                          (!is8kItem || codecCapability.supports8k);

                      // 1. 设备硬件 HDR / 杜比视界支持判断
                      final bool isDolbyItem = item.qn == 126;
                      final bool isHdr10Item = item.qn == 125;
                      final bool isHdrItem = isDolbyItem || isHdr10Item;

                      bool isDeviceSupported = isHwSupportedByMedia;
                      if (!isHwSupportedByMedia) {
                        isDeviceSupported = false;
                      } else if (isDolbyItem) {
                        isDeviceSupported = displayCapability.hasDolbyVision;
                      } else if (isHdr10Item) {
                        isDeviceSupported =
                            displayCapability.hasHdr10 ||
                            displayCapability.isHdrSupported;
                      }

                      // 2. 账号登录与大会员权限判断
                      bool isAuthPermitted = true;
                      String lockBadge = '';
                      String lockReason = '';

                      if (!isDeviceSupported) {
                        lockBadge = '设备不支持';
                        if (!isHwSupportedByMedia) {
                          lockReason = is8kItem
                              ? '当前设备芯片硬件最高支持4K硬解，暂不支持8K超高清解码'
                              : '当前设备芯片硬件暂不支持该清晰度的超规格流（如120fps超高帧率）';
                        } else {
                          lockReason =
                              '当前设备或显示屏不支持 ${isDolbyItem ? "杜比视界" : "HDR10"} 硬件渲染';
                        }
                      } else if (!isLoggedIn && item.qn >= 80) {
                        isAuthPermitted = false;
                        lockBadge = '需登录';
                        lockReason = '1080P 及以上画质需登录后使用，请前往【我的】扫码登录';
                      } else if (isLoggedIn && !isVip && item.qn > 80) {
                        isAuthPermitted = false;
                        lockBadge = '大会员';
                        lockReason = '1080P高码率及以上超清画质为哔哩哔哩大会员专享';
                      }

                      final bool isAvailable =
                          isDeviceSupported && isAuthPermitted;

                      final theme = TvMaterialTheme.of(context);
                      return TvMaterialInteractiveSurface(
                        stableKey: 'player.quality.${item.qn}',
                        focusNode: focusNode,
                        autofocus: isCurrent,
                        isEntry: isCurrent,
                        selected: isCurrent,
                        onClick: () {
                          if (!isAvailable) {
                            _showNotice(lockReason);
                          } else {
                            widget.onSelectQuality(item.qn);
                          }
                        },
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        style: TvSurfaceDefaults.colors(theme),
                        child: AnimatedOpacity(
                          duration: resolveTvMotion(context, tokens.motionFast),
                          opacity: isAvailable ? 1.0 : 0.45,
                          child: SizedBox(
                            height: 52,
                            child: Row(
                              children: [
                                Icon(
                                  !isAvailable
                                      ? (isHdrItem && !isDeviceSupported
                                            ? Icons.tv_off_rounded
                                            : Icons.lock_outline_rounded)
                                      : (isCurrent
                                            ? Icons.check_circle_rounded
                                            : Icons
                                                  .radio_button_unchecked_rounded),
                                  size: 18,
                                  color: !isAvailable
                                      ? tokens.textMuted
                                      : (isCurrent
                                            ? tokens.accent
                                            : tokens.textMuted),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    item.desc,
                                    style: TextStyle(
                                      color: !isAvailable
                                          ? tokens.textMuted
                                          : (isCurrent
                                                ? tokens.textPrimary
                                                : tokens.textPrimary),
                                      fontSize: 15,
                                      fontWeight: isCurrent
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                                if (isCurrent)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tokens.accent,
                                      borderRadius: tokens.cardRadius,
                                    ),
                                    child: Text(
                                      '当前',
                                      style: TextStyle(
                                        color: tokens.canvas,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  )
                                else if (!isAvailable)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDeviceSupported
                                          ? (item.qn > 80 && isLoggedIn
                                                ? tokens.accent
                                                : tokens.warning)
                                          : tokens.textMuted,
                                      borderRadius: tokens.cardRadius,
                                    ),
                                    child: Text(
                                      lockBadge,
                                      style: TextStyle(
                                        color: tokens.canvas,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
