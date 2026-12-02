import 'pagination_meta.dart';

typedef JsonDecoder<T> = T Function(Object? json);

/// Successful API envelope. Error responses are parsed as `ApiError`.
class ApiResponse<T> {
  const ApiResponse({required this.data, this.message, this.meta});

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    JsonDecoder<T> decodeData,
  ) {
    if (json['success'] != true) {
      throw const FormatException('Expected a successful API response');
    }

    final rawMeta = json['meta'];
    return ApiResponse<T>(
      data: decodeData(json['data']),
      message: json['message'] as String?,
      meta: rawMeta is Map<String, dynamic>
          ? PaginationMeta.fromJson(rawMeta)
          : null,
    );
  }

  final T data;
  final String? message;
  final PaginationMeta? meta;
  bool get success => true;
}
