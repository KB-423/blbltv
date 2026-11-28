import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../home/presentation/widgets/tv_video_card.dart';
import '../providers/search_provider.dart';
import '../providers/search_state.dart';

/// TV 搜索界面
/// 完全遵循 10-foot TV 交互规范：
/// - 采用原生 TV TextField（调起电视系统自带的输入法，如 Android TV Gboard / Leanback IME / 搜狗输入法）
/// - 支持遥控器一键点击实时热搜词快速直达
/// - 搜索结果采用 4 列卡片网格复用展示，支持遥控器导航与无缝全屏播放
class TvSearchScreen extends ConsumerStatefulWidget {
  const TvSearchScreen({super.key});

  @override
  ConsumerState<TvSearchScreen> createState() => _TvSearchScreenState();
}

class _TvSearchScreenState extends ConsumerState<TvSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _textFieldFocusNode = FocusNode(debugLabel: 'SearchTextField');
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _closeKeyboard();
    _searchController.removeListener(_onTextChanged);
    _searchController.dispose();
    _textFieldFocusNode.dispose();
    _scrollController.dispose();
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

  void _submitSearch(String text) {
    final query = text.trim();
    if (query.isNotEmpty) {
      ref.read(searchProvider.notifier).search(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);

    return TvScaffold(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部标题与搜索输入框工具栏 (独立 TvFocusGroup，横向停止逃逸)
          TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: Row(
              children: [
                Text('全站搜索',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(width: 24),

              // TV 优化搜索输入框 (调起系统原生输入法)
              Expanded(
                child: TvFocusable(
                  autofocus: true,
                  excludeChildFocus: false,
                  enableEffects: false,
                  onSelect: _openKeyboard,
                  builder: (context, isFocused, child) {
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      decoration: TvTheme.cinemaGlassPanelDecoration(
                        isFocused: isFocused,
                        radius: TvTheme.radiusPill,
                      ),
                      child: TextField(
                        focusNode: _textFieldFocusNode,
                        controller: _searchController,
                        style: const TextStyle(
                          color: TvTheme.tvTextPrimary,
                          fontSize: 15.5,
                        ),
                        decoration: const InputDecoration(
                          hintText: '输入关键词搜索全站视频',
                          hintStyle: TextStyle(
                            color: TvTheme.tvTextDisabled,
                            fontSize: 14,
                          ),
                          prefixIcon: Padding(
                            padding: EdgeInsets.only(left: 16, right: 8),
                            child: Icon(
                              Icons.search_rounded,
                              color: TvTheme.tvTextSecondary,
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
                TvFocusable(
                  key: const ValueKey('search_clear_btn'),
                  enableEffects: false,
                  onSelect: () {
                    _searchController.clear();
                    notifier.clear();
                  },
                  builder: (context, isFocused, child) {
                    return AnimatedScale(
                      scale: isFocused ? 1.06 : 1.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          decoration: TvTheme.cinemaPillDecoration(
                            isFocused: isFocused,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            color: isFocused
                                ? TvTheme.tvFocusOnLight
                                : TvTheme.tvTextSecondary,
                            size: 20,
                          ),
                        ),
                      ),
                    );
                  },
                  child: const SizedBox.shrink(),
                ),
              ],
              const SizedBox(width: 12),

              // 搜索按钮（统一液态玻璃与纯白焦点反转）
              TvFocusable(
                key: const ValueKey('search_submit_btn'),
                enableEffects: false,
                onSelect: () => _submitSearch(_searchController.text),
                builder: (context, isFocused, child) {
                  final fg = isFocused ? TvTheme.tvFocusOnLight : Colors.white;
                  return AnimatedScale(
                    scale: isFocused ? 1.05 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: SizedBox(
                      height: 48,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        decoration: TvTheme.cinemaPillDecoration(
                          isFocused: isFocused,
                          isSelected: true,
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              color: fg,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '搜索',
                              style: TextStyle(
                                color: fg,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                child: const SizedBox.shrink(),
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
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: searchState.hotWords.length + 1,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return const Row(
                      children: [
                        Text(
                          '大家在搜',
                          style: TextStyle(
                            color: TvTheme.tvTextTertiary,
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

                  return TvFocusable(
                    enableEffects: false,
                    onSelect: () {
                      _searchController.text = word;
                      _submitSearch(word);
                    },
                    builder: (context, isFocused, child) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: TvTheme.cinemaPillDecoration(
                          isFocused: isFocused,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$rank',
                              style: TextStyle(
                                color: isFocused
                                    ? TvTheme.tvFocusOnLight
                                        .withValues(alpha: 0.55)
                                    : (rank <= 3
                                        ? TvTheme.vipGold
                                        : TvTheme.tvTextTertiary),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              word,
                              style: TextStyle(
                                color: isFocused
                                    ? TvTheme.tvFocusOnLight
                                    : Colors.white.withValues(alpha: 0.84),
                                fontSize: 13,
                                fontWeight: isFocused
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    child: const SizedBox.shrink(),
                  );
                },
              ),
            ),
          ),
        ],
        ],
      ),
      body: _buildBody(searchState, notifier),
    );
  }

  Widget _buildBody(SearchState searchState, SearchNotifier notifier) {
    if (searchState.isLoading) {
      return TvLoadingView(message: '正在搜索 "${searchState.keyword}"...');
    }

    if (searchState.error != null && searchState.videos.isEmpty) {
      return TvErrorView(error: searchState.error!, onRetry: () => notifier.retry());
    }

    // 未执行搜索时的欢迎与指引页
    if (!searchState.hasSearched) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_rounded, size: 64, color: TvTheme.tvTextDisabled),
            const SizedBox(height: 16),
            const Text(
              '探索精彩视频',
              style: TextStyle(
                color: TvTheme.tvTextPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '按遥控器 OK 激活输入框打开电视输入法，或点击上方热搜标签直接检索',
              style: TextStyle(color: TvTheme.tvTextSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    // 搜索结果为空
    if (searchState.videos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.sentiment_dissatisfied_rounded,
              size: 56,
              color: TvTheme.tvTextDisabled,
            ),
            const SizedBox(height: 16),
            Text(
              '未找到关于 "${searchState.keyword}" 的视频',
              style: const TextStyle(
                color: TvTheme.tvTextPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '请尝试更换关键词或检查输入是否有误',
              style: TextStyle(color: TvTheme.tvTextSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    final videos = searchState.videos;

    // 4 列大屏搜索结果网格
    return TvFocusGroup(
      id: TvFocusId.regionSearchGrid,
      memoryKey: 'region.search.grid',
      enter: TvEnterBehavior.restore,
      child: CustomScrollView(
        controller: _scrollController,
        cacheExtent: 720,
        slivers: [
          // 搜索结果统计摘要
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                '共找到约 ${searchState.numResults} 个相关视频 (第 ${searchState.page} / ${searchState.numPages} 页)',
                style: const TextStyle(color: TvTheme.tvTextSecondary, fontSize: 13),
              ),
            ),
          ),

          // 3 列宽松无边框影院大剧照搜索结果网格
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 1.24,
                crossAxisSpacing: 26,
                mainAxisSpacing: 22,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final video = videos[index];
                return TvVideoCard(
                  video: video,
                  autofocus: index == 0,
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
              }, childCount: videos.length),
            ),
          ),

          // 底部追加加载指示器
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: searchState.isLoadingMore
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white70),
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          '正在加载更多搜索结果...',
                          style: TextStyle(color: TvTheme.tvTextSecondary, fontSize: 14),
                        ),
                      ],
                    )
                  : (!searchState.hasMore
                        ? const Center(
                            child: Text(
                              '— 已加载全部搜索结果 —',
                              style: TextStyle(color: TvTheme.tvTextDisabled, fontSize: 13),
                            ),
                          )
                        : const SizedBox.shrink()),
            ),
          ),
        ],
      ),
    );
  }
}
