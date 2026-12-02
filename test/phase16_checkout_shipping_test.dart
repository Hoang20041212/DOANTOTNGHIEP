import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/repositories/api/commerce_repository_impl.dart';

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

  test('checkout quote uses server totals and shipping options', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpResponse(200, {
        'success': true,
        'data': {
          'subtotal': 400000,
          'discount_amount': 60000,
          'voucher_code': 'SAVE50',
          'shipping_options': [
            {
              'service_code': 'standard',
              'name': 'Tiêu chuẩn',
              'total_fee': 60000,
              'estimated_days': '3-5',
              'total_amount': 400000,
            },
          ],
        },
      }),
    );
    final repository = OrderRepositoryImpl(client(adapter));

    final quote = await repository.quoteCheckout(
      addressId: 'address-1',
      cartItemIds: const ['cart-1', 'cart-2'],
      voucherCode: 'SAVE50',
    );

    expect(quote.discountAmount, 60000);
    expect(quote.shippingOptions.single.totalAmount, 400000);
    final body = Map<String, dynamic>.from(adapter.requests.single.data as Map);
    expect(body['voucher_code'], 'SAVE50');
    expect(body.containsKey('subtotal'), isFalse);
    expect(body.containsKey('shipping_fee'), isFalse);
    expect(body.containsKey('total_amount'), isFalse);
  });

  test('create order sends voucher but never client-computed money', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpResponse(201, {'success': true, 'data': orderJson()}),
    );
    final repository = OrderRepositoryImpl(client(adapter));

    await repository.createOrder(
      addressId: 'address-1',
      shippingMethod: 'express',
      paymentMethod: 'vnpay',
      cartItemIds: const ['cart-1'],
      voucherCode: 'LUME10',
    );

    final body = Map<String, dynamic>.from(adapter.requests.single.data as Map);
    expect(body['voucher_code'], 'LUME10');
    expect(body.keys, isNot(contains('amount')));
    expect(body.keys, isNot(contains('discount_amount')));
  });

  test('tracking response is parsed from backend', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpResponse(200, {'success': true, 'data': shipmentJson()}),
    );
    final repository = OrderRepositoryImpl(client(adapter));

    final shipment = await repository.getTracking('order-1');

    expect(shipment.trackingCode, 'LUME-TRACK-1');
    expect(shipment.status, 'shipping');
    expect(adapter.requests.single.path, endsWith('/orders/order-1/tracking'));
  });
}

Map<String, dynamic> orderJson() => {
  'id': 'order-1',
  'checkout_group_id': 'group-1',
  'order_code': 'LUME-ORDER-1',
  'status': 'pending',
  'subtotal': 200000,
  'shipping_fee': 50000,
  'discount_amount': 10000,
  'total_amount': 240000,
  'payment_method': 'vnpay',
  'payment_status': 'pending',
  'item_count': 1,
  'shipping_address': <String, dynamic>{},
  'items': <dynamic>[],
  'shipment': null,
  'created_at': '2026-08-27T00:00:00Z',
};

Map<String, dynamic> shipmentJson() => {
  'id': 'shipment-1',
  'provider': 'local',
  'service_code': 'standard',
  'tracking_code': 'LUME-TRACK-1',
  'shipping_fee': 30000,
  'status': 'shipping',
  'estimated_delivery': '2026-08-30T00:00:00Z',
};
