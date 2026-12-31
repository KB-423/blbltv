import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/danmaku/tv_danmaku_overlay.dart';
import '../../../../core/player/player_overlay_state.dart';
import '../../../../core/player/tv_player_overlay_controller.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../../widgets/tv_video_viewport.dart';
import 'tv_ugc_control_overlay.dart';
import 'tv_ugc_player_contract.dart';
import 'tv_ugc_right_option_stack.dart';
import 'ugc_video_companion_provider.dart';

/// 普通投稿视频（UGC）独立整页播放器组件
///
/// 按视频类型封装，可直接用于：
/// - 全屏独立视频路由（[renderVideoViewport] = true）
/// - 首页推荐 / 热门页嵌入态（[renderVideoViewport] = false，底层由 GlobalTvVideoSurface 承载画面）
///
/// 内置统一交互状态机：
/// - 播放中 & 无浮层按 OK → 暂停并呼出控制浮层（首焦落进度条）
/// - 浮层显示 & 焦在进度条按 OK → 隐藏浮层并恢复播放
/// - 暂停中 & 无浮层按 OK → 不显示浮层，直接恢复播放
/// - 右侧选项栈（画质/倍速/合集/详情/设置）打开时自动隐藏底部控制栏
class TvUgcPlayer extends ConsumerStatefulWidget {
  final TvUgcPlayerData data;
  final TvUgcPlayerActions actions;

  /// 是否由本组件渲染底层视频画面与弹幕（独立路由为 true；壳内嵌入态为 false）
  final bool renderVideoViewport;

  /// 当本组件作为纯享/全屏层激活时，是否接管画布焦点与遥控器按键
  final bool active;

  /// 可选外部视频画布焦点节点（便于宿主在进入纯享态时主动落焦）
  final FocusNode? canvasFocusNode;

  /// 纯享无浮层状态下，画布上收到左右/上方向键时的自定义回调（例如推荐页呼出视频栏）
  final TvDirectionCallback? onCanvasDirection;

  /// 浮层显隐变化回调（便于宿主同步状态）
  final ValueChanged<bool>? onOverlayVisibilityChanged;

  /// 是否初始显示控制浮层
  final bool initialShowControls;

  /// 是否按 `bvid` 自动加载 UGC 伴随业务数据（相关推荐、UP主更多作品、合集、真实详情与互动）。
  /// 普通稿件播放器默认开启，确保任意入口体验 100% 一致；PGC 复用壳传入 `false`。
  final bool autoLoadCompanion;

  const TvUgcPlayer({
    super.key,
    required this.data,
    required this.actions,
    this.renderVideoViewport = true,
    this.active = true,
    this.canvasFocusNode,
    this.onCanvasDirection,
    this.onOverlayVisibilityChanged,
    this.initialShowControls = false,
    this.autoLoadCompanion = true,
  });

  @override
  ConsumerState<TvUgcPlayer> createState() => _TvUgcPlayerState();
}

class _TvUgcPlayerState extends ConsumerState<TvUgcPlayer> {
  FocusNode? _ownedCanvasFocusNode;
  late final TvPlayerOverlayController _overlay;
  late final ValueNotifier<TvUgcPlayerData> _dataNotifier;
  Route<void>? _activeModalRoute;
  bool _suppressRestoreControlsOnRoutePop = false;

  TvUgcRightSheetKind? _activeRightSheet;
  bool _showShareQr = false;

  // 长按 OK 2x 倍速播放状态
  Timer? _boostHoldTimer;
  bool _isSpeedBoostActive = false;
  double _speedBeforeBoost = 1.0;
  bool _suppressNextCanvasSelect = false;

  FocusNode get _canvasFocusNode =>
      widget.canvasFocusNode ??
      (_ownedCanvasFocusNode ??= FocusNode(debugLabel: 'TvUgcPlayerCanvas'));

  bool get _hasAnyOverlay => _overlay.hasAnyOverlay;

  bool get _isControlsOverlayShown =>
      widget.active &&
      _overlay.controlsVisible &&
      _activeRightSheet == null &&
      !_showShareQr;

  void _requestCanvasFocusNextFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _canvasFocusNode.canRequestFocus) {
        _canvasFocusNode.requestFocus();
      }
    });
  }

  void _syncGlobalOverlay() {
    if (!mounted) return;
    final isRouteCurrent = isRouteCurrentInHierarchy(context);
    _overlay.attachGlobalNotifier(
      maybeReadPlayerOverlayNotifier(context),
      active: widget.active,
      isRouteCurrent: isRouteCurrent,
    );
  }

  @override
  void initState() {
    super.initState();
    _dataNotifier = ValueNotifier<TvUgcPlayerData>(widget.data);
    _overlay = TvPlayerOverlayController(
      ownerId: widget.data.bvid.isNotEmpty
          ? 'ugc:${widget.data.bvid}'
          : 'ugc:default',
      initialControlsVisible: widget.initialShowControls,
      onStateChanged: () {
        if (mounted) {
          setState(() {});
        }
      },
      onAnyOverlayVisibilityChanged: (visible) =>
          widget.onOverlayVisibilityChanged?.call(visible),
      onAutoHide: _requestCanvasFocusNextFrame,
    );
    FocusManager.instance.addListener(_handleOverlayFocusActivity);
    if (_overlay.controlsVisible) {
      _overlay.resetAutoHideTimer(isPlaying: widget.data.isPlaying);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncGlobalOverlay();
  }

  @override
  void didUpdateWidget(TvUgcPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_dataNotifier.value, widget.data)) {
      final latestData = widget.data;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !identical(_dataNotifier.value, latestData)) {
          _dataNotifier.value = latestData;
        }
      });
    }
    if (oldWidget.active != widget.active) {
      _syncGlobalOverlay();
    }
    if (oldWidget.data.bvid != widget.data.bvid) {
      _overlay.cancelAutoHideTimer();
      final restoreControls = _overlay.controlsVisible;
      _activeRightSheet = null;
      _showShareQr = false;
      _dismissActiveModalRoute(restoreControls: restoreControls);
      if (_overlay.modalVisible) {
        _overlay.closeModal(
          restoreControls: restoreControls,
          isPlaying: widget.data.isPlaying,
        );
      } else if (_overlay.controlsVisible && widget.data.isPlaying) {
        _overlay.resetAutoHideTimer(isPlaying: true);
      }
    } else if (oldWidget.data.isPlaying != widget.data.isPlaying) {
      _overlay.handlePlayingChanged(
        wasPlaying: oldWidget.data.isPlaying,
        isPlaying: widget.data.isPlaying,
      );
    }
    if (!widget.active && _hasAnyOverlay) {
      _closeAllOverlays(requestCanvasFocus: false);
    } else if (oldWidget.initialShowControls &&
        !widget.initialShowControls &&
        _overlay.controlsVisible &&
        _activeModalRoute == null) {
      _closeAllOverlays(requestCanvasFocus: true);
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleOverlayFocusActivity);
    _endSpeedBoost(restore: false);
    _dismissActiveModalRoute(restoreControls: false);
    _overlay.dispose();
    _dataNotifier.dispose();
    _ownedCanvasFocusNode?.dispose();
    super.dispose();
  }

  void _handleOverlayFocusActivity() {
    if (!mounted) return;
    _overlay.handleFocusActivity(isPlaying: widget.data.isPlaying);
  }

  void _dismissActiveModalRoute({required bool restoreControls}) {
    final route = _activeModalRoute;
    if (route == null) return;
    _activeModalRoute = null;
    if (!restoreControls) {
      _suppressRestoreControlsOnRoutePop = true;
    }
    if (route.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
    }
  }

  bool _isOkKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
  }

  void _endSpeedBoost({required bool restore}) {
    _boostHoldTimer?.cancel();
    _boostHoldTimer = null;
    if (_isSpeedBoostActive) {
      _isSpeedBoostActive = false;
      if (restore) {
        widget.actions.onSelectSpeed(_speedBeforeBoost);
      }
      if (mounted) {
        setState(() {});
      }
    }
  }

  bool _handleKeyEvent(KeyEvent event) {
    // 纯享无浮层播放时：长按 OK 触发 2x>> 倍速，松开恢复原倍速
    if (!_hasAnyOverlay && _isOkKey(event.logicalKey)) {
      if (event is KeyDownEvent && widget.data.isPlaying) {
        _boostHoldTimer?.cancel();
        _boostHoldTimer = Timer(const Duration(milliseconds: 380), () {
          if (!mounted || !widget.active || _hasAnyOverlay) return;
          if (!widget.data.isPlaying) return;
          _speedBeforeBoost = widget.data.speed;
          _isSpeedBoostActive = true;
          _suppressNextCanvasSelect = true;
          widget.actions.onSelectSpeed(2.0);
          setState(() {});
        });
      } else if (event is KeyUpEvent) {
        if (_isSpeedBoostActive) {
          _endSpeedBoost(restore: true);
          return true;
        }
        _boostHoldTimer?.cancel();
        _boostHoldTimer = null;
      }
    }

    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      _endSpeedBoost(restore: true);
      if (_hasAnyOverlay) {
        _closeAllOverlays(requestCanvasFocus: true);
      } else {
        _openControlsOverlay();
      }
      return true;
    }

    // 浮层可见期间，任意遥控器按键（方向键移动焦点、确认、长按等）均立即续期 5 秒自动隐藏定时器，
    // 彻底杜绝用户在浮层中移动焦点时中途突然自动隐藏。
    _overlay.handleKeyActivity(event, isPlaying: widget.data.isPlaying);
    return false;
  }

  void _openControlsOverlay({String? initialFocusKey}) {
    _activeRightSheet = null;
    _showShareQr = false;
    _overlay.openControls(
      initialFocusKey: initialFocusKey,
      isPlaying: widget.data.isPlaying,
    );
  }

  void _closeAllOverlays({required bool requestCanvasFocus}) {
    _dismissActiveModalRoute(restoreControls: false);
    _activeRightSheet = null;
    _showShareQr = false;
    _overlay.closeAll();
    if (requestCanvasFocus) {
      _requestCanvasFocusNextFrame();
    }
  }

  void _handleCanvasOk() {
    if (_suppressNextCanvasSelect) {
      _suppressNextCanvasSelect = false;
      return;
    }
    _endSpeedBoost(restore: true);
    // 核心 OK 键状态机：
    // 1. 播放中 & 无浮层 → 暂停并呼出控制浮层（首焦落进度条）
    // 2. 暂停中 & 无浮层 → 不显示浮层，直接恢复播放
    if (widget.data.isPlaying) {
      widget.actions.onPause();
      _openControlsOverlay();
    } else {
      widget.actions.onPlay();
    }
  }

  void _handleProgressBarOk() {
    // 浮层显示 & 焦在进度条按 OK → 隐藏浮层并恢复播放
    _closeAllOverlays(requestCanvasFocus: true);
    if (!widget.data.isPlaying) {
      widget.actions.onPlay();
    }
  }

  TvUgcPlayerData _latestResolvedData = const TvUgcPlayerData();
  TvUgcPlayerActions? _latestResolvedActions;

  void _syncDataNotifier(TvUgcPlayerData resolved) {
    _latestResolvedData = resolved;
    if (!identical(_dataNotifier.value, resolved)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !identical(_dataNotifier.value, resolved)) {
          _dataNotifier.value = resolved;
        }
      });
    }
  }

  TvUgcPlayerData _mergeCompanionData(
    TvUgcPlayerData base,
    UgcVideoCompanionState? companion,
  ) {
    if (companion == null) return base;
    final mergedCardGroups = base.cardGroups.isNotEmpty
        ? base.cardGroups
        : <TvUgcCardGroup>[
            if (companion.relatedVideos.isNotEmpty)
              TvUgcCardGroup(
                id: 'related',
                title: '相关推荐',
                items: companion.relatedVideos,
              ),
            if (companion.upWorks.isNotEmpty)
              TvUgcCardGroup(
                id: 'up_works',
                title: 'UP主更多作品',
                items: companion.upWorks,
              ),
          ];

    return TvUgcPlayerData(
      bvid: base.bvid,
      cid: base.cid,
      title: base.title.isNotEmpty && base.title != '加载中...'
          ? base.title
          : (companion.title.isNotEmpty ? companion.title : base.title),
      subtitle: base.subtitle,
      author: base.author.isNotEmpty ? base.author : companion.author,
      description: companion.description.isNotEmpty
          ? companion.description
          : base.description,
      onlineCount: base.onlineCount,
      isPlaying: base.isPlaying,
      isLoading: base.isLoading,
      isBuffering: base.isBuffering,
      position: base.position,
      duration: base.duration,
      speed: base.speed,
      currentQn: base.currentQn,
      qualities: base.qualities,
      hasLike: companion.hasInteractionOverride
          ? companion.hasLike
          : (base.hasLike || companion.hasLike),
      hasDislike: companion.hasInteractionOverride
          ? companion.hasDislike
          : (base.hasDislike || companion.hasDislike),
      hasCoin: companion.hasInteractionOverride
          ? companion.hasCoin
          : (base.hasCoin || companion.hasCoin),
      hasFav: companion.hasInteractionOverride
          ? companion.hasFav
          : (base.hasFav || companion.hasFav),
      hasSubscribeCollection: base.hasSubscribeCollection,
      ugcSeason: base.ugcSeason ?? companion.ugcSeason,
      parts: base.parts.isNotEmpty ? base.parts : companion.parts,
      currentPartIndex: () {
        final mergedParts = base.parts.isNotEmpty ? base.parts : companion.parts;
        if (base.currentPartIndex > 0 && base.currentPartIndex < mergedParts.length) {
          return base.currentPartIndex;
        }
        if (mergedParts.length > 1 && base.cid > 0) {
          final matched = mergedParts.indexWhere((p) => p.cid == base.cid);
          if (matched >= 0) return matched;
        }
        return base.currentPartIndex;
      }(),
      cdnLines: base.cdnLines,
      currentCdnIndex: base.currentCdnIndex,
      playMode: base.playMode,
      cardGroups: mergedCardGroups,
      error: base.error,
      isPreview: base.isPreview,
      previewHint: base.previewHint,
      purchaseActionLabel: base.purchaseActionLabel,
    );
  }

  TvUgcPlayerActions _mergeCompanionActions(
    TvUgcPlayerActions base,
    UgcVideoCompanionNotifier? companionNotifier,
  ) {
    if (companionNotifier == null) return base;
    return TvUgcPlayerActions(
      onPlay: base.onPlay,
      onPause: base.onPause,
      onSeekTo: base.onSeekTo,
      onSeekBySeconds: base.onSeekBySeconds,
      onToggleSubscribeCollection: base.onToggleSubscribeCollection,
      onToggleLike: base.onToggleLike ?? companionNotifier.toggleLike,
      onTriple: base.onTriple ?? companionNotifier.doTriple,
      onToggleDislike: base.onToggleDislike ?? companionNotifier.toggleDislike,
      onCoin: base.onCoin ?? companionNotifier.addCoin,
      onToggleFav: base.onToggleFav ?? companionNotifier.toggleFavorite,
      onSelectQuality: base.onSelectQuality,
      onSelectSpeed: base.onSelectSpeed,
      onSelectPlayMode: base.onSelectPlayMode,
      onSelectCdnLine: base.onSelectCdnLine,
      onSelectPart: base.onSelectPart,
      onSelectCollectionVideo: base.onSelectCollectionVideo,
      onSelectVideo: base.onSelectVideo,
      onRetry: base.onRetry,
      onUnhandledBack: base.onUnhandledBack,
      onOpenPurchase: base.onOpenPurchase,
    );
  }

  void _openRightSheet(TvUgcRightSheetKind kind) {
    if (!mounted || _activeModalRoute != null) return;
    _suppressRestoreControlsOnRoutePop = false;
    _dataNotifier.value = _latestResolvedData;
    // 右侧透明选项栈打开时自动隐藏底部控制栏
    _showShareQr = false;
    _activeRightSheet = kind;
    _overlay.openModal(returnFocusKey: TvFocusRuntime.current?.currentTargetKey);

    final resolvedActions = _latestResolvedActions ?? widget.actions;
    final sheetActions = TvUgcPlayerActions(
      onPlay: resolvedActions.onPlay,
      onPause: resolvedActions.onPause,
      onSeekTo: resolvedActions.onSeekTo,
      onSeekBySeconds: resolvedActions.onSeekBySeconds,
      onToggleSubscribeCollection: resolvedActions.onToggleSubscribeCollection,
      onToggleLike: resolvedActions.onToggleLike,
      onTriple: resolvedActions.onTriple,
      onToggleDislike: resolvedActions.onToggleDislike,
      onCoin: resolvedActions.onCoin,
      onToggleFav: resolvedActions.onToggleFav,
      onSelectQuality: resolvedActions.onSelectQuality,
      onSelectSpeed: resolvedActions.onSelectSpeed,
      onSelectPlayMode: resolvedActions.onSelectPlayMode,
      onSelectCdnLine: resolvedActions.onSelectCdnLine,
      onSelectPart: resolvedActions.onSelectPart == null
          ? null
          : (partIndex) {
              _suppressRestoreControlsOnRoutePop = true;
              _overlay.closeAll();
              resolvedActions.onSelectPart!(partIndex);
            },
      onSelectCollectionVideo: (video) {
        _suppressRestoreControlsOnRoutePop = true;
        _overlay.closeAll();
        (resolvedActions.onSelectCollectionVideo ??
            resolvedActions.onSelectVideo)(video);
      },
      onSelectVideo: resolvedActions.onSelectVideo,
      onRetry: resolvedActions.onRetry,
      onUnhandledBack: resolvedActions.onUnhandledBack,
      onOpenPurchase: resolvedActions.onOpenPurchase,
    );

    late final TvModalOverlayRoute<void> route;
    route = TvUgcRightOptionStack.buildRoute(
      kind: kind,
      dataListenable: _dataNotifier,
      actions: sheetActions,
      onClose: () {
        if (route.isActive) {
          route.navigator?.pop();
        }
      },
    );
    _activeModalRoute = route;
    Navigator.of(context).push<void>(route).whenComplete(() {
      if (identical(_activeModalRoute, route)) {
        _activeModalRoute = null;
      }
      final suppress = _suppressRestoreControlsOnRoutePop;
      _suppressRestoreControlsOnRoutePop = false;
      if (!mounted) return;
      _activeRightSheet = null;
      if (suppress || !widget.active) {
        if (_overlay.modalVisible) {
          _overlay.closeModal(
            restoreControls: false,
            isPlaying: widget.data.isPlaying,
          );
        }
        return;
      }
      _overlay.closeModal(
        restoreControls: true,
        isPlaying: widget.data.isPlaying,
      );
    });
  }

  void _openShareQr() {
    if (!mounted || _activeModalRoute != null) return;
    _suppressRestoreControlsOnRoutePop = false;
    _activeRightSheet = null;
    _showShareQr = true;
    _overlay.openModal(returnFocusKey: TvFocusRuntime.current?.currentTargetKey);

    late final TvModalOverlayRoute<void> route;
    route = TvUgcShareQrDialog.buildRoute(
      bvid: widget.data.bvid,
      title: widget.data.title,
      onClose: () {
        if (route.isActive) {
          route.navigator?.pop();
        }
      },
    );
    _activeModalRoute = route;
    Navigator.of(context).push<void>(route).whenComplete(() {
      if (identical(_activeModalRoute, route)) {
        _activeModalRoute = null;
      }
      final suppress = _suppressRestoreControlsOnRoutePop;
      _suppressRestoreControlsOnRoutePop = false;
      if (!mounted) return;
      _showShareQr = false;
      if (suppress || !widget.active) {
        if (_overlay.modalVisible) {
          _overlay.closeModal(
            restoreControls: false,
            isPlaying: widget.data.isPlaying,
          );
        }
        return;
      }
      _overlay.closeModal(
        restoreControls: true,
        isPlaying: widget.data.isPlaying,
      );
    });
  }

  void _resetAutoHideTimer() {
    _overlay.resetAutoHideTimer(isPlaying: widget.data.isPlaying);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final useCompanion =
        widget.active && widget.autoLoadCompanion && widget.data.bvid.isNotEmpty;
    final companionState = useCompanion
        ? ref.watch(ugcVideoCompanionProvider(widget.data.bvid))
        : null;
    final companionNotifier = useCompanion
        ? ref.read(ugcVideoCompanionProvider(widget.data.bvid).notifier)
        : null;
    final data = _mergeCompanionData(widget.data, companionState);
    final actions = _mergeCompanionActions(widget.actions, companionNotifier);
    _latestResolvedActions = actions;
    _syncDataNotifier(data);

    return TvKeyScope(
      enabled: widget.active,
      onKeyEvent: _handleKeyEvent,
      child: Stack(
      fit: StackFit.expand,
      children: [
        // 1. 视频画面与画布焦点（独立路由时渲染 TvVideoViewport + 弹幕；嵌入态透传底层画面）
        if (widget.active)
          TvFocusable(
            id: TvFocusId.playerCanvas,
            stableKey: 'ugc.player.canvas',
            focusNode: _canvasFocusNode,
            autofocus: !_hasAnyOverlay,
            enableEffects: false,
            onSelect: _handleCanvasOk,
            onDirection: (direction) {
              if (!_hasAnyOverlay) {
                if (widget.onCanvasDirection?.call(direction) == true) {
                  return true;
                }
                if (direction == TraversalDirection.down ||
                    direction == TraversalDirection.left ||
                    direction == TraversalDirection.right) {
                  // 不在画布层私自接管左右快进/快退，统一拉起控制浮层并将焦点落到进度条，
                  // 交由浮层进度条统一处理短按与长按加速调节。
                  _openControlsOverlay(initialFocusKey: 'ugc.progress.bar');
                  return true;
                }
              }
              return false;
            },
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _handleCanvasOk,
              child: widget.renderVideoViewport
                  ? const Center(child: TvVideoViewport(fit: BoxFit.contain))
                  : const SizedBox.expand(),
            ),
          )
        else if (widget.renderVideoViewport)
          const Center(child: TvVideoViewport(fit: BoxFit.contain)),

        // 2. 独立路由实时弹幕层（嵌入态已由 GlobalTvVideoSurface 承载）
        if (widget.renderVideoViewport && data.cid > 0)
          Positioned.fill(
            child: TvDanmakuOverlay(
              cid: data.cid,
              position: data.position,
              isPlaying: data.isPlaying,
              playbackSpeed: data.speed,
            ),
          ),

        // 3. 缓冲加载指示器
        if (widget.renderVideoViewport && (data.isLoading || data.isBuffering))
          Center(
            child: SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                strokeWidth: 3.0,
                valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
              ),
            ),
          ),

        // 4. 错误视图
        if (widget.renderVideoViewport && data.error != null && !data.isLoading)
          Center(
            child: TvErrorView(error: data.error!, onRetry: widget.actions.onRetry ?? () {}),
          ),

        // 5. 底部两段式控制浮层（右侧栈或扫码弹窗开启时自动隐藏，退场第 0 帧即释放焦点域与返回栈）
        if (widget.active)
          TvOverlaySurface(
            visible: _isControlsOverlayShown,
            scopeKey: 'ugc.control.overlay',
            debugKey: 'ugc.controls.switcher',
            duration: tokens.motionFast,
            slideOffset: const Offset(0, 0.03),
            child: TvUgcControlOverlay(
              manageOverlayScope: false,
              data: data,
              actions: actions,
              initialFocusKey: _overlay.returnFocusKey,
              onProgressBarOk: _handleProgressBarOk,
              onOpenShareQr: _openShareQr,
              onOpenRightSheet: _openRightSheet,
              onUserInteraction: _resetAutoHideTimer,
              onCloseOverlay: () => _closeAllOverlays(requestCanvasFocus: true),
            ),
          ),

        // 6. 纯享态长按 OK 2 倍速提示（中间靠下简洁 2x>> Text）
        // 注：右侧透明选项栈与扫码分享弹窗已迁入独立 TvModalOverlayRoute，不再内联于 Stack 中。
        if (widget.active && _isSpeedBoostActive)
          Positioned(
            left: 0,
            right: 0,
            bottom: 92,
            child: TvPassiveOverlay(
              visible: true,
              duration: tokens.motionFast,
              child: Center(
                child: Text(
                  '2x>>',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    shadows: [
                      Shadow(
                        color: tokens.shadow.withValues(alpha: 0.8),
                        blurRadius: 8,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
      ),
    );
  }
}
