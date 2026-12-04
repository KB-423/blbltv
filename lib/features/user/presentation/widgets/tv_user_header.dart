import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../models/user/user_info_model.dart';
import '../../../../widgets/tv_image.dart';
import '../providers/auth_provider.dart';

/// TV 个人中心顶部用户信息栏（Cinema Liquid Glass v2 去厚边框通透排版）
class TvUserHeader extends ConsumerWidget {
  final UserInfoModel user;

  const TvUserHeader({super.key, required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVip = user.vipStatus == 1;
    final tokens = TvDesignSystem.of(context);

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(26, 22, 26, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              tokens.accent.withValues(alpha: 0.10),
              tokens.surfaceRaised,
            ),
            tokens.surface.withValues(alpha: 0.92),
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
      child: Row(
        children: [
          // 柔和微光头像环
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isVip
                    ? tokens.warning.withValues(alpha: 0.72)
                    : tokens.accentCool.withValues(alpha: 0.50),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: tokens.shadow.withValues(alpha: 0.45),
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
                    ? TvImage(imageUrl: user.face, fit: BoxFit.cover)
                    : Container(
                        color: tokens.glass,
                        child: Icon(
                          Icons.person_rounded,
                          color: tokens.textSecondary,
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
                      style: TextStyle(
                        color: tokens.textPrimary,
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
                        color: tokens.glass,
                        borderRadius: tokens.pillRadius,
                        border: Border.all(color: tokens.hairline),
                      ),
                      child: Text(
                        'LV${user.currentLevel}',
                        style: TextStyle(
                          color: tokens.textSecondary,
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
                          color: tokens.warning.withValues(alpha: 0.12),
                          borderRadius: tokens.pillRadius,
                          border: Border.all(
                            color: tokens.warning.withValues(alpha: 0.45),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          user.vipLabelText.isNotEmpty
                              ? user.vipLabelText
                              : '年度大会员',
                          style: TextStyle(
                            color: tokens.warning,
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
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '·',
                        style: TextStyle(color: tokens.textMuted),
                      ),
                    ),
                    Text(
                      '硬币: ${user.money.toStringAsFixed(1)}',
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 退出登录按钮（统一象牙纯白聚焦胶囊）
          TvOutlinedButton(
            stableKey: 'user.logout',
            onClick: () => _confirmLogout(context, ref),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.logout_rounded, size: 16),
                SizedBox(width: 7),
                Text('退出登录'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    final tokens = TvDesignSystem.of(context);
    showDialog(
      context: context,
      builder: (ctx) => TvFocusScope(
        stableKey: 'modal.user.logout',
        modal: true,
        capturesFocus: true,
        child: AlertDialog(
          backgroundColor: tokens.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: tokens.panelRadius,
            side: BorderSide(color: tokens.hairline),
          ),
          title: Text('退出登录', style: TextStyle(color: tokens.textPrimary)),
          content: Text(
            '确定要退出当前哔哩哔哩账号登录吗？退出后将切回游客模式。',
            style: TextStyle(color: tokens.textSecondary),
          ),
          actions: [
            TvButton(
              stableKey: 'user.logout.cancel',
              variant: TvButtonVariant.text,
              autofocus: true,
              onClick: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            const SizedBox(width: 8),
            TvButton(
              stableKey: 'user.logout.confirm',
              onClick: () {
                Navigator.of(ctx).pop();
                ref.read(authProvider.notifier).logout();
              },
              child: const Text('确认退出'),
            ),
          ],
        ),
      ),
    );
  }
}
