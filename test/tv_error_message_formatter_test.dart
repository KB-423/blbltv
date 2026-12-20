import 'package:flutter_test/flutter_test.dart';

import 'package:bili_tv/core/utils/tv_error_message_formatter.dart';

void main() {
  group('TvErrorMessageFormatter', () {
    test('Debug mode preserves raw technical error message unchanged', () {
      const raw = 'DioException [connection timeout]: SocketException: Failed host lookup';
      final result = TvErrorMessageFormatter.format(raw, isDebug: true);
      expect(result.message, raw);
      expect(result.title, '内容暂时不可用');
    });

    test('Release mode translates network, auth, rate-limit, playback and runtime errors to friendly Chinese', () {
      final network = TvErrorMessageFormatter.format(
        'DioException [connection error]: SocketException: Failed host lookup: api.bilibili.com',
        isDebug: false,
      );
      expect(network.title, '网络连接异常');
      expect(network.message, isNot(contains('DioException')));

      final auth = TvErrorMessageFormatter.format(
        'Exception: 未登录，请先扫码登录后查看历史记录 (code: -101)',
        isDebug: false,
      );
      expect(auth.title, '需要登录账号');

      final risk = TvErrorMessageFormatter.format(
        'Exception: 风控校验失败 (code: -352)',
        isDebug: false,
      );
      expect(risk.title, '访问过于频繁');

      final playback = TvErrorMessageFormatter.format(
        '视频流解析失败，请尝试切换画质或重试: Exception: 接口未返回可用的视频播放流地址 (dash/durl 为空)',
        isDebug: false,
      );
      expect(playback.title, '视频暂时无法播放');
      expect(playback.message, isNot(contains('dash/durl')));

      final runtime = TvErrorMessageFormatter.format(
        "TypeError: Null check operator used on a null value",
        isDebug: false,
      );
      expect(runtime.title, '服务暂时开小差');
      expect(runtime.message, isNot(contains('TypeError')));
    });

    test('Release mode preserves clean Chinese business messages such as trailer-only notice', () {
      final trailer = TvErrorMessageFormatter.format(
        'Exception: 当前剧集仅提供预告片，暂未上线正片',
        isDebug: false,
      );
      expect(trailer.title, '暂无法观看');
      expect(trailer.message, '当前剧集仅提供预告片，暂未上线正片');
    });
  });
}
