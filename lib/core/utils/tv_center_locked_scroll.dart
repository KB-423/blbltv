import 'package:flutter/widgets.dart';

/// TV 居中锁定式滚动控制器工具 (Center-Locked Scrolling Helper)
///
/// 核心交互契约：
/// 1. 列表起始阶段：焦点由顶部逐项向下移动（此时列表不滚动，offset = 0）；
/// 2. 居中阶段：一旦焦点到达视窗物理中心位置，后续上下移动时「焦点不动，列表动」，
///    当前获焦项始终锁定在屏幕视窗中央；
/// 3. 到底/到顶阶段：当滚动到达边缘（maxScrollExtent 或 0）时，列表停止滚动，焦点移动到边缘项。
abstract final class TvCenterLockedScrollHelper {
  /// 计算目标项居中时对应的精确滚动偏移量
  static double? computeTargetOffset({
    required ScrollController controller,
    required int index,
    required double itemExtent,
    double additionalLeadingExtent = 0.0,
  }) {
    if (!controller.hasClients) return null;

    final position = controller.position;
    final viewportDimension = position.viewportDimension;
    if (viewportDimension <= 0) return null;

    final desiredCenterOffset =
        additionalLeadingExtent + index * itemExtent - (viewportDimension - itemExtent) / 2.0;

    final maxScroll = position.maxScrollExtent;
    return desiredCenterOffset.clamp(0.0, maxScroll > 0 ? maxScroll : 0.0);
  }

  /// 计算并执行居中锁定滚动
  static void scrollToFocusedItem({
    required ScrollController controller,
    required int index,
    required double itemExtent,
    double additionalLeadingExtent = 0.0,
    bool animate = true,
    Duration duration = const Duration(milliseconds: 250),
    Curve curve = Curves.easeOutCubic,
  }) {
    final targetOffset = computeTargetOffset(
      controller: controller,
      index: index,
      itemExtent: itemExtent,
      additionalLeadingExtent: additionalLeadingExtent,
    );
    if (targetOffset == null) return;

    final position = controller.position;
    // 避免微小抖动
    if ((position.pixels - targetOffset).abs() < 1.0) return;

    if (!animate) {
      controller.jumpTo(targetOffset);
      return;
    }

    controller.animateTo(
      targetOffset,
      duration: duration,
      curve: curve,
    );
  }
}
