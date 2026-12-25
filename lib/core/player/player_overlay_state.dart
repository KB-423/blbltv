import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 右上角头像 + 时间状态区的展示模式。
///
/// 由两个正交状态严格决定：顶栏是否可见 (`topBarVisible`) 与
/// 播放器悬浮控制层是否可见 (`playerOverlayVisible`)。
enum TvCornerStatusMode {
  /// 顶栏可见：正常尺寸，可获焦（与顶栏「历史」左右连通）。
  full,

  /// 顶栏隐藏且播放器悬浮层可见：缩小态（不可获焦），与播放器浮层同步显隐。
  compact,

  /// 顶栏隐藏且播放器悬浮层隐藏：完全淡出隐藏，不可获焦。
  hidden,
}

/// 根据顶栏显隐与播放器悬浮层显隐解析右上角状态区模式。
TvCornerStatusMode resolveTvCornerStatusMode({
  required bool topBarVisible,
  required bool playerOverlayVisible,
}) {
  if (topBarVisible) return TvCornerStatusMode.full;
  if (playerOverlayVisible) return TvCornerStatusMode.compact;
  return TvCornerStatusMode.hidden;
}

/// 单个播放器实例上报的悬浮层状态条目。
@immutable
class PlayerOverlayEntry {
  final String ownerId;
  final bool controlsVisible;
  final bool modalVisible;

  const PlayerOverlayEntry({
    required this.ownerId,
    required this.controlsVisible,
    this.modalVisible = false,
  });

  bool get anyVisible => controlsVisible || modalVisible;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PlayerOverlayEntry &&
            other.ownerId == ownerId &&
            other.controlsVisible == controlsVisible &&
            other.modalVisible == modalVisible;
  }

  @override
  int get hashCode => Object.hash(ownerId, controlsVisible, modalVisible);
}

/// 全局播放器悬浮层聚合状态。
@immutable
class PlayerOverlayState {
  final Map<Object, PlayerOverlayEntry> entries;

  const PlayerOverlayState({this.entries = const {}});

  /// 是否有任一活跃播放器正在显示主控制浮层。
  bool get isControlsVisible => entries.values.any((e) => e.controlsVisible);

  /// 是否有任一活跃播放器正在显示模态子浮层（画质/倍速/选集/设置/扫码等）。
  bool get isModalVisible => entries.values.any((e) => e.modalVisible);

  /// 是否有任一活跃播放器存在任意浮层（主控制层或模态子浮层）。
  bool get hasAnyOverlay => entries.values.any((e) => e.anyVisible);
}

/// 全局播放器悬浮层状态 Notifier。
class PlayerOverlayNotifier extends Notifier<PlayerOverlayState> {
  @override
  PlayerOverlayState build() => const PlayerOverlayState();

  void report(
    Object token, {
    required String ownerId,
    required bool controlsVisible,
    bool modalVisible = false,
  }) {
    if (!ref.mounted) return;
    final next = PlayerOverlayEntry(
      ownerId: ownerId,
      controlsVisible: controlsVisible,
      modalVisible: modalVisible,
    );
    final existing = state.entries[token];
    if (existing == next) return;

    final updated = Map<Object, PlayerOverlayEntry>.of(state.entries)
      ..[token] = next;
    state = PlayerOverlayState(entries: Map.unmodifiable(updated));
  }

  void unregister(Object token) {
    if (!ref.mounted) return;
    if (!state.entries.containsKey(token)) return;

    final updated = Map<Object, PlayerOverlayEntry>.of(state.entries)
      ..remove(token);
    state = PlayerOverlayState(entries: Map.unmodifiable(updated));
  }
}

final playerOverlayProvider =
    NotifierProvider<PlayerOverlayNotifier, PlayerOverlayState>(
      PlayerOverlayNotifier.new,
    );

/// 安全读取 [PlayerOverlayNotifier]：兼容未包裹 [ProviderScope] 的独立 Widget 测试。
PlayerOverlayNotifier? maybeReadPlayerOverlayNotifier(BuildContext context) {
  try {
    return ProviderScope.containerOf(
      context,
      listen: false,
    ).read(playerOverlayProvider.notifier);
  } on StateError {
    return null;
  }
}
