import 'package:flutter/material.dart';

import '../../core/repositories/commerce_repositories.dart';
import '../../models/commerce.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';
import '../../widgets/network_media.dart';
import '../../services/payment_url_launcher.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.repository,
    required this.orderId,
  });
  final OrderRepository repository;
  final String orderId;
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  CommerceOrder? _order;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await widget.repository.getOrder(widget.orderId);
      if (mounted) setState(() => _order = value);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không thể tải chi tiết đơn hàng.');
    }
  }

  Future<void> _cancel() async {
    try {
      final value = await widget.repository.cancelOrder(widget.orderId);
      if (mounted) setState(() => _order = value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đơn hàng không thể hủy.')),
        );
      }
    }
  }

  Future<void> _retryPayment() async {
    final order = _order;
    final repository = widget.repository;
    if (order == null || repository is! OrderPaymentRetryRepository) return;
    try {
      final payment = await (repository as OrderPaymentRetryRepository)
          .retryPayment(order.id, order.paymentMethod);
      final url = payment.paymentUrl;
      if (url == null || !await const ExternalPaymentUrlLauncher().open(url)) {
        throw StateError('PAYMENT_URL_UNAVAILABLE');
      }
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể tạo lượt thanh toán mới.')),
        );
      }
    }
  }

  Future<void> _refreshTracking() async {
    final order = _order;
    final repository = widget.repository;
    if (order == null || repository is! ShipmentRepository) return;
    try {
      final shipment = await (repository as ShipmentRepository).getTracking(
        order.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Vận đơn ${shipment.trackingCode}: ${shipment.status}',
            ),
          ),
        );
      }
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa thể cập nhật hành trình vận đơn.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Scaffold(
      key: const ValueKey('order-detail-screen'),
      appBar: AppBar(title: const Text('Chi tiết đơn hàng')),
      body: _error != null
          ? Center(child: Text(_error!))
          : order == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  order.orderCode,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text('Trạng thái: ${order.status}'),
                Text(
                  'Thanh toán: ${order.paymentMethod} · ${order.paymentStatus}',
                ),
                const Divider(),
                Text(
                  '${order.address['receiver_name'] ?? ''} · ${order.address['phone'] ?? ''}',
                ),
                Text(
                  '${order.address['address_line'] ?? ''}, ${order.address['ward'] ?? ''}, ${order.address['district'] ?? ''}, ${order.address['province'] ?? ''}',
                ),
                const Divider(),
                for (final item in order.items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SizedBox.square(
                      dimension: 52,
                      child: NetworkMedia(url: item.productImage),
                    ),
                    title: Text(item.productName),
                    subtitle: Text(
                      '${formatVnd(item.unitPrice)} × ${item.quantity}',
                    ),
                    trailing: Text(formatVnd(item.totalPrice)),
                  ),
                const Divider(),
                _row('Tạm tính', order.subtotal),
                _row('Phí vận chuyển', order.shippingFee),
                _row('Giảm giá', -order.discountAmount),
                _row('Tổng cộng', order.totalAmount),
                if (order.shipment case final shipment?) ...[
                  const Divider(),
                  Text(
                    'Vận đơn',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${shipment.provider.toUpperCase()} · ${shipment.trackingCode}',
                  ),
                  Text('Trạng thái: ${shipment.status}'),
                  const SizedBox(height: AppSpacing.sm),
                  if (widget.repository is ShipmentRepository)
                    OutlinedButton.icon(
                      onPressed: _refreshTracking,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Cập nhật hành trình'),
                    ),
                ],
                if (order.paymentMethod != 'cod' &&
                    const {
                      'failed',
                      'cancelled',
                      'expired',
                    }.contains(order.paymentStatus) &&
                    widget.repository is OrderPaymentRetryRepository)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                    child: FilledButton.icon(
                      key: const ValueKey('order-retry-payment-button'),
                      onPressed: _retryPayment,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Thanh toán lại'),
                    ),
                  ),
                if (order.status == 'pending' || order.status == 'confirmed')
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                    child: OutlinedButton(
                      onPressed: _cancel,
                      child: const Text('Hủy đơn hàng'),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _row(String label, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(label),
        const Spacer(),
        Text(
          formatVnd(value),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
