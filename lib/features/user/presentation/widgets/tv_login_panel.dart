import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/tv_ui/tv_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../providers/auth_provider.dart';

/// TV 扫码登录面板
/// 遵守规范：
/// 1. 仅当用户真正进入此登录界面时才发起二维码请求，退出界面时自动注销轮询
/// 2. 深度自适应电视屏幕比例，使用紧凑弹性布局避免文字组件挤压溢出
class TvLoginPanel extends ConsumerStatefulWidget {
  final FocusNode? refreshFocusNode;

  const TvLoginPanel({super.key, this.refreshFocusNode});

  @override
  ConsumerState<TvLoginPanel> createState() => _TvLoginPanelState();
}

class _TvLoginPanelState extends ConsumerState<TvLoginPanel> {
  AuthNotifier? _authNotifier;

  @override
  void initState() {
    super.initState();
    _authNotifier = ref.read(authProvider.notifier);
    // 仅在打开登录界面且未拉取过有效二维码时按需发起请求
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = ref.read(authProvider);
      if (!auth.isLoggedIn && (auth.qrUrl.isEmpty || auth.isQrExpired)) {
        _authNotifier?.startQrLogin();
      }
    });
  }

  @override
  void dispose() {
    // 离开登录界面时停止后台无谓轮询，杜绝使用 unmounted ref
    _authNotifier?.stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final authState = ref.watch(authProvider);
    final size = MediaQuery.of(context).size;
    final bool isCompact = size.height <= 650;
    final double qrBoxSize = isCompact ? 168.0 : 200.0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 左侧：高清二维码与扫码状态
          Expanded(
            flex: 5,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 20 : 28,
                vertical: isCompact ? 16 : 22,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    tokens.surfaceRaised.withValues(alpha: 0.94),
                    tokens.surface.withValues(alpha: 0.88),
                  ],
                ),
                borderRadius: tokens.panelRadius,
                border: Border.all(color: tokens.hairline),
                boxShadow: [
                  BoxShadow(
                    color: tokens.shadow.withValues(alpha: 0.42),
                    blurRadius: 34,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 二维码容器
                  Container(
                    width: qrBoxSize,
                    height: qrBoxSize,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FC),
                      borderRadius: tokens.cardRadius,
                      boxShadow: [
                        BoxShadow(
                          color: tokens.shadow.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: tokens.cardRadius,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (authState.qrUrl.isNotEmpty)
                            QrImageView(
                              data: authState.qrUrl,
                              version: QrVersions.auto,
                              size: qrBoxSize,
                              padding: const EdgeInsets.all(10),
                              backgroundColor: Colors.white,
                            )
                          else
                            CircularProgressIndicator(color: tokens.accentCool),

                          // 二维码过期遮罩
                          if (authState.isQrExpired)
                            Container(
                              color: tokens.canvas.withValues(alpha: 0.82),
                              child: const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.refresh_rounded,
                                      size: 36,
                                      color: Color(0xFFF8F9FC),
                                    ),
                                    SizedBox(height: 6),
                                    Text(
                                      '二维码已过期',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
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
                  SizedBox(height: isCompact ? 12 : 18),

                  // 扫码状态提示
                  Text(
                    authState.qrMessage.isNotEmpty
                        ? authState.qrMessage
                        : '请使用 哔哩哔哩手机客户端 扫码登录',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: authState.isQrExpired
                          ? tokens.warning
                          : tokens.textPrimary,
                      fontSize: isCompact ? 13.5 : 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '打开哔哩哔哩手机客户端，点击右上角扫一扫',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: isCompact ? 11.5 : 12.5,
                    ),
                  ),
                  SizedBox(height: isCompact ? 14 : 18),

                  // 刷新二维码按键
                  TvButton(
                    stableKey: 'user.login.refreshQr',
                    focusNode: widget.refreshFocusNode,
                    variant: TvButtonVariant.text,
                    autofocus: true,
                    onClick: () =>
                        ref.read(authProvider.notifier).startQrLogin(),
                    leading: const Icon(Icons.refresh_rounded, size: 16),
                    child: const Text('刷新二维码'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 24),

          // 右侧：大屏登录权益说明
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '登录畅享完整大屏体验',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: isCompact ? 17 : 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: isCompact ? 12 : 16),
                _buildFeatureItem(
                  icon: Icons.hd_rounded,
                  title: '解锁 1080P60 / 4K 超清画质',
                  desc: '登录账号后自动适配电视屏幕最高支持的高清码率与原画画质',
                  isCompact: isCompact,
                ),
                SizedBox(height: isCompact ? 10 : 14),
                _buildFeatureItem(
                  icon: Icons.history_rounded,
                  title: '云端多端同步历史记录',
                  desc: '在手机、电脑观看的视频，随时在电视大屏无缝断点续播',
                  isCompact: isCompact,
                ),
                SizedBox(height: isCompact ? 10 : 14),
                _buildFeatureItem(
                  icon: Icons.star_rounded,
                  title: '同步个人收藏夹与稍后再看',
                  desc: '在大屏一键浏览播放个人收藏视频，大屏享受更沉浸',
                  isCompact: isCompact,
                ),
                SizedBox(height: isCompact ? 10 : 14),
                _buildFeatureItem(
                  icon: Icons.movie_filter_rounded,
                  title: '追番追剧追番剧集动态更新',
                  desc: '大屏快速追踪关注的番剧连载与影视最新剧集',
                  isCompact: isCompact,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String desc,
    required bool isCompact,
  }) {
    final tokens = TvDesignSystem.of(context);
    return Container(
      padding: EdgeInsets.all(isCompact ? 11 : 14),
      decoration: BoxDecoration(
        color: tokens.glass,
        borderRadius: tokens.cardRadius,
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: tokens.accent.withValues(alpha: 0.13),
              borderRadius: tokens.cardRadius,
            ),
            child: Icon(icon, color: tokens.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: isCompact ? 13.5 : 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: isCompact ? 11.5 : 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
