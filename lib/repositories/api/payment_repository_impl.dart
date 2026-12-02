import '../../core/api/api_client.dart';
import '../../core/repositories/payment_repository.dart';
import '../../models/payment.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  PaymentRepositoryImpl(this._client);

  final ApiClient _client;

  @override
  Future<Payment> createPayment({
    required String orderId,
    required String provider,
  }) async => (await _client.post<Payment>(
    '/orders/$orderId/payments',
    data: {'provider': provider},
    decoder: (json) => Payment.fromJson(Map<String, dynamic>.from(json as Map)),
  )).data;

  @override
  Future<Payment> getPayment(String id) async => (await _client.get<Payment>(
    '/payments/$id',
    decoder: (json) => Payment.fromJson(Map<String, dynamic>.from(json as Map)),
  )).data;
}
