import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../models/dynamic_feed_model.dart';

class DynamicsApiException implements Exception {
  final int code;
  final String message;

  const DynamicsApiException({required this.code, required this.message});

  @override
  String toString() => message;
}

class DynamicsLoginRequiredException extends DynamicsApiException {
  const DynamicsLoginRequiredException()
    : super(code: -101, message: '登录后查看关注动态');
}

class DynamicsRepository {
  final ApiClient _apiClient;

  const DynamicsRepository(this._apiClient);

  Future<DynamicFeedPage> fetchFollowingDynamics({String offset = ''}) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiConstants.followingDynamics,
      queryParameters: {
        'type': 'all',
        'timezone_offset': '-480',
        'offset': offset,
        'features': 'itemOpusStyle',
      },
    );
    final body = response.data;
    if (body == null) {
      throw const DynamicsApiException(code: -1, message: '动态接口未返回数据');
    }

    final code = _readInt(body['code']);
    if (code != 0) {
      final message = _readString(body['message']);
      if (code == -101) throw const DynamicsLoginRequiredException();
      throw DynamicsApiException(
        code: code,
        message: message.isNotEmpty ? message : '动态加载失败，请稍后重试',
      );
    }

    final rawData = body['data'];
    if (rawData is! Map) {
      throw const DynamicsApiException(code: -2, message: '动态数据格式异常');
    }
    return DynamicFeedPage.fromJson(
      rawData.map((key, value) => MapEntry(key.toString(), value)),
    );
  }
}

final dynamicsRepositoryProvider = Provider<DynamicsRepository>((ref) {
  return DynamicsRepository(ref.watch(apiClientProvider));
});

int _readInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

String _readString(dynamic value) {
  if (value == null) return '';
  return value is String ? value : value.toString();
}
