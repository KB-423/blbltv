import 'dart:async';

import 'package:flutter/material.dart';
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
/// Primary navigation and utility actions share one focus domain. Compact mode
/// only removes supporting labels, so the current FocusNode never unmounts.
class TvTopHeader extends ConsumerStatefulWidget {
  final String currentPath;

  const TvTopHeader({super.key, required this.currentPath});

  @override
  ConsumerState<TvTopHeader> createState() => _TvTopHeaderState();
}

class _TvTopHeaderState extends ConsumerState<TvTopHeader> {
  late Timer _clockTimer;
  Timer? _navigationUnlockTimer;
  String _currentTime = '';

  void _navigateOrFocus(String path) {
    final navService = ref.read(navRailFocusServiceProvider);
    if (widget.currentPath == path) {
      navService.focusContent();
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
    _navigationUnlockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final authState = ref.watch(authProvider);
    final displayMode = ref.watch(topBarDisplayModeProvider);
    final navService = ref.read(navRailFocusServiceProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = displayMode == TopBarDisplayMode.compact;
    final narrowLayout = width < 720;
    final showUtilityLabels = !isCompact && !narrowLayout && width >= 900;
    final showAccountName = !isCompact && !narrowLayout && width >= 1180;
    final showMembership = !isCompact && !narrowLayout && width >= 1180;

    return AnimatedContainer(
      duration: resolveTvMotion(context, tokens.motionMedium),
      curve: tokens.enterCurve,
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
              child: IgnorePointer(
                ignoring: isCompact,
                child: AnimatedOpacity(
                  duration: resolveTvMotion(context, tokens.motionFast),
                  curve: tokens.enterCurve,
                  opacity: isCompact ? 0.0 : 1.0,
                  child: AnimatedSlide(
                    duration: resolveTvMotion(context, tokens.motionMedium),
                    curve: tokens.enterCurve,
                    offset: isCompact ? const Offset(0, -0.35) : Offset.zero,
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
                          contentPath: widget.currentPath,
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: resolveTvMotion(context, tokens.motionMedium),
              curve: tokens.enterCurve,
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10 : 0,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: isCompact ? tokens.glass : Colors.transparent,
                borderRadius: tokens.pillRadius,
                border: Border.all(
                  color: isCompact ? tokens.hairline : Colors.transparent,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _AccountAction(
                    authState: authState,
                    focusNode: navService.avatarFocusNode,
                    compact: !showAccountName,
                    contentPath: widget.currentPath,
                  ),
                  AnimatedSwitcher(
                    duration: resolveTvMotion(context, tokens.motionFast),
                    switchInCurve: tokens.enterCurve,
                    switchOutCurve: tokens.exitCurve,
                    child: showMembership
                        ? Padding(
                            key: const ValueKey('membership.full'),
                            padding: const EdgeInsetsDirectional.only(start: 8),
                            child: _MembershipBadge(authState: authState),
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('membership.compact'),
                          ),
                  ),
                  SizedBox(width: isCompact ? 8 : 14),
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
              ),
            ),
          ],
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
      padding: EdgeInsetsDirectional.fromSTEB(
        tokens.pageInset,
        0,
        tokens.pageInset,
        8,
      ),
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
    return Row(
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
        const SizedBox(width: 8),
        _CategoryNavItem(
          id: TvFocusId.navPopular,
          title: '热门',
          path: RoutePaths.popular,
          currentPath: currentPath,
          focusNode: service.popularFocusNode,
          compact: compact,
        ),
        const SizedBox(width: 8),
        _CategoryNavItem(
          id: TvFocusId.navLive,
          title: '直播',
          path: RoutePaths.live,
          currentPath: currentPath,
          focusNode: service.liveFocusNode,
          compact: compact,
        ),
        const SizedBox(width: 8),
        _CategoryNavItem(
          id: TvFocusId.navChannel,
          title: '频道',
          path: RoutePaths.channel,
          currentPath: currentPath,
          focusNode: service.channelFocusNode,
          compact: compact,
        ),
        const SizedBox(width: 8),
        _CategoryNavItem(
          id: TvFocusId.navDynamics,
          title: '动态',
          path: RoutePaths.dynamics,
          currentPath: currentPath,
          focusNode: service.dynamicsFocusNode,
          compact: compact,
        ),
        const SizedBox(width: 8),
        _CategoryNavItem(
          id: TvFocusId.navBangumi,
          title: '追番',
          path: RoutePaths.bangumi,
          currentPath: currentPath,
          focusNode: service.bangumiFocusNode,
          compact: compact,
        ),
      ],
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
      return currentPath == RoutePaths.home ||
          currentPath == RoutePaths.initial;
    }
    if (path == RoutePaths.channel) {
      return currentPath == RoutePaths.channel ||
          currentPath == RoutePaths.partition;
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
          ref.read(navRailFocusServiceProvider).focusContent();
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
  final String contentPath;

  const _TopBarAction({
    required this.id,
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onSelect,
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
      onDirection: (direction) => _handleNavDown(ref, direction, contentPath),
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
      onDirection: (direction) => _handleNavDown(ref, direction, contentPath),
      leading: ClipOval(
        child: user != null && user.face.isNotEmpty
            ? TvImage(
                imageUrl: user.face,
                width: 26,
                height: 26,
                fit: BoxFit.cover,
              )
            : const SizedBox(
                width: 26,
                height: 26,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0x24242D3A)),
                  child: Icon(Icons.person_rounded, size: 16),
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
        border: Border.all(
          color: isVip
              ? tokens.warning.withValues(alpha: 0.34)
              : tokens.hairline,
        ),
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
  if (path == RoutePaths.search) return TvFocusId.regionSearchGrid;
  return null;
}

bool _handleNavDown(
  WidgetRef ref,
  TraversalDirection direction,
  String currentPath,
) {
  if (direction != TraversalDirection.down) return false;
  if (ref.read(navRailFocusServiceProvider).focusContent()) return true;
  final region = _contentRegionForPath(currentPath);
  if (region != null && TvFocusCoordinator.instance.focusTo(region)) {
    return true;
  }
  return false;
}
