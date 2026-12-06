import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/danmaku/danmaku_settings_provider.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import 'tv_ugc_player_contract.dart';

/// 右侧透明垂直选项栈类型
enum TvUgcRightSheetKind {
  quality,
  speed,
  collection,
  detail,
  settings,
}

/// 设置一级菜单可推入的二级子页类型
enum _SettingsSubPage {
  playMode,
  danmaku,
  cdnLine,
}

/// 右侧透明垂直选项栈（无背景容器，Stack 右边缘对齐，4px 圆角灰黑/白按钮，支持二级子页入栈覆盖）
class TvUgcRightOptionStack extends ConsumerStatefulWidget {
  final TvUgcRightSheetKind kind;
  final TvUgcPlayerData data;
  final TvUgcPlayerActions actions;
  final VoidCallback onClose;

  const TvUgcRightOptionStack({
    super.key,
    required this.kind,
    required this.data,
    required this.actions,
    required this.onClose,
  });

  @override
  ConsumerState<TvUgcRightOptionStack> createState() =>
      _TvUgcRightOptionStackState();
}

class _TvUgcRightOptionStackState extends ConsumerState<TvUgcRightOptionStack> {
  _SettingsSubPage? _subPage;
  final TvLazyListState _listState = TvLazyListState();
  final FocusNode _entryFocusNode = FocusNode(
    debugLabel: 'UgcRightStackEntryFocus',
  );

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _scheduleEntryFocus();
  }

  @override
  void didUpdateWidget(TvUgcRightOptionStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) {
      _subPage = null;
      _scheduleEntryFocus();
    }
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
      if (_entryFocusNode.canRequestFocus) {
        _entryFocusNode.requestFocus();
      }
    });
  }

  void _openSubPage(_SettingsSubPage sub) {
    setState(() => _subPage = sub);
    _scheduleEntryFocus();
  }

  void _handleBack() {
    if (_subPage != null) {
      setState(() => _subPage = null);
      _scheduleEntryFocus();
      return;
    }
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final danmaku = ref.watch(danmakuSettingsProvider);
    final danmakuNotifier = ref.read(danmakuSettingsProvider.notifier);

    return TvFocusScope(
      stableKey: 'ugc.right.stack.${widget.kind.name}',
      modal: true,
      capturesFocus: true,
      child: TvBackHandler(
        enabled: true,
        onBack: _handleBack,
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 40, top: 44, bottom: 44),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 320,
                maxHeight: 560,
              ),
              // 背景完全透明，无底板容器
              child: AnimatedSwitcher(
                duration: resolveTvMotion(context, tokens.motionFast),
                switchInCurve: tokens.enterCurve,
                switchOutCurve: tokens.exitCurve,
                transitionBuilder: (child, anim) {
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.08, 0),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey('${widget.kind.name}_${_subPage?.name ?? "l1"}'),
                  child: _buildActivePage(danmaku, danmakuNotifier),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActivePage(
    DanmakuSettings danmaku,
    DanmakuSettingsNotifier danmakuNotifier,
  ) {
    if (widget.kind == TvUgcRightSheetKind.settings && _subPage != null) {
      return _buildSettingsSubPage(_subPage!, danmaku, danmakuNotifier);
    }

    switch (widget.kind) {
      case TvUgcRightSheetKind.quality:
        return _buildQualityList();
      case TvUgcRightSheetKind.speed:
        return _buildSpeedList();
      case TvUgcRightSheetKind.collection:
        return _buildCollectionList();
      case TvUgcRightSheetKind.detail:
        return _buildDetailPanel();
      case TvUgcRightSheetKind.settings:
        return _buildSettingsRoot(danmaku);
    }
  }

  Widget _buildQualityList() {
    final qualities = widget.data.qualities;
    if (qualities.isEmpty) {
      return _buildVerticalOptions([
        _RightOptionItem(
          stableKey: 'ugc.q.empty',
          label: '暂无可选画质',
          selected: true,
          autofocus: true,
          onSelect: widget.onClose,
        ),
      ]);
    }
    return _buildVerticalOptions([
      for (var i = 0; i < qualities.length; i++)
        _RightOptionItem(
          stableKey: 'ugc.q.${qualities[i].qn}',
          label: qualities[i].desc,
          selected: qualities[i].qn == widget.data.currentQn,
          autofocus: qualities[i].qn == widget.data.currentQn ||
              (i == 0 && !qualities.any((q) => q.qn == widget.data.currentQn)),
          onSelect: () {
            widget.actions.onSelectQuality(qualities[i].qn);
            widget.onClose();
          },
        ),
    ]);
  }

  Widget _buildSpeedList() {
    return _buildVerticalOptions([
      for (final s in _speedOptions)
        _RightOptionItem(
          stableKey: 'ugc.speed.$s',
          label: '${s}x',
          selected: (widget.data.speed - s).abs() < 0.01,
          autofocus: (widget.data.speed - s).abs() < 0.01,
          onSelect: () {
            widget.actions.onSelectSpeed(s);
            widget.onClose();
          },
        ),
    ]);
  }

  Widget _buildCollectionList() {
    final season = widget.data.ugcSeason;
    if (season != null && season.items.isNotEmpty) {
      return _buildVerticalOptions([
        for (var i = 0; i < season.items.length; i++)
          _RightOptionItem(
            stableKey: 'ugc.col.${season.items[i].bvid}',
            label: '${i + 1}. ${season.items[i].title}',
            selected: season.items[i].bvid == widget.data.bvid,
            autofocus: season.items[i].bvid == widget.data.bvid ||
                (i == 0 &&
                    !season.items.any((v) => v.bvid == widget.data.bvid)),
            onSelect: () {
              widget.actions.onSelectVideo(season.items[i]);
              widget.onClose();
            },
          ),
      ]);
    }
    final parts = widget.data.parts;
    if (parts.length > 1) {
      return _buildVerticalOptions([
        for (var i = 0; i < parts.length; i++)
          _RightOptionItem(
            stableKey: 'ugc.part.${parts[i].cid}',
            label: 'P${i + 1} ${parts[i].part}',
            selected: i == widget.data.currentPartIndex,
            autofocus: i == widget.data.currentPartIndex,
            onSelect: () {
              widget.actions.onSelectPart?.call(i);
              widget.onClose();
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
        onSelect: widget.onClose,
      ),
    ]);
  }

  Widget _buildSettingsRoot(DanmakuSettings danmaku) {
    final cdnLabel = widget.data.cdnLines.isNotEmpty &&
            widget.data.currentCdnIndex < widget.data.cdnLines.length
        ? widget.data.cdnLines[widget.data.currentCdnIndex].label
        : '默认线路';

    return _buildVerticalOptions([
      _RightOptionItem(
        stableKey: 'ugc.set.playmode',
        label: '播放方式 · ${widget.data.playMode.label}',
        trailingIcon: Icons.chevron_right_rounded,
        autofocus: true,
        onSelect: () => _openSubPage(_SettingsSubPage.playMode),
      ),
      _RightOptionItem(
        stableKey: 'ugc.set.danmaku',
        label: '弹幕设置 · ${danmaku.enabled ? "已开启" : "已关闭"}',
        trailingIcon: Icons.chevron_right_rounded,
        onSelect: () => _openSubPage(_SettingsSubPage.danmaku),
      ),
      _RightOptionItem(
        stableKey: 'ugc.set.cdn',
        label: '线路选择 · $cdnLabel',
        trailingIcon: Icons.chevron_right_rounded,
        onSelect: () => _openSubPage(_SettingsSubPage.cdnLine),
      ),
    ]);
  }

  Widget _buildSettingsSubPage(
    _SettingsSubPage sub,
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
              selected: widget.data.playMode == mode,
              autofocus: widget.data.playMode == mode,
              onSelect: () {
                widget.actions.onSelectPlayMode(mode);
                setState(() => _subPage = null);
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
            selected: danmaku.fontSizeScale > 0.85 &&
                danmaku.fontSizeScale < 1.15,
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
        final lines = widget.data.cdnLines.isNotEmpty
            ? widget.data.cdnLines
            : const [TvUgcCdnLine(label: '默认主线路', url: '')];
        return _buildVerticalOptions([
          for (var i = 0; i < lines.length; i++)
            _RightOptionItem(
              stableKey: 'ugc.cdn.$i',
              label: lines[i].label,
              selected: i == widget.data.currentCdnIndex,
              autofocus: i == widget.data.currentCdnIndex,
              onSelect: () {
                widget.actions.onSelectCdnLine?.call(i);
                setState(() => _subPage = null);
              },
            ),
        ]);
    }
  }

  Widget _buildDetailPanel() {
    final desc = widget.data.description.trim().isNotEmpty
        ? widget.data.description.trim()
        : '暂无视频简介';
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
              color: const Color(0xCC1C1F26),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.data.author.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'UP主：${widget.data.author}',
                    style: const TextStyle(
                      color: Color(0xFFB8C0CC),
                      fontSize: 12.5,
                    ),
                  ),
                ],
                if (widget.data.bvid.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'BV号：${widget.data.bvid}',
                    style: const TextStyle(
                      color: Color(0xFF949CA8),
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  desc,
                  maxLines: 8,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFD8DEE9),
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
              onSelect: widget.onClose,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalOptions(List<_RightOptionItem> items) {
    final pageKey = '${widget.kind.name}.${_subPage?.name ?? "l1"}';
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
  final bool selected;
  final bool autofocus;
  final IconData? trailingIcon;
  final VoidCallback onSelect;

  const _RightOptionItem({
    required this.stableKey,
    required this.label,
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
        final highlighted = focused || item.selected;
        final bgColor = focused
            ? Colors.white
            : item.selected
            ? const Color(0xEBFFFFFF)
            : const Color(0xCC242730);
        final fgColor = highlighted
            ? const Color(0xFF14161C)
            : const Color(0xFFE6EAF0);

        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          width: 248,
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
                    fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (item.trailingIcon != null) ...[
                const SizedBox(width: 6),
                Icon(item.trailingIcon, size: 18, color: fgColor),
              ],
            ],
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}

/// 手机扫码分享弹窗（「转发」按钮弹出）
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

  @override
  Widget build(BuildContext context) {
    final url = bvid.isNotEmpty
        ? 'https://www.bilibili.com/video/$bvid'
        : 'https://www.bilibili.com';

    return TvFocusScope(
      stableKey: 'ugc.share.qr',
      modal: true,
      capturesFocus: true,
      child: TvBackHandler(
        enabled: true,
        onBack: onClose,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.62),
          child: Center(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xF01C1F26),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '手机扫码分享 / 观看',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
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
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0CC),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _RightOptionTile(
                    item: _RightOptionItem(
                      stableKey: 'ugc.share.close',
                      label: '关闭',
                      autofocus: true,
                      onSelect: onClose,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
