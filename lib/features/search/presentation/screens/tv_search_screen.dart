import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_page_header.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../home/presentation/widgets/tv_video_card.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../providers/search_provider.dart';
import '../providers/search_state.dart';

/// TV 搜索界面
/// 完全遵循 10-foot TV 交互规范：
/// - 采用原生 TV TextField（调起电视系统自带的输入法，如 Android TV Gboard / Leanback IME / 搜狗输入法）
/// - 支持遥控器一键点击实时热搜词快速直达
/// - 搜索结果采用 3 列卡片网格复用展示，支持遥控器导航与无缝全屏播放
class TvSearchScreen extends ConsumerStatefulWidget {
  const TvSearchScreen({super.key});

  @override
  ConsumerState<TvSearchScreen> createState() => _TvSearchScreenState();
}

class _TvSearchScreenState extends ConsumerState<TvSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _textFieldFocusNode = FocusNode(
    debugLabel: 'SearchTextField',
  );
  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _gridListState;
  final TvLazyListState _hotWordsListState = TvLazyListState();
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'SearchContentFocusMemory',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;
  int _initialFocusGeneration = 0;

  @override
  void initState() {
    super.initState();
    _gridListState = TvLazyListState(
      controller: _scrollController,
      ownsController: false,
    );
    _searchController.addListener(_onTextChanged);
    final focusGeneration = ++_initialFocusGeneration;
    _requestInitialInputFocus(focusGeneration, 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final service = ref.read(navRailFocusServiceProvider);
        _navFocusService = service;
        _contentFocusRegistration = service.registerContentFocusCallback(
          _restoreContentFocus,
        );
      }
    });
  }

  void _onTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _requestInitialInputFocus(int generation, int frame) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _initialFocusGeneration) return;
      final route = ModalRoute.of(context);
      if (route?.isCurrent == false) {
        if (frame < 12) {
          _requestInitialInputFocus(generation, frame + 1);
        }
        return;
      }
      if (_textFieldFocusNode.context?.mounted == true &&
          _textFieldFocusNode.canRequestFocus) {
        _textFieldFocusNode.requestFocus();
        if (_textFieldFocusNode.hasFocus) return;
      }
      if (frame < 12) {
        _requestInitialInputFocus(generation, frame + 1);
      }
    });
  }

  @override
  void dispose() {
    _initialFocusGeneration++;
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    _closeKeyboard();
    _contentFocusMemory.dispose();
    _searchController.removeListener(_onTextChanged);
    _searchController.dispose();
    _textFieldFocusNode.dispose();
    _gridListState.dispose();
    _scrollController.dispose();
    _hotWordsListState.dispose();
    super.dispose();
  }

  /// 呼出系统原生软键盘/输入法 (SHOW_FORCED)
  void _openKeyboard() {
    _textFieldFocusNode.requestFocus();
    try {
      const MethodChannel('cloud.kitasaitamablues.bili_tv/ime')
          .invokeMethod('showIme');
    } catch (e) {
      debugPrint('[TvSearchScreen] invoke showIme failed: $e');
    }
  }

  /// 隐藏软键盘
  void _closeKeyboard() {
    try {
      const MethodChannel('cloud.kitasaitamablues.bili_tv/ime')
          .invokeMethod('hideIme');
    } catch (_) {}
  }

  bool _focusSearchInput() {
    if (!_textFieldFocusNode.canRequestFocus) return false;
    _textFieldFocusNode.requestFocus();
    return true;
  }

  bool _restoreContentFocus() {
    return _contentFocusMemory.restore() || _focusSearchInput();
  }

  void _submitSearch(String text) {
    final query = text.trim();
    if (query.isNotEmpty) {
      ref.read(searchProvider.notifier).search(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final searchState = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TvPageHeader(
              eyebrow: '全站查找',
              title: '全站搜索',
              description: '输入关键词查找视频、番剧与 UP 主',
            ),
            const SizedBox(height: 16),
            TvFocusGroup(
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.leave,
              child: Row(
                children: [
                  // TV 优化搜索输入框 (调起系统原生输入法)
                  Expanded(
                    child: TvFocusable(
                      excludeChildFocus: false,
                      enableEffects: false,
                      onSelect: _openKeyboard,
                      onDirection: (direction) {
                        if (direction == TraversalDirection.up) {
                          return TvFocusCoordinator.instance.focusTo(
                            TvFocusId.topSearch,
                          );
                        }
                        return false;
                      },
                      builder: (context, isFocused, child) {
                        final fieldTextColor = isFocused
                            ? tokens.canvas
                            : tokens.textPrimary;
                        final fieldMutedColor = isFocused
                            ? Color.alphaBlend(
                                tokens.textMuted.withValues(alpha: 0.56),
                                tokens.canvas,
                              )
                            : tokens.textMuted;
                        return AnimatedContainer(
                          duration: resolveTvMotion(
                            context,
                            tokens.motionMedium,
                          ),
                          curve: tokens.enterCurve,
                          decoration: BoxDecoration(
                            color: isFocused
                                ? tokens.focusFill
                                : tokens.glassStrong,
                            borderRadius: tokens.cardRadius,
                            border: Border.all(
                              color: isFocused
                                  ? tokens.focusRing
                                  : tokens.hairline,
                              width: isFocused ? 1.2 : 1,
                            ),
                            boxShadow: isFocused
                                ? [
                                    BoxShadow(
                                      color: tokens.focusRing.withValues(
                                        alpha: 0.22,
                                      ),
                                      blurRadius: 24,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: TextField(
                            focusNode: _textFieldFocusNode,
                            controller: _searchController,
                            style: TextStyle(
                              color: fieldTextColor,
                              fontSize: 15.5,
                            ),
                            decoration: InputDecoration(
                              hintText: '输入关键词搜索全站视频',
                              hintStyle: TextStyle(
                                color: fieldMutedColor,
                                fontSize: 14,
                              ),
                              prefixIcon: Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  16,
                                  0,
                                  8,
                                  0,
                                ),
                                child: Icon(
                                  Icons.search_rounded,
                                  color: fieldMutedColor,
                                  size: 20,
                                ),
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 18,
                              ),
                            ),
                            textInputAction: TextInputAction.search,
                            onTap: _openKeyboard,
                            onSubmitted: (text) {
                              _closeKeyboard();
                              _submitSearch(text);
                            },
                          ),
                        );
                      },
                      child: const SizedBox.shrink(),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    TvIconButton(
                      key: const ValueKey('search_clear_btn'),
                      stableKey: 'search.clear',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      outlined: true,
                      onClick: () {
                        _searchController.clear();
                        notifier.clear();
                      },
                    ),
                  ],
                  const SizedBox(width: 12),

                  TvButton(
                    key: const ValueKey('search_submit_btn'),
                    stableKey: 'search.submit',
                    variant: TvButtonVariant.text,
                    onClick: () => _submitSearch(_searchController.text),
                    leading: const Icon(Icons.search_rounded, size: 18),
                    child: const Text('搜索'),
                  ),
                ],
              ),
            ),

            // 真实热搜榜推荐标签栏 (独立 TvFocusGroup，防止横向串焦逃逸到其他结构)
            if (searchState.hotWords.isNotEmpty) ...[
              const SizedBox(height: 14),
              TvFocusGroup(
                horizontalEdge: TvEdgeBehavior.stop,
                verticalEdge: TvEdgeBehavior.leave,
                child: SizedBox(
                  height: 38,
                  child: TvLazyRow(
                    state: _hotWordsListState,
                    focusGroupKey: 'search.hotWords',
                    memoryKey: 'search.hotWords',
                    itemCount: searchState.hotWords.length + 1,
                    spacing: 10,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Row(
                          children: [
                            Text(
                              '大家在搜',
                              style: TextStyle(
                                color: tokens.textMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        );
                      }

                      final int rank = index;
                      final word = searchState.hotWords[index - 1];

                      return TvButton(
                        stableKey: 'search.hot.$rank.$word',
                        variant: TvButtonVariant.text,
                        onClick: () {
                          _searchController.text = word;
                          _submitSearch(word);
                        },
                        onDirection: (direction) {
                          if (direction == TraversalDirection.up) {
                            return _focusSearchInput();
                          }
                          return false;
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$rank',
                              style: TextStyle(
                                color: rank <= 3
                                    ? tokens.warning
                                    : tokens.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(word, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
        body: _buildBody(searchState, notifier),
      ),
    );
  }

  Widget _buildBody(SearchState searchState, SearchNotifier notifier) {
    final tokens = TvDesignSystem.of(context);
    if (searchState.isLoading) {
      return TvLoadingView(message: '正在搜索 "${searchState.keyword}"...');
    }

    if (searchState.error != null && searchState.videos.isEmpty) {
      return TvErrorView(
        error: searchState.error!,
        onRetry: () => notifier.retry(),
      );
    }

    // 未执行搜索时的欢迎与指引页
    if (!searchState.hasSearched) {
      return const _SearchMessage(
        icon: Icons.travel_explore_rounded,
        title: '探索精彩视频',
        description: '按遥控器 OK 激活输入框打开电视输入法，或选择上方热搜直接检索',
      );
    }

    // 搜索结果为空
    if (searchState.videos.isEmpty) {
      return _SearchMessage(
        icon: Icons.manage_search_rounded,
        title: '未找到关于 "${searchState.keyword}" 的视频',
        description: '请尝试更换关键词或检查输入是否有误',
      );
    }

    final videos = searchState.videos;

    // 3 列大屏搜索结果网格
    return TvFocusGroup(
      id: TvFocusId.regionSearchGrid,
      memoryKey: 'region.search.grid',
      enter: TvEnterBehavior.restore,
      child: TvLazyVerticalGrid(
        state: _gridListState,
        itemCount: videos.length,
        crossAxisCount: 3,
        childAspectRatio: 1.24,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
        cacheExtent: 720,
        focusGroupKey: 'search.results',
        memoryKey: 'search.results',
        header: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            '共找到约 ${searchState.numResults} 个相关视频 (第 ${searchState.page} / ${searchState.numPages} 页)',
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: searchState.isLoadingMore
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '正在加载更多搜索结果...',
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                )
              : (!searchState.hasMore
                    ? Center(
                        child: Text(
                          '— 已加载全部搜索结果 —',
                          style: TextStyle(
                            color: tokens.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : const SizedBox.shrink()),
        ),
        itemBuilder: (context, index) {
          final video = videos[index];
          return TvVideoCard(
            video: video,
            autofocus: index == 0,
            onDirection: (direction) {
              if (direction == TraversalDirection.up && index < 3) {
                return TvFocusCoordinator.instance.focusTo(TvFocusId.topSearch);
              }
              return false;
            },
            onFocusChange: (focused) {
              // 遥控器触底加载更多
              if (focused && index >= videos.length - 4) {
                notifier.loadMore();
              }
            },
            onPlay: () {
              context.push(RoutePaths.playerWithBvid(video.bvid));
            },
          );
        },
      ),
    );
  }
}

class _SearchMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _SearchMessage({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        padding: const EdgeInsetsDirectional.fromSTEB(36, 30, 36, 30),
        decoration: BoxDecoration(
          color: tokens.surfaceRaised.withValues(alpha: 0.88),
          borderRadius: tokens.panelRadius,
          border: Border.all(color: tokens.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 50, color: tokens.accentCool),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
