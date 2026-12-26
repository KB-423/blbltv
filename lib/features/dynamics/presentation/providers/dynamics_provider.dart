import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../user/presentation/providers/auth_provider.dart';
import '../../data/models/dynamic_feed_model.dart';
import '../../data/repositories/dynamics_repository.dart';

part 'generated/dynamics_provider.freezed.dart';

@freezed
abstract class DynamicsFeedState with _$DynamicsFeedState {
  const factory DynamicsFeedState({
    @Default(<DynamicFeedItem>[]) List<DynamicFeedItem> items,
    @Default(<DynamicUpPortalItem>[]) List<DynamicUpPortalItem> upList,
    int? selectedHostMid,
    @Default(false) bool isSwitchingUp,
    @Default('') String offset,
    @Default(true) bool hasMore,
    @Default(false) bool isLoadingMore,
    String? loadMoreError,
  }) = _DynamicsFeedState;
}

class DynamicsFeedNotifier extends AsyncNotifier<DynamicsFeedState> {
  int _requestGeneration = 0;

  DynamicsRepository get _repository => ref.read(dynamicsRepositoryProvider);

  @override
  Future<DynamicsFeedState> build() {
    final accountMid = ref.watch(authProvider.select((auth) => auth.user?.mid));
    if (accountMid == null) {
      throw const DynamicsLoginRequiredException();
    }
    return _fetchFirstPage();
  }

  Future<DynamicsFeedState> _fetchFirstPage({
    int? hostMid,
    List<DynamicUpPortalItem>? cachedUpList,
  }) async {
    final generation = ++_requestGeneration;
    final upListFuture = cachedUpList != null
        ? Future<List<DynamicUpPortalItem>>.value(cachedUpList)
        : _repository.fetchPortalUpList();
    final pageFuture = _repository.fetchFollowingDynamics(hostMid: hostMid);
    final results = await Future.wait([pageFuture, upListFuture]);
    if (generation != _requestGeneration) {
      throw StateError('动态请求已被新的刷新替代');
    }
    final page = results[0] as DynamicFeedPage;
    final upList = results[1] as List<DynamicUpPortalItem>;
    return DynamicsFeedState(
      items: page.items,
      upList: upList,
      selectedHostMid: hostMid,
      isSwitchingUp: false,
      offset: page.offset,
      hasMore: page.hasMore,
    );
  }

  Future<void> refresh() async {
    final previous = state.value;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _fetchFirstPage(hostMid: previous?.selectedHostMid),
    );
  }

  /// 切换左侧关注 UP 主筛选；保留 `upList` 避免左侧焦点栏闪动或重建。
  Future<void> selectUp(int? hostMid) async {
    final current = state.value;
    if (current == null) {
      state = const AsyncLoading();
      state = await AsyncValue.guard(() => _fetchFirstPage(hostMid: hostMid));
      return;
    }
    if (current.selectedHostMid == hostMid && !current.isSwitchingUp) {
      return;
    }

    final generation = ++_requestGeneration;
    state = AsyncData(
      current.copyWith(
        selectedHostMid: hostMid,
        isSwitchingUp: true,
        loadMoreError: null,
      ),
    );
    try {
      final page = await _repository.fetchFollowingDynamics(hostMid: hostMid);
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          items: page.items,
          selectedHostMid: hostMid,
          isSwitchingUp: false,
          offset: page.offset,
          hasMore: page.hasMore,
          isLoadingMore: false,
          loadMoreError: null,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          isSwitchingUp: false,
          loadMoreError: error.toString(),
        ),
      );
    }
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        !current.hasMore ||
        current.isLoadingMore ||
        current.isSwitchingUp ||
        current.offset.isEmpty) {
      return;
    }

    final generation = _requestGeneration;
    state = AsyncData(
      current.copyWith(isLoadingMore: true, loadMoreError: null),
    );
    try {
      final page = await _repository.fetchFollowingDynamics(
        offset: current.offset,
        hostMid: current.selectedHostMid,
      );
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          items: [...latest.items, ...page.items],
          offset: page.offset,
          hasMore: page.hasMore,
          isLoadingMore: false,
          loadMoreError: null,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _requestGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(isLoadingMore: false, loadMoreError: error.toString()),
      );
    }
  }
}

final dynamicsFeedProvider =
    AsyncNotifierProvider<DynamicsFeedNotifier, DynamicsFeedState>(
      DynamicsFeedNotifier.new,
    );
