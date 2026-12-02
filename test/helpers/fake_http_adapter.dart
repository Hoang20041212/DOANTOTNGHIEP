import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef FakeHttpHandler =
    FutureOr<FakeHttpResponse> Function(RequestOptions options);

class FakeHttpResponse {
  const FakeHttpResponse(this.statusCode, [this.body]);
  final int statusCode;
  final Object? body;
}

class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this.handler);
  final FakeHttpHandler handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final response = await handler(options);
    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
