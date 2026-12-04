import 'package:flutter/widgets.dart';

import 'tv_focus_types.dart';

/// 局部焦点请求句柄，对标 Compose `FocusRequester`。
///
/// Requester 不拥有 [FocusNode]；节点生命周期仍由实际页面组件负责。
class TvFocusRequester {
  FocusNode? _node;
  TvFocusGroupController? _group;
  Object? _attachmentToken;
  String? _stableKey;

  FocusNode? get attachedNode => _node;
  TvFocusGroupController? get attachedGroup => _group;
  String? get stableKey => _stableKey;
  bool get isAttached => _node != null || _group != null;

  /// 仅供 Target 组件在挂载时调用。
  void attachNode(
    FocusNode node, {
    required Object token,
    required String stableKey,
  }) {
    if (_group != null && !identical(_attachmentToken, token)) {
      assert(false, 'TvFocusRequester 已绑定到 Group：$stableKey');
      return;
    }
    _node = node;
    _group = null;
    _attachmentToken = token;
    _stableKey = stableKey;
  }

  /// 仅供 Group 组件在挂载时调用。
  void attachGroup(
    TvFocusGroupController group, {
    required Object token,
    required String stableKey,
  }) {
    if (_node != null && !identical(_attachmentToken, token)) {
      assert(false, 'TvFocusRequester 已绑定到 Target：$stableKey');
      return;
    }
    _node = null;
    _group = group;
    _attachmentToken = token;
    _stableKey = stableKey;
  }

  /// 仅供当前挂载者解除绑定。
  void detach(Object token) {
    if (!identical(_attachmentToken, token)) return;
    _node = null;
    _group = null;
    _attachmentToken = null;
    _stableKey = null;
  }

  /// 请求此 Target 或 Group。
  ///
  /// [afterFrame] / [whenAvailable] 会在真实焦点提交后返回 definite result。
  Future<TvFocusResult> requestFocus({
    TvFocusRequestTiming timing = TvFocusRequestTiming.immediate,
    TvFocusReason reason = TvFocusReason.programmatic,
  }) {
    return TvFocusRequesterDispatcher.instance.request(
      this,
      timing: timing,
      reason: reason,
    );
  }

  /// 供兼容层同步发起一次请求，只表示请求是否被 Runtime 接受。
  bool requestFocusNow({TvFocusReason reason = TvFocusReason.programmatic}) {
    return TvFocusRequesterDispatcher.instance.requestNow(this, reason: reason);
  }

  @override
  String toString() {
    return 'TvFocusRequester($_stableKey, attached: $isAttached)';
  }
}

/// 由 Runtime 安装的 Requester 调度桥，避免 Requester 反向依赖具体 Runtime。
abstract interface class TvFocusRequesterScheduler {
  Future<TvFocusResult> request(
    TvFocusRequester requester, {
    required TvFocusRequestTiming timing,
    required TvFocusReason reason,
  });

  bool requestNow(TvFocusRequester requester, {required TvFocusReason reason});
}

class TvFocusRequesterDispatcher {
  TvFocusRequesterDispatcher._();

  static final TvFocusRequesterDispatcher instance =
      TvFocusRequesterDispatcher._();

  TvFocusRequesterScheduler? _scheduler;

  void install(TvFocusRequesterScheduler scheduler) {
    _scheduler = scheduler;
  }

  void uninstall(TvFocusRequesterScheduler scheduler) {
    if (identical(_scheduler, scheduler)) {
      _scheduler = null;
    }
  }

  Future<TvFocusResult> request(
    TvFocusRequester requester, {
    required TvFocusRequestTiming timing,
    required TvFocusReason reason,
  }) async {
    final scheduler = _scheduler;
    if (scheduler == null) {
      return const TvFocusResult(
        TvFocusResultStatus.targetUnavailable,
        message: 'TvFocusRuntime 尚未安装',
      );
    }
    return scheduler.request(requester, timing: timing, reason: reason);
  }

  bool requestNow(TvFocusRequester requester, {required TvFocusReason reason}) {
    final scheduler = _scheduler;
    if (scheduler == null) return false;
    return scheduler.requestNow(requester, reason: reason);
  }
}
