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

  Future<DynamicsFeedState> _fetchFirstPage() async {
    final generation = ++_requestGeneration;
    final page = await _repository.fetchFollowingDynamics();
    if (generation != _requestGeneration) {
      throw StateError('动态请求已被新的刷新替代');
    }
    return DynamicsFeedState(
      items: page.items,
      offset: page.offset,
      hasMore: page.hasMore,
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetchFirstPage);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        !current.hasMore ||
        current.isLoadingMore ||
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
