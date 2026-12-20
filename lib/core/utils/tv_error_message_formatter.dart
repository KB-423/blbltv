import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 面向 TV 用户的错误展示结构
class TvFriendlyError {
  final String title;
  final String message;
  final IconData icon;

  const TvFriendlyError({
    required this.title,
    required this.message,
    required this.icon,
  });
}

/// 统一错误文案格式化器：
/// - Debug 模式下透传原始报错，便于开发联调定位；
/// - Release / Profile 模式下屏蔽底层异常栈与英文技术术语，展示清晰友好的中文提示。
abstract final class TvErrorMessageFormatter {
  static final RegExp _technicalPattern = RegExp(
    r'(Exception|Error|DioException|SocketException|TimeoutException|'
    r'FormatException|StateError|TypeError|RangeError|HandshakeException|'
    r'HttpException|PlatformException|MissingPluginException|'
    r'StackTrace|https?://|status\s*code|code\s*[:=]|errno|OS Error|'
    r'ExoPlayer|MediaCodec|dash/durl|\[[A-Za-z]+\])',
    caseSensitive: false,
  );

  static TvFriendlyError format(String rawError, {bool? isDebug}) {
    final debugMode = isDebug ?? kDebugMode;
    final trimmed = rawError.trim();

    if (debugMode) {
      return TvFriendlyError(
        title: '内容暂时不可用',
        message: trimmed.isNotEmpty ? trimmed : '未知错误',
        icon: Icons.wifi_off_rounded,
      );
    }

    if (trimmed.isEmpty) {
      return const TvFriendlyError(
        title: '内容暂时不可用',
        message: '加载遇到了一点问题，请稍后点击重新加载',
        icon: Icons.error_outline_rounded,
      );
    }

    final lower = trimmed.toLowerCase();

    // 1. 鉴权 / 登录态失效
    if (lower.contains('-101') ||
        lower.contains('未登录') ||
        lower.contains('登录已失效') ||
        lower.contains('401') ||
        lower.contains('unauthorized')) {
      return const TvFriendlyError(
        title: '需要登录账号',
        message: '当前内容需要登录后查看，请前往个人中心扫码登录',
        icon: Icons.lock_outline_rounded,
      );
    }

    // 2. 风控 / 频控
    if (lower.contains('-352') ||
        lower.contains('-412') ||
        lower.contains('412') ||
        lower.contains('429') ||
        lower.contains('风控') ||
        lower.contains('请求过于频繁') ||
        lower.contains('too many requests')) {
      return const TvFriendlyError(
        title: '访问过于频繁',
        message: '当前请求受到临时限制，请稍等片刻后再试',
        icon: Icons.hourglass_top_rounded,
      );
    }

    // 3. 网络连接 / DNS / 超时
    if (lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('connection closed') ||
        lower.contains('network is unreachable') ||
        lower.contains('handshakeexception') ||
        lower.contains('timeout') ||
        lower.contains('connection error') ||
        lower.contains('网络异常') ||
        lower.contains('网络超时')) {
      return const TvFriendlyError(
        title: '网络连接异常',
        message: '请检查电视网络连接是否正常，然后点击重新加载',
        icon: Icons.wifi_off_rounded,
      );
    }

    // 4. 版权 / 地区 / 下架 / 会员 / 预告片等业务提示
    if (lower.contains('预告') ||
        lower.contains('尚未上线') ||
        lower.contains('大会员') ||
        lower.contains('付费') ||
        lower.contains('地区') ||
        lower.contains('版权')) {
      final clean = _extractCleanChineseMessage(trimmed);
      return TvFriendlyError(
        title: '暂无法观看',
        message: clean ?? '该内容因版权、地区或会员权限限制暂无法播放',
        icon: Icons.lock_outline_rounded,
      );
    }

    if (lower.contains('-404') ||
        lower.contains('404') ||
        lower.contains('已下架') ||
        lower.contains('稿件不可见') ||
        lower.contains('不存在')) {
      return const TvFriendlyError(
        title: '内容已失效',
        message: '该视频或剧集可能已下架或不存在，去看看其他内容吧',
        icon: Icons.videocam_off_outlined,
      );
    }

    // 5. 播放流 / 解码 / 403 链路异常
    if (lower.contains('exoplayer') ||
        lower.contains('mediacodec') ||
        lower.contains('playback') ||
        lower.contains('403') ||
        lower.contains('视频流') ||
        lower.contains('播放地址') ||
        lower.contains('播放流') ||
        lower.contains('dash') ||
        lower.contains('durl')) {
      return const TvFriendlyError(
        title: '视频暂时无法播放',
        message: '播放线路响应异常，请点击重新加载或切换画质与线路',
        icon: Icons.error_outline_rounded,
      );
    }

    // 6. 服务端 5xx 或客户端解析/运行时技术异常
    if (lower.contains('500') ||
        lower.contains('502') ||
        lower.contains('503') ||
        lower.contains('504') ||
        _technicalPattern.hasMatch(trimmed)) {
      return const TvFriendlyError(
        title: '服务暂时开小差',
        message: '内容加载遇到了一点问题，请稍后点击重新加载',
        icon: Icons.cloud_off_rounded,
      );
    }

    // 7. 本身已是简短干净的自然中文提示，直接保留
    if (trimmed.length <= 60 && _containsChinese(trimmed)) {
      return TvFriendlyError(
        title: '内容暂时不可用',
        message: trimmed,
        icon: Icons.error_outline_rounded,
      );
    }

    return const TvFriendlyError(
      title: '内容暂时不可用',
      message: '加载遇到了一点问题，请稍后点击重新加载',
      icon: Icons.error_outline_rounded,
    );
  }

  static bool _containsChinese(String text) {
    return RegExp(r'[\u4e00-\u9fff]').hasMatch(text);
  }

  static String? _extractCleanChineseMessage(String raw) {
    var candidate = raw.replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
    if (candidate.isEmpty ||
        candidate.length > 60 ||
        _technicalPattern.hasMatch(candidate) ||
        !_containsChinese(candidate)) {
      return null;
    }
    return candidate;
  }
}
