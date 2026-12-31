import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/danmaku/danmaku_settings_provider.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import 'tv_ugc_player_contract.dart';

/// 右侧透明垂直选项栈类型
enum TvUgcRightSheetKind { quality, speed, collection, detail, settings }

/// 设置一级菜单可推入的二级子路由类型
enum _SettingsSubPage { playMode, danmaku, cdnLine }

/// UGC/PGC 播放器右侧透明垂直选项栈。
///
/// 底层交互（子 [Navigator] L1 → L2 入栈、强焦点域隔离、唯一默认落焦与逐级返回）
/// 统一复用通用组件 [TvRightSheetStack] / [TvRightOptionList] / [TvRightInfoCard]。
class TvUgcRightOptionStack extends ConsumerWidget {
  final TvUgcRightSheetKind kind;
  final ValueListenable<TvUgcPlayerData> dataListenable;
  final ValueListenable<bool>? parentActiveListenable;
  final TvUgcPlayerActions actions;
  final VoidCallback onClose;

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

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
  Widget build(BuildContext context, WidgetRef ref) {
    final danmaku = ref.watch(danmakuSettingsProvider);
    final danmakuNotifier = ref.read(danmakuSettingsProvider.notifier);

    return TvRightSheetStack<_SettingsSubPage>(
      rootScopeKey: 'ugc.right.stack.${kind.name}.l1',
      subPageScopeKey: (sub) => 'ugc.right.stack.settings.${sub.name}',
      rootRouteName: '/ugc/right_sheet/${kind.name}/l1',
      subPageRouteName: (sub) => '/ugc/right_sheet/settings/${sub.name}',
      parentActiveListenable: parentActiveListenable,
      onClose: onClose,
      rootBuilder: (ctx, entryFocusNode, pushSubPage) {
        return ValueListenableBuilder<TvUgcPlayerData>(
          valueListenable: dataListenable,
          builder: (innerCtx, data, _) {
            switch (kind) {
              case TvUgcRightSheetKind.quality:
                return _buildQualityList(innerCtx, data, entryFocusNode);
              case TvUgcRightSheetKind.speed:
                return _buildSpeedList(data, entryFocusNode);
              case TvUgcRightSheetKind.collection:
                return _buildCollectionList(data, entryFocusNode);
              case TvUgcRightSheetKind.detail:
                return _buildDetailPanel(data, entryFocusNode);
              case TvUgcRightSheetKind.settings:
                return _buildSettingsRoot(
                  data,
                  danmaku,
                  entryFocusNode,
                  pushSubPage,
                );
            }
          },
        );
      },
      subPageBuilder: (ctx, subPage, entryFocusNode, popSubPage) {
        return ValueListenableBuilder<TvUgcPlayerData>(
          valueListenable: dataListenable,
          builder: (_, data, _) => _buildSettingsSubPage(
            subPage,
            data,
            danmaku,
            danmakuNotifier,
            entryFocusNode,
            popSubPage,
          ),
        );
      },
    );
  }

  Widget _buildQualityList(
    BuildContext context,
    TvUgcPlayerData data,
    FocusNode entryFocusNode,
  ) {
    final qualities = data.qualities;
    if (qualities.isEmpty) {
      return _buildOptions(
        pageKey: 'quality.l1',
        entryFocusNode: entryFocusNode,
        items: [
          TvRightOptionItem(
            stableKey: 'ugc.q.empty',
            label: '暂无可选画质',
            selected: true,
            autofocus: true,
            onSelect: onClose,
          ),
        ],
      );
    }
    return _buildOptions(
      pageKey: 'quality.l1',
      entryFocusNode: entryFocusNode,
      items: [
        for (var i = 0; i < qualities.length; i++)
          TvRightOptionItem(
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
              actions.onSelectQuality(q.qn);
              onClose();
            },
          ),
      ],
    );
  }

  Widget _buildSpeedList(TvUgcPlayerData data, FocusNode entryFocusNode) {
    return _buildOptions(
      pageKey: 'speed.l1',
      entryFocusNode: entryFocusNode,
      items: [
        for (final s in _speedOptions)
          TvRightOptionItem(
            stableKey: 'ugc.speed.$s',
            label: '${s}x',
            selected: (data.speed - s).abs() < 0.01,
            autofocus: (data.speed - s).abs() < 0.01,
            onSelect: () {
              actions.onSelectSpeed(s);
              onClose();
            },
          ),
      ],
    );
  }

  Widget _buildCollectionList(TvUgcPlayerData data, FocusNode entryFocusNode) {
    final season = data.ugcSeason;
    if (season != null && season.items.isNotEmpty) {
      return _buildOptions(
        pageKey: 'collection.l1',
        entryFocusNode: entryFocusNode,
        items: [
          for (var i = 0; i < season.items.length; i++)
            TvRightOptionItem(
              stableKey: 'ugc.col.$i.${season.items[i].bvid}',
              label: '${i + 1}. ${season.items[i].title}',
              selected: season.items[i].bvid == data.bvid,
              autofocus:
                  season.items[i].bvid == data.bvid ||
                  (i == 0 && !season.items.any((v) => v.bvid == data.bvid)),
              onSelect: () {
                final ep = season.items[i];
                if (ep.bvid.isNotEmpty) {
                  (actions.onSelectCollectionVideo ?? actions.onSelectVideo)(ep);
                }
                onClose();
              },
            ),
        ],
      );
    }
    final parts = data.parts;
    if (parts.length > 1) {
      return _buildOptions(
        pageKey: 'collection.l1',
        entryFocusNode: entryFocusNode,
        items: [
          for (var i = 0; i < parts.length; i++)
            TvRightOptionItem(
              stableKey: 'ugc.part.${parts[i].cid}',
              label: 'P${i + 1} ${parts[i].part}',
              selected: i == data.currentPartIndex,
              autofocus: i == data.currentPartIndex,
              onSelect: () {
                actions.onSelectPart?.call(i);
                onClose();
              },
            ),
        ],
      );
    }
    return _buildOptions(
      pageKey: 'collection.l1',
      entryFocusNode: entryFocusNode,
      items: [
        TvRightOptionItem(
          stableKey: 'ugc.col.empty',
          label: '当前视频无合集',
          selected: true,
          autofocus: true,
          onSelect: onClose,
        ),
      ],
    );
  }

  Widget _buildSettingsRoot(
    TvUgcPlayerData data,
    DanmakuSettings danmaku,
    FocusNode entryFocusNode,
    ValueChanged<_SettingsSubPage> onOpenSubPage,
  ) {
    final cdnLabel =
        data.cdnLines.isNotEmpty && data.currentCdnIndex < data.cdnLines.length
        ? data.cdnLines[data.currentCdnIndex].label
        : '默认线路';

    return _buildOptions(
      pageKey: 'settings.l1',
      entryFocusNode: entryFocusNode,
      items: [
        TvRightOptionItem(
          stableKey: 'ugc.set.playmode',
          label: '播放方式 · ${data.playMode.label}',
          trailingIcon: Icons.chevron_right_rounded,
          autofocus: true,
          onSelect: () => onOpenSubPage(_SettingsSubPage.playMode),
        ),
        TvRightOptionItem(
          stableKey: 'ugc.set.danmaku',
          label: '弹幕设置 · ${danmaku.enabled ? "已开启" : "已关闭"}',
          trailingIcon: Icons.chevron_right_rounded,
          onSelect: () => onOpenSubPage(_SettingsSubPage.danmaku),
        ),
        TvRightOptionItem(
          stableKey: 'ugc.set.cdn',
          label: '线路选择 · $cdnLabel',
          trailingIcon: Icons.chevron_right_rounded,
          onSelect: () => onOpenSubPage(_SettingsSubPage.cdnLine),
        ),
      ],
    );
  }

  Widget _buildSettingsSubPage(
    _SettingsSubPage sub,
    TvUgcPlayerData data,
    DanmakuSettings danmaku,
    DanmakuSettingsNotifier danmakuNotifier,
    FocusNode entryFocusNode,
    VoidCallback onPopSubPage,
  ) {
    switch (sub) {
      case _SettingsSubPage.playMode:
        return _buildOptions(
          pageKey: 'settings.${sub.name}',
          entryFocusNode: entryFocusNode,
          items: [
            for (final mode in TvUgcPlayMode.values)
              TvRightOptionItem(
                stableKey: 'ugc.pm.${mode.name}',
                label: mode.label,
                selected: data.playMode == mode,
                autofocus: data.playMode == mode,
                onSelect: () {
                  actions.onSelectPlayMode(mode);
                  onPopSubPage();
                },
              ),
          ],
        );
      case _SettingsSubPage.danmaku:
        return _buildOptions(
          pageKey: 'settings.${sub.name}',
          entryFocusNode: entryFocusNode,
          items: [
            TvRightOptionItem(
              stableKey: 'ugc.dm.toggle',
              label: danmaku.enabled ? '弹幕开关：开启' : '弹幕开关：关闭',
              selected: danmaku.enabled,
              autofocus: true,
              onSelect: danmakuNotifier.toggleEnabled,
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.size.small',
              label: '字号：小',
              selected: danmaku.fontSizeScale <= 0.85,
              onSelect: () => danmakuNotifier.setFontSizeScale(0.8),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.size.normal',
              label: '字号：标准',
              selected:
                  danmaku.fontSizeScale > 0.85 && danmaku.fontSizeScale < 1.15,
              onSelect: () => danmakuNotifier.setFontSizeScale(1.0),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.size.large',
              label: '字号：大',
              selected: danmaku.fontSizeScale >= 1.15,
              onSelect: () => danmakuNotifier.setFontSizeScale(1.3),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.speed.slow',
              label: '速度：慢',
              selected: danmaku.speedScale <= 0.85,
              onSelect: () => danmakuNotifier.setSpeedScale(0.75),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.speed.normal',
              label: '速度：标准',
              selected: danmaku.speedScale > 0.85 && danmaku.speedScale < 1.15,
              onSelect: () => danmakuNotifier.setSpeedScale(1.0),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.speed.fast',
              label: '速度：快',
              selected: danmaku.speedScale >= 1.15,
              onSelect: () => danmakuNotifier.setSpeedScale(1.35),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.area.half',
              label: '区域：半屏',
              selected: danmaku.displayArea <= 0.55,
              onSelect: () => danmakuNotifier.setDisplayArea(0.5),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.area.threeQuarter',
              label: '区域：3/4 屏',
              selected: danmaku.displayArea > 0.55 && danmaku.displayArea < 0.9,
              onSelect: () => danmakuNotifier.setDisplayArea(0.75),
            ),
            TvRightOptionItem(
              stableKey: 'ugc.dm.area.full',
              label: '区域：全屏',
              selected: danmaku.displayArea >= 0.9,
              onSelect: () => danmakuNotifier.setDisplayArea(1.0),
            ),
          ],
        );
      case _SettingsSubPage.cdnLine:
        final lines = data.cdnLines.isNotEmpty
            ? data.cdnLines
            : const [TvUgcCdnLine(label: '默认主线路', url: '')];
        return _buildOptions(
          pageKey: 'settings.${sub.name}',
          entryFocusNode: entryFocusNode,
          items: [
            for (var i = 0; i < lines.length; i++)
              TvRightOptionItem(
                stableKey: 'ugc.cdn.$i',
                label: lines[i].label,
                selected: i == data.currentCdnIndex,
                autofocus: i == data.currentCdnIndex,
                onSelect: () {
                  actions.onSelectCdnLine?.call(i);
                  onPopSubPage();
                },
              ),
          ],
        );
    }
  }

  Widget _buildDetailPanel(TvUgcPlayerData data, FocusNode entryFocusNode) {
    final desc = data.description.trim().isNotEmpty
        ? data.description.trim()
        : '暂无视频简介';
    return TvRightInfoCard(
      groupKey: 'ugc.detail.group',
      title: data.title,
      metadataLines: [
        if (data.author.isNotEmpty) 'UP主：${data.author}',
        if (data.bvid.isNotEmpty) 'BV号：${data.bvid}',
      ],
      body: desc,
      closeStableKey: 'ugc.detail.close',
      closeLabel: '关闭详情',
      entryFocusNode: entryFocusNode,
      onClose: onClose,
    );
  }

  Widget _buildOptions({
    required String pageKey,
    required FocusNode entryFocusNode,
    required List<TvRightOptionItem> items,
  }) {
    return TvRightOptionList(
      groupKey: 'ugc.right.options.$pageKey',
      entryFocusNode: entryFocusNode,
      items: items,
    );
  }
}

/// 手机扫码分享弹窗（「转发」按钮弹出），复用统一 [TvQrDialog]。
class TvUgcShareQrDialog extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final url = bvid.isNotEmpty
        ? 'https://www.bilibili.com/video/$bvid'
        : 'https://www.bilibili.com';
    return TvQrDialog(
      title: '手机扫码分享 / 观看',
      qrData: url,
      subtitle: title,
      closeStableKey: 'ugc.share.close',
      onClose: onClose,
    );
  }
}
