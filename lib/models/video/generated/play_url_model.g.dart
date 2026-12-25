// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../play_url_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_VideoQualityItem _$VideoQualityItemFromJson(Map<String, dynamic> json) =>
    _VideoQualityItem(
      qn: (json['qn'] as num).toInt(),
      desc: json['desc'] as String,
      isHardwareSupported: json['isHardwareSupported'] as bool? ?? true,
      isStreamAvailable: json['isStreamAvailable'] as bool? ?? true,
      frameRate: (json['frameRate'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$VideoQualityItemToJson(_VideoQualityItem instance) =>
    <String, dynamic>{
      'qn': instance.qn,
      'desc': instance.desc,
      'isHardwareSupported': instance.isHardwareSupported,
      'isStreamAvailable': instance.isStreamAvailable,
      'frameRate': instance.frameRate,
    };

_VideoPlayInfo _$VideoPlayInfoFromJson(Map<String, dynamic> json) =>
    _VideoPlayInfo(
      bvid: json['bvid'] as String? ?? '',
      cid: (json['cid'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      playUrl: json['playUrl'] as String? ?? '',
      videoFallbackUrls:
          (json['videoFallbackUrls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      audioUrl: json['audioUrl'] as String? ?? '',
      audioFallbackUrls:
          (json['audioFallbackUrls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      currentQn: (json['currentQn'] as num?)?.toInt() ?? 80,
      qualities:
          (json['qualities'] as List<dynamic>?)
              ?.map((e) => VideoQualityItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <VideoQualityItem>[],
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      isPreview: json['isPreview'] as bool? ?? false,
      previewStatus: (json['previewStatus'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$VideoPlayInfoToJson(_VideoPlayInfo instance) =>
    <String, dynamic>{
      'bvid': instance.bvid,
      'cid': instance.cid,
      'title': instance.title,
      'playUrl': instance.playUrl,
      'videoFallbackUrls': instance.videoFallbackUrls,
      'audioUrl': instance.audioUrl,
      'audioFallbackUrls': instance.audioFallbackUrls,
      'currentQn': instance.currentQn,
      'qualities': instance.qualities,
      'durationSeconds': instance.durationSeconds,
      'width': instance.width,
      'height': instance.height,
      'isPreview': instance.isPreview,
      'previewStatus': instance.previewStatus,
    };
