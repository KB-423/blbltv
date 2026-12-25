import 'package:freezed_annotation/freezed_annotation.dart';

part 'generated/play_url_model.freezed.dart';
part 'generated/play_url_model.g.dart';

/// 视频清晰度条目
@freezed
abstract class VideoQualityItem with _$VideoQualityItem {
  const VideoQualityItem._();

  const factory VideoQualityItem({
    required int qn,
    required String desc,
    @Default(true) bool isHardwareSupported,
    @Default(true) bool isStreamAvailable,
    @Default(0) int frameRate,
  }) = _VideoQualityItem;

  /// 组合展示清晰度与刷新率（例如「超清 4K · 60fps」、「高清 1080P · 30fps」）
  String get displayLabel {
    if (frameRate <= 0) return desc;
    final fpsText = '${frameRate}fps';
    if (desc.toLowerCase().contains(fpsText)) return desc;
    // 兼容 B 站自带帧率后缀（如「高清 1080P60」→「高清 1080P · 60fps」）
    final suffix = '$frameRate';
    if (desc.endsWith(suffix) && desc.length > suffix.length) {
      final base = desc.substring(0, desc.length - suffix.length).trimRight();
      return '$base · $fpsText';
    }
    return '$desc · $fpsText';
  }

  /// 不可用或受限清晰度的状态提示标签
  String? get statusBadge {
    if (!isHardwareSupported) return '硬件不支持';
    if (!isStreamAvailable) {
      if (qn >= 112) return '大会员';
      if (qn == 80) return '需登录';
      return '不可用';
    }
    return null;
  }

  bool get isPlayable => isHardwareSupported && isStreamAvailable;

  factory VideoQualityItem.fromJson(Map<String, dynamic> json) =>
      _$VideoQualityItemFromJson(json);
}

/// 播放流核心信息模型
@freezed
abstract class VideoPlayInfo with _$VideoPlayInfo {
  const factory VideoPlayInfo({
    @Default('') String bvid,
    @Default(0) int cid,
    @Default('') String title,
    @Default('') String playUrl,
    @Default(<String>[]) List<String> videoFallbackUrls,
    @Default('') String audioUrl,
    @Default(<String>[]) List<String> audioFallbackUrls,
    @Default(80) int currentQn,
    @Default(<VideoQualityItem>[]) List<VideoQualityItem> qualities,
    @Default(0) int durationSeconds,
    @Default(0) int width,
    @Default(0) int height,
    @Default(false) bool isPreview,
    @Default(0) int previewStatus,
  }) = _VideoPlayInfo;

  factory VideoPlayInfo.fromJson(Map<String, dynamic> json) =>
      _$VideoPlayInfoFromJson(json);
}
