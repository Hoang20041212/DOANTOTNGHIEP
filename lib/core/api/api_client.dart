import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import 'api_error.dart';
import 'api_exception.dart';
import 'api_response.dart';
import 'token_storage.dart';

typedef SessionExpiredCallback = void Function();

class ApiClient {
  ApiClient({
    required this.tokenStorage,
    Dio? dio,
    Dio? refreshDio,
    this.onSessionExpired,
    String baseUrl = ApiConfig.baseUrl,
  }) : _dio = dio ?? Dio(),
       _refreshDio = refreshDio ?? Dio() {
    final options = BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      sendTimeout: ApiConfig.sendTimeout,
      headers: <String, dynamic>{
        'Accept': 'application/json',
        'X-Device-Name': kIsWeb ? 'Web browser' : defaultTargetPlatform.name,
        'Content-Type': 'application/json',
      },
    );
    _dio.options = options;
    _refreshDio.options = options;
    _dio.interceptors.add(
      InterceptorsWrapper(onRequest: _onRequest, onError: _onError),
    );
  }

  static const _skipAuth = 'skip_auth';
  static const _retried = 'retried_after_refresh';

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStorage tokenStorage;
  SessionExpiredCallback? onSessionExpired;
  Future<bool>? _refreshFuture;

  Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, dynamic>? query,
    required JsonDecoder<T> decoder,
    bool authenticated = true,
  }) => _request(
    path,
    method: 'GET',
    query: query,
    decoder: decoder,
    authenticated: authenticated,
  );

  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    required JsonDecoder<T> decoder,
    bool authenticated = true,
  }) => _request(
    path,
    method: 'POST',
    data: data,
    decoder: decoder,
    authenticated: authenticated,
  );

  Future<ApiResponse<T>> patch<T>(
    String path, {
    Object? data,
    required JsonDecoder<T> decoder,
  }) => _request(path, method: 'PATCH', data: data, decoder: decoder);

  Future<ApiResponse<T>> upload<T>(
    String path, {
    required Uint8List bytes,
    required String filename,
    required Map<String, String> fields,
    required JsonDecoder<T> decoder,
    String? mediaType,
    ProgressCallback? onSendProgress,
  }) async {
    try {
      final form = FormData.fromMap({
        ...fields,
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: mediaType == null ? null : DioMediaType.parse(mediaType),
        ),
      });
      final response = await _dio.post<Object?>(
        path,
        data: form,
        onSendProgress: onSendProgress,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(minutes: 15),
          receiveTimeout: const Duration(minutes: 15),
        ),
      );
      return ApiResponse<T>.fromJson(_jsonMap(response.data), decoder);
    } on DioException catch (error) {
      throw _apiException(error);
    }
  }

  Future<ApiResponse<T>> uploadPath<T>(
    String path, {
    required String filePath,
    required String filename,
    required Map<String, String> fields,
    required JsonDecoder<T> decoder,
    String? mediaType,
    ProgressCallback? onSendProgress,
  }) async {
    try {
      final form = FormData.fromMap({
        ...fields,
        'file': await MultipartFile.fromFile(
          filePath,
          filename: filename,
          contentType: mediaType == null ? null : DioMediaType.parse(mediaType),
        ),
      });
      final response = await _dio.post<Object?>(
        path,
        data: form,
        onSendProgress: onSendProgress,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(minutes: 15),
          receiveTimeout: const Duration(minutes: 15),
        ),
      );
      return ApiResponse<T>.fromJson(_jsonMap(response.data), decoder);
    } on DioException catch (error) {
      throw _apiException(error);
    }
  }

  Future<void> delete(String path) => _requestNoContent(path, method: 'DELETE');
  Future<ApiResponse<T>> deleteDecoded<T>(
    String path, {
    required JsonDecoder<T> decoder,
  }) => _request(path, method: 'DELETE', decoder: decoder);
  Future<void> postNoContent(String path) =>
      _requestNoContent(path, method: 'POST');
  Future<void> postNoContentWithOptions(
    String path, {
    Object? data,
    bool authenticated = true,
  }) => _requestNoContent(
    path,
    method: 'POST',
    data: data,
    authenticated: authenticated,
  );

  Future<Map<String, dynamic>> postRawMap(String path, {Object? data}) async {
    try {
      final response = await _dio.post<Object?>(path, data: data);
      return _jsonMap(response.data);
    } on DioException catch (error) {
      throw _apiException(error);
    }
  }

  Future<bool> refreshSession() {
    final active = _refreshFuture;
    if (active != null) return active;
    final refresh = _performRefresh();
    _refreshFuture = refresh;
    return refresh.whenComplete(() {
      if (identical(_refreshFuture, refresh)) _refreshFuture = null;
    });
  }

  Future<ApiResponse<T>> _request<T>(
    String path, {
    required String method,
    Object? data,
    Map<String, dynamic>? query,
    required JsonDecoder<T> decoder,
    bool authenticated = true,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        data: data,
        queryParameters: query,
        options: Options(method: method, extra: {_skipAuth: !authenticated}),
      );
      return ApiResponse<T>.fromJson(_jsonMap(response.data), decoder);
    } on DioException catch (error) {
      throw _apiException(error);
    } on FormatException catch (error) {
      throw ApiException(
        error: ApiError(message: error.message, code: 'SERVER_ERROR'),
      );
    }
  }

  Future<void> _requestNoContent(
    String path, {
    required String method,
    Object? data,
    bool authenticated = true,
  }) async {
    try {
      await _dio.request<void>(
        path,
        data: data,
        options: Options(method: method, extra: {_skipAuth: !authenticated}),
      );
    } on DioException catch (error) {
      throw _apiException(error);
    }
  }

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[_skipAuth] != true) {
      final token = await tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final options = error.requestOptions;
    final body = error.response?.data;
    final unauthenticated =
        error.response?.statusCode == 401 &&
        body is Map &&
        body['code'] == 'UNAUTHENTICATED';
    if (!unauthenticated ||
        options.extra[_skipAuth] == true ||
        options.extra[_retried] == true) {
      handler.next(error);
      return;
    }

    if (!await refreshSession()) {
      handler.next(error);
      return;
    }

    try {
      options.extra[_retried] = true;
      final token = await tokenStorage.readAccessToken();
      options.headers['Authorization'] = 'Bearer $token';
      handler.resolve(await _dio.fetch<Object?>(options));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<bool> _performRefresh() async {
    final refreshToken = await tokenStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireSession();
      return false;
    }

    try {
      final response = await _refreshDio.post<Object?>(
        '/auth/refresh',
        data: <String, dynamic>{'refresh_token': refreshToken},
      );
      final envelope = _jsonMap(response.data);
      final data = _jsonMap(envelope['data']);
      await tokenStorage.writeTokens(
        TokenPair(
          accessToken: data['access_token'].toString(),
          refreshToken: data['refresh_token'].toString(),
        ),
      );
      return true;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) await _expireSession();
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _expireSession() async {
    await tokenStorage.clear();
    onSessionExpired?.call();
  }

  ApiException _apiException(DioException error) {
    final data = error.response?.data;
    if (data is Map) {
      return ApiException(
        error: ApiError.fromJson(Map<String, dynamic>.from(data)),
        statusCode: error.response?.statusCode,
      );
    }
    return const ApiException(
      error: ApiError(
        message: 'Không thể kết nối máy chủ. Vui lòng thử lại.',
        code: 'SERVER_ERROR',
      ),
    );
  }

  Map<String, dynamic> _jsonMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Phản hồi máy chủ không hợp lệ');
  }
}
