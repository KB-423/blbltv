import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../models/user/user_info_model.dart';
import '../../../../widgets/tv_image.dart';
import '../providers/auth_provider.dart';

/// TV 个人中心顶部用户信息栏（Cinema Liquid Glass v2 去厚边框通透排版）
class TvUserHeader extends ConsumerWidget {
  final UserInfoModel user;

  const TvUserHeader({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVip = user.vipStatus == 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
      decoration: TvTheme.cinemaGlassPanelDecoration(isFocused: false),
      child: Row(
        children: [
          // 柔和微光头像环
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isVip
                    ? TvTheme.vipGold.withValues(alpha: 0.65)
                    : Colors.white.withValues(alpha: 0.28),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipOval(
              child: SizedBox(
                width: 60,
                height: 60,
                child: user.face.isNotEmpty
                    ? TvImage(
                        imageUrl: user.face,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: Colors.white.withValues(alpha: 0.10),
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white70,
                          size: 32,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 20),

          // 昵称与克制低噪徽章
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      user.uname.isNotEmpty ? user.uname : '哔哩哔哩用户',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius:
                            BorderRadius.circular(TvTheme.radiusPill),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        'LV${user.currentLevel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isVip) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius:
                              BorderRadius.circular(TvTheme.radiusPill),
                          border: Border.all(
                            color: TvTheme.vipGold.withValues(alpha: 0.45),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          user.vipLabelText.isNotEmpty
                              ? user.vipLabelText
                              : '年度大会员',
                          style: const TextStyle(
                            color: TvTheme.vipGold,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'UID: ${user.mid}',
                      style: const TextStyle(
                        color: TvTheme.tvTextSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '·',
                        style: TextStyle(color: TvTheme.tvTextTertiary),
                      ),
                    ),
                    Text(
                      '硬币: ${user.money.toStringAsFixed(1)}',
                      style: const TextStyle(
                        color: TvTheme.tvTextSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 退出登录按钮（统一象牙纯白聚焦胶囊）
          TvFocusable(
            enableEffects: false,
            onSelect: () => _confirmLogout(context, ref),
            builder: (context, isFocused, child) {
              final fg = isFocused
                  ? TvTheme.tvFocusOnLight
                  : TvTheme.tvTextSecondary;
              return AnimatedScale(
                scale: isFocused ? 1.05 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: TvTheme.cinemaPillDecoration(
                    isFocused: isFocused,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: 16,
                        color: fg,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '退出登录',
                        style: TextStyle(
                          color: fg,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TvTheme.tvSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TvTheme.radiusCard),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.14),
            width: 1.0,
          ),
        ),
        title: const Text('退出登录', style: TextStyle(color: Colors.white)),
        content: const Text(
          '确定要退出当前哔哩哔哩账号登录吗？退出后将切回游客模式。',
          style: TextStyle(color: TvTheme.tvTextSecondary),
        ),
        actions: [
          TvFocusable(
            autofocus: true,
            enableEffects: false,
            onSelect: () => Navigator.of(ctx).pop(),
            builder: (context, isFocused, child) => AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: TvTheme.cinemaPillDecoration(isFocused: isFocused),
              child: Text(
                '取消',
                style: TextStyle(
                  color: isFocused ? TvTheme.tvFocusOnLight : Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            child: const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
          TvFocusable(
            enableEffects: false,
            onSelect: () {
              Navigator.of(ctx).pop();
              ref.read(authProvider.notifier).logout();
            },
            builder: (context, isFocused, child) => AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: isFocused ? Colors.white : Colors.red.shade800,
                borderRadius: BorderRadius.circular(TvTheme.radiusPill),
              ),
              child: Text(
                '确认退出',
                style: TextStyle(
                  color: isFocused ? TvTheme.tvFocusOnLight : Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            child: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
