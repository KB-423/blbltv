import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/dynamics/data/models/dynamic_comment_model.dart';
import 'package:bili_tv/features/dynamics/data/models/dynamic_feed_model.dart';
import 'package:bili_tv/features/dynamics/data/repositories/dynamics_repository.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ApiClient apiClient;
  late DynamicsRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_wbi_img': 'test_img_key',
      'key_wbi_sub': 'test_sub_key',
      'key_buvid': 'test_buvid',
    });
    final prefs = await SharedPreferences.getInstance();
    apiClient = ApiClient(StorageService(prefs));
    repository = DynamicsRepository(apiClient);
  });

  test(
    'parses following dynamics and keeps real attachment metadata',
    () async {
      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        expect(
          options.path.contains('/x/polymer/web-dynamic/v1/feed/all'),
          isTrue,
        );
        expect(options.queryParameters['type'], 'all');
        expect(options.queryParameters['features'], 'itemOpusStyle');

        final body = {
          'code': 0,
          'message': '0',
          'data': {
            'has_more': true,
            'offset': 'next-page-token',
            'items': [
              {
                'id_str': 'dynamic-video-1',
                'type': 'DYNAMIC_TYPE_AV',
                'modules': {
                  'module_author': {
                    'mid': 2233,
                    'name': '测试 UP 主',
                    'face': 'https://example.com/avatar.jpg',
                    'pub_time': '2 小时前',
                    'pub_action': '投稿了视频',
                    'pub_ts': 1764900000,
                    'vip': {'status': 1},
                  },
                  'module_dynamic': {
                    'desc': {'text': '这是一条真实接口结构的视频动态'},
                    'major': {
                      'type': 'MAJOR_TYPE_ARCHIVE',
                      'archive': {
                        'bvid': 'BV1DynamicsTest',
                        'title': '动态视频标题',
                        'cover': 'https://example.com/cover.jpg',
                        'duration_text': '12:34',
                        'stat': {'play': '3.2万', 'danmaku': '128'},
                      },
                    },
                    'topic': {'name': '大屏体验'},
                  },
                  'module_stat': {
                    'comment': {'count': 15},
                    'forward': {'count': '2'},
                    'like': {'count': 1088},
                  },
                },
              },
            ],
          },
        };
        return ResponseBody.fromBytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final page = await repository.fetchFollowingDynamics();

      expect(page.items, hasLength(1));
      expect(page.offset, 'next-page-token');
      expect(page.hasMore, isTrue);
      final item = page.items.single;
      expect(item.kind, DynamicCardKind.video);
      expect(item.author?.name, '测试 UP 主');
      expect(item.author?.isVip, isTrue);
      expect(item.description, '这是一条真实接口结构的视频动态');
      expect(item.topic, '大屏体验');
      expect(item.video?.bvid, 'BV1DynamicsTest');
      expect(item.video?.playCount, 32000);
      expect(item.video?.durationText, '12:34');
      expect(item.commentCount, 15);
      expect(item.forwardCount, 2);
      expect(item.likeCount, 1088);
    },
  );

  test('surfaces login requirement as a dedicated exception', () async {
    apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      final body = {'code': -101, 'message': '账号未登录', 'data': null};
      return ResponseBody.fromBytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    await expectLater(
      repository.fetchFollowingDynamics(),
      throwsA(isA<DynamicsLoginRequiredException>()),
    );
  });

  test('parses comment_id_str, comment_type, and recursive orig video/image routing', () {
    final forwardedVideo = DynamicFeedItem.fromJson({
      'id_str': 'fwd-video-1',
      'type': 'DYNAMIC_TYPE_FORWARD',
      'basic': {'comment_id_str': '998877', 'comment_type': 17},
      'modules': {
        'module_author': {'mid': 100, 'name': '转发者'},
        'module_dynamic': {
          'desc': {'text': '快来看这个视频'},
        },
      },
      'orig': {
        'id_str': 'orig-video-1',
        'type': 'DYNAMIC_TYPE_AV',
        'modules': {
          'module_author': {'mid': 200, 'name': '原UP主'},
          'module_dynamic': {
            'major': {
              'archive': {
                'bvid': 'BV1OrigVideo',
                'title': '被转发的视频标题',
                'cover': 'https://example.com/orig.jpg',
                'duration_text': '05:10',
              },
            },
          },
        },
      },
    });
    expect(forwardedVideo.commentIdStr, '998877');
    expect(forwardedVideo.commentType, 17);
    expect(forwardedVideo.resolvedCommentOid, '998877');
    expect(forwardedVideo.opensVideoPlayer, isTrue);
    expect(forwardedVideo.opensDetailPage, isFalse);
    expect(forwardedVideo.effectiveVideo?.bvid, 'BV1OrigVideo');

    final forwardedImages = DynamicFeedItem.fromJson({
      'id_str': 'fwd-img-1',
      'type': 'DYNAMIC_TYPE_FORWARD',
      'modules': {
        'module_author': {'mid': 101, 'name': '图文转发者'},
        'module_dynamic': {
          'desc': {'text': '好看！'},
        },
      },
      'orig': {
        'id_str': 'orig-img-1',
        'type': 'DYNAMIC_TYPE_DRAW',
        'modules': {
          'module_author': {'mid': 201, 'name': '画师UP'},
          'module_dynamic': {
            'desc': {'text': '新图发布'},
            'major': {
              'draw': {
                'items': [
                  {'src': 'https://example.com/p1.jpg', 'width': 800, 'height': 600},
                  {'src': 'https://example.com/p2.jpg', 'width': 800, 'height': 600},
                ],
              },
            },
          },
        },
      },
    });
    expect(forwardedImages.opensVideoPlayer, isFalse);
    expect(forwardedImages.opensDetailPage, isTrue);
    expect(forwardedImages.effectiveImages, hasLength(2));
  });

  test('fetchPortalUpList supports both list and {items: []} shapes and passes host_mid filter', () async {
    apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      if (options.path.contains('/x/polymer/web-dynamic/v1/portal')) {
        return ResponseBody.fromBytes(
          utf8.encode(
            jsonEncode({
              'code': 0,
              'data': {
                'up_list': {
                  'items': [
                    {'mid': 1234, 'uname': 'UP甲', 'face': 'https://example.com/1.jpg', 'has_update': true},
                    {'mid': 5678, 'uname': 'UP乙', 'face': '', 'has_update': false},
                  ],
                },
              },
            }),
          ),
          200,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      }
      expect(options.queryParameters['host_mid'], '1234');
      return ResponseBody.fromBytes(
        utf8.encode(jsonEncode({'code': 0, 'data': {'has_more': false, 'offset': '', 'items': []}})),
        200,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
      );
    });

    final ups = await repository.fetchPortalUpList();
    expect(ups, hasLength(2));
    expect(ups[0].mid, 1234);
    expect(ups[0].hasUpdate, isTrue);
    expect(ups[1].hasUpdate, isFalse);

    final filtered = await repository.fetchFollowingDynamics(hostMid: 1234);
    expect(filtered.items, isEmpty);
  });

  test('fetchComments falls back to legacy /x/v2/reply/main and parses inline sub-replies', () async {
    var calledLegacy = false;
    apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      if (options.path.contains('/x/v2/reply/wbi/main')) {
        return ResponseBody.fromBytes(
          utf8.encode(jsonEncode({'code': -352, 'message': '风控'})),
          200,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      }
      if (options.path.contains('/x/v2/reply/main')) {
        calledLegacy = true;
        expect(options.queryParameters['mode'], DynamicCommentSort.latest.mode);
        expect(options.queryParameters['oid'], '555666');
        expect(options.queryParameters['type'], 11);
        return ResponseBody.fromBytes(
          utf8.encode(
            jsonEncode({
              'code': 0,
              'data': {
                'cursor': {
                  'all_count': 42,
                  'next': 2,
                  'is_end': false,
                  'pagination_reply': {'next_offset': 'offset_2'},
                },
                'top_replies': [
                  {
                    'rpid_str': 'top1',
                    'like': 99,
                    'rcount': 0,
                    'member': {'mid': 1, 'uname': '置顶用户', 'avatar': ''},
                    'content': {'message': '置顶评论'},
                  },
                ],
                'replies': [
                  {
                    'rpid_str': 'r1',
                    'like': 18,
                    'rcount': 5,
                    'member': {'mid': 2, 'uname': '主评论用户', 'avatar': ''},
                    'content': {'message': '主评论正文'},
                    'up_action': {'like': true},
                    'replies': [
                      {
                        'rpid_str': 'sub1',
                        'like': 3,
                        'member': {'mid': 3, 'uname': '子回复A', 'avatar': ''},
                        'content': {'message': '赞同！'},
                      },
                      {
                        'rpid_str': 'sub2',
                        'like': 1,
                        'member': {'mid': 4, 'uname': '子回复B', 'avatar': ''},
                        'content': {'message': '+1'},
                      },
                    ],
                  },
                ],
              },
            }),
          ),
          200,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      }
      throw StateError('Unexpected path: ${options.path}');
    });

    final page = await repository.fetchComments(
      oid: '555666',
      type: 11,
      sort: DynamicCommentSort.latest,
    );
    expect(calledLegacy, isTrue);
    expect(page.totalCount, 42);
    expect(page.nextOffset, 'offset_2');
    expect(page.nextCursor, 2);
    expect(page.isEnd, isFalse);
    expect(page.items, hasLength(2));
    expect(page.items[0].isTop, isTrue);
    expect(page.items[1].upLiked, isTrue);
    expect(page.items[1].subReplies, hasLength(2));
  });
}
