import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/auth_state.dart';
import '../widgets/tv_bangumi_tab.dart';
import '../widgets/tv_favorites_tab.dart';
import '../widgets/tv_history_tab.dart';
import '../widgets/tv_login_panel.dart';

/// TV 历史 / 收藏 / 追番片库屏幕：进入后直出内容，无冗余标题与二级入口按钮。
class TvUserScreen extends ConsumerStatefulWidget {
  const TvUserScreen({super.key});

  @override
  ConsumerState<TvUserScreen> createState() => _TvUserScreenState();
}

class _TvUserScreenState extends ConsumerState<TvUserScreen> {
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'UserContentFocusMemory',
  );
  final FocusNode _loginRefreshFocusNode = FocusNode(debugLabel: 'UserLoginRefresh');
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
        _contentFocusRegistration = service.registerContentFocusCallback(_restoreContentFocus);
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
    super.dispose();
  }

  bool _restoreContentFocus() {
    if (_contentFocusMemory.restore()) return true;
    final authState = ref.read(authProvider);
    if (!authState.isLoggedIn && _loginRefreshFocusNode.canRequestFocus) {
      _loginRefreshFocusNode.requestFocus();
      return true;
    }
    if (authState.isLoggedIn) {
      return TvFocusRuntime.current?.focusGroupByKey('user.assets.tabs') ?? false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(body: _buildBody(authState)),
    );
  }

  Widget _buildBody(AuthState authState) {
    if (authState.isCheckingLogin) {
      return const TvLoadingView(message: '正在核验登录状态...');
    }

    if (!authState.isLoggedIn || authState.user == null) {
      return TvLoginPanel(refreshFocusNode: _loginRefreshFocusNode);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TvTabRow(
          stableKey: 'user.assets.tabs',
          tabs: [
            for (final tab in _tabs) TvTabData(label: tab.label, icon: Icon(tab.icon, size: 16)),
          ],
          selectedIndex: _selectedTabIndex,
          autofocus: false,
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
