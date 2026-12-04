import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../widgets/tv_page_header.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_section_paging_view.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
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
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'UserContentFocusMemory',
  );
  final FocusNode _loginRefreshFocusNode = FocusNode(
    debugLabel: 'UserLoginRefresh',
  );
  final FocusNode _assetsEntryFocusNode = FocusNode(
    debugLabel: 'UserAssetsEntry',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;
  int _selectedTabIndex = 0;

  final List<({IconData icon, String label})> _tabs = const [
    (icon: Icons.history_rounded, label: '观看历史'),
    (icon: Icons.star_rounded, label: '我的收藏'),
    (icon: Icons.movie_filter_rounded, label: '我的追番'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final service = ref.read(navRailFocusServiceProvider);
        _navFocusService = service;
        _contentFocusRegistration = service.registerContentFocusCallback(
          _restoreContentFocus,
        );
      }
    });
  }

  @override
  void dispose() {
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    _contentFocusMemory.dispose();
    _loginRefreshFocusNode.dispose();
    _assetsEntryFocusNode.dispose();
    super.dispose();
  }

  bool _restoreContentFocus() {
    if (_contentFocusMemory.restore()) return true;
    final fallback = ref.read(authProvider).isLoggedIn
        ? _assetsEntryFocusNode
        : _loginRefreshFocusNode;
    if (!fallback.canRequestFocus) return false;
    fallback.requestFocus();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final tokens = TvDesignSystem.of(context);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(
        header: TvPageHeader(
          eyebrow: '我的空间',
          title: '个人中心',
          description: authState.isLoggedIn && authState.user != null
              ? '已登录 · ${authState.user!.uname}'
              : '登录后同步历史、收藏与追番',
          trailing: DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.glass,
              borderRadius: tokens.pillRadius,
              border: Border.all(color: tokens.hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    authState.isLoggedIn
                        ? Icons.verified_user_rounded
                        : Icons.person_outline_rounded,
                    size: 15,
                    color: authState.isLoggedIn
                        ? tokens.success
                        : tokens.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    authState.isLoggedIn ? '账号已连接' : '游客模式',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        body: _buildBody(authState),
      ),
    );
  }

  Widget _buildBody(dynamic authState) {
    if (authState.isCheckingLogin) {
      return const TvLoadingView(message: '正在核验登录状态...');
    }

    if (!authState.isLoggedIn || authState.user == null) {
      return TvLoginPanel(refreshFocusNode: _loginRefreshFocusNode);
    }

    final user = authState.user!;

    return TvSectionPagingView(
      key: _pagingKey,
      sections: [_buildUserOverviewSection(user), _buildUserAssetsSection()],
    );
  }

  Widget _buildUserOverviewSection(dynamic user) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TvUserHeader(user: user),
          const SizedBox(height: 22),
          TvButton(
            stableKey: 'user.assets.enter',
            variant: TvButtonVariant.outlined,
            autofocus: true,
            focusNode: _assetsEntryFocusNode,
            onClick: () {
              _pagingKey.currentState?.nextSection();
            },
            leading: const Icon(Icons.arrow_downward_rounded, size: 20),
            child: const Text('观看历史 · 我的收藏 · 我的追番'),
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
        TvTabRow(
          stableKey: 'user.assets.tabs',
          tabs: [
            for (final tab in _tabs)
              TvTabData(label: tab.label, icon: Icon(tab.icon, size: 16)),
          ],
          selectedIndex: _selectedTabIndex,
          autofocus: true,
          spacing: 12,
          onTabSelected: (index) {
            setState(() {
              _selectedTabIndex = index;
            });
          },
        ),

        const SizedBox(height: 16),

        Expanded(child: _buildCurrentTab(_selectedTabIndex)),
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
