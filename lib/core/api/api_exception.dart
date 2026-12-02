import 'api_error.dart';

/// Transport-independent exception exposed to repositories and controllers.
class ApiException implements Exception {
  const ApiException({required this.error, this.statusCode});

  final ApiError error;
  final int? statusCode;

  @override
  String toString() => 'ApiException(${error.code}): ${error.message}';
}
