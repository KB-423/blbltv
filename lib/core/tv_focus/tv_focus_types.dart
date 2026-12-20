import 'package:flutter/widgets.dart';

/// 焦点进入 Group 时的默认落点策略。
enum TvEnterBehavior { restore, entry, nearest }

/// 焦点到达 Group 边缘时的行为。
enum TvEdgeBehavior { leave, stop, wrap }

/// 焦点请求的时序策略。
enum TvFocusRequestTiming { immediate, afterFrame, whenAvailable }

/// 焦点请求的最终结果。
enum TvFocusResultStatus {
  success,
  coalesced,
  blocked,
  targetUnavailable,
  canceled,
  timeout,
}

/// 焦点变化或请求的业务原因。
enum TvFocusReason {
  directional,
  programmatic,
  restore,
  modalOpen,
  modalClose,
  routeEnter,
  routeReturn,
  dataReady,
  recovery,
  back,
}

/// 显式焦点属性对方向移动给出的结果。
enum TvFocusRedirectKind { defaultTraversal, cancel, target }

/// 一次焦点请求的结果。
@immutable
class TvFocusResult {
  final TvFocusResultStatus status;
  final FocusNode? node;
  final String? message;

  const TvFocusResult(this.status, {this.node, this.message});

  bool get isSuccess => status == TvFocusResultStatus.success;

  TvFocusResult withNode(FocusNode node) {
    return TvFocusResult(status, node: node, message: message);
  }

  @override
  String toString() {
    return 'TvFocusResult($status, node: ${node?.debugLabel}, message: $message)';
  }
}

/// 方向移动、入组和出组的显式重定向。
@immutable
class TvFocusRedirect {
  final TvFocusRedirectKind kind;

  /// Target 可以是 [TvFocusRequester]、[TvFocusGroupController]、
  /// `FocusNode`、`TvFocusId` 或 `String stableKey`。
  final Object? target;

  const TvFocusRedirect.defaultTraversal()
    : kind = TvFocusRedirectKind.defaultTraversal,
      target = null;

  const TvFocusRedirect.cancel()
    : kind = TvFocusRedirectKind.cancel,
      target = null;

  const TvFocusRedirect.to(Object this.target)
    : kind = TvFocusRedirectKind.target;

  /// 按优先级声明多个候选目标 Label（单组件或分组），责任链将选择第一个符合资格的目标。
  const TvFocusRedirect.toAny(List<String> targets)
    : kind = TvFocusRedirectKind.target,
      target = targets;

  bool get isDefault => kind == TvFocusRedirectKind.defaultTraversal;
  bool get isCancel => kind == TvFocusRedirectKind.cancel;
  bool get isTarget => kind == TvFocusRedirectKind.target;
}

typedef TvFocusEnterCallback = TvFocusRedirect Function(
  TraversalDirection direction,
);
typedef TvFocusExitCallback = TvFocusRedirect Function(
  TraversalDirection direction,
);
typedef TvFocusMaterializeItemCallback = Future<bool> Function(int index);

/// 焦点转移资格审查上下文（供责任链拦截器检查候选目标或分组是否具备获焦资格）。
@immutable
class TvFocusEligibilityContext {
  final FocusNode? originNode;
  final String? originTargetKey;
  final String? originGroupKey;
  final TraversalDirection? direction;
  final String candidateKey;
  final bool isGroup;
  final FocusNode? candidateNode;
  final String? candidateScopeKey;

  const TvFocusEligibilityContext({
    required this.originNode,
    required this.originTargetKey,
    required this.originGroupKey,
    required this.direction,
    required this.candidateKey,
    required this.isGroup,
    required this.candidateNode,
    required this.candidateScopeKey,
  });
}

/// 焦点转移资格审查拦截器：返回 true 表示允许该候选获焦，false 表示拒绝并继续责任链。
typedef TvFocusEligibilityInterceptor =
    bool Function(TvFocusEligibilityContext context);

/// Group 向 Runtime 暴露的最小控制面。
abstract interface class TvFocusGroupController {
  String get focusStableKey;
  double? get focusOrder;
  FocusNode get focusGroupNode;
  bool get focusEnabled;
  double? get focusPivotAlignment;
  double get focusPivotLeadingPadding;
  TvEnterBehavior get focusEnterBehavior;
  Object? get focusEntryRequester;
  TvFocusMaterializeItemCallback? get focusMaterializeItem;
  TvFocusRedirect focusOnEnter(TraversalDirection direction);
  TvFocusRedirect focusOnExit(TraversalDirection direction);
  TvEdgeBehavior focusEdgeFor(TraversalDirection direction);
  void focusNotifyEdge(TraversalDirection direction);
}

/// 供 `TvFocusRuntime` 直接从 `ScrollableState.context` 解析外层 `TvFocusGroup` 配置的
/// InheritedWidget（避免依赖 `Focus.maybeOf` 在中间嵌套节点上丢失对应 Group）。
class TvFocusGroupInherited extends InheritedWidget {
  final TvFocusGroupController group;

  const TvFocusGroupInherited({
    super.key,
    required this.group,
    required super.child,
  });

  static TvFocusGroupController? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<TvFocusGroupInherited>()
        ?.group;
  }

  @override
  bool updateShouldNotify(TvFocusGroupInherited oldWidget) {
    return !identical(group, oldWidget.group);
  }
}

/// Scope 向 Runtime 和返回派发器暴露的最小控制面。
abstract interface class TvFocusScopeController {
  String get focusStableKey;
  FocusNode get focusScopeNode;
  bool get focusActive;
  bool get focusIsModal;
  bool get focusCapturesFocus;
  bool get focusIsRoot;
}

/// 一次可观测的焦点变化。
@immutable
class TvFocusEvent {
  final FocusNode? previous;
  final FocusNode? current;
  final TvFocusReason reason;
  final String? scopeKey;
  final List<String> groupPath;
  final bool isCaptured;

  const TvFocusEvent({
    required this.previous,
    required this.current,
    required this.reason,
    required this.scopeKey,
    required this.groupPath,
    required this.isCaptured,
  });
}

/// 供开发与测试读取的焦点运行时快照。
@immutable
class TvFocusDiagnosticsSnapshot {
  final String? activeScopeKey;
  final List<String> activeScopeChain;
  final String? currentTargetKey;
  final String? currentGroupKey;
  final int registeredScopeCount;
  final int registeredGroupCount;
  final int registeredTargetCount;
  final List<TvFocusEvent> recentEvents;

  const TvFocusDiagnosticsSnapshot({
    required this.activeScopeKey,
    required this.activeScopeChain,
    required this.currentTargetKey,
    required this.currentGroupKey,
    required this.registeredScopeCount,
    required this.registeredGroupCount,
    required this.registeredTargetCount,
    required this.recentEvents,
  });
}

/// 供 [TvFocusable] 标记区域入口项的轻量标识。
abstract final class TvFocusMarks {
  static final Expando<bool> isEntry = Expando<bool>('tv.focus.entry');
}

enum TvFocusScrollPolicy { ensureVisible, none }
