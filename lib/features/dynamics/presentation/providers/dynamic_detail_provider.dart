import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/dynamic_comment_model.dart';
import '../../data/models/dynamic_feed_model.dart';
import '../../data/repositories/dynamics_repository.dart';

/// 动态详情页与只读侧边评论区状态。
@immutable
class DynamicDetailState {
  final DynamicFeedItem? item;
  final bool isLoadingDetail;
  final String? detailError;

  final DynamicCommentSort sort;
  final List<DynamicCommentItem> comments;
  final int totalComments;
  final String nextOffset;
  final int nextCursor;
  final bool isEnd;
  final bool isLoadingComments;
  final bool isLoadingMoreComments;
  final String? commentError;

  const DynamicDetailState({
    this.item,
    this.isLoadingDetail = false,
    this.detailError,
    this.sort = DynamicCommentSort.hot,
    this.comments = const <DynamicCommentItem>[],
    this.totalComments = 0,
    this.nextOffset = '',
    this.nextCursor = 0,
    this.isEnd = false,
    this.isLoadingComments = false,
    this.isLoadingMoreComments = false,
    this.commentError,
  });

  DynamicDetailState copyWith({
    DynamicFeedItem? item,
    bool? isLoadingDetail,
    String? detailError,
    bool clearDetailError = false,
    DynamicCommentSort? sort,
    List<DynamicCommentItem>? comments,
    int? totalComments,
    String? nextOffset,
    int? nextCursor,
    bool? isEnd,
    bool? isLoadingComments,
    bool? isLoadingMoreComments,
    String? commentError,
    bool clearCommentError = false,
  }) {
    return DynamicDetailState(
      item: item ?? this.item,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      detailError: clearDetailError ? null : (detailError ?? this.detailError),
      sort: sort ?? this.sort,
      comments: comments ?? this.comments,
      totalComments: totalComments ?? this.totalComments,
      nextOffset: nextOffset ?? this.nextOffset,
      nextCursor: nextCursor ?? this.nextCursor,
      isEnd: isEnd ?? this.isEnd,
      isLoadingComments: isLoadingComments ?? this.isLoadingComments,
      isLoadingMoreComments:
          isLoadingMoreComments ?? this.isLoadingMoreComments,
      commentError:
          clearCommentError ? null : (commentError ?? this.commentError),
    );
  }
}

/// 动态详情页状态机（支持初始对象直传、按 ID 补全详情与只读评论排序/分页）。
class DynamicDetailNotifier extends Notifier<DynamicDetailState> {
  final String dynamicId;
  int _commentGeneration = 0;
  bool _initialized = false;

  DynamicDetailNotifier(this.dynamicId);

  DynamicsRepository get _repository => ref.read(dynamicsRepositoryProvider);

  @override
  DynamicDetailState build() => const DynamicDetailState();

  /// 初始化详情页：若已知 `initialItem` 则先立即渲染并拉取评论，同时按需补全详情字段。
  Future<void> initialize(DynamicFeedItem? initialItem) async {
    if (_initialized) return;
    _initialized = true;

    if (initialItem != null) {
      state = state.copyWith(
        item: initialItem,
        isLoadingDetail: false,
        clearDetailError: true,
        totalComments: initialItem.commentCount,
      );
      unawaited(_loadFirstCommentsPage(initialItem, sort: state.sort));
      if (initialItem.commentIdStr.isEmpty) {
        unawaited(_refreshDetailMetadata(initialItem.id));
      }
      return;
    }

    state = state.copyWith(isLoadingDetail: true, clearDetailError: true);
    try {
      final fetched = await _repository.fetchDynamicDetail(dynamicId);
      if (!ref.mounted) return;
      if (fetched == null) {
        state = state.copyWith(
          isLoadingDetail: false,
          detailError: '未能加载该动态详情',
        );
        return;
      }
      state = state.copyWith(
        item: fetched,
        isLoadingDetail: false,
        clearDetailError: true,
        totalComments: fetched.commentCount,
      );
      await _loadFirstCommentsPage(fetched, sort: state.sort);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        detailError: e.toString(),
      );
    }
  }

  Future<void> _refreshDetailMetadata(String id) async {
    try {
      final detail = await _repository.fetchDynamicDetail(id);
      if (!ref.mounted || detail == null) return;
      final prevOid = state.item?.resolvedCommentOid ?? '';
      state = state.copyWith(
        item: detail,
        totalComments: detail.commentCount > state.totalComments
            ? detail.commentCount
            : state.totalComments,
      );
      if (detail.resolvedCommentOid != prevOid &&
          detail.resolvedCommentOid.isNotEmpty) {
        await _loadFirstCommentsPage(detail, sort: state.sort);
      }
    } catch (e) {
      debugPrint('[DynamicDetailNotifier] 补全详情失败: $e');
    }
  }

  Future<void> _loadFirstCommentsPage(
    DynamicFeedItem target, {
    required DynamicCommentSort sort,
  }) async {
    final oid = target.resolvedCommentOid;
    if (oid.isEmpty) return;

    final generation = ++_commentGeneration;
    state = state.copyWith(
      sort: sort,
      isLoadingComments: true,
      isLoadingMoreComments: false,
      clearCommentError: true,
      comments: const <DynamicCommentItem>[],
      nextOffset: '',
      nextCursor: 0,
      isEnd: false,
    );

    try {
      final page = await _repository.fetchComments(
        oid: oid,
        type: target.resolvedCommentType,
        sort: sort,
      );
      if (!ref.mounted || generation != _commentGeneration) return;
      state = state.copyWith(
        comments: page.items,
        totalComments: page.totalCount > 0
            ? page.totalCount
            : (page.items.length > state.totalComments
                  ? page.items.length
                  : state.totalComments),
        nextOffset: page.nextOffset,
        nextCursor: page.nextCursor,
        isEnd: page.isEnd,
        isLoadingComments: false,
        clearCommentError: true,
      );
    } catch (e) {
      if (!ref.mounted || generation != _commentGeneration) return;
      state = state.copyWith(
        isLoadingComments: false,
        commentError: e.toString(),
      );
    }
  }

  Future<void> switchSort(DynamicCommentSort sort) async {
    final item = state.item;
    if (item == null || (state.sort == sort && !state.isLoadingComments)) {
      return;
    }
    await _loadFirstCommentsPage(item, sort: sort);
  }

  Future<void> retryComments() async {
    final item = state.item;
    if (item == null) {
      _initialized = false;
      await initialize(null);
      return;
    }
    await _loadFirstCommentsPage(item, sort: state.sort);
  }

  Future<void> loadMoreComments() async {
    final item = state.item;
    if (item == null ||
        state.isEnd ||
        state.isLoadingComments ||
        state.isLoadingMoreComments) {
      return;
    }
    if (state.nextOffset.isEmpty && state.nextCursor <= 0) return;

    final generation = _commentGeneration;
    state = state.copyWith(
      isLoadingMoreComments: true,
      clearCommentError: true,
    );

    try {
      final page = await _repository.fetchComments(
        oid: item.resolvedCommentOid,
        type: item.resolvedCommentType,
        sort: state.sort,
        paginationOffset: state.nextOffset,
        nextCursor: state.nextCursor,
      );
      if (!ref.mounted || generation != _commentGeneration) return;

      final existingIds = state.comments.map((c) => c.rpid).toSet();
      final merged = <DynamicCommentItem>[
        ...state.comments,
        for (final c in page.items)
          if (c.rpid.isEmpty || existingIds.add(c.rpid)) c,
      ];

      state = state.copyWith(
        comments: merged,
        totalComments: page.totalCount > 0 ? page.totalCount : state.totalComments,
        nextOffset: page.nextOffset,
        nextCursor: page.nextCursor,
        isEnd: page.isEnd,
        isLoadingMoreComments: false,
        clearCommentError: true,
      );
    } catch (e) {
      if (!ref.mounted || generation != _commentGeneration) return;
      state = state.copyWith(
        isLoadingMoreComments: false,
        commentError: e.toString(),
      );
    }
  }
}

final dynamicDetailProvider = NotifierProvider.autoDispose
    .family<DynamicDetailNotifier, DynamicDetailState, String>(
      DynamicDetailNotifier.new,
    );
