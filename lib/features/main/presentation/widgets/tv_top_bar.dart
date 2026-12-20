import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../user/presentation/providers/auth_provider.dart';
import '../../../user/presentation/providers/auth_state.dart';
import '../providers/nav_rail_focus_provider.dart';

/// Single-row command bar for the TV shell.
///
/// Primary navigation and utility actions share one focus domain.
/// In `TvMainShell`, the trailing account avatar and clock are hosted by
/// [TvShellStatusOverlay] as a `Stack` `Positioned` layer so collapsing the
/// command bar in immersive mode leaves zero invisible layout occlusion.
class TvTopHeader extends ConsumerStatefulWidget {
  final String currentPath;

  /// When false (used inside [TvMainShell]), the right-side account/clock
  /// controls are rendered by [TvShellStatusOverlay] in the parent `Stack`
  /// and this bar only reserves trailing space while visible.
  final bool includeStatusOverlay;

  const TvTopHeader({
    super.key,
    required this.currentPath,
    this.includeStatusOverlay = true,
  });

  @override
  ConsumerState<TvTopHeader> createState() => _TvTopHeaderState();
}

class _TvTopHeaderState extends ConsumerState<TvTopHeader> {
  Timer? _navigationUnlockTimer;

  void _navigateOrFocus(String path) {
    if (widget.currentPath == path) {
      return;
    }
    if (_navigationUnlockTimer?.isActive ?? false) return;

    final router = GoRouter.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) router.go(path);
    });
    _navigationUnlockTimer = Timer(const Duration(milliseconds: 220), () {
      _navigationUnlockTimer = null;
    });
  }

  @override
  void dispose() {
    _navigationUnlockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final navService = ref.read(navRailFocusServiceProvider);
    final width = MediaQuery.sizeOf(context).width;
    final narrowLayout = width < 720;
    final showUtilityLabels = !narrowLayout && width >= 900;
    final showAccountName = !narrowLayout && width >= 1180;
    final reservedOverlayWidth = showAccountName ? 248.0 : 124.0;

    return Container(
      alignment: Alignment.center,
      padding: EdgeInsetsDirectional.fromSTEB(
        tokens.pageInset - 16,
        8,
        tokens.pageInset - 16,
        8,
      ),
      child: TvFocusGroup(
        stableKey: 'shell.navigation',
        horizontalEdge: TvEdgeBehavior.stop,
        verticalEdge: TvEdgeBehavior.leave,
        onFocusChange: navService.notifyFocusChange,
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: _PrimaryNavigation(
                      currentPath: widget.currentPath,
                      compact: narrowLayout,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _TopBarAction(
                    id: TvFocusId.topSearch,
                    focusNode: navService.searchFocusNode,
                    icon: Icons.search_rounded,
                    label: showUtilityLabels ? '搜索' : null,
                    selected: widget.currentPath == RoutePaths.search,
                    onSelect: () => _navigateOrFocus(RoutePaths.search),
                    contentPath: widget.currentPath,
                  ),
                  const SizedBox(width: 4),
                  _TopBarAction(
                    id: TvFocusId.topHistory,
                    focusNode: navService.historyFocusNode,
                    icon: Icons.history_rounded,
                    label: showUtilityLabels ? '历史' : null,
                    selected: widget.currentPath == RoutePaths.user,
                    onSelect: () => _navigateOrFocus(RoutePaths.user),
                    onRightDirection: () =>
                        TvFocusCoordinator.instance.focusTo(TvFocusId.topAvatar),
                    contentPath: widget.currentPath,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            if (widget.includeStatusOverlay)
              TvShellStatusOverlay(
                currentPath: widget.currentPath,
                isImmersive: false,
                visible: true,
                embedded: true,
              )
            else
              SizedBox(width: reservedOverlayWidth),
          ],
        ),
      ),
    );
  }
}

/// Top-right account avatar + clock overlay.
///
/// Hosted as a `Positioned` layer in [TvMainShell]'s `Stack`:
/// - Non-immersive (`isImmersive == false`): full size, aligned with top bar, focusable.
/// - Immersive with UI visible (`isImmersive == true && visible == true`, e.g.
///   recommend/popular rail `index >= 1` or playback control overlay): shrinks smoothly
///   into a compact non-focusable corner indicator without occupying layout height.
/// - Pure playback (`visible == false`): fades out with the same lifecycle as the
///   player overlay.
class TvShellStatusOverlay extends ConsumerStatefulWidget {
  final String currentPath;
  final bool isImmersive;
  final bool visible;
  final bool embedded;

  const TvShellStatusOverlay({
    super.key,
    required this.currentPath,
    required this.isImmersive,
    required this.visible,
    this.embedded = false,
  });

  @override
  ConsumerState<TvShellStatusOverlay> createState() =>
      _TvShellStatusOverlayState();
}

class _TvShellStatusOverlayState extends ConsumerState<TvShellStatusOverlay> {
  late Timer _clockTimer;
  String _currentTime = '';

  @override
  void initState() {
    super.initState();
    _updateClock();
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _updateClock();
    });
  }

  void _updateClock() {
    final now = DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final formatted = '$hour:$minute';
    if (_currentTime != formatted && mounted) {
      setState(() => _currentTime = formatted);
    }
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final authState = ref.watch(authProvider);
    final navService = ref.read(navRailFocusServiceProvider);
    final width = MediaQuery.sizeOf(context).width;
    final narrowLayout = width < 720;
    final showAccountName = !widget.isImmersive && !narrowLayout && width >= 1180;
    final showMembership = !widget.isImmersive && !narrowLayout && width >= 1180;
    final nonInteractive = widget.isImmersive || !widget.visible;
    final motionFast = resolveTvMotion(context, tokens.motionFast);
    final motionMedium = resolveTvMotion(context, tokens.motionMedium);

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AccountAction(
          authState: authState,
          focusNode: navService.avatarFocusNode,
          compact: !showAccountName,
          contentPath: widget.currentPath,
        ),
        AnimatedSwitcher(
          duration: motionFast,
          switchInCurve: tokens.enterCurve,
          switchOutCurve: tokens.exitCurve,
          child: showMembership
              ? Padding(
                  key: const ValueKey('membership.full'),
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: _MembershipBadge(authState: authState),
                )
              : const SizedBox.shrink(key: ValueKey('membership.compact')),
        ),
        SizedBox(width: widget.isImmersive ? 8 : 14),
        Text(
          _currentTime.isNotEmpty ? _currentTime : '--:--',
          style: TextStyle(
            color: tokens.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.9,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    if (widget.embedded) {
      return row;
    }

    return IgnorePointer(
      ignoring: nonInteractive,
      child: ExcludeFocus(
        excluding: nonInteractive,
        child: AnimatedOpacity(
          duration: motionMedium,
          curve: tokens.enterCurve,
          opacity: widget.visible ? 1.0 : 0.0,
          child: AnimatedScale(
            duration: motionMedium,
            curve: tokens.enterCurve,
            scale: widget.isImmersive ? 0.88 : 1.0,
            alignment: Alignment.centerRight,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: tokens.pageInset - 16,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: row,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compatibility entry point for pages/tests that mount the category navigation
/// without the full shell command bar.
class TvCategoryBar extends ConsumerWidget {
  final String currentPath;

  const TvCategoryBar({super.key, required this.currentPath});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = TvDesignSystem.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(tokens.pageInset, 0, tokens.pageInset, 8),
      child: TvFocusGroup(
        stableKey: 'shell.category.navigation',
        horizontalEdge: TvEdgeBehavior.stop,
        verticalEdge: TvEdgeBehavior.leave,
        onFocusChange: ref.read(navRailFocusServiceProvider).notifyFocusChange,
        child: _PrimaryNavigation(currentPath: currentPath, compact: false),
      ),
    );
  }
}

/// Compatibility wrapper retained for older imports.
class TvTopBar extends ConsumerWidget {
  final String currentPath;

  const TvTopBar({super.key, required this.currentPath});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayMode = ref.watch(topBarDisplayModeProvider);
    if (displayMode == TopBarDisplayMode.hidden) {
      return const SizedBox.shrink();
    }
    return TvTopHeader(currentPath: currentPath);
  }
}

class _PrimaryNavigation extends ConsumerWidget {
  final String currentPath;
  final bool compact;

  const _PrimaryNavigation({required this.currentPath, required this.compact});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(navRailFocusServiceProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CategoryNavItem(
            id: TvFocusId.navRecommend,
            title: '推荐',
            path: RoutePaths.home,
            currentPath: currentPath,
            focusNode: service.recommendFocusNode,
            compact: compact,
          ),
          const SizedBox(width: 6),
          _CategoryNavItem(
            id: TvFocusId.navPopular,
            title: '热门',
            path: RoutePaths.popular,
            currentPath: currentPath,
            focusNode: service.popularFocusNode,
            compact: compact,
          ),
          const SizedBox(width: 6),
          _CategoryNavItem(
            id: TvFocusId.navLive,
            title: '直播',
            path: RoutePaths.live,
            currentPath: currentPath,
            focusNode: service.liveFocusNode,
            compact: compact,
          ),
          const SizedBox(width: 6),
          _CategoryNavItem(
            id: TvFocusId.navChannel,
            title: '频道',
            path: RoutePaths.channel,
            currentPath: currentPath,
            focusNode: service.channelFocusNode,
            compact: compact,
          ),
          const SizedBox(width: 6),
          _CategoryNavItem(
            id: TvFocusId.navDynamics,
            title: '动态',
            path: RoutePaths.dynamics,
            currentPath: currentPath,
            focusNode: service.dynamicsFocusNode,
            compact: compact,
          ),
          const SizedBox(width: 6),
          _CategoryNavItem(
            id: TvFocusId.navBangumi,
            title: '追番',
            path: RoutePaths.bangumi,
            currentPath: currentPath,
            focusNode: service.bangumiFocusNode,
            compact: compact,
          ),
          const SizedBox(width: 6),
          _CategoryNavItem(
            id: TvFocusId.navCinema,
            title: '影视',
            path: RoutePaths.cinema,
            currentPath: currentPath,
            focusNode: service.cinemaFocusNode,
            compact: compact,
          ),
        ],
      ),
    );
  }
}

class _CategoryNavItem extends ConsumerWidget {
  final TvFocusId id;
  final String title;
  final String path;
  final String currentPath;
  final FocusNode focusNode;
  final bool compact;

  const _CategoryNavItem({
    required this.id,
    required this.title,
    required this.path,
    required this.currentPath,
    required this.focusNode,
    required this.compact,
  });

  bool get _selected {
    if (path == RoutePaths.home) {
      return currentPath == RoutePaths.home || currentPath == RoutePaths.initial;
    }
    if (path == RoutePaths.channel) {
      return currentPath == RoutePaths.channel || currentPath == RoutePaths.partition;
    }
    return currentPath == path;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TvTab(
      id: id,
      stableKey: id.key,
      selected: _selected,
      focusNode: focusNode,
      onClick: () {
        if (_selected) {
          return;
        }
        context.go(path);
      },
      onFocusChange: (focused) {
        final service = ref.read(navRailFocusServiceProvider);
        if (focused) {
          service.registerSelectedNode(focusNode);
          ref.read(topBarDisplayModeProvider.notifier).showFull();
        }
      },
      onDirection: (direction) {
        if (direction != TraversalDirection.down) return false;
        if (ref.read(navRailFocusServiceProvider).focusContent()) {
          return true;
        }
        final region = _contentRegionForPath(currentPath);
        if (region != null && TvFocusCoordinator.instance.focusTo(region)) {
          return true;
        }
        return false;
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Text(title, style: TextStyle(fontSize: compact ? 13 : 14))],
      ),
    );
  }
}

class _TopBarAction extends ConsumerWidget {
  final TvFocusId id;
  final FocusNode focusNode;
  final IconData icon;
  final String? label;
  final bool selected;
  final VoidCallback onSelect;
  final bool Function()? onRightDirection;
  final String contentPath;

  const _TopBarAction({
    required this.id,
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onSelect,
    this.onRightDirection,
    required this.contentPath,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = TvDesignSystem.of(context);
    return TvButton(
      id: id,
      stableKey: id.key,
      focusNode: focusNode,
      variant: TvButtonVariant.text,
      selected: selected,
      onClick: onSelect,
      onFocusChange: (focused) {
        if (focused) {
          final service = ref.read(navRailFocusServiceProvider);
          service.registerSelectedNode(focusNode);
          service.notifyFocusChange(true);
          ref.read(topBarDisplayModeProvider.notifier).showFull();
        }
      },
      onDirection: (direction) {
        if (direction == TraversalDirection.right && onRightDirection != null) {
          return onRightDirection!();
        }
        return _handleNavDown(ref, direction, contentPath);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          AnimatedSwitcher(
            duration: resolveTvMotion(context, tokens.motionFast),
            switchInCurve: tokens.enterCurve,
            switchOutCurve: tokens.exitCurve,
            child: label == null
                ? const SizedBox.shrink(key: ValueKey('action.compact'))
                : Padding(
                    key: ValueKey('action.$label'),
                    padding: const EdgeInsetsDirectional.only(start: 7),
                    child: Text(label!, style: const TextStyle(fontSize: 13)),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AccountAction extends ConsumerWidget {
  final AuthState authState;
  final FocusNode focusNode;
  final bool compact;
  final String contentPath;

  const _AccountAction({
    required this.authState,
    required this.focusNode,
    required this.compact,
    required this.contentPath,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = authState.user;
    final tokens = TvDesignSystem.of(context);
    return TvButton(
      id: TvFocusId.topAvatar,
      stableKey: TvFocusId.topAvatar.key,
      focusNode: focusNode,
      variant: TvButtonVariant.text,
      selected: contentPath == RoutePaths.settings,
      onClick: () => context.go(RoutePaths.settings),
      onFocusChange: (focused) {
        if (focused) {
          final service = ref.read(navRailFocusServiceProvider);
          service.registerSelectedNode(focusNode);
          service.notifyFocusChange(true);
          ref.read(topBarDisplayModeProvider.notifier).showFull();
        }
      },
      onDirection: (direction) {
        if (direction == TraversalDirection.left) {
          return TvFocusCoordinator.instance.focusTo(TvFocusId.topHistory);
        }
        return _handleNavDown(ref, direction, contentPath);
      },
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 6),
      leading: SizedBox.square(
        dimension: 28,
        child: ClipOval(
          child: user != null && user.face.isNotEmpty
              ? TvImage(imageUrl: user.face, width: 28, height: 28, fit: BoxFit.cover)
              : DecoratedBox(
                  decoration: BoxDecoration(color: tokens.glassStrong),
                  child: const Icon(Icons.person_rounded, size: 16),
                ),
        ),
      ),
      child: AnimatedSwitcher(
        duration: resolveTvMotion(context, tokens.motionFast),
        switchInCurve: tokens.enterCurve,
        switchOutCurve: tokens.exitCurve,
        child: compact
            ? const SizedBox.shrink(key: ValueKey('account.compact'))
            : Text(
                key: const ValueKey('account.full'),
                authState.isLoggedIn && user != null ? user.uname : '未登录',
                style: const TextStyle(fontSize: 13),
              ),
      ),
    );
  }
}

class _MembershipBadge extends StatelessWidget {
  final AuthState authState;

  const _MembershipBadge({required this.authState});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final user = authState.user;
    final isVip = authState.isLoggedIn && user?.vipStatus == 1;
    final label = authState.isLoggedIn && user != null
        ? (user.vipLabelText.isNotEmpty ? user.vipLabelText : '会员')
        : '游客';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isVip ? tokens.warning.withValues(alpha: 0.14) : tokens.glass,
        borderRadius: tokens.pillRadius,
        border: Border.all(color: isVip ? tokens.warning.withValues(alpha: 0.34) : tokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isVip ? Icons.workspace_premium_rounded : Icons.person_rounded,
              size: 13,
              color: isVip ? tokens.warning : tokens.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isVip ? tokens.warning : tokens.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TvFocusId? _contentRegionForPath(String path) {
  if (path == RoutePaths.home || path == RoutePaths.initial) {
    return TvFocusId.regionHomeRail;
  }
  if (path == RoutePaths.popular) return TvFocusId.regionPopularRail;
  if (path == RoutePaths.channel || path == RoutePaths.partition) {
    return TvFocusId.regionChannelMain;
  }
  if (path == RoutePaths.dynamics) return TvFocusId.regionDynamicsFeed;
  if (path == RoutePaths.live) return TvFocusId.regionLiveGrid;
  if (path == RoutePaths.bangumi) return TvFocusId.regionBangumiGrid;
  if (path == RoutePaths.cinema) return TvFocusId.regionCinemaShelf;
  if (path == RoutePaths.search) return TvFocusId.regionSearchGrid;
  return null;
}

bool _handleNavDown(WidgetRef ref, TraversalDirection direction, String currentPath) {
  if (direction != TraversalDirection.down) return false;
  if (ref.read(navRailFocusServiceProvider).focusContent()) return true;
  final region = _contentRegionForPath(currentPath);
  if (region != null && TvFocusCoordinator.instance.focusTo(region)) {
    return true;
  }
  return false;
}
