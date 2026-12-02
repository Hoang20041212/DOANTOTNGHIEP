import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/payment_repository.dart';
import 'package:social_commerce_app/data/payment_controller.dart';
import 'package:social_commerce_app/models/payment.dart';
import 'package:social_commerce_app/repositories/api/payment_repository_impl.dart';
import 'package:social_commerce_app/services/payment_url_launcher.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  ApiClient client(FakeHttpAdapter adapter) {
    final dio = Dio()..httpClientAdapter = adapter;
    final refresh = Dio()..httpClientAdapter = adapter;
    return ApiClient(
      tokenStorage: MemoryTokenStorage(accessToken: 'token'),
      dio: dio,
      refreshDio: refresh,
      baseUrl: 'https://example.test/api/v1',
    );
  }

  test('PaymentRepository creates payment without sending amount', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpResponse(201, {
        'success': true,
        'data': paymentJson(status: 'processing'),
      }),
    );
    final payment = await PaymentRepositoryImpl(
      client(adapter),
    ).createPayment(orderId: 'order-1', provider: 'momo');

    expect(payment.amount, 608000);
    expect(adapter.requests.single.path, endsWith('/orders/order-1/payments'));
    expect(adapter.requests.single.data, {'provider': 'momo'});
  });

  test(
    'PaymentController opens provider URL then refreshes paid state',
    () async {
      final repository = _FakePaymentRepository();
      final launcher = _FakeLauncher();
      final controller = PaymentController(
        repository: repository,
        urlLauncher: launcher,
      );

      final payment = await controller.createAndOpen(
        orderId: 'order-1',
        provider: 'vnpay',
      );
      expect(payment, isNotNull);
      expect(controller.state, PaymentViewState.waiting);
      expect(launcher.opened, 'https://provider.test/pay');

      await controller.refresh('payment-1');
      expect(controller.state, PaymentViewState.paid);
    },
  );

  test(
    'PaymentController exposes failed, cancelled and expired states',
    () async {
      for (final entry in const {
        'failed': PaymentViewState.failed,
        'cancelled': PaymentViewState.cancelled,
        'expired': PaymentViewState.expired,
      }.entries) {
        final controller = PaymentController(
          repository: _StatusRepository(entry.key),
          urlLauncher: _FakeLauncher(),
        );
        await controller.refresh('payment-1');
        expect(controller.state, entry.value);
      }
    },
  );
}

Map<String, dynamic> paymentJson({required String status}) => {
  'id': 'payment-1',
  'order_id': 'order-1',
  'provider': 'momo',
  'status': status,
  'amount': 608000,
  'payment_url': 'https://provider.test/pay',
};

class _FakePaymentRepository implements PaymentRepository {
  @override
  Future<Payment> createPayment({
    required String orderId,
    required String provider,
  }) async => Payment.fromJson(paymentJson(status: 'processing'));

  @override
  Future<Payment> getPayment(String id) async =>
      Payment.fromJson(paymentJson(status: 'paid'));
}

class _StatusRepository implements PaymentRepository {
  _StatusRepository(this.status);
  final String status;

  @override
  Future<Payment> createPayment({
    required String orderId,
    required String provider,
  }) => throw UnimplementedError();

  @override
  Future<Payment> getPayment(String id) async =>
      Payment.fromJson(paymentJson(status: status));
}

class _FakeLauncher implements PaymentUrlLauncher {
  String? opened;

  @override
  Future<bool> open(String url) async {
    opened = url;
    return true;
  }
}
