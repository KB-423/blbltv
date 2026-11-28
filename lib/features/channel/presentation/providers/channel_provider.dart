import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../models/video/video_item_model.dart';
import '../../data/models/channel_item_model.dart';
import '../../data/repositories/channel_repository.dart';

/// 频道板块状态
class ChannelState {
  final int selectedMainIndex;
  final int selectedSubIndex;
  final AsyncValue<List<VideoItemModel>> videos;
  final int pageNumber;
  final bool isLoadingMore;
  final bool hasMore;

  const ChannelState({
    this.selectedMainIndex = 0,
    this.selectedSubIndex = 0,
    this.videos = const AsyncValue.loading(),
    this.pageNumber = 1,
    this.isLoadingMore = false,
    this.hasMore = true,
  });

  MainChannel get currentMainChannel =>
      MainChannel.defaultChannels[selectedMainIndex];

  SubChannel get currentSubChannel =>
      currentMainChannel.subChannels[selectedSubIndex];

  int get currentRid => currentSubChannel.rid;

  ChannelState copyWith({
    int? selectedMainIndex,
    int? selectedSubIndex,
    AsyncValue<List<VideoItemModel>>? videos,
    int? pageNumber,
    bool? isLoadingMore,
    bool? hasMore,
  }) {
    return ChannelState(
      selectedMainIndex: selectedMainIndex ?? this.selectedMainIndex,
      selectedSubIndex: selectedSubIndex ?? this.selectedSubIndex,
      videos: videos ?? this.videos,
      pageNumber: pageNumber ?? this.pageNumber,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

class ChannelNotifier extends Notifier<ChannelState> {
  late final ChannelRepository _repository;
  int _requestId = 0;

  @override
  ChannelState build() {
    _repository = ref.read(channelRepositoryProvider);
    Future.microtask(() => _fetchVideos(
          rid: MainChannel.defaultChannels[0].subChannels[0].rid,
          page: 1,
        ));
    return const ChannelState();
  }

  Future<void> selectMainChannel(int mainIndex) async {
    if (mainIndex < 0 || mainIndex >= MainChannel.defaultChannels.length) return;
    if (state.selectedMainIndex == mainIndex) return;

    state = state.copyWith(
      selectedMainIndex: mainIndex,
      selectedSubIndex: 0,
      pageNumber: 1,
      hasMore: true,
      isLoadingMore: false,
      videos: const AsyncValue.loading(),
    );

    final subChannel = MainChannel.defaultChannels[mainIndex].subChannels[0];
    await _fetchVideos(rid: subChannel.rid, page: 1);
  }

  Future<void> selectSubChannel(int subIndex) async {
    final subChannels = state.currentMainChannel.subChannels;
    if (subIndex < 0 || subIndex >= subChannels.length) return;
    if (state.selectedSubIndex == subIndex && state.videos.hasValue) return;

    state = state.copyWith(
      selectedSubIndex: subIndex,
      pageNumber: 1,
      hasMore: true,
      isLoadingMore: false,
      videos: const AsyncValue.loading(),
    );

    final subChannel = subChannels[subIndex];
    await _fetchVideos(rid: subChannel.rid, page: 1);
  }

  Future<void> refresh() async {
    state = state.copyWith(
      pageNumber: 1,
      hasMore: true,
      isLoadingMore: false,
      videos: const AsyncValue.loading(),
    );
    await _fetchVideos(rid: state.currentRid, page: 1);
  }

  /// 到底加载更多 (实现真分页动态追加)
  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    final currentList = state.videos.value;
    if (currentList == null || currentList.isEmpty) return;

    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.pageNumber + 1;
    final curReq = _requestId;

    try {
      final moreVideos = await _repository.fetchChannelVideos(
        rid: state.currentRid,
        pn: nextPage,
      );

      if (curReq == _requestId && ref.mounted) {
        if (moreVideos.isEmpty) {
          state = state.copyWith(
            isLoadingMore: false,
            hasMore: false,
          );
        } else {
          // 滤重追加
          final existingBvids = currentList.map((e) => e.bvid).toSet();
          final uniqueNew =
              moreVideos.where((e) => !existingBvids.contains(e.bvid)).toList();
          state = state.copyWith(
            videos: AsyncValue.data([...currentList, ...uniqueNew]),
            pageNumber: nextPage,
            isLoadingMore: false,
            hasMore: moreVideos.length >= 10,
          );
        }
      }
    } catch (e) {
      debugPrint('[ChannelNotifier] 加载更多失败: $e');
      if (curReq == _requestId && ref.mounted) {
        state = state.copyWith(isLoadingMore: false);
      }
    }
  }

  Future<void> _fetchVideos({required int rid, required int page}) async {
    final curReq = ++_requestId;
    try {
      final list = await _repository.fetchChannelVideos(rid: rid, pn: page);
      if (curReq == _requestId && ref.mounted) {
        state = state.copyWith(
          videos: AsyncValue.data(list),
          pageNumber: page,
          hasMore: list.length >= 10,
        );
      }
    } catch (e, st) {
      if (curReq == _requestId && ref.mounted) {
        state = state.copyWith(videos: AsyncValue.error(e, st));
      }
    }
  }
}

final channelProvider =
    NotifierProvider<ChannelNotifier, ChannelState>(ChannelNotifier.new);
