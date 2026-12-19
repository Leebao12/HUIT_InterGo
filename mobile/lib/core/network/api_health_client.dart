import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/build_environment.dart';

class ApiHealthResult {
  const ApiHealthResult({required this.isHealthy, required this.message});

  const ApiHealthResult.healthy()
    : isHealthy = true,
      message = 'Backend đang hoạt động.';

  const ApiHealthResult.unavailable(this.message) : isHealthy = false;

  final bool isHealthy;
  final String message;
}

class ApiHealthClient {
  ApiHealthClient({required String baseUrl, Dio? dio})
    : baseUrl = baseUrl.trim().replaceFirst(RegExp(r'/+$'), ''),
      _dio = dio ?? _createDio(baseUrl.trim().replaceFirst(RegExp(r'/+$'), ''));

  final String baseUrl;
  final Dio _dio;

  static Dio _createDio(String baseUrl) => Dio(
    BaseOptions(
      baseUrl: baseUrl.isEmpty ? '' : '$baseUrl/',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 90),
      responseType: ResponseType.json,
    ),
  );

  Future<ApiHealthResult> check() async {
    if (baseUrl.isEmpty) {
      return const ApiHealthResult.unavailable('Chưa cấu hình API_BASE_URL.');
    }

    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'http', 'https'}.contains(uri.scheme)) {
      return const ApiHealthResult.unavailable('API_BASE_URL không hợp lệ.');
    }

    try {
      final response = await _dio.get<dynamic>('health');
      final body = response.data;
      if (response.statusCode == 200 && body is Map && body['status'] == 'ok') {
        return const ApiHealthResult.healthy();
      }
      return const ApiHealthResult.unavailable(
        'Backend chưa phản hồi trạng thái mong đợi.',
      );
    } on DioException {
      return const ApiHealthResult.unavailable(
        'Không thể kết nối tới Backend. Kiểm tra mạng và địa chỉ API rồi thử lại.',
      );
    } catch (_) {
      return const ApiHealthResult.unavailable(
        'Đã xảy ra lỗi khi kiểm tra Backend.',
      );
    }
  }
}

final apiHealthClientProvider = Provider<ApiHealthClient>(
  (ref) => ApiHealthClient(baseUrl: BuildEnvironment.apiBaseUrl),
);

final apiHealthProvider = FutureProvider<ApiHealthResult>(
  (ref) => ref.watch(apiHealthClientProvider).check(),
);
