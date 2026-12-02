import 'package:flutter/foundation.dart';

import '../core/repositories/payment_repository.dart';
import '../models/payment.dart';
import '../services/payment_url_launcher.dart';

enum PaymentViewState {
  idle,
  creating,
  waiting,
  paid,
  failed,
  cancelled,
  expired,
  error,
}

class PaymentController extends ChangeNotifier {
  PaymentController({required this.repository, required this.urlLauncher});

  final PaymentRepository repository;
  final PaymentUrlLauncher urlLauncher;
  PaymentViewState state = PaymentViewState.idle;
  Payment? payment;
  String? error;

  Future<Payment?> createAndOpen({
    required String orderId,
    required String provider,
  }) async {
    state = PaymentViewState.creating;
    error = null;
    notifyListeners();
    try {
      payment = await repository.createPayment(
        orderId: orderId,
        provider: provider,
      );
      final url = payment!.paymentUrl;
      if (url == null || url.isEmpty || !await urlLauncher.open(url)) {
        throw StateError('Không thể mở trang thanh toán.');
      }
      state = PaymentViewState.waiting;
      notifyListeners();
      return payment;
    } catch (exception) {
      state = PaymentViewState.error;
      error = exception.toString();
      notifyListeners();
      return null;
    }
  }

  Future<Payment?> refresh(String paymentId) async {
    try {
      payment = await repository.getPayment(paymentId);
      state = switch (payment!.status) {
        'paid' => PaymentViewState.paid,
        'failed' => PaymentViewState.failed,
        'cancelled' => PaymentViewState.cancelled,
        'expired' => PaymentViewState.expired,
        _ => PaymentViewState.waiting,
      };
      error = null;
    } catch (exception) {
      state = PaymentViewState.error;
      error = exception.toString();
    }
    notifyListeners();
    return payment;
  }
}
