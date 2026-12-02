import 'package:flutter/material.dart';

import '../../core/repositories/commerce_repositories.dart';
import '../../core/repositories/payment_repository.dart';
import '../../data/payment_controller.dart';
import '../../models/commerce.dart';
import '../../services/payment_url_launcher.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';

class PaymentResultScreen extends StatefulWidget {
  const PaymentResultScreen({
    super.key,
    required this.paymentId,
    required this.paymentRepository,
    required this.orderRepository,
  });

  final String paymentId;
  final PaymentRepository paymentRepository;
  final OrderRepository orderRepository;

  @override
  State<PaymentResultScreen> createState() => _PaymentResultScreenState();
}

class _PaymentResultScreenState extends State<PaymentResultScreen>
    with WidgetsBindingObserver {
  late final PaymentController _controller;
  CommerceOrder? _order;
  late String _paymentId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _paymentId = widget.paymentId;
    _controller = PaymentController(
      repository: widget.paymentRepository,
      urlLauncher: const ExternalPaymentUrlLauncher(),
    )..addListener(_changed);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    final payment = await _controller.refresh(_paymentId);
    if (payment != null) {
      try {
        final order = await widget.orderRepository.getOrder(payment.orderId);
        if (mounted) setState(() => _order = order);
      } catch (_) {}
    }
  }

  Future<void> _retry() async {
    final payment = _controller.payment;
    if (payment == null) return;
    final next = await _controller.createAndOpen(
      orderId: payment.orderId,
      provider: payment.provider,
    );
    if (next != null) _paymentId = next.id;
  }

  @override
  Widget build(BuildContext context) {
    final payment = _controller.payment;
    final state = _controller.state;
    final (icon, title, color) = switch (state) {
      PaymentViewState.paid => (
        Icons.check_circle_rounded,
        'Thanh toán thành công',
        Colors.green,
      ),
      PaymentViewState.failed => (
        Icons.error_rounded,
        'Thanh toán không thành công',
        Colors.red,
      ),
      PaymentViewState.cancelled => (
        Icons.cancel_rounded,
        'Giao dịch đã hủy',
        Colors.orange,
      ),
      PaymentViewState.expired => (
        Icons.timer_off_rounded,
        'Giao dịch đã hết hạn',
        Colors.orange,
      ),
      PaymentViewState.error => (
        Icons.cloud_off_rounded,
        'Chưa thể kiểm tra thanh toán',
        Colors.red,
      ),
      _ => (
        Icons.hourglass_top_rounded,
        'Đang chờ xác nhận thanh toán',
        Theme.of(context).colorScheme.primary,
      ),
    };

    return Scaffold(
      key: const ValueKey('payment-result-screen'),
      appBar: AppBar(title: const Text('Kết quả thanh toán')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 64, color: color),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (payment != null) ...[
                      _row('Mã đơn', _order?.orderCode ?? payment.orderId),
                      _row('Số tiền', formatVnd(payment.amount)),
                      _row('Phương thức', payment.provider.toUpperCase()),
                    ],
                    if (state == PaymentViewState.error)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.md),
                        child: Text(
                          'Kết quả redirect không phải bằng chứng thanh toán. Lume sẽ đọc trạng thái đã xác minh từ máy chủ.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      key: const ValueKey('payment-refresh-button'),
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Kiểm tra lại'),
                    ),
                    if ({
                      PaymentViewState.failed,
                      PaymentViewState.cancelled,
                      PaymentViewState.expired,
                    }.contains(state)) ...[
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton(
                        key: const ValueKey('payment-retry-button'),
                        onPressed: _retry,
                        child: const Text('Thử thanh toán lại'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(label),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}
