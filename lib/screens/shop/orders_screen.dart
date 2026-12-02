import 'package:flutter/material.dart';

import '../../core/repositories/commerce_repositories.dart';
import '../../models/commerce.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.repository});
  final OrderRepository repository;
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<CommerceOrder> _orders = const [];
  String? _status;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await widget.repository.getOrders(status: _status);
      if (mounted) setState(() => _orders = orders);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không thể tải đơn hàng.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('orders-screen'),
    appBar: AppBar(title: const Text('Đơn hàng của tôi')),
    body: Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children:
                {
                      null: 'Tất cả',
                      'pending': 'Chờ xác nhận',
                      'processing': 'Đang xử lý',
                      'shipping': 'Đang giao',
                      'delivered': 'Đã giao',
                      'cancelled': 'Đã hủy',
                    }.entries
                    .map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: _status == entry.key,
                          onSelected: (_) {
                            setState(() => _status = entry.key);
                            _load();
                          },
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                  child: FilledButton(onPressed: _load, child: Text(_error!)),
                )
              : _orders.isEmpty
              ? const Center(child: Text('Chưa có đơn hàng'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: _orders.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      return ListTile(
                        key: ValueKey('order-${order.id}'),
                        title: Text(
                          order.orderCode,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${order.status} · ${order.itemCount} sản phẩm',
                        ),
                        trailing: Text(formatVnd(order.totalAmount)),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => OrderDetailScreen(
                              repository: widget.repository,
                              orderId: order.id,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    ),
  );
}
