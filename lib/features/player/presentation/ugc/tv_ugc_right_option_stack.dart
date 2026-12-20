import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/danmaku/danmaku_settings_provider.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import 'tv_ugc_player_contract.dart';

/// 右侧透明垂直选项栈类型
enum TvUgcRightSheetKind { quality, speed, collection, detail, settings }

/// 设置一级菜单可推入的二级子路由类型
enum _SettingsSubPage { playMode, danmaku, cdnLine }

/// 右侧透明垂直选项栈（通过 [TvModalOverlayRoute] 独立透明路由承载，
/// 内嵌子 [Navigator] 实现 L1 → L2 真子路由入栈覆盖、独立 Scope 与逐级返焦）。
class TvUgcRightOptionStack extends ConsumerStatefulWidget {
  final TvUgcRightSheetKind kind;
  final ValueListenable<TvUgcPlayerData> dataListenable;
  final ValueListenable<bool>? parentActiveListenable;
  final TvUgcPlayerActions actions;
  final VoidCallback onClose;

  const TvUgcRightOptionStack({
    super.key,
    required this.kind,
    required this.dataListenable,
    this.parentActiveListenable,
    required this.actions,
    required this.onClose,
  });

  /// 构造供播放器推入的透明模态路由，提供强焦点域隔离与路由级按键屏障。
  static TvModalOverlayRoute<void> buildRoute({
    required TvUgcRightSheetKind kind,
    required ValueListenable<TvUgcPlayerData> dataListenable,
    required TvUgcPlayerActions actions,
    required VoidCallback onClose,
  }) {
    late final TvModalOverlayRoute<void> route;
    route = TvModalOverlayRoute<void>(
      scopeKey: 'ugc.right.stack.${kind.name}',
      onMenuClose: onClose,
      settings: RouteSettings(name: '/ugc/right_sheet/${kind.name}'),
      builder: (_) => TvUgcRightOptionStack(
        kind: kind,
        dataListenable: dataListenable,
        parentActiveListenable: route.routeActiveListenable,
        actions: actions,
        onClose: onClose,
      ),
    );
    return route;
  }

  @override
  ConsumerState<TvUgcRightOptionStack> createState() =>
      _TvUgcRightOptionStackState();
}

class _TvUgcRightOptionStackState extends ConsumerState<TvUgcRightOptionStack> {
  final GlobalKey<NavigatorState> _subNavKey = GlobalKey<NavigatorState>();

  void _openSubPage(_SettingsSubPage sub) {
    final nav = _subNavKey.currentState;
    if (nav == null) return;
    nav.push<void>(
      _buildSubPageRoute(
        name: '/ugc/right_sheet/settings/${sub.name}',
        builder: (_) => _RightSheetSubRoutePage(
          scopeKey: 'ugc.right.stack.settings.${sub.name}',
          kind: widget.kind,
          subPage: sub,
          dataListenable: widget.dataListenable,
          parentActiveListenable: widget.parentActiveListenable,
          actions: widget.actions,
          onOpenSubPage: _openSubPage,
          onPopSubPage: _popSubPage,
          onCloseSheet: widget.onClose,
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
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(right: 40, top: 44, bottom: 44),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320, maxHeight: 560),
            // 背景完全透明，无底板容器；由独立子 Navigator 管理 L1/L2 子路由
            child: Navigator(
              key: _subNavKey,
              onGenerateRoute: (_) => _buildSubPageRoute(
                name: '/ugc/right_sheet/${widget.kind.name}/l1',
                builder: (_) => _RightSheetSubRoutePage(
                  scopeKey: 'ugc.right.stack.${widget.kind.name}.l1',
                  kind: widget.kind,
                  subPage: null,
                  dataListenable: widget.dataListenable,
                  parentActiveListenable: widget.parentActiveListenable,
                  actions: widget.actions,
                  onOpenSubPage: _openSubPage,
                  onPopSubPage: _popSubPage,
                  onCloseSheet: widget.onClose,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单个右侧子路由页面（L1 或 L2），持有独立 [TvFocusScope]、独立 [TvLazyListState]
/// 与独立入口 [FocusNode]，被二级子路由覆盖时自动隐藏并失活。
class _RightSheetSubRoutePage extends ConsumerStatefulWidget {
  final String scopeKey;
  final TvUgcRightSheetKind kind;
  final _SettingsSubPage? subPage;
  final ValueListenable<TvUgcPlayerData> dataListenable;
  final ValueListenable<bool>? parentActiveListenable;
  final TvUgcPlayerActions actions;
  final ValueChanged<_SettingsSubPage> onOpenSubPage;
  final VoidCallback onPopSubPage;
  final VoidCallback onCloseSheet;

  const _RightSheetSubRoutePage({
    required this.scopeKey,
    required this.kind,
    required this.subPage,
    required this.dataListenable,
    this.parentActiveListenable,
    required this.actions,
    required this.onOpenSubPage,
    required this.onPopSubPage,
    required this.onCloseSheet,
  });

  @override
  ConsumerState<_RightSheetSubRoutePage> createState() =>
      _RightSheetSubRoutePageState();
}

class _RightSheetSubRoutePageState
    extends ConsumerState<_RightSheetSubRoutePage> {
  final TvLazyListState _listState = TvLazyListState();
  final FocusNode _entryFocusNode = FocusNode(
    debugLabel: 'UgcRightSubRouteEntryFocus',
  );

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _scheduleEntryFocus();
  }

  @override
  void dispose() {
    _entryFocusNode.dispose();
    _listState.dispose();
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
    final danmaku = ref.watch(danmakuSettingsProvider);
    final danmakuNotifier = ref.read(danmakuSettingsProvider.notifier);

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
          child: ValueListenableBuilder<TvUgcPlayerData>(
            valueListenable: widget.dataListenable,
            builder: (context, data, _) {
              return _buildContent(data, danmaku, danmakuNotifier);
            },
          ),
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

  Widget _buildContent(
    TvUgcPlayerData data,
    DanmakuSettings danmaku,
    DanmakuSettingsNotifier danmakuNotifier,
  ) {
    if (widget.kind == TvUgcRightSheetKind.settings && widget.subPage != null) {
      return _buildSettingsSubPage(
        widget.subPage!,
        data,
        danmaku,
        danmakuNotifier,
      );
    }
    switch (widget.kind) {
      case TvUgcRightSheetKind.quality:
        return _buildQualityList(data);
      case TvUgcRightSheetKind.speed:
        return _buildSpeedList(data);
      case TvUgcRightSheetKind.collection:
        return _buildCollectionList(data);
      case TvUgcRightSheetKind.detail:
        return _buildDetailPanel(data);
      case TvUgcRightSheetKind.settings:
        return _buildSettingsRoot(data, danmaku);
    }
  }

  Widget _buildQualityList(TvUgcPlayerData data) {
    final qualities = data.qualities;
    if (qualities.isEmpty) {
      return _buildVerticalOptions([
        _RightOptionItem(
          stableKey: 'ugc.q.empty',
          label: '暂无可选画质',
          selected: true,
          autofocus: true,
          onSelect: widget.onCloseSheet,
        ),
      ]);
    }
    return _buildVerticalOptions([
      for (var i = 0; i < qualities.length; i++)
        _RightOptionItem(
          stableKey: 'ugc.q.${qualities[i].qn}',
          label: qualities[i].displayLabel,
          badgeText: qualities[i].statusBadge,
          muted: !qualities[i].isPlayable,
          selected: qualities[i].qn == data.currentQn,
          autofocus:
              qualities[i].qn == data.currentQn ||
              (i == 0 && !qualities.any((q) => q.qn == data.currentQn)),
          onSelect: () {
            final q = qualities[i];
            if (!q.isPlayable) {
              final reason = !q.isHardwareSupported
                  ? '当前设备硬件暂不支持「${q.displayLabel}」硬解'
                  : '当前账号暂未获取「${q.displayLabel}」流轨（${q.statusBadge ?? "不可用"}）';
              final messenger = ScaffoldMessenger.maybeOf(context);
              messenger?.removeCurrentSnackBar();
              messenger?.showSnackBar(
                SnackBar(
                  content: Text(reason),
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }
            widget.actions.onSelectQuality(q.qn);
            widget.onCloseSheet();
          },
        ),
    ]);
  }

  Widget _buildSpeedList(TvUgcPlayerData data) {
    return _buildVerticalOptions([
      for (final s in _speedOptions)
        _RightOptionItem(
          stableKey: 'ugc.speed.$s',
          label: '${s}x',
          selected: (data.speed - s).abs() < 0.01,
          autofocus: (data.speed - s).abs() < 0.01,
          onSelect: () {
            widget.actions.onSelectSpeed(s);
            widget.onCloseSheet();
          },
        ),
    ]);
  }

  Widget _buildCollectionList(TvUgcPlayerData data) {
    final season = data.ugcSeason;
    if (season != null && season.items.isNotEmpty) {
      return _buildVerticalOptions([
        for (var i = 0; i < season.items.length; i++)
          _RightOptionItem(
            stableKey: 'ugc.col.${season.items[i].bvid}',
            label: '${i + 1}. ${season.items[i].title}',
            selected: season.items[i].bvid == data.bvid,
            autofocus:
                season.items[i].bvid == data.bvid ||
                (i == 0 && !season.items.any((v) => v.bvid == data.bvid)),
            onSelect: () {
              (widget.actions.onSelectCollectionVideo ??
                  widget.actions.onSelectVideo)(season.items[i]);
              widget.onCloseSheet();
            },
          ),
      ]);
    }
    final parts = data.parts;
    if (parts.length > 1) {
      return _buildVerticalOptions([
        for (var i = 0; i < parts.length; i++)
          _RightOptionItem(
            stableKey: 'ugc.part.${parts[i].cid}',
            label: 'P${i + 1} ${parts[i].part}',
            selected: i == data.currentPartIndex,
            autofocus: i == data.currentPartIndex,
            onSelect: () {
              widget.actions.onSelectPart?.call(i);
              widget.onCloseSheet();
            },
          ),
      ]);
    }
    return _buildVerticalOptions([
      _RightOptionItem(
        stableKey: 'ugc.col.empty',
        label: '当前视频无合集',
        selected: true,
        autofocus: true,
        onSelect: widget.onCloseSheet,
      ),
    ]);
  }

  Widget _buildSettingsRoot(TvUgcPlayerData data, DanmakuSettings danmaku) {
    final cdnLabel =
        data.cdnLines.isNotEmpty && data.currentCdnIndex < data.cdnLines.length
        ? data.cdnLines[data.currentCdnIndex].label
        : '默认线路';

    return _buildVerticalOptions([
      _RightOptionItem(
        stableKey: 'ugc.set.playmode',
        label: '播放方式 · ${data.playMode.label}',
        trailingIcon: Icons.chevron_right_rounded,
        autofocus: true,
        onSelect: () => widget.onOpenSubPage(_SettingsSubPage.playMode),
      ),
      _RightOptionItem(
        stableKey: 'ugc.set.danmaku',
        label: '弹幕设置 · ${danmaku.enabled ? "已开启" : "已关闭"}',
        trailingIcon: Icons.chevron_right_rounded,
        onSelect: () => widget.onOpenSubPage(_SettingsSubPage.danmaku),
      ),
      _RightOptionItem(
        stableKey: 'ugc.set.cdn',
        label: '线路选择 · $cdnLabel',
        trailingIcon: Icons.chevron_right_rounded,
        onSelect: () => widget.onOpenSubPage(_SettingsSubPage.cdnLine),
      ),
    ]);
  }

  Widget _buildSettingsSubPage(
    _SettingsSubPage sub,
    TvUgcPlayerData data,
    DanmakuSettings danmaku,
    DanmakuSettingsNotifier danmakuNotifier,
  ) {
    switch (sub) {
      case _SettingsSubPage.playMode:
        return _buildVerticalOptions([
          for (final mode in TvUgcPlayMode.values)
            _RightOptionItem(
              stableKey: 'ugc.pm.${mode.name}',
              label: mode.label,
              selected: data.playMode == mode,
              autofocus: data.playMode == mode,
              onSelect: () {
                widget.actions.onSelectPlayMode(mode);
                widget.onPopSubPage();
              },
            ),
        ]);
      case _SettingsSubPage.danmaku:
        return _buildVerticalOptions([
          _RightOptionItem(
            stableKey: 'ugc.dm.toggle',
            label: danmaku.enabled ? '弹幕开关：开启' : '弹幕开关：关闭',
            selected: danmaku.enabled,
            autofocus: true,
            onSelect: danmakuNotifier.toggleEnabled,
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.size.small',
            label: '字号：小',
            selected: danmaku.fontSizeScale <= 0.85,
            onSelect: () => danmakuNotifier.setFontSizeScale(0.8),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.size.normal',
            label: '字号：标准',
            selected:
                danmaku.fontSizeScale > 0.85 && danmaku.fontSizeScale < 1.15,
            onSelect: () => danmakuNotifier.setFontSizeScale(1.0),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.size.large',
            label: '字号：大',
            selected: danmaku.fontSizeScale >= 1.15,
            onSelect: () => danmakuNotifier.setFontSizeScale(1.3),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.speed.slow',
            label: '速度：慢',
            selected: danmaku.speedScale <= 0.85,
            onSelect: () => danmakuNotifier.setSpeedScale(0.75),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.speed.normal',
            label: '速度：标准',
            selected: danmaku.speedScale > 0.85 && danmaku.speedScale < 1.15,
            onSelect: () => danmakuNotifier.setSpeedScale(1.0),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.speed.fast',
            label: '速度：快',
            selected: danmaku.speedScale >= 1.15,
            onSelect: () => danmakuNotifier.setSpeedScale(1.35),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.area.half',
            label: '区域：半屏',
            selected: danmaku.displayArea <= 0.55,
            onSelect: () => danmakuNotifier.setDisplayArea(0.5),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.area.threeQuarter',
            label: '区域：3/4 屏',
            selected: danmaku.displayArea > 0.55 && danmaku.displayArea < 0.9,
            onSelect: () => danmakuNotifier.setDisplayArea(0.75),
          ),
          _RightOptionItem(
            stableKey: 'ugc.dm.area.full',
            label: '区域：全屏',
            selected: danmaku.displayArea >= 0.9,
            onSelect: () => danmakuNotifier.setDisplayArea(1.0),
          ),
        ]);
      case _SettingsSubPage.cdnLine:
        final lines = data.cdnLines.isNotEmpty
            ? data.cdnLines
            : const [TvUgcCdnLine(label: '默认主线路', url: '')];
        return _buildVerticalOptions([
          for (var i = 0; i < lines.length; i++)
            _RightOptionItem(
              stableKey: 'ugc.cdn.$i',
              label: lines[i].label,
              selected: i == data.currentCdnIndex,
              autofocus: i == data.currentCdnIndex,
              onSelect: () {
                widget.actions.onSelectCdnLine?.call(i);
                widget.onPopSubPage();
              },
            ),
        ]);
    }
  }

  Widget _buildDetailPanel(TvUgcPlayerData data) {
    final desc = data.description.trim().isNotEmpty
        ? data.description.trim()
        : '暂无视频简介';
    final tokens = TvDesignSystem.of(context);
    return TvFocusGroup(
      stableKey: 'ugc.detail.group',
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.stop,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 300,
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
                  data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (data.author.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'UP主：${data.author}',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                if (data.bvid.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'BV号：${data.bvid}',
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  desc,
                  maxLines: 8,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary.withValues(alpha: 0.86),
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _RightOptionTile(
            focusNode: _entryFocusNode,
            item: _RightOptionItem(
              stableKey: 'ugc.detail.close',
              label: '关闭详情',
              autofocus: true,
              onSelect: widget.onCloseSheet,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalOptions(List<_RightOptionItem> items) {
    final pageKey = '${widget.kind.name}.${widget.subPage?.name ?? "l1"}';
    var entryIndex = items.indexWhere((e) => e.autofocus);
    if (entryIndex < 0 && items.isNotEmpty) entryIndex = 0;

    return TvLazyColumn(
      state: _listState,
      itemCount: items.length,
      spacing: 8,
      focusGroupKey: 'ugc.right.options.$pageKey',
      memoryKey: 'ugc.right.options.$pageKey',
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.stop,
      itemBuilder: (context, index) {
        return Align(
          alignment: Alignment.centerRight,
          child: _RightOptionTile(
            item: items[index],
            focusNode: index == entryIndex ? _entryFocusNode : null,
          ),
        );
      },
    );
  }
}

class _RightOptionItem {
  final String stableKey;
  final String label;
  final String? badgeText;
  final bool muted;
  final bool selected;
  final bool autofocus;
  final IconData? trailingIcon;
  final VoidCallback onSelect;

  const _RightOptionItem({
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

class _RightOptionTile extends StatelessWidget {
  final _RightOptionItem item;
  final FocusNode? focusNode;

  const _RightOptionTile({required this.item, this.focusNode});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: item.stableKey,
      focusNode: focusNode,
      autofocus: item.autofocus,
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
          width: 280,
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

/// 手机扫码分享弹窗（「转发」按钮弹出），同样通过 [TvModalOverlayRoute] 独立透明路由承载。
class TvUgcShareQrDialog extends StatefulWidget {
  final String bvid;
  final String title;
  final VoidCallback onClose;

  const TvUgcShareQrDialog({
    super.key,
    required this.bvid,
    required this.title,
    required this.onClose,
  });

  static TvModalOverlayRoute<void> buildRoute({
    required String bvid,
    required String title,
    required VoidCallback onClose,
  }) {
    return TvModalOverlayRoute<void>(
      scopeKey: 'ugc.share.qr',
      overlayBarrierColor: Colors.black.withValues(alpha: 0.62),
      slideBeginOffset: Offset.zero,
      onMenuClose: onClose,
      settings: const RouteSettings(name: '/ugc/share_qr'),
      builder: (_) =>
          TvUgcShareQrDialog(bvid: bvid, title: title, onClose: onClose),
    );
  }

  @override
  State<TvUgcShareQrDialog> createState() => _TvUgcShareQrDialogState();
}

class _TvUgcShareQrDialogState extends State<TvUgcShareQrDialog> {
  final FocusNode _closeFocusNode = FocusNode(
    debugLabel: 'UgcShareQrCloseFocus',
  );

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
    final url = widget.bvid.isNotEmpty
        ? 'https://www.bilibili.com/video/${widget.bvid}'
        : 'https://www.bilibili.com';

    return TvBackHandler(
      enabled: true,
      onBack: widget.onClose,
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
                '手机扫码分享 / 观看',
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
                  data: url,
                  version: QrVersions.auto,
                  size: 168,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 16),
              _RightOptionTile(
                focusNode: _closeFocusNode,
                item: _RightOptionItem(
                  stableKey: 'ugc.share.close',
                  label: '关闭',
                  autofocus: true,
                  onSelect: widget.onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
