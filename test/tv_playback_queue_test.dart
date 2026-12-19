import 'package:bili_tv/features/player/presentation/ugc/tv_playback_queue.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/models/video/video_collection_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/models/video/video_part_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(TvPlaybackSessionHistory.clearForTest);

  const season = VideoCollectionModel(
    id: 10,
    title: '合集A',
    cover: '',
    intro: '',
    epCount: 2,
    items: [
      VideoItemModel(bvid: 'BV1COL1', cid: 1, title: '合集1', pic: ''),
      VideoItemModel(bvid: 'BV1COL2', cid: 2, title: '合集2', pic: ''),
    ],
  );

  const related = [
    VideoItemModel(bvid: 'BV1REL1', cid: 11, title: '相关1', pic: ''),
    VideoItemModel(bvid: 'BV1REL2', cid: 12, title: '相关2', pic: ''),
  ];

  test('resolveInitialMode separates feedList, collection, and singleRelated cleanly', () {
    expect(
      TvPlaybackQueueResolver.resolveInitialMode(hasFeedList: true, hasCollection: true),
      TvPlaybackQueueMode.feedList,
    );
    expect(
      TvPlaybackQueueResolver.resolveInitialMode(hasFeedList: false, hasCollection: true),
      TvPlaybackQueueMode.collection,
    );
    expect(
      TvPlaybackQueueResolver.resolveInitialMode(hasFeedList: false, hasCollection: false),
      TvPlaybackQueueMode.singleRelated,
    );
  });

  test('feedList mode plays next feed index even if current video has a collection', () {
    final action = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.feedList,
      currentBvid: 'BV1COL1',
      currentFeedIndex: 2,
      feedLength: 10,
      ugcSeason: season,
      relatedVideos: related,
    );
    expect(action, isA<TvPlaybackNextFeedIndex>());
    expect((action as TvPlaybackNextFeedIndex).feedIndex, 3);
  });

  test('feedList mode requests loadMore at end when hasMoreFeed is true, otherwise falls back to related', () {
    final loadMoreAction = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.feedList,
      currentBvid: 'BV1LAST',
      currentFeedIndex: 9,
      feedLength: 10,
      hasMoreFeed: true,
      relatedVideos: related,
    );
    expect(loadMoreAction, isA<TvPlaybackNextLoadMoreFeed>());

    final fallbackAction = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.feedList,
      currentBvid: 'BV1LAST',
      currentFeedIndex: 9,
      feedLength: 10,
      hasMoreFeed: false,
      relatedVideos: related,
    );
    expect(fallbackAction, isA<TvPlaybackNextVideo>());
    expect((fallbackAction as TvPlaybackNextVideo).video.bvid, 'BV1REL1');
  });

  test('collection mode plays next part or next ugcSeason episode, then falls through to unplayed related', () {
    // 1. Multi-part advances to next part
    final partAction = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.collection,
      currentBvid: 'BV1MULTI',
      parts: const [
        VideoPartItem(cid: 101, page: 1, part: 'P1'),
        VideoPartItem(cid: 102, page: 2, part: 'P2'),
      ],
      currentPartIndex: 0,
      relatedVideos: related,
    );
    expect(partAction, isA<TvPlaybackNextPart>());
    expect((partAction as TvPlaybackNextPart).partIndex, 1);

    // 2. ugcSeason advances to next episode
    final seasonAction = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.collection,
      currentBvid: 'BV1COL1',
      ugcSeason: season,
      relatedVideos: related,
    );
    expect(seasonAction, isA<TvPlaybackNextVideo>());
    expect((seasonAction as TvPlaybackNextVideo).video.bvid, 'BV1COL2');
    expect(seasonAction.fromCollection, isTrue);

    // 3. Last episode of collection -> picks first unplayed related video
    final afterLastAction = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.collection,
      currentBvid: 'BV1COL2',
      ugcSeason: season,
      relatedVideos: related,
      playedBvids: {'BV1REL1'},
    );
    expect(afterLastAction, isA<TvPlaybackNextVideo>());
    expect((afterLastAction as TvPlaybackNextVideo).video.bvid, 'BV1REL2');
    expect(afterLastAction.fromCollection, isFalse);
  });

  test('singleRelated mode skips played bvids and singleLoop always loops current', () {
    TvPlaybackSessionHistory.recordPlayed('BV1REL1');
    final nextRelated = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.sequential,
      queueMode: TvPlaybackQueueMode.singleRelated,
      currentBvid: 'BV1SINGLE',
      relatedVideos: related,
      playedBvids: TvPlaybackSessionHistory.playedSet,
    );
    expect(nextRelated, isA<TvPlaybackNextVideo>());
    expect((nextRelated as TvPlaybackNextVideo).video.bvid, 'BV1REL2');

    final loopAction = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: TvUgcPlayMode.singleLoop,
      queueMode: TvPlaybackQueueMode.collection,
      currentBvid: 'BV1COL1',
      ugcSeason: season,
      relatedVideos: related,
    );
    expect(loopAction, isA<TvPlaybackNextLoopCurrent>());
  });
}
