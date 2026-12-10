import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../providers/auth_provider.dart';
import '../widgets/tv_login_panel.dart';

/// 独立大屏扫码登录页面（脱离顶栏 Shell，避免与「历史/个人中心」顶栏混淆）
class TvLoginScreen extends ConsumerStatefulWidget {
  const TvLoginScreen({super.key});

  @override
  ConsumerState<TvLoginScreen> createState() => _TvLoginScreenState();
}

class _TvLoginScreenState extends ConsumerState<TvLoginScreen> {
  final FocusNode _refreshFocusNode = FocusNode(debugLabel: 'StandaloneLoginRefresh');
  bool _hasPopped = false;

  @override
  void dispose() {
    _refreshFocusNode.dispose();
    super.dispose();
  }

  void _popBack() {
    if (_hasPopped || !mounted) return;
    _hasPopped = true;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else if (context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);

    ref.listen(authProvider.select((s) => s.isLoggedIn), (prev, loggedIn) {
      if (loggedIn && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _popBack();
        });
      }
    });

    return TvBackRoot(
      child: Scaffold(
        backgroundColor: tokens.canvas,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(tokens.pageInset),
            child: TvLoginPanel(refreshFocusNode: _refreshFocusNode, autofocus: true),
          ),
        ),
      ),
    );
  }
}
