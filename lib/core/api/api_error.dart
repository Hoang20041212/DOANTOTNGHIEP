/// Structured error body returned by the Lume API.
class ApiError {
  const ApiError({
    required this.message,
    required this.code,
    this.errors = const <String, List<String>>{},
  });

  factory ApiError.fromJson(Map<String, dynamic> json) {
    final rawErrors = json['errors'];
    final errors = <String, List<String>>{};
    if (rawErrors is Map) {
      for (final entry in rawErrors.entries) {
        final value = entry.value;
        errors[entry.key.toString()] = value is List
            ? value.map((item) => item.toString()).toList(growable: false)
            : <String>[value.toString()];
      }
    }

    return ApiError(
      message: json['message']?.toString() ?? 'Đã có lỗi xảy ra',
      code: json['code']?.toString() ?? 'SERVER_ERROR',
      errors: errors,
    );
  }

  final String message;
  final String code;
  final Map<String, List<String>> errors;

  /// Most useful message to show to a user.
  ///
  /// Validation responses keep a generic envelope message and put the actual
  /// reason in the field-level `errors` map.
  String get displayMessage {
    for (final messages in errors.values) {
      for (final value in messages) {
        final detail = value.trim();
        if (detail.isNotEmpty) return detail;
      }
    }
    return message;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'success': false,
    'message': message,
    'code': code,
    if (errors.isNotEmpty) 'errors': errors,
  };
}
