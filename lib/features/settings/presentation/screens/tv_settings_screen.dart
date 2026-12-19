import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/services/codec_capability_service.dart';
import '../../../../core/services/display_capability_service.dart';
import '../../../../core/services/tv_ime_service.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../../user/presentation/providers/auth_provider.dart';

/// TV 系统与播放设置屏幕
class TvSettingsScreen extends ConsumerStatefulWidget {
  const TvSettingsScreen({super.key});

  @override
  ConsumerState<TvSettingsScreen> createState() => _TvSettingsScreenState();
}

class _TvSettingsScreenState extends ConsumerState<TvSettingsScreen> {
  final TvLazyListState _settingsListState = TvLazyListState();
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'SettingsContentFocusMemory',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(navRailFocusServiceProvider);
      _navFocusService = service;
      _contentFocusRegistration = service.registerContentFocusCallback(_restoreContentFocus);
    });
  }

  bool _restoreContentFocus() {
    if (_contentFocusMemory.restore()) return true;
    return TvFocusRuntime.current?.focusGroupByKey('settings.list') ?? false;
  }

  List<int> _availableQualityOptions(
    DisplayHdrCapability displayCap,
    DeviceCodecCapability codecCap,
  ) {
    return <int>[
      if (displayCap.hasDolbyVision && codecCap.supports4k) 126,
      if (displayCap.isHdrSupported && codecCap.supports4k) 125,
      if (codecCap.supports4k) 120,
      112,
      80,
      64,
    ];
  }

  int _resolveEffectiveQn(int storedQn, List<int> available) {
    if (available.contains(storedQn)) return storedQn;
    for (final qn in available) {
      if (qn <= storedQn) return qn;
    }
    return available.last;
  }

  @override
  void dispose() {
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    _contentFocusMemory.dispose();
    _settingsListState.dispose();
    super.dispose();
  }

  String _getQualityName(int qn) {
    switch (qn) {
      case 126:
        return '杜比视界 (HDR 硬件直通)';
      case 125:
        return 'HDR 真彩 (10-bit 硬件直通)';
      case 120:
        return '4K 超清 (大会员专享)';
      case 112:
        return '1080P 高码率 (大会员专享)';
      case 80:
        return '1080P 高清 (推荐大屏电视)';
      case 64:
        return '720P 高清 (节省带宽)';
      default:
        return '自动优先 (4K)';
    }
  }

  String _getQualityBadge(int qn) {
    switch (qn) {
      case 126:
        return '杜比视界';
      case 125:
        return 'HDR 真彩';
      case 120:
        return '4K 超清';
      case 112:
        return '1080P 高码率';
      case 80:
        return '1080P 高清';
      case 64:
        return '720P 高清';
      default:
        return '4K';
    }
  }

  void _showNotice(String message) {
    if (!mounted || !context.mounted) return;
    if (Scaffold.maybeOf(context) != null) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
    }
  }

  Future<void> _openImeDiagnostics() async {
    try {
      final result = await ref.read(tvImeGatewayProvider).openDiagnostics();
      if (!mounted) return;
      if (result is TvImeUnavailable) {
        _showNotice('无法打开原生输入法诊断页，请稍后重试');
      }
    } catch (error) {
      debugPrint('[TvSettingsScreen] Failed to open IME diagnostics: $error');
      if (!mounted) return;
      _showNotice('无法打开原生输入法诊断页，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final storage = ref.watch(storageServiceProvider);
    final authState = ref.watch(authProvider);
    final displayCapability = ref.watch(displayCapabilityProvider);
    final codecCapability = ref.watch(codecCapabilityProvider);
    final availableQualities = _availableQualityOptions(displayCapability, codecCapability);
    final currentQn = _resolveEffectiveQn(storage.preferredQuality, availableQualities);
    final settingsItems = <Widget>[
      _buildInteractiveCard(
        title: '显示设备 HDR / 杜比视界支持',
        subtitle: displayCapability.isHdrSupported
            ? '硬件支持: ${displayCapability.hasDolbyVision ? "杜比视界、" : ""}${displayCapability.hasHdr10 ? "HDR10" : "HDR"} 直通渲染已就绪${displayCapability.maxLuminance > 0 ? " (峰值: ${displayCapability.maxLuminance.toInt()} nits)" : ""}'
            : '当前设备或显示屏仅支持 SDR 标准动态范围 (未检测到系统 HDR10 / 杜比视界硬件支持)',
        icon: Icons.hdr_on_rounded,
        badge: displayCapability.isHdrSupported ? '支持 HDR' : '仅 SDR',
        badgeColor: displayCapability.isHdrSupported ? tokens.success : tokens.textMuted,
        autofocus: false,
        onSelect: () {
          _showNotice(
            displayCapability.isHdrSupported
                ? '检测到当前显示设备支持 HDR 原生直通渲染，播放 HDR 片源时将自动触发高动态范围'
                : '当前设备或显示屏不支持 HDR 硬件直通，画质面板中 HDR 选项将按大屏规范置灰',
          );
        },
      ),
      if (kDebugMode)
        _buildInteractiveCard(
          title: 'PC 调试模拟：强制支持 HDR',
          subtitle: storage.debugSimulateHdrSupport
              ? '已启用模拟 (方便在电脑端测试 HDR 10-bit 片源播放与画质切换，画质面板已解锁 HDR)'
              : '已关闭模拟 (当前使用真实硬件检测结果: ${ref.watch(rawDisplayCapabilityProvider).isHdrSupported ? "支持 HDR" : "仅 SDR"})',
          icon: Icons.developer_mode_rounded,
          badge: storage.debugSimulateHdrSupport ? '模拟开启' : '真实状态',
          badgeColor: storage.debugSimulateHdrSupport ? tokens.accentCool : tokens.textMuted,
          onSelect: () async {
            final next = !storage.debugSimulateHdrSupport;
            await storage.setDebugSimulateHdrSupport(next);
            if (!mounted) return;
            setState(() {});
            _showNotice(next ? '已开启 PC 调试 HDR 模拟，画质面板已解锁 HDR/杜比视界选项' : '已关闭 PC 调试 HDR 模拟，恢复真实硬件状态');
          },
        ),
      _buildInteractiveCard(
        title: '默认视频清晰度',
        subtitle: '当前：${_getQualityName(currentQn)}  (按确定键循环切换)',
        icon: Icons.high_quality_rounded,
        badge: _getQualityBadge(currentQn),
        badgeColor: tokens.accentCool,
        onSelect: () async {
          final currentIndex = availableQualities.indexOf(currentQn);
          final nextIndex = (currentIndex + 1) % availableQualities.length;
          final nextQn = availableQualities[nextIndex];
          await storage.setPreferredQuality(nextQn);
          if (!mounted) return;
          setState(() {});
          _showNotice('默认清晰度已设置为: ${_getQualityName(nextQn)}');
        },
      ),
      _buildInteractiveCard(
        title: '视频硬件解码策略',
        subtitle: '硬解优先 (自动调度 MediaCodec / D3D11VA / 系统硬件加速，降低发热与丢帧)',
        icon: Icons.memory_rounded,
        badge: '硬解优先',
        badgeColor: tokens.success,
        onSelect: () {
          _showNotice('当前已强制锁定系统硬件加速，遇到不支持规格时自动软解兜底');
        },
      ),
      if (kDebugMode)
        _buildInteractiveCard(
          title: '系统输入法诊断',
          subtitle: '测试电视系统输入法在独立页面中能否正常唤起与提交文本',
          icon: Icons.keyboard_alt_outlined,
          badge: '调试工具',
          badgeColor: tokens.accentCool,
          onSelect: () => unawaited(_openImeDiagnostics()),
        ),
      if (authState.isLoggedIn && authState.user != null)
        _buildInteractiveCard(
          title: '登录账号：${authState.user!.uname}',
          subtitle:
              'UID: ${authState.user!.mid} | 状态: ${authState.user!.vipStatus == 1 ? "哔哩哔哩大会员" : "普通用户"} (按确定键退出登录)',
          icon: Icons.account_circle_outlined,
          badge: '退出登录',
          badgeColor: tokens.warning,
          onSelect: () async {
            await ref.read(authProvider.notifier).logout();
            if (!mounted) return;
            _showNotice('已退出当前账号登录');
          },
        )
      else
        _buildInteractiveCard(
          title: '账号登录',
          subtitle: '扫码登录同步历史、收藏与追番',
          icon: Icons.qr_code_2_rounded,
          badge: '去登录',
          badgeColor: tokens.accent,
          onSelect: () => context.push(RoutePaths.login),
        ),
      _buildInteractiveCard(
        title: '关于 bilibili TV',
        subtitle: '版本 v1.0.0 (仅供个人技术学习与大屏架构交流，非商业运营)',
        icon: Icons.info_outline_rounded,
        badge: 'v1.0.0',
        badgeColor: tokens.textMuted,
        onSelect: () {
          _showNotice('bilibili TV 大屏客户端 - 个人技术学习交流项目');
        },
      ),
    ];

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(
        body: TvLazyColumn(
          state: _settingsListState,
          itemCount: settingsItems.length,
          spacing: 14,
          contentPadding: const EdgeInsets.all(6),
          focusGroupKey: 'settings.list',
          memoryKey: 'settings.list',
          itemBuilder: (context, index) => settingsItems[index],
        ),
      ),
    );
  }

  Widget _buildInteractiveCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String badge,
    required Color badgeColor,
    required VoidCallback onSelect,
    bool autofocus = false,
  }) {
    final tokens = TvDesignSystem.of(context);
    return TvListItem(
      stableKey: 'settings.item.$title',
      autofocus: autofocus,
      onClick: onSelect,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: tokens.glass,
          borderRadius: tokens.cardRadius,
          border: Border.all(color: tokens.hairline),
        ),
        child: Icon(icon, size: 21),
      ),
      headline: Text(title),
      supportingText: Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Color.alphaBlend(badgeColor.withValues(alpha: 0.10), tokens.glass),
              borderRadius: tokens.pillRadius,
              border: Border.all(color: badgeColor.withValues(alpha: 0.28)),
            ),
            child: Text(
              badge,
              style: TextStyle(color: badgeColor, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, size: 24),
        ],
      ),
    );
  }
}
