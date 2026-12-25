import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../tv_focus/tv_focus_scope.dart';
import 'player_overlay_state.dart';

/// 检查当前路由及外层 [TvRouteFocusScope]（含嵌套 `ShellRoute`）是否均处于栈顶活跃态。
///
/// 两项查询均在当前 [BuildContext] 上注册 `InheritedWidget` 依赖，
/// 外层路由被覆盖或恢复时会自动触发 `didChangeDependencies`。
bool isRouteCurrentInHierarchy(BuildContext context) {
  final nearestCurrent = ModalRoute.of(context)?.isCurrent ?? true;
  final routeScopeCurrent = TvRouteFocusScope.isCurrentOf(context);
  return nearestCurrent && routeScopeCurrent;
}

/// 所有播放器共用的悬浮控制层状态与生命周期控制器。
///
/// 统一托管：
/// - 主控制浮层 (`controlsVisible`) 与模态子浮层 (`modalVisible`) 显隐；
/// - 5 秒无操作自动隐藏定时器与暂停态保持；
/// - 按键活动与焦点移动自动续期；
/// - 向全局 [playerOverlayProvider] 同步上报（自动避开 build/unmount 帧内写操作）。
class TvPlayerOverlayController {
  final String ownerId;
  final Duration autoHideDuration;
  final VoidCallback? onStateChanged;
  final ValueChanged<bool>? onAnyOverlayVisibilityChanged;
  final VoidCallback? onAutoHide;

  final Object _token = Object();
  bool _controlsVisible;
  bool _modalVisible = false;
  String? returnFocusKey;

  Timer? _autoHideTimer;
  FocusNode? _lastOverlayFocusNode;
  PlayerOverlayNotifier? _globalNotifier;
  bool _active = true;
  bool _isRouteCurrent = true;
  bool _isDisposed = false;

  TvPlayerOverlayController({
    required this.ownerId,
    bool initialControlsVisible = false,
    this.autoHideDuration = const Duration(seconds: 5),
    this.onStateChanged,
    this.onAnyOverlayVisibilityChanged,
    this.onAutoHide,
  }) : _controlsVisible = initialControlsVisible;

  bool get controlsVisible => _controlsVisible;
  bool get modalVisible => _modalVisible;
  bool get hasAnyOverlay => _controlsVisible || _modalVisible;

  void _runWithGlobalSafety(void Function() action) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      action();
    } else {
      Future<void>.microtask(action);
    }
  }

  void _syncGlobal() {
    final notifier = _globalNotifier;
    if (notifier == null) return;
    final effectiveControls =
        _active && _isRouteCurrent && _controlsVisible && !_modalVisible;
    final effectiveModal = _active && _isRouteCurrent && _modalVisible;
    _runWithGlobalSafety(() {
      if (_isDisposed || !identical(_globalNotifier, notifier)) return;
      notifier.report(
        _token,
        ownerId: ownerId,
        controlsVisible: effectiveControls,
        modalVisible: effectiveModal,
      );
    });
  }

  void attachGlobalNotifier(
    PlayerOverlayNotifier? notifier, {
    required bool active,
    required bool isRouteCurrent,
  }) {
    final previous = _globalNotifier;
    if (!identical(previous, notifier) && previous != null) {
      _runWithGlobalSafety(() => previous.unregister(_token));
    }
    _globalNotifier = notifier;
    _active = active;
    _isRouteCurrent = isRouteCurrent;
    _syncGlobal();
  }

  void openControls({
    String? initialFocusKey,
    required bool isPlaying,
  }) {
    returnFocusKey = initialFocusKey;
    _controlsVisible = true;
    _modalVisible = false;
    resetAutoHideTimer(isPlaying: isPlaying);
    _syncGlobal();
    onStateChanged?.call();
    onAnyOverlayVisibilityChanged?.call(true);
  }

  void openModal({String? returnFocusKey}) {
    cancelAutoHideTimer();
    this.returnFocusKey = returnFocusKey;
    _controlsVisible = false;
    _modalVisible = true;
    _syncGlobal();
    onStateChanged?.call();
    onAnyOverlayVisibilityChanged?.call(true);
  }

  void closeModal({
    required bool restoreControls,
    required bool isPlaying,
  }) {
    _modalVisible = false;
    if (restoreControls && _active) {
      _controlsVisible = true;
      resetAutoHideTimer(isPlaying: isPlaying);
    } else if (!restoreControls) {
      cancelAutoHideTimer();
    }
    _syncGlobal();
    onStateChanged?.call();
    onAnyOverlayVisibilityChanged?.call(hasAnyOverlay);
  }

  void closeAll() {
    cancelAutoHideTimer();
    _controlsVisible = false;
    _modalVisible = false;
    _lastOverlayFocusNode = null;
    _syncGlobal();
    onStateChanged?.call();
    onAnyOverlayVisibilityChanged?.call(false);
  }

  void resetAutoHideTimer({required bool isPlaying}) {
    _autoHideTimer?.cancel();
    if (_isDisposed || !_controlsVisible || _modalVisible || !isPlaying) return;
    _autoHideTimer = Timer(autoHideDuration, () {
      if (_isDisposed || !_controlsVisible || _modalVisible) return;
      closeAll();
      onAutoHide?.call();
    });
  }

  void cancelAutoHideTimer() {
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
  }

  void handlePlayingChanged({
    required bool wasPlaying,
    required bool isPlaying,
  }) {
    if (wasPlaying == isPlaying) return;
    if (isPlaying && _controlsVisible && !_modalVisible) {
      resetAutoHideTimer(isPlaying: true);
    } else if (!isPlaying) {
      cancelAutoHideTimer();
    }
  }

  void handleFocusActivity({required bool isPlaying}) {
    if (_isDisposed || !_active || !_controlsVisible || _modalVisible) {
      _lastOverlayFocusNode = null;
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && !identical(primary, _lastOverlayFocusNode)) {
      _lastOverlayFocusNode = primary;
      resetAutoHideTimer(isPlaying: isPlaying);
    }
  }

  void handleKeyActivity(KeyEvent event, {required bool isPlaying}) {
    if (!_controlsVisible || _modalVisible) return;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.audioVolumeUp ||
        key == LogicalKeyboardKey.audioVolumeDown ||
        key == LogicalKeyboardKey.audioVolumeMute) {
      return;
    }
    resetAutoHideTimer(isPlaying: isPlaying);
  }

  void dispose() {
    _isDisposed = true;
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
    final notifier = _globalNotifier;
    _globalNotifier = null;
    if (notifier != null) {
      _runWithGlobalSafety(() => notifier.unregister(_token));
    }
  }
}
