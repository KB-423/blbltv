import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/tv_ime_service.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../bangumi/data/models/bangumi_season_model.dart';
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
  final FocusNode _searchInputFocusNode = FocusNode(debugLabel: 'SearchInput');
  final FocusNode _clearFocusNode = FocusNode(debugLabel: 'SearchClearAction');
  final FocusNode _submitFocusNode = FocusNode(
    debugLabel: 'SearchSubmitAction',
  );
  final TvFocusRequester _firstHotWordRequester = TvFocusRequester();
  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _gridListState;
  final TvLazyListState _hotWordsListState = TvLazyListState();
  final TvLazyListState _pgcListState = TvLazyListState();
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'SearchContentFocusMemory',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;
  int _initialFocusGeneration = 0;
  int _imeRequestGeneration = 0;
  TvImeGateway? _imeGateway;
  StreamSubscription<TvInlineImeEvent>? _inlineImeSub;
  bool _isSearchEditing = false;

  @override
  void initState() {
    super.initState();
    _gridListState = TvLazyListState(
      controller: _scrollController,
      ownsController: false,
    );
    _searchController.addListener(_onTextChanged);
    _textFieldFocusNode.addListener(_onTextFieldFocusChanged);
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

  void _onTextFieldFocusChanged() {
    if (!mounted) return;
    final isFocused = _textFieldFocusNode.hasFocus;
    if (_isSearchEditing != isFocused) {
      setState(() => _isSearchEditing = isFocused);
    }
    if (!isFocused) {
      _hideKeyboard();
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
      if (_searchInputFocusNode.context?.mounted == true &&
          _searchInputFocusNode.canRequestFocus) {
        _searchInputFocusNode.requestFocus();
        if (_searchInputFocusNode.hasFocus) return;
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
    _imeRequestGeneration++;
    _isSearchEditing = false;
    _inlineImeSub?.cancel();
    _inlineImeSub = null;
    _hideKeyboard();
    _contentFocusMemory.dispose();
    _searchController.removeListener(_onTextChanged);
    _textFieldFocusNode.removeListener(_onTextFieldFocusChanged);
    _searchController.dispose();
    _textFieldFocusNode.dispose();
    _searchInputFocusNode.dispose();
    _clearFocusNode.dispose();
    _submitFocusNode.dispose();
    _gridListState.dispose();
    _scrollController.dispose();
    _hotWordsListState.dispose();
    _pgcListState.dispose();
    super.dispose();
  }

  TvImeGateway _requireImeGateway() {
    final cached = _imeGateway;
    if (cached != null) return cached;
    final gateway = ref.read(tvImeGatewayProvider);
    _imeGateway = gateway;
    _inlineImeSub?.cancel();
    _inlineImeSub = gateway.inlineEvents.listen(_handleInlineImeEvent);
    return gateway;
  }

  void _handleInlineImeEvent(TvInlineImeEvent event) {
    if (!mounted) return;
    switch (event) {
      case TvInlineImeTextChanged(:final text):
        if (_searchController.text != text) {
          _searchController.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
        }
      case TvInlineImeSubmitted(:final text):
        final normalized = text.trim();
        _searchController.value = TextEditingValue(
          text: normalized,
          selection: TextSelection.collapsed(offset: normalized.length),
        );
        _exitSearchEditing();
        _submitSearch(normalized);
      case TvInlineImeExited(:final direction):
        final moveTo = switch (direction) {
          'up' => TraversalDirection.up,
          'down' => TraversalDirection.down,
          'left' => TraversalDirection.left,
          'right' => TraversalDirection.right,
          _ => null,
        };
        _exitSearchEditing(moveTo: moveTo);
    }
  }

  /// 通过隐形原生 EditText 原位唤起电视系统输入法（无额外弹窗）。
  void _openKeyboard() {
    if (!mounted) return;
    final generation = ++_imeRequestGeneration;
    if (!_isSearchEditing) {
      setState(() => _isSearchEditing = true);
    }
    unawaited(_startInlineKeyboard(generation));
  }

  Future<void> _startInlineKeyboard(int generation) async {
    try {
      final result = await _requireImeGateway().startInline(
        initialText: _searchController.text,
      );
      if (!mounted || generation != _imeRequestGeneration) return;
      if (result case TvImeUnavailable(:final code)) {
        debugPrint('[TvSearchScreen] inline IME unavailable: ${code.name}');
        setState(() => _isSearchEditing = false);
        _showImeUnavailableNotice(code);
      }
    } catch (error) {
      debugPrint('[TvSearchScreen] inline IME start failed: $error');
      if (mounted && generation == _imeRequestGeneration) {
        setState(() => _isSearchEditing = false);
      }
    }
  }

  void _showImeUnavailableNotice(TvImeFailureCode code) {
    if (!mounted) return;
    final message = switch (code) {
      TvImeFailureCode.platformUnavailable => '当前设备没有可用的系统输入法',
      TvImeFailureCode.requestRejected ||
      TvImeFailureCode.platformError => '电视输入法暂未响应，请检查系统输入法设置后重试',
    };
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 隐藏软键盘
  void _hideKeyboard() {
    final gateway = _imeGateway;
    if (gateway == null) return;
    unawaited(_hideKeyboardSafely(gateway));
  }

  Future<void> _hideKeyboardSafely(TvImeGateway gateway) async {
    try {
      await gateway.stopInline();
      await gateway.hide();
    } catch (error) {
      debugPrint('[TvSearchScreen] IME hide failed: $error');
    }
  }

  void _exitSearchEditing({TraversalDirection? moveTo}) {
    _imeRequestGeneration++;
    if (_isSearchEditing && mounted) {
      setState(() => _isSearchEditing = false);
    }
    _hideKeyboard();

    switch (moveTo) {
      case TraversalDirection.up:
        TvFocusCoordinator.instance.focusTo(TvFocusId.topSearch);
      case TraversalDirection.down:
        final state = ref.read(searchProvider);
        if (state.hotWords.isNotEmpty &&
            _firstHotWordRequester.requestFocusNow(
              reason: TvFocusReason.programmatic,
            )) {
          return;
        }
        if (state.videos.isNotEmpty &&
            TvFocusCoordinator.instance.focusTo(TvFocusId.regionSearchGrid)) {
          return;
        }
        _submitFocusNode.requestFocus();
      case TraversalDirection.right:
        if (_searchController.text.isNotEmpty &&
            _clearFocusNode.canRequestFocus) {
          _clearFocusNode.requestFocus();
          return;
        }
        if (_submitFocusNode.canRequestFocus) {
          _submitFocusNode.requestFocus();
          return;
        }
        _searchInputFocusNode.requestFocus();
      case TraversalDirection.left:
      case null:
        _searchInputFocusNode.requestFocus();
    }
  }

  bool _focusSearchInput() {
    if (!_searchInputFocusNode.canRequestFocus) return false;
    _searchInputFocusNode.requestFocus();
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

    return TvBackHandler(
      enabled: _isSearchEditing,
      onBack: _exitSearchEditing,
      child: TvFocusMemoryBoundary(
        controller: _contentFocusMemory,
        child: TvScaffold(
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TvFocusGroup(
                horizontalEdge: TvEdgeBehavior.stop,
                verticalEdge: TvEdgeBehavior.leave,
                child: Row(
                  children: [
                    // TV 优化搜索输入框 (调起系统原生输入法)
                    Expanded(
                      child: TvFocusable(
                        focusNode: _searchInputFocusNode,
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
                            child: Shortcuts(
                              shortcuts: const <ShortcutActivator, Intent>{
                                SingleActivator(
                                  LogicalKeyboardKey.arrowUp,
                                ): _ExitSearchEditingIntent(
                                  TraversalDirection.up,
                                ),
                                SingleActivator(
                                  LogicalKeyboardKey.arrowDown,
                                ): _ExitSearchEditingIntent(
                                  TraversalDirection.down,
                                ),
                              },
                              child: Actions(
                                actions: <Type, Action<Intent>>{
                                  _ExitSearchEditingIntent:
                                      CallbackAction<_ExitSearchEditingIntent>(
                                        onInvoke: (intent) {
                                          _exitSearchEditing(
                                            moveTo: intent.direction,
                                          );
                                          return null;
                                        },
                                      ),
                                },
                                child: TextField(
                                  focusNode: _textFieldFocusNode,
                                  controller: _searchController,
                                  readOnly: true,
                                  showCursor: _isSearchEditing,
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
                                      padding:
                                          const EdgeInsetsDirectional.fromSTEB(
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
                                    _exitSearchEditing();
                                    _submitSearch(text);
                                  },
                                ),
                              ),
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
                        focusNode: _clearFocusNode,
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
                      focusNode: _submitFocusNode,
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
                          requester: index == 1 ? _firstHotWordRequester : null,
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
      ),
    );
  }

  Widget _buildBody(SearchState searchState, SearchNotifier notifier) {
    final tokens = TvDesignSystem.of(context);
    if (searchState.isLoading) {
      return TvLoadingView(message: '正在搜索 "${searchState.keyword}"...');
    }

    if (searchState.error != null &&
        searchState.videos.isEmpty &&
        searchState.pgcItems.isEmpty) {
      return TvErrorView(
        error: searchState.error!,
        onRetry: () => notifier.retry(),
      );
    }

    // 未执行搜索时保持留白，不渲染多余引导占位卡片
    if (!searchState.hasSearched) {
      return const SizedBox.shrink();
    }

    // 搜索结果为空
    if (searchState.videos.isEmpty && searchState.pgcItems.isEmpty) {
      return _SearchMessage(
        icon: Icons.manage_search_rounded,
        title: '未找到关于 "${searchState.keyword}" 的视频或影视',
        description: '请尝试更换关键词或检查输入是否有误',
      );
    }

    final videos = searchState.videos;
    final pgcItems = searchState.pgcItems;

    // 统一放进单个 CustomScrollView（TvLazyVerticalGrid.header），杜绝双层滚动互相遮挡和焦点串区
    final Widget combinedHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (pgcItems.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              '影视 / 番剧',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TvFocusGroup(
            stableKey: 'search.pgc.group',
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: SizedBox(
              height: 236,
              child: TvLazyRow(
                state: _pgcListState,
                focusGroupKey: 'search.pgc',
                memoryKey: 'search.pgc',
                itemCount: pgcItems.length,
                spacing: 14,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                focusAlignment: TvLazyFocusAlignment.pivot,
                pivotFraction: 0.22,
                itemBuilder: (context, index) {
                  final season = pgcItems[index];
                  return _SearchPgcPosterCard(
                    season: season,
                    onSelect: () {
                      context.push(
                        RoutePaths.bangumiPlayerWithSeasonId(season.seasonId),
                      );
                    },
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (videos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              '共找到约 ${searchState.numResults} 个相关视频 (第 ${searchState.page} / ${searchState.numPages} 页)',
              style: TextStyle(color: tokens.textSecondary, fontSize: 13),
            ),
          ),
      ],
    );

    final Widget footerWidget = Padding(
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
                  style: TextStyle(color: tokens.textSecondary, fontSize: 14),
                ),
              ],
            )
          : (!searchState.hasMore
                ? Center(
                    child: Text(
                      '— 已加载全部搜索结果 —',
                      style: TextStyle(color: tokens.textMuted, fontSize: 13),
                    ),
                  )
                : const SizedBox.shrink()),
    );

    return ClipRect(
      child: TvFocusGroup(
        id: TvFocusId.regionSearchGrid,
        memoryKey: 'region.search.grid',
        enter: TvEnterBehavior.restore,
        horizontalEdge: TvEdgeBehavior.stop,
        verticalEdge: TvEdgeBehavior.leave,
        child: TvLazyVerticalGrid(
          state: _gridListState,
          focusGroupKey: 'search.results',
          memoryKey: 'search.results',
          crossAxisCount: 3,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 1.24,
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          cacheExtent: 720,
          header: combinedHeader,
          footer: videos.isEmpty ? null : footerWidget,
          itemCount: videos.length,
          itemBuilder: (context, index) {
            final video = videos[index];
            return TvVideoCard(
              video: video,
              autofocus: pgcItems.isEmpty && index == 0,
              onDirection: (direction) {
                if (direction == TraversalDirection.up &&
                    index < 3 &&
                    pgcItems.isEmpty) {
                  return TvFocusCoordinator.instance.focusTo(
                    TvFocusId.topSearch,
                  );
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
      ),
    );
  }
}

class _SearchPgcPosterCard extends StatelessWidget {
  const _SearchPgcPosterCard({
    required this.season,
    required this.onSelect,
  });

  final BangumiSeasonModel season;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvClickableSurface(
      stableKey: 'search.pgc.${season.seasonId}',
      onClick: onSelect,
      semanticLabel: season.title,
      child: SizedBox(
        width: 144,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: tokens.cardRadius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TvImage(imageUrl: season.cover, fit: BoxFit.cover),
                    if (season.badge.isNotEmpty)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            season.badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    if (season.score.isNotEmpty)
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            season.score,
                            style: TextStyle(
                              color: tokens.warning,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
              child: Text(
                season.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExitSearchEditingIntent extends Intent {
  const _ExitSearchEditingIntent(this.direction);

  final TraversalDirection direction;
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
