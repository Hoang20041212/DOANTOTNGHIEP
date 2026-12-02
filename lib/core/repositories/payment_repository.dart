import '../../models/payment.dart';

abstract interface class PaymentRepository {
  Future<Payment> createPayment({
    required String orderId,
    required String provider,
  });

  Future<Payment> getPayment(String id);
}
