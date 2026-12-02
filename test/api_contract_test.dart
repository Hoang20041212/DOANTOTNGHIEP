import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_error.dart';
import 'package:social_commerce_app/core/api/api_response.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/repositories/auth_repository.dart';
import 'package:social_commerce_app/core/repositories/chat_repository.dart';
import 'package:social_commerce_app/core/repositories/post_repository.dart';
import 'package:social_commerce_app/core/repositories/shop_repository.dart';
import 'package:social_commerce_app/core/repositories/user_repository.dart';

void main() {
  test('parses a successful response and cursor metadata', () {
    final response = ApiResponse<List<String>>.fromJson(<String, dynamic>{
      'success': true,
      'data': <String>['post_1', 'post_2'],
      'meta': <String, dynamic>{'next_cursor': 'cursor_2', 'has_more': true},
    }, (json) => (json! as List).cast<String>());

    expect(response.success, isTrue);
    expect(response.data, hasLength(2));
    expect(response.meta?.nextCursor, 'cursor_2');
    expect(response.meta?.hasMore, isTrue);
  });

  test('parses a structured validation error', () {
    final error = ApiError.fromJson(<String, dynamic>{
      'success': false,
      'message': 'Dữ liệu không hợp lệ',
      'code': 'VALIDATION_ERROR',
      'errors': <String, dynamic>{
        'email': <String>['Email không hợp lệ'],
      },
    });

    expect(error.code, 'VALIDATION_ERROR');
    expect(error.errors['email'], <String>['Email không hợp lệ']);
    expect(error.displayMessage, 'Email không hợp lệ');
  });

  test('falls back to the API envelope message without field errors', () {
    const error = ApiError(message: 'Mất kết nối', code: 'SERVER_ERROR');

    expect(error.displayMessage, 'Mất kết nối');
  });

  test('parses page pagination metadata', () {
    final meta = PaginationMeta.fromJson(<String, dynamic>{
      'has_more': false,
      'current_page': 2,
      'last_page': 4,
      'per_page': 20,
      'total': 78,
    });

    expect(meta.currentPage, 2);
    expect(meta.lastPage, 4);
    expect(meta.total, 78);
  });

  test('repository contracts are available to integration adapters', () {
    expect(AuthRepository, isNotNull);
    expect(UserRepository, isNotNull);
    expect(PostRepository, isNotNull);
    expect(ChatRepository, isNotNull);
    expect(ShopRepository, isNotNull);
  });
}
