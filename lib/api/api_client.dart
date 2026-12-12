/// Dio 网络客户端封装：统一 baseUrl、超时、日志、统一异常
/// baseUrl 与 evalBaseUrl 同走 8090 根路径；响应格式约定：{ code, message, data }
library;

import 'package:dio/dio.dart';

import '../core/app_config.dart';

class ApiException implements Exception {
  final int? code;
  final String message;
  const ApiException(this.code, this.message);

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();

  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    ),
  )..interceptors.addAll([
      // 开发期日志拦截器；上线可关闭
      LogInterceptor(
        request: true,
        responseBody: true,
        error: true,
      ),
      InterceptorsWrapper(
        onError: (e, handler) {
          handler.reject(
            DioException(
              requestOptions: e.requestOptions,
              message: _mapError(e),
            ),
          );
        },
      ),
    ]);

  static String _mapError(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return '网络超时，请稍后重试';
    }
    if (e.type == DioExceptionType.connectionError) {
      return '无法连接服务器，请检查网络';
    }
    if (e.response?.statusCode == 401) return '登录已失效，请重新登录';
    if (e.response?.statusCode == 429) return '请求过于频繁，请稍后再试';
    return '请求失败(${e.response?.statusCode ?? '未知'})';
  }

  /// 统一解析响应：约定 body 形如 { "code":0, "message":"ok", "data": ... }
  static dynamic decode(Response res) {
    final body = res.data;
    if (body is Map && body.containsKey('code')) {
      final code = body['code'];
      if (code == 0 || code == 200) {
        return body['data'];
      }
      throw ApiException(code as int?, body['message']?.toString() ?? '服务异常');
    }
    return body; // 非标准结构直接返回原始数据
  }

  static Dio get dio => _dio;
}
