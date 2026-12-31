import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/codec_capability_service.dart';
import '../../../../core/utils/video_url_resolver.dart';
import '../../../../models/video/play_url_model.dart';
import '../../../../models/video/video_collection_model.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../models/video/video_part_model.dart';

/// 视频播放器数据仓库
class PlayerRepository {
  final ApiClient _apiClient;
  final DeviceCodecCapability _codecCapability;

  PlayerRepository(this._apiClient, {DeviceCodecCapability? codecCapability})
    : _codecCapability = codecCapability ?? const DeviceCodecCapability();

  /// 获取多 P 选集分 P 列表
  Future<List<VideoPartItem>> fetchPageList(String bvid) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.playerPageList,
        queryParameters: {'bvid': bvid},
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] is List) {
        final list = data['data'] as List;
        return list
            .map((item) => VideoPartItem.fromJson(item as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[PlayerRepository] 获取分P列表异常: $e');
      return [];
    }
  }

  /// 获取实时在线观看人数统计
  Future<String> fetchOnlineTotal({
    required String bvid,
    required int cid,
  }) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.onlineTotal,
        queryParameters: {'bvid': bvid, 'cid': cid},
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final total = data['data']['total'] ?? data['data']['count'];
        if (total != null) {
          return total.toString();
        }
      }
      return '';
    } catch (e) {
      debugPrint('[PlayerRepository] 获取在线人数失败: $e');
      return '';
    }
  }

  /// 查询用户是否已对该视频点赞
  Future<bool> fetchHasLike(String bvid) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.hasLikeVideo,
        queryParameters: {'bvid': bvid},
      );
      final data = res.data;
      if (data != null && data['code'] == 0) {
        return (data['data'] as int? ?? 0) == 1;
      }
      return false;
    } catch (e) {
      debugPrint('[PlayerRepository] 获取点赞状态失败: $e');
      return false;
    }
  }

  /// 点赞 / 取消点赞操作
  Future<bool> toggleLike({
    required String bvid,
    required bool currentLiked,
  }) async {
    try {
      final csrf = await _apiClient.getCsrfToken();
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.likeVideo,
        queryParameters: {
          'bvid': bvid,
          'like': currentLiked ? 2 : 1, // 1点赞，2取消点赞
          if (csrf.isNotEmpty) 'csrf': csrf,
        },
      );
      final data = res.data;
      return data != null && data['code'] == 0;
    } catch (e) {
      debugPrint('[PlayerRepository] 点赞操作失败: $e');
      return false;
    }
  }

  /// 一键三连操作 (点赞 + 投币 + 收藏)
  Future<bool> doTriple(String bvid) async {
    try {
      final csrf = await _apiClient.getCsrfToken();
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.tripleLike,
        queryParameters: {'bvid': bvid, if (csrf.isNotEmpty) 'csrf': csrf},
      );
      final data = res.data;
      return data != null && data['code'] == 0;
    } catch (e) {
      debugPrint('[PlayerRepository] 一键三连失败: $e');
      return false;
    }
  }

  /// 获取视频详情及首 P 的 cid
  Future<({String title, int cid, int durationSeconds})> fetchVideoDetail(
    String bvid,
  ) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.videoDetail,
        queryParameters: {'bvid': bvid},
      );

      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final detail = data['data'];
        final title = detail['title'] as String? ?? 'Bilibili 视频';
        final cid =
            detail['cid'] as int? ??
            (detail['pages'] != null && (detail['pages'] as List).isNotEmpty
                ? detail['pages'][0]['cid'] as int
                : 0);
        final duration = detail['duration'] as int? ?? 0;

        if (cid == 0) {
          throw Exception('该稿件未包含有效的分P/CID信息');
        }

        return (title: title, cid: cid, durationSeconds: duration);
      }

      throw Exception(
        data?['message'] ?? '获取视频详情失败: 接口返回异常状态 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[PlayerRepository] 获取视频详情失败: $e');
      rethrow;
    }
  }

  /// 获取视频完整详情（包括UP主、统计数据、合集/系列信息等）
  Future<
    ({
      String title,
      int cid,
      int aid,
      int durationSeconds,
      String desc,
      VideoOwner? owner,
      VideoStat? stat,
      VideoCollectionModel? ugcSeason,
      List<VideoPartItem> pages,
    })
  >
  fetchFullVideoDetail(String bvid) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.videoDetail,
        queryParameters: {'bvid': bvid},
      );
      final data = res.data;
      if (data != null &&
          data['code'] == 0 &&
          data['data'] is Map<String, dynamic>) {
        final detail = data['data'] as Map<String, dynamic>;
        final title = detail['title'] as String? ?? 'Bilibili 视频';
        final aid = detail['aid'] as int? ?? 0;
        final cid =
            detail['cid'] as int? ??
            (detail['pages'] != null && (detail['pages'] as List).isNotEmpty
                ? detail['pages'][0]['cid'] as int
                : 0);
        final duration = detail['duration'] as int? ?? 0;
        final desc = detail['desc'] as String? ?? '';

        final ownerData = detail['owner'];
        final owner = ownerData is Map<String, dynamic>
            ? VideoOwner.fromJson(ownerData)
            : null;

        final statData = detail['stat'];
        final stat = statData is Map<String, dynamic>
            ? VideoStat.fromJson(statData)
            : null;

        VideoCollectionModel? ugcSeason;
        if (detail['ugc_season'] is Map<String, dynamic>) {
          final seasonMap = detail['ugc_season'] as Map<String, dynamic>;
          final sections = seasonMap['sections'] as List?;
          final List<VideoItemModel> seasonItems = [];
          if (sections != null) {
            for (final sec in sections) {
              if (sec is Map<String, dynamic> && sec['episodes'] is List) {
                for (final ep in sec['episodes']) {
                  if (ep is Map<String, dynamic>) {
                    final arc = ep['arc'] as Map<String, dynamic>?;
                    final epBvid = (ep['bvid']?.toString().isNotEmpty == true)
                        ? ep['bvid'].toString()
                        : (arc?['bvid']?.toString() ?? '');
                    seasonItems.add(
                      VideoItemModel(
                        id: ep['id'] as int? ?? 0,
                        bvid: epBvid,
                        cid: ep['cid'] as int? ?? 0,
                        title: ep['title']?.toString() ?? '',
                        pic: arc?['pic']?.toString() ?? '',
                        duration: arc?['duration'] as int? ?? 0,
                        owner: owner,
                      ),
                    );
                  }
                }
              }
            }
          }
          ugcSeason = VideoCollectionModel(
            id: seasonMap['id'] as int? ?? 0,
            title: seasonMap['title']?.toString() ?? '',
            cover: seasonMap['cover']?.toString() ?? '',
            intro: seasonMap['intro']?.toString() ?? '',
            epCount: seasonItems.length,
            items: seasonItems,
          );
        }

        final pagesList = detail['pages'] as List?;
        final List<VideoPartItem> pages = pagesList != null
            ? pagesList
                  .whereType<Map<String, dynamic>>()
                  .map(VideoPartItem.fromJson)
                  .toList()
            : [];

        return (
          title: title,
          cid: cid,
          aid: aid,
          durationSeconds: duration,
          desc: desc,
          owner: owner,
          stat: stat,
          ugcSeason: ugcSeason,
          pages: pages,
        );
      }
      throw Exception(data?['message'] ?? '获取视频详情失败');
    } catch (e) {
      debugPrint('[PlayerRepository] 获取完整视频详情失败: $e');
      rethrow;
    }
  }

  /// 获取相关推荐视频列表
  Future<List<VideoItemModel>> fetchRelatedVideos(String bvid) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.relatedVideos,
        queryParameters: {'bvid': bvid},
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] is List) {
        final list = data['data'] as List;
        return list
            .whereType<Map<String, dynamic>>()
            .map(VideoItemModel.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[PlayerRepository] 获取相关视频失败: $e');
      return [];
    }
  }

  /// 获取UP主的作品列表
  Future<List<VideoItemModel>> fetchUpWorks({
    required int mid,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final res = await _apiClient.getWbi<Map<String, dynamic>>(
        ApiConstants.upSpaceVideos,
        queryParameters: {
          'mid': mid,
          'ps': pageSize,
          'pn': page,
          'order': 'pubdate',
        },
      );
      final data = res.data;
      if (data != null &&
          data['code'] == 0 &&
          data['data']?['list']?['vlist'] is List) {
        final list = data['data']['list']['vlist'] as List;
        return list
            .whereType<Map<String, dynamic>>()
            .map(VideoItemModel.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[PlayerRepository] 获取UP主作品列表失败: $e');
      return [];
    }
  }

  /// 投币操作
  Future<bool> addCoin({required String bvid, int multiply = 1}) async {
    try {
      final csrf = await _apiClient.getCsrfToken();
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.coinVideo,
        queryParameters: {
          'bvid': bvid,
          'multiply': multiply,
          'select_like': 0,
          if (csrf.isNotEmpty) 'csrf': csrf,
        },
      );
      final data = res.data;
      return data != null && data['code'] == 0;
    } catch (e) {
      debugPrint('[PlayerRepository] 投币失败: $e');
      return false;
    }
  }

  /// 查询用户是否已对该视频投币
  Future<bool> fetchHasCoin(String bvid) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.hasCoinVideo,
        queryParameters: {'bvid': bvid},
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] is Map) {
        final multiply = (data['data'] as Map)['multiply'] as int? ?? 0;
        return multiply > 0;
      }
      return false;
    } catch (e) {
      debugPrint('[PlayerRepository] 获取投币状态失败: $e');
      return false;
    }
  }

  /// 查询用户是否已收藏该视频
  Future<bool> fetchHasFav(int aid) async {
    if (aid <= 0) return false;
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.hasFavVideo,
        queryParameters: {'aid': aid},
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] is Map) {
        return (data['data'] as Map)['favoured'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('[PlayerRepository] 获取收藏状态失败: $e');
      return false;
    }
  }

  /// 收藏 / 取消收藏（操作当前登录账号默认收藏夹）
  Future<bool> toggleFavorite({
    required int aid,
    required bool currentFav,
  }) async {
    if (aid <= 0) return false;
    try {
      final csrf = await _apiClient.getCsrfToken();
      if (csrf.isEmpty) return false;

      final cookies = await _apiClient.getCookies(
        Uri.parse(ApiConstants.webBaseUrl),
      );
      var upMid = '';
      for (final c in cookies) {
        if (c.name == 'DedeUserID') {
          upMid = c.value;
          break;
        }
      }
      if (upMid.isEmpty) return false;

      final folderRes = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.userFavFolders,
        queryParameters: {'up_mid': upMid},
      );
      final folderData = folderRes.data;
      final list = folderData?['data']?['list'];
      if (folderData?['code'] != 0 || list is! List || list.isEmpty) {
        return false;
      }
      final firstFolder = list.first;
      final mediaId = firstFolder is Map ? (firstFolder['id'] as int? ?? 0) : 0;
      if (mediaId <= 0) return false;

      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.addFavVideo,
        queryParameters: {
          'rid': aid,
          'type': 2,
          if (currentFav) 'del_media_ids': mediaId else 'add_media_ids': mediaId,
          'csrf': csrf,
        },
      );
      final data = res.data;
      return data != null && data['code'] == 0;
    } catch (e) {
      debugPrint('[PlayerRepository] 收藏操作失败: $e');
      return false;
    }
  }

  /// 获取指定清晰度的视频流播放链接与支持的清晰度列表
  /// 动态适配不同设备物理芯片的硬解能力 (8K / 4K / 1080P)
  Future<VideoPlayInfo> fetchPlayUrl({
    required String bvid,
    required int cid,
    int? epId,
    bool isBangumi = false,
    int qn = 120, // 默认申请高规格画质，由服务端根据会员身份自动协商下发
  }) async {
    // 动态硬件上限限制：若请求清晰度超过设备硬件硬解能力上限，自动安全降级
    final int maxSupportedQn = _codecCapability.maxSupportedQn;
    final int safeQn = qn > maxSupportedQn ? maxSupportedQn : qn;

    // 动态协商 fnval：若设备支持 8K 硬解，开启 4048(带 8K)；若设备最高支持 4K/1080P，开启 3024(不带 8K)
    final int appropriateFnval = _codecCapability.appropriateFnval;
    try {
      final Map<String, dynamic> queryParams = {
        'bvid': bvid,
        'cid': cid,
        'qn': safeQn,
        'fnval': appropriateFnval,
        'fourk': 1,
        'fnver': 0,
      };
      if (epId != null && epId > 0) {
        queryParams['ep_id'] = epId;
      }

      final Response<Map<String, dynamic>> res;
      if (isBangumi || (epId != null && epId > 0)) {
        res = await _apiClient.get<Map<String, dynamic>>(
          ApiConstants.bangumiPlayUrl,
          queryParameters: queryParams,
        );
      } else {
        res = await _apiClient.getWbi<Map<String, dynamic>>(
          ApiConstants.videoPlayUrl,
          queryParameters: queryParams,
        );
      }

      final data = res.data;
      if (data != null &&
          data['code'] == 0 &&
          (data['data'] != null || data['result'] != null)) {
        final playData =
            (data['data'] ?? data['result']) as Map<String, dynamic>;
        final int currentQn = playData['quality'] as int? ?? qn;

        // 解析支持的全部清晰度列表 (按服务端排序或降序排列)
        final List<dynamic> acceptQnList = playData['accept_quality'] ?? [];
        final List<dynamic> acceptDescList =
            playData['accept_description'] ?? [];

        // 提取全部可用 DASH 轨
        final List<dynamic> rawVideoList =
            (playData['dash'] != null && playData['dash']['video'] is List)
            ? (playData['dash']['video'] as List)
            : const [];

        // 动态校验流轨硬件硬解支持情况
        final List<Map<String, dynamic>> rawDashTracks = [];
        for (final v in rawVideoList) {
          if (v is Map<String, dynamic>) {
            rawDashTracks.add(v);
          }
        }
        final List<bool> dashTrackSupport =
            await CodecCapabilityService.filterSupportedTracks(
              rawDashTracks,
              capability: _codecCapability,
            );

        // 统计各清晰度：1) 服务端实际下发的流轨集合；2) 硬件支持集合；3) 实际刷新率（优先取硬件支持轨的最大帧率）
        final Set<int> deliveredQns = {};
        final Set<int> hardwareSupportedQns = {};
        final Map<int, int> supportedFpsByQn = {};
        final Map<int, int> deliveredFpsByQn = {};
        for (int i = 0; i < rawDashTracks.length; i++) {
          final track = rawDashTracks[i];
          final id = track['id'] as int? ?? 0;
          if (id <= 0) continue;
          deliveredQns.add(id);
          final fps = CodecCapabilityService.parseFrameRate(
            track['frameRate'] ?? track['frame_rate'],
          ).round();
          if (fps > 0) {
            final prev = deliveredFpsByQn[id] ?? 0;
            if (fps > prev) deliveredFpsByQn[id] = fps;
          }
          final isSupported = i < dashTrackSupport.length
              ? dashTrackSupport[i]
              : true;
          if (isSupported) {
            hardwareSupportedQns.add(id);
            if (fps > 0) {
              final prev = supportedFpsByQn[id] ?? 0;
              if (fps > prev) supportedFpsByQn[id] = fps;
            }
          }
        }

        final bool hasDashTracks = rawDashTracks.isNotEmpty;
        final List<VideoQualityItem> qualities = [];
        for (int i = 0; i < acceptQnList.length; i++) {
          final int q = acceptQnList[i] as int;
          final String desc = i < acceptDescList.length
              ? acceptDescList[i].toString()
              : _mapQnToDescription(q);

          final bool isDelivered = !hasDashTracks || deliveredQns.contains(q);
          final bool isSupported;
          if (q == 127 && !_codecCapability.supports8k) {
            isSupported = false;
          } else if (hasDashTracks && deliveredQns.contains(q)) {
            isSupported = hardwareSupportedQns.contains(q);
          } else {
            isSupported = q < 120 || _codecCapability.supports4k;
          }
          final int fps = supportedFpsByQn[q] ?? deliveredFpsByQn[q] ?? 0;
          qualities.add(
            VideoQualityItem(
              qn: q,
              desc: desc,
              isHardwareSupported: isSupported,
              isStreamAvailable: isDelivered,
              frameRate: fps,
            ),
          );
        }

        String playUrl = '';
        String audioUrl = '';
        List<String> videoFallbackUrls = const <String>[];
        List<String> audioFallbackUrls = const <String>[];
        Map<String, dynamic>? selectedVideo;

        // 1. 优先提取 DASH 音视频分离流
        if (playData['dash'] != null) {
          final dash = playData['dash'] as Map<String, dynamic>;
          final List<dynamic> videoList = dash['video'] ?? [];
          final List<dynamic> audioList = dash['audio'] ?? [];

          // 核心优化：动态校验并优选具备最高硬件硬解兼容性的编码轨
          selectedVideo = await _selectBestCodecTrack(videoList, safeQn);

          if (selectedVideo != null) {
            // 备用 upgcxcode 地址优先，baseUrl 与清洗后的 MCDN 地址作为后续回退。
            final videoUrls = VideoUrlResolver.resolveUrls(selectedVideo);
            if (videoUrls.isNotEmpty) {
              playUrl = videoUrls.first;
              videoFallbackUrls = videoUrls.skip(1).toList(growable: false);
            }
          }

          // 提取最高品质音轨并过滤 MCDN
          if (audioList.isNotEmpty && audioList.first is Map<String, dynamic>) {
            final firstAudio = audioList.first as Map<String, dynamic>;
            final audioUrls = VideoUrlResolver.resolveUrls(firstAudio);
            if (audioUrls.isNotEmpty) {
              audioUrl = audioUrls.first;
              audioFallbackUrls = audioUrls.skip(1).toList(growable: false);
            }
          }
        }

        // 2. 兜底提取 DURL 单文件流 (兼容老稿件)
        if (playUrl.isEmpty) {
          final List<dynamic>? durlList = playData['durl'];
          if (durlList != null && durlList.isNotEmpty) {
            final firstDurl = durlList.first;
            if (firstDurl is Map<String, dynamic>) {
              final rawUrls = <String>[
                firstDurl['url'] as String? ?? '',
                ..._readStringList(
                  firstDurl['backup_url'] ?? firstDurl['backupUrl'],
                ),
              ];
              final resolvedUrls = VideoUrlResolver.normalizeUrls(rawUrls);
              if (resolvedUrls.isNotEmpty) {
                playUrl = resolvedUrls.first;
                videoFallbackUrls = resolvedUrls
                    .skip(1)
                    .toList(growable: false);
              }
            }
          }
        }

        if (playUrl.isNotEmpty) {
          final int actualQn =
              (selectedVideo != null && selectedVideo['id'] is int)
              ? (selectedVideo['id'] as int)
              : currentQn;
          final int streamWidth =
              (selectedVideo?['width'] as num?)?.toInt() ?? 0;
          final int streamHeight =
              (selectedVideo?['height'] as num?)?.toInt() ?? 0;
          final bool isPreview =
              playData['is_preview'] == 1 || playData['is_preview'] == true;
          final int previewStatus = (playData['status'] as num?)?.toInt() ?? 0;

          return VideoPlayInfo(
            bvid: bvid,
            cid: cid,
            playUrl: playUrl,
            videoFallbackUrls: videoFallbackUrls,
            audioUrl: audioUrl,
            audioFallbackUrls: audioFallbackUrls,
            currentQn: actualQn,
            qualities: qualities,
            width: streamWidth,
            height: streamHeight,
            isPreview: isPreview,
            previewStatus: previewStatus,
          );
        }

        throw Exception('接口未返回可用的视频播放流地址 (dash/durl 为空)');
      }

      throw Exception(
        data?['message'] ?? '获取视频播放地址失败: 接口返回异常状态 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[PlayerRepository] 获取播放链接失败: $e');
      rethrow;
    }
  }

  /// 校验视频轨是否在当前设备硬件硬解能力范围内 (动态自适应)
  bool isHardwareSupported(Map<String, dynamic> track) {
    return CodecCapabilityService.fallbackCheck(
      track,
      capability: _codecCapability,
    );
  }

  /// 从满足目标清晰度的多个轨中，智能优选具备最高硬件硬解兼容性的编码轨
  /// 优先级策略：
  /// 1. HEVC (H.265, codecid: 12 / hvc1 / hev1 / dvh1)：得分最高 (300分)。
  ///    电视 SOC (如联发科 Pentonic MT5877/MT9655、晶晨、海思等) 具备成熟的 4K 60fps/120fps HEVC 硬解流水线。
  /// 2. 4K / 8K / HDR / 1080P60 (targetQn >= 116)：
  ///    AV1 (codecid: 13 / av01) -> 250分，AVC (codecid: 7 / avc1) -> 100分。
  ///    【核心避坑】：现代 Android TV (Android 10+) 均强制配备 4K 60fps AV1 硬件解码器 (c2.mtk.av1.decoder)，
  ///    而 AVC (H.264) 硬件解码模块上限为 Level 5.2，在 4K 60fps 超大码率下会造成高达 70%+ 的灾难性丢帧！
  /// 3. 常规清晰度 (targetQn < 116，如 1080P 30fps 及以下)：
  ///    AVC (codecid: 7) -> 250分，AV1 (codecid: 13) -> 100分，兼顾老款无 AV1 硬解的电视盒子。
  Future<Map<String, dynamic>?> _selectBestCodecTrack(
    List<dynamic> videoList,
    int targetQn,
  ) async {
    final List<Map<String, dynamic>> candidateTracks = [];
    for (final v in videoList) {
      if (v is Map<String, dynamic>) {
        candidateTracks.add(v);
        debugPrint(
          '[PlayerRepository] 候选轨: id=${v['id']}, codecid=${v['codecid']}, frameRate=${v['frameRate'] ?? v['frame_rate']}, ${v['width']}x${v['height']}, codecs=${v['codecs']}, bandwidth=${v['bandwidth']}',
        );
      }
    }

    // 关键硬件保护：调用 CodecCapabilityService.filterSupportedTracks 批量校验
    // 动态调用 Android MediaCodecList 校验，防止超规格轨 (8K 或超吞吐极限的 4K 120fps) 导致硬件驱动报错崩溃
    final List<bool> supportList =
        await CodecCapabilityService.filterSupportedTracks(
          candidateTracks,
          capability: _codecCapability,
        );

    final List<Map<String, dynamic>> validTracks = [];
    for (int i = 0; i < candidateTracks.length; i++) {
      final v = candidateTracks[i];
      final isSupported = i < supportList.length ? supportList[i] : true;
      if (!isSupported) {
        debugPrint(
          '[PlayerRepository] 过滤超出硬件解码极限的超规格轨: id=${v['id']}, ${v['width']}x${v['height']}, frameRate=${v['frameRate'] ?? v['frame_rate']}, codecs=${v['codecs']}',
        );
        continue;
      }
      validTracks.add(v);
    }

    if (validTracks.isEmpty) {
      // 极端兜底：如果全部轨都被过滤，回退至原列表
      validTracks.addAll(candidateTracks);
    }

    // 先锁定单一目标清晰度层级，再在该清晰度内部做编解码器优选：
    // 1. 优先精确匹配 targetQn；
    // 2. 无精确匹配时，取 <= targetQn 的最高可用清晰度（例如申请 4K=120 但视频最高 1080P=80 时锁定 80）；
    // 3. 若所有可用轨均高于 targetQn，取最接近 targetQn 的最低可用清晰度。
    // 严禁跨清晰度直接比较编解码得分，防止低分辨率非 128 对齐轨（如 852x480）的高分 AVC 击败 1080P HEVC。
    final Set<int> availableQns = {
      for (final v in validTracks)
        if (v['id'] is int && (v['id'] as int) > 0) v['id'] as int,
    };
    int? resolvedQn;
    if (availableQns.contains(targetQn)) {
      resolvedQn = targetQn;
    } else if (availableQns.isNotEmpty) {
      final lowerOrEqual = availableQns.where((id) => id <= targetQn).toList()
        ..sort((a, b) => b.compareTo(a));
      if (lowerOrEqual.isNotEmpty) {
        resolvedQn = lowerOrEqual.first;
      } else {
        final higher = availableQns.toList()..sort();
        resolvedQn = higher.first;
      }
    }

    final List<Map<String, dynamic>> matchedTracks = [];
    if (resolvedQn != null) {
      for (final v in validTracks) {
        if (v['id'] == resolvedQn) {
          matchedTracks.add(v);
        }
      }
    }

    if (matchedTracks.isEmpty) {
      matchedTracks.addAll(validTracks);
    }

    if (matchedTracks.isEmpty) return null;

    // 评分机制：优先保障硬件解码流畅度与电视 SOC 硬解兼容性
    int getCodecScore(Map<String, dynamic> track) {
      final codecid = track['codecid'] as int? ?? 0;
      final codecs = (track['codecs'] as String? ?? '').toLowerCase();
      final trackQn = track['id'] as int? ?? targetQn;
      final w = track['width'] as int? ?? 0;
      final h = track['height'] as int? ?? 0;
      final isAvc = codecid == 7 || codecid == 1 || codecs.startsWith('avc');
      final isAv1 =
          codecid == 13 ||
          codecs.startsWith('av01') ||
          codecs.startsWith('av1');
      final isDolbyVision = codecs.startsWith('dvh');
      final isHevc =
          codecid == 12 ||
          codecs.startsWith('hev') ||
          codecs.startsWith('hvc') ||
          isDolbyVision;

      // 联发科 MT9655 等电视 SoC 的 HEVC 硬解器（c2.mtk.hevc.decoder / MSTAR_VDEC MFDEC）
      // 内部以 128 像素作为水平步长对齐基准，垂直方向至少需要 8 像素对齐：
      // - 标准横屏分辨率（3840x2160 / 2560x1440 / 1920x1080 / 1280x720 / 640x480）均满足
      //   width % 128 == 0 && height % 8 == 0，直通正常；
      // - 非 128 像素水平对齐（如 BV16GCkzjE1T 的 1440x1080、BV1jns16XEM1 的 1922x1080、竖屏 1080x1920）
      //   或非 8 像素垂直对齐（如 BV1dsHL6oEQN 的 1920x1076 底部出现绿屏/乱码条），
      //   在 HEVC Device(MM) 硬件直通层易触发步长/底部裁剪错配导致绿屏或花屏。
      // 此时主动避开 HEVC（杜比视界除外），常规清晰度优先 AVC，4K/高帧率优先 AV1。
      final hasHevcStrideRisk =
          (w > 0 && w % 128 != 0) || (h > 0 && h % 8 != 0);

      if (hasHevcStrideRisk && !isDolbyVision) {
        if (trackQn >= 116) {
          if (isAv1) return 400;
          if (isAvc) return 350;
          if (isHevc) return 150;
        } else {
          if (isAvc) return 400;
          if (isAv1) return 350;
          if (isHevc) return 150;
        }
      }

      // 1. HEVC (H.265 / 杜比视界) -> 标准 128 对齐分辨率下优先 (300分)
      if (isHevc) {
        return 300;
      }

      // 2. 超高清 / 高帧率 (4K, 8K, HDR, 1080P60: qn >= 116)
      // 必须优先使用 AV1 硬件解码 (250分)，严禁使用 4K AVC (100分)
      if (trackQn >= 116) {
        if (isAv1) return 250;
        if (isAvc) return 100;
      } else {
        // 3. 常规清晰度 (1080P 及以下)：AVC 硬解成熟轻量 (250分)，AV1 为 100分
        if (isAvc) return 250;
        if (isAv1) return 100;
      }
      return 0;
    }

    matchedTracks.sort((a, b) {
      final scoreA = getCodecScore(a);
      final scoreB = getCodecScore(b);
      if (scoreA != scoreB) {
        return scoreB.compareTo(scoreA);
      }
      final bwA = a['bandwidth'] as int? ?? 0;
      final bwB = b['bandwidth'] as int? ?? 0;
      return bwB.compareTo(bwA);
    });

    final bestTrack = matchedTracks.first;
    debugPrint(
      '[PlayerRepository] 优选解码轨: qn=${bestTrack['id']}, codecid=${bestTrack['codecid']}, codecs=${bestTrack['codecs']}, bandwidth=${bestTrack['bandwidth']}',
    );
    return bestTrack;
  }

  /// 供单元测试验证解码轨优选评分策略
  @visibleForTesting
  Future<Map<String, dynamic>?> selectBestCodecTrack(
    List<dynamic> videoList,
    int targetQn,
  ) => _selectBestCodecTrack(videoList, targetQn);

  /// 向 B 站官方上报播放进度与心跳，使视频正式进入用户的观看历史记录
  Future<void> reportHeartbeat({
    required String bvid,
    required int cid,
    required int playedTime,
    int duration = 0,
    int type = 3,
    int subType = 0,
    int? epid,
    int? sid,
  }) async {
    try {
      final csrf = await _apiClient.getCsrfToken();

      await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.videoHeartbeat,
        queryParameters: {
          'bvid': bvid,
          'cid': cid,
          'played_time': playedTime,
          'realtime': playedTime,
          'start_ts': DateTime.now().millisecondsSinceEpoch ~/ 1000,
          'type': type,
          'sub_type': subType,
          if (epid != null && epid > 0) 'epid': epid,
          if (sid != null && sid > 0) 'sid': sid,
          if (csrf.isNotEmpty) 'csrf': csrf,
        },
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      debugPrint(
        '[PlayerRepository] 成功上报播放心跳: bvid=$bvid, playedTime=$playedTime',
      );
    } catch (e) {
      debugPrint('[PlayerRepository] 上报播放心跳失败 (不影响播放): $e');
    }
  }

  List<String> _readStringList(dynamic value) {
    if (value is List) {
      return value
          .whereType<Object>()
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String && value.isNotEmpty) {
      return <String>[value];
    }
    return const <String>[];
  }

  /// 清晰度数值映射描述
  String _mapQnToDescription(int qn) {
    switch (qn) {
      case 127:
        return '8K 超高清';
      case 126:
        return '杜比视界';
      case 125:
        return 'HDR 真彩';
      case 120:
        return '4K 超清';
      case 116:
        return '1080P60 高帧率';
      case 112:
        return '1080P 高码率';
      case 80:
        return '1080P 高清';
      case 74:
        return '720P60 高帧率';
      case 64:
        return '720P 高清';
      case 32:
        return '480P 清晰';
      case 16:
        return '360P 流畅';
      default:
        return '${qn}P';
    }
  }
}

/// Riverpod Provider
final playerRepositoryProvider = Provider<PlayerRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  final codecCap = ref.watch(codecCapabilityProvider);
  return PlayerRepository(client, codecCapability: codecCap);
});
