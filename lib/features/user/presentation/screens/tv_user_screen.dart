import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_section_paging_view.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/auth_provider.dart';
import '../widgets/tv_bangumi_tab.dart';
import '../widgets/tv_favorites_tab.dart';
import '../widgets/tv_history_tab.dart';
import '../widgets/tv_login_panel.dart';
import '../widgets/tv_user_header.dart';

/// TV 个人中心屏幕 (Cinema Liquid Glass v2 大气影院片库风格)
class TvUserScreen extends ConsumerStatefulWidget {
  const TvUserScreen({super.key});

  @override
  ConsumerState<TvUserScreen> createState() => _TvUserScreenState();
}

class _TvUserScreenState extends ConsumerState<TvUserScreen> {
  final GlobalKey<TvSectionPagingViewState> _pagingKey =
      GlobalKey<TvSectionPagingViewState>();
  int _selectedTabIndex = 0;

  final List<({IconData icon, String label})> _tabs = const [
    (icon: Icons.history_rounded, label: '观看历史'),
    (icon: Icons.star_rounded, label: '我的收藏'),
    (icon: Icons.movie_filter_rounded, label: '我的追番'),
  ];

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return TvScaffold(
      header: Row(
        children: [
          Text(
            '个人中心',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          if (authState.isLoggedIn && authState.user != null) ...[
            const SizedBox(width: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(TvTheme.radiusPill),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 0.8,
                ),
              ),
              child: Text(
                '已登录 · ${authState.user!.uname}',
                style: const TextStyle(
                  color: TvTheme.tvTextSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
      body: _buildBody(authState),
    );
  }

  Widget _buildBody(dynamic authState) {
    if (authState.isCheckingLogin) {
      return const TvLoadingView(message: '正在核验登录状态...');
    }

    if (!authState.isLoggedIn || authState.user == null) {
      return const TvLoginPanel();
    }

    final user = authState.user!;

    return TvSectionPagingView(
      key: _pagingKey,
      sections: [
        _buildUserOverviewSection(user),
        _buildUserAssetsSection(),
      ],
    );
  }

  Widget _buildUserOverviewSection(dynamic user) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TvUserHeader(user: user),
          const SizedBox(height: 22),
          TvFocusable(
            autofocus: true,
            enableEffects: false,
            onSelect: () {
              _pagingKey.currentState?.nextSection();
            },
            builder: (context, isFocused, child) {
              final fg = isFocused
                  ? TvTheme.tvFocusOnLight
                  : Colors.white.withValues(alpha: 0.86);
              return AnimatedScale(
                scale: isFocused ? 1.02 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                  decoration: TvTheme.cinemaPillDecoration(
                    isFocused: isFocused,
                    radius: TvTheme.radiusCard,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.arrow_downward_rounded,
                        color: fg,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '观看历史 · 我的收藏 · 我的追番',
                          style: TextStyle(
                            color: fg,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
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

  Widget _buildUserAssetsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 统一单色液态玻璃分类标签栏（彻底去除粉渐变/白块反差混杂）
        Row(
          children: List.generate(_tabs.length, (index) {
            final tab = _tabs[index];
            final isSelected = _selectedTabIndex == index;

            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TvFocusable(
                autofocus: index == 0,
                enableEffects: false,
                onSelect: () {
                  setState(() {
                    _selectedTabIndex = index;
                  });
                },
                builder: (context, isFocused, child) {
                  final Color fgColor = isFocused
                      ? TvTheme.tvFocusOnLight
                      : (isSelected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.65));

                  return AnimatedScale(
                    scale: isFocused ? 1.05 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: TvTheme.cinemaPillDecoration(
                        isFocused: isFocused,
                        isSelected: isSelected,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            tab.icon,
                            size: 16,
                            color: fgColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            tab.label,
                            style: TextStyle(
                              color: fgColor,
                              fontSize: 14,
                              fontWeight: (isSelected || isFocused)
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: const SizedBox.shrink(),
              ),
            );
          }),
        ),

        const SizedBox(height: 16),

        Expanded(
          child: _buildCurrentTab(_selectedTabIndex),
        ),
      ],
    );
  }

  Widget _buildCurrentTab(int index) {
    switch (index) {
      case 0:
        return const TvHistoryTab();
      case 1:
        return const TvFavoritesTab();
      case 2:
        return const TvBangumiTab();
      default:
        return const SizedBox.shrink();
    }
  }
}
