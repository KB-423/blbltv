import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/tv_design_system.dart';
import '../../tv_focus/tv_focus.dart';
import '../foundation/tv_foundation.dart';

/// 右侧选项列表项语义模型（完全业务无关）。
@immutable
class TvRightOptionItem {
  final String stableKey;
  final String label;
  final String? badgeText;
  final bool muted;
  final bool selected;
  final bool autofocus;
  final IconData? trailingIcon;
  final VoidCallback onSelect;

  const TvRightOptionItem({
    required this.stableKey,
    required this.label,
    this.badgeText,
    this.muted = false,
    this.selected = false,
    this.autofocus = false,
    this.trailingIcon,
    required this.onSelect,
  });
}

/// 右侧选项栈统一圆角矩形条目（4px 圆角、获焦反色、选中勾选、状态角标）。
class TvRightOptionTile extends StatelessWidget {
  final TvRightOptionItem item;
  final FocusNode? focusNode;
  final bool? autofocusOverride;
  final double width;

  const TvRightOptionTile({
    super.key,
    required this.item,
    this.focusNode,
    this.autofocusOverride,
    this.width = 280.0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: item.stableKey,
      focusNode: focusNode,
      autofocus: autofocusOverride ?? item.autofocus,
      enableEffects: false,
      onSelect: item.onSelect,
      builder: (context, focused, _) {
        // 仅当前获焦项为纯白色；已生效但未获焦项保持灰黑底色，仅以柔和勾选态区分
        final bgColor = focused
            ? tokens.focusFill
            : tokens.surfaceRaised.withValues(alpha: 0.88);
        final fgColor = focused
            ? tokens.canvas
            : item.muted
            ? tokens.textMuted
            : item.selected
            ? tokens.textPrimary
            : tokens.textPrimary.withValues(alpha: 0.9);
        final badgeBg = focused
            ? tokens.canvas.withValues(alpha: 0.14)
            : (item.muted
                  ? tokens.warning.withValues(alpha: 0.16)
                  : tokens.accent.withValues(alpha: 0.18));
        final badgeFg = focused
            ? tokens.canvas
            : (item.muted ? tokens.warning : tokens.accent);

        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 14,
                    fontWeight: (focused || item.selected)
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
              if (item.badgeText != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    item.badgeText!,
                    style: TextStyle(
                      color: badgeFg,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (item.trailingIcon != null) ...[
                const SizedBox(width: 6),
                Icon(item.trailingIcon, size: 18, color: fgColor),
              ] else if (item.selected) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: focused ? tokens.canvas : tokens.accent,
                ),
              ],
            ],
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}

/// 右侧透明垂直选项列表（自动保障唯一 `autofocus`、边缘锁定与懒加载滚动）。
class TvRightOptionList extends StatefulWidget {
  final String groupKey;
  final List<TvRightOptionItem> items;
  final FocusNode? entryFocusNode;
  final double tileWidth;
  final double spacing;
  final TvLazyListState? listState;

  const TvRightOptionList({
    super.key,
    required this.groupKey,
    required this.items,
    this.entryFocusNode,
    this.tileWidth = 280.0,
    this.spacing = 8.0,
    this.listState,
  });

  /// 解析唯一的默认落焦项索引：
  /// 1. 显式 `autofocus == true` 的第一项；
  /// 2. 否则 `selected == true` 的第一项；
  /// 3. 否则回退至第 0 项（列表非空时）。
  static int resolveEntryIndex(List<TvRightOptionItem> items) {
    if (items.isEmpty) return -1;
    final explicit = items.indexWhere((e) => e.autofocus);
    if (explicit >= 0) return explicit;
    final selected = items.indexWhere((e) => e.selected);
    if (selected >= 0) return selected;
    return 0;
  }

  @override
  State<TvRightOptionList> createState() => _TvRightOptionListState();
}

class _TvRightOptionListState extends State<TvRightOptionList> {
  TvLazyListState? _ownedListState;

  TvLazyListState get _effectiveListState =>
      widget.listState ?? (_ownedListState ??= TvLazyListState());

  @override
  void dispose() {
    _ownedListState?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entryIndex = TvRightOptionList.resolveEntryIndex(widget.items);
    return TvLazyColumn(
      state: _effectiveListState,
      itemCount: widget.items.length,
      spacing: widget.spacing,
      focusGroupKey: widget.groupKey,
      memoryKey: widget.groupKey,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.stop,
      itemBuilder: (context, index) {
        final isEntry = index == entryIndex;
        return Align(
          alignment: Alignment.centerRight,
          child: TvRightOptionTile(
            item: widget.items[index],
            width: widget.tileWidth,
            autofocusOverride: isEntry,
            focusNode: isEntry ? widget.entryFocusNode : null,
          ),
        );
      },
    );
  }
}

/// 右侧详情 / 信息卡片（统一标题、元数据行、正文简介与关闭按钮焦点组）。
class TvRightInfoCard extends StatelessWidget {
  final String groupKey;
  final String title;
  final List<String> metadataLines;
  final String? body;
  final String closeStableKey;
  final String closeLabel;
  final VoidCallback onClose;
  final FocusNode? entryFocusNode;
  final double cardWidth;
  final double closeButtonWidth;

  const TvRightInfoCard({
    super.key,
    required this.groupKey,
    required this.title,
    this.metadataLines = const [],
    this.body,
    required this.closeStableKey,
    this.closeLabel = '关闭',
    required this.onClose,
    this.entryFocusNode,
    this.cardWidth = 300.0,
    this.closeButtonWidth = 280.0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final trimmedBody = body?.trim();
    return TvFocusGroup(
      stableKey: groupKey,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.stop,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: cardWidth,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.surfaceRaised.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (var i = 0; i < metadataLines.length; i++) ...[
                  SizedBox(height: i == 0 ? 6 : 4),
                  Text(
                    metadataLines[i],
                    style: TextStyle(
                      color: i == 0 ? tokens.textSecondary : tokens.textMuted,
                      fontSize: i == 0 ? 12.5 : 12,
                    ),
                  ),
                ],
                if (trimmedBody != null && trimmedBody.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    trimmedBody,
                    maxLines: 8,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary.withValues(alpha: 0.86),
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          TvRightOptionTile(
            focusNode: entryFocusNode,
            width: closeButtonWidth,
            autofocusOverride: true,
            item: TvRightOptionItem(
              stableKey: closeStableKey,
              label: closeLabel,
              autofocus: true,
              onSelect: onClose,
            ),
          ),
        ],
      ),
    );
  }
}

/// 右侧透明内容区统一停靠外框（垂直居中靠右、安全边距与限高）。
class TvRightSheetFrame extends StatelessWidget {
  final Widget child;
  final double rightInset;
  final double verticalInset;
  final double maxWidth;
  final double maxHeightFraction;

  const TvRightSheetFrame({
    super.key,
    required this.child,
    this.rightInset = 40.0,
    this.verticalInset = 44.0,
    this.maxWidth = 320.0,
    this.maxHeightFraction = 0.74,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxHeight = (screenHeight * maxHeightFraction).clamp(240.0, 560.0);
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: EdgeInsets.only(
          right: rightInset,
          top: verticalInset,
          bottom: verticalInset,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: maxHeight,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 单级右侧透明模态路由工厂。
abstract final class TvRightSheetRoute {
  static TvModalOverlayRoute<void> single({
    required String scopeKey,
    required VoidCallback onClose,
    required Widget Function(BuildContext context, FocusNode entryFocusNode)
    builder,
    String? routeName,
    double rightInset = 40.0,
    double verticalInset = 44.0,
    double maxWidth = 320.0,
    double maxHeightFraction = 0.74,
  }) {
    late final TvModalOverlayRoute<void> route;
    route = TvModalOverlayRoute<void>(
      scopeKey: scopeKey,
      onMenuClose: onClose,
      overlayBarrierColor: Colors.transparent,
      slideBeginOffset: const Offset(0.08, 0),
      settings: RouteSettings(name: routeName ?? scopeKey),
      builder: (_) => _TvSingleRightSheetHost(
        onClose: onClose,
        rightInset: rightInset,
        verticalInset: verticalInset,
        maxWidth: maxWidth,
        maxHeightFraction: maxHeightFraction,
        builder: builder,
      ),
    );
    return route;
  }
}

class _TvSingleRightSheetHost extends StatefulWidget {
  final VoidCallback onClose;
  final double rightInset;
  final double verticalInset;
  final double maxWidth;
  final double maxHeightFraction;
  final Widget Function(BuildContext context, FocusNode entryFocusNode) builder;

  const _TvSingleRightSheetHost({
    required this.onClose,
    required this.rightInset,
    required this.verticalInset,
    required this.maxWidth,
    required this.maxHeightFraction,
    required this.builder,
  });

  @override
  State<_TvSingleRightSheetHost> createState() =>
      _TvSingleRightSheetHostState();
}

class _TvSingleRightSheetHostState extends State<_TvSingleRightSheetHost> {
  final FocusNode _entryFocusNode = FocusNode(
    debugLabel: 'TvRightSheetEntryFocus',
  );
  bool _isClosing = false;

  void _handleClose() {
    if (_isClosing) return;
    _isClosing = true;
    widget.onClose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _entryFocusNode.canRequestFocus) {
        _entryFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _entryFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TvBackHandler(
      enabled: true,
      onBack: _handleClose,
      child: TvRightSheetFrame(
        rightInset: widget.rightInset,
        verticalInset: widget.verticalInset,
        maxWidth: widget.maxWidth,
        maxHeightFraction: widget.maxHeightFraction,
        child: widget.builder(context, _entryFocusNode),
      ),
    );
  }
}

/// 支持 L1 → L2 真子路由入栈的右侧透明选项栈组件。
///
/// 内嵌独立子 [Navigator]，每个层级持有独立的 [TvFocusScope] 与入口 [FocusNode]：
/// - 推入 L2 时自动隐藏并失活 L1 焦点域；
/// - 返回键按 L2 → L1 → [onClose] 逐级回退，并在 L2 退回 L1 时自动恢复焦点；
/// - 动画自动尊重系统减少动画设置（[resolveTvMotion]）。
class TvRightSheetStack<TSubPage> extends StatefulWidget {
  final String rootScopeKey;
  final String Function(TSubPage subPage) subPageScopeKey;
  final String? rootRouteName;
  final String Function(TSubPage subPage)? subPageRouteName;
  final ValueListenable<bool>? parentActiveListenable;
  final Widget Function(
    BuildContext context,
    FocusNode entryFocusNode,
    ValueChanged<TSubPage> pushSubPage,
  )
  rootBuilder;
  final Widget Function(
    BuildContext context,
    TSubPage subPage,
    FocusNode entryFocusNode,
    VoidCallback popSubPage,
  )
  subPageBuilder;
  final VoidCallback onClose;
  final double rightInset;
  final double verticalInset;
  final double maxWidth;
  final double maxHeightFraction;

  const TvRightSheetStack({
    super.key,
    required this.rootScopeKey,
    required this.subPageScopeKey,
    this.rootRouteName,
    this.subPageRouteName,
    this.parentActiveListenable,
    required this.rootBuilder,
    required this.subPageBuilder,
    required this.onClose,
    this.rightInset = 40.0,
    this.verticalInset = 44.0,
    this.maxWidth = 320.0,
    this.maxHeightFraction = 0.74,
  });

  /// 构造承载多级右侧选项栈的透明模态路由。
  static TvModalOverlayRoute<void> buildRoute<TSubPage>({
    required String scopeKey,
    required String rootScopeKey,
    required String Function(TSubPage subPage) subPageScopeKey,
    String? routeName,
    String? rootRouteName,
    String Function(TSubPage subPage)? subPageRouteName,
    required Widget Function(
      BuildContext context,
      FocusNode entryFocusNode,
      ValueChanged<TSubPage> pushSubPage,
    )
    rootBuilder,
    required Widget Function(
      BuildContext context,
      TSubPage subPage,
      FocusNode entryFocusNode,
      VoidCallback popSubPage,
    )
    subPageBuilder,
    required VoidCallback onClose,
    double rightInset = 40.0,
    double verticalInset = 44.0,
    double maxWidth = 320.0,
    double maxHeightFraction = 0.74,
  }) {
    late final TvModalOverlayRoute<void> route;
    route = TvModalOverlayRoute<void>(
      scopeKey: scopeKey,
      onMenuClose: onClose,
      overlayBarrierColor: Colors.transparent,
      slideBeginOffset: const Offset(0.08, 0),
      settings: RouteSettings(name: routeName ?? scopeKey),
      builder: (_) => TvRightSheetStack<TSubPage>(
        rootScopeKey: rootScopeKey,
        subPageScopeKey: subPageScopeKey,
        rootRouteName: rootRouteName,
        subPageRouteName: subPageRouteName,
        parentActiveListenable: route.routeActiveListenable,
        rootBuilder: rootBuilder,
        subPageBuilder: subPageBuilder,
        onClose: onClose,
        rightInset: rightInset,
        verticalInset: verticalInset,
        maxWidth: maxWidth,
        maxHeightFraction: maxHeightFraction,
      ),
    );
    return route;
  }

  @override
  State<TvRightSheetStack<TSubPage>> createState() =>
      _TvRightSheetStackState<TSubPage>();
}

class _TvRightSheetStackState<TSubPage>
    extends State<TvRightSheetStack<TSubPage>> {
  final GlobalKey<NavigatorState> _subNavKey = GlobalKey<NavigatorState>();
  final ValueNotifier<int> _stackDepthNotifier = ValueNotifier<int>(1);

  @override
  void dispose() {
    _stackDepthNotifier.dispose();
    super.dispose();
  }

  void _pushSubPage(TSubPage subPage) {
    final nav = _subNavKey.currentState;
    if (nav == null) return;
    nav.push<void>(
      _buildSubPageRoute(
        name:
            widget.subPageRouteName?.call(subPage) ??
            widget.subPageScopeKey(subPage),
        builder: (_) => _TvRightSheetPageHost(
          scopeKey: widget.subPageScopeKey(subPage),
          parentActiveListenable: widget.parentActiveListenable,
          builder: (ctx, focusNode) =>
              widget.subPageBuilder(ctx, subPage, focusNode, _popSubPage),
        ),
      ),
    );
  }

  void _popSubPage() {
    final nav = _subNavKey.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else {
      widget.onClose();
    }
  }

  void _handleBack() {
    final nav = _subNavKey.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
      return;
    }
    widget.onClose();
  }

  PageRoute<void> _buildSubPageRoute({
    required String name,
    required WidgetBuilder builder,
  }) {
    return PageRouteBuilder<void>(
      opaque: false,
      maintainState: true,
      settings: RouteSettings(name: name),
      transitionDuration: const Duration(milliseconds: 140),
      reverseTransitionDuration: const Duration(milliseconds: 110),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.08, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return TvBackHandler(
      enabled: true,
      onBack: _handleBack,
      child: TvRightSheetFrame(
        rightInset: widget.rightInset,
        verticalInset: widget.verticalInset,
        maxWidth: widget.maxWidth,
        maxHeightFraction: widget.maxHeightFraction,
        child: Navigator(
          key: _subNavKey,
          observers: [_TvSubNavObserver(_stackDepthNotifier)],
          onGenerateRoute: (_) => _buildSubPageRoute(
            name: widget.rootRouteName ?? widget.rootScopeKey,
            builder: (_) => _TvRightSheetPageHost(
              scopeKey: widget.rootScopeKey,
              parentActiveListenable: widget.parentActiveListenable,
              builder: (ctx, focusNode) =>
                  widget.rootBuilder(ctx, focusNode, _pushSubPage),
            ),
          ),
        ),
      ),
    );
  }
}

class _TvSubNavObserver extends NavigatorObserver {
  final ValueNotifier<int> depthNotifier;
  int _depth = 0;

  _TvSubNavObserver(this.depthNotifier);

  void _sync() {
    if (depthNotifier.value != _depth) {
      depthNotifier.value = _depth;
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _depth++;
    _sync();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_depth > 0) _depth--;
    _sync();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_depth > 0) _depth--;
    _sync();
  }
}

class _TvRightSheetPageHost extends StatefulWidget {
  final String scopeKey;
  final ValueListenable<bool>? parentActiveListenable;
  final Widget Function(BuildContext context, FocusNode entryFocusNode) builder;

  const _TvRightSheetPageHost({
    required this.scopeKey,
    this.parentActiveListenable,
    required this.builder,
  });

  @override
  State<_TvRightSheetPageHost> createState() => _TvRightSheetPageHostState();
}

class _TvRightSheetPageHostState extends State<_TvRightSheetPageHost> {
  final FocusNode _entryFocusNode = FocusNode(
    debugLabel: 'TvRightSheetSubPageEntryFocus',
  );
  bool _wasCurrent = false;

  @override
  void initState() {
    super.initState();
    _scheduleEntryFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (isCurrent && !_wasCurrent) {
      _scheduleEntryFocus();
    }
    _wasCurrent = isCurrent;
  }

  @override
  void dispose() {
    _entryFocusNode.dispose();
    super.dispose();
  }

  void _scheduleEntryFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
      if (!isCurrent) return;
      if (_entryFocusNode.canRequestFocus) {
        _entryFocusNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;

    Widget buildScoped(bool parentActive) {
      final scopeActive = isCurrent && parentActive;
      return Visibility(
        visible: isCurrent,
        maintainState: true,
        child: TvFocusScope(
          stableKey: widget.scopeKey,
          active: scopeActive,
          modal: true,
          capturesFocus: true,
          child: widget.builder(context, _entryFocusNode),
        ),
      );
    }

    final parentListenable = widget.parentActiveListenable;
    if (parentListenable != null) {
      return ValueListenableBuilder<bool>(
        valueListenable: parentListenable,
        builder: (_, parentActive, _) => buildScoped(parentActive),
      );
    }
    return buildScoped(TvFocusScope.maybeOf(context)?.focusActive ?? true);
  }
}

/// 居中扫码模态对话框（基于 [TvModalOverlayRoute] + [TvDesignSystem]）。
class TvQrDialog extends StatefulWidget {
  final String title;
  final String qrData;
  final String? subtitle;
  final String closeLabel;
  final String closeStableKey;
  final VoidCallback onClose;

  const TvQrDialog({
    super.key,
    required this.title,
    required this.qrData,
    this.subtitle,
    this.closeLabel = '关闭',
    this.closeStableKey = 'tv.qr.close',
    required this.onClose,
  });

  static TvModalOverlayRoute<void> buildRoute({
    required String scopeKey,
    required String title,
    required String qrData,
    String? subtitle,
    String closeLabel = '关闭',
    String closeStableKey = 'tv.qr.close',
    String? routeName,
    required VoidCallback onClose,
  }) {
    return TvModalOverlayRoute<void>(
      scopeKey: scopeKey,
      overlayBarrierColor: Colors.black.withValues(alpha: 0.62),
      slideBeginOffset: Offset.zero,
      onMenuClose: onClose,
      settings: RouteSettings(name: routeName ?? scopeKey),
      builder: (_) => TvQrDialog(
        title: title,
        qrData: qrData,
        subtitle: subtitle,
        closeLabel: closeLabel,
        closeStableKey: closeStableKey,
        onClose: onClose,
      ),
    );
  }

  @override
  State<TvQrDialog> createState() => _TvQrDialogState();
}

class _TvQrDialogState extends State<TvQrDialog> {
  final FocusNode _closeFocusNode = FocusNode(debugLabel: 'TvQrDialogClose');
  bool _isClosing = false;

  void _handleClose() {
    if (_isClosing) return;
    _isClosing = true;
    widget.onClose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _closeFocusNode.canRequestFocus) {
        _closeFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _closeFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final subtitle = widget.subtitle;
    return TvBackHandler(
      enabled: true,
      onBack: _handleClose,
      child: Center(
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tokens.surfaceRaised.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.title,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens.focusFill,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: QrImageView(
                  data: widget.qrData,
                  version: QrVersions.auto,
                  size: 168,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TvRightOptionTile(
                focusNode: _closeFocusNode,
                autofocusOverride: true,
                item: TvRightOptionItem(
                  stableKey: widget.closeStableKey,
                  label: widget.closeLabel,
                  autofocus: true,
                  onSelect: _handleClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
