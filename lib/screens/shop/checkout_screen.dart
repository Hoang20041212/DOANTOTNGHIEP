import 'package:flutter/material.dart';

import '../../data/cart_controller.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../utils/currency_formatter.dart';
import '../../widgets/network_media.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../models/commerce.dart';
import '../../core/api/api_exception.dart';
import '../../core/repositories/payment_repository.dart';
import '../../data/payment_controller.dart';
import '../../services/payment_url_launcher.dart';
import 'payment_result_screen.dart';

enum ShippingMethod { standard, express }

enum PaymentMethod { momo, vnpay, cod }

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.cartController,
    this.addressRepository,
    this.orderRepository,
    this.paymentRepository,
    this.paymentUrlLauncher = const ExternalPaymentUrlLauncher(),
  });

  final CartController cartController;
  final AddressRepository? addressRepository;
  final OrderRepository? orderRepository;
  final PaymentRepository? paymentRepository;
  final PaymentUrlLauncher paymentUrlLauncher;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  ShippingMethod _shippingMethod = ShippingMethod.standard;
  PaymentMethod _paymentMethod = PaymentMethod.cod;
  List<Address> _addresses = const [];
  Address? _selectedAddress;
  bool _submitting = false;
  String? _error;
  final _voucherController = TextEditingController();
  CheckoutQuote? _quote;
  bool _quoting = false;
  String? _appliedVoucher;

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    if (widget.addressRepository == null) return;
    try {
      final addresses = await widget.addressRepository!.getAddresses();
      if (mounted) {
        setState(() {
          _addresses = addresses;
          _selectedAddress = addresses.isEmpty
              ? null
              : addresses.firstWhere(
                  (item) => item.isDefault,
                  orElse: () => addresses.first,
                );
        });
        await _refreshQuote();
      }
    } catch (exception) {
      if (mounted) setState(() => _error = _message(exception));
    }
  }

  int get _shippingFee {
    final selected = _selectedShippingOption;
    if (selected != null) return selected.totalFee;
    if (widget.orderRepository is CheckoutQuoteRepository) return 0;
    final perShop = _shippingMethod == ShippingMethod.standard ? 30000 : 50000;
    final shops = widget.cartController.selectedItems
        .map((item) => item.product.sellerId)
        .where((id) => id.isNotEmpty)
        .toSet();
    return perShop * (shops.isEmpty ? 1 : shops.length);
  }

  int get _discount => _quote?.discountAmount ?? 0;

  int get _grandTotal =>
      _selectedShippingOption?.totalAmount ??
      widget.cartController.subtotal + _shippingFee - _discount;

  ShippingOption? get _selectedShippingOption {
    final options = _quote?.shippingOptions ?? const <ShippingOption>[];
    for (final option in options) {
      if (option.serviceCode == _shippingMethod.name) return option;
    }
    return options.firstOrNull;
  }

  Future<void> _refreshQuote({String? voucherCode}) async {
    final repository = widget.orderRepository;
    final address = _selectedAddress;
    if (repository is! CheckoutQuoteRepository || address == null) return;
    setState(() {
      _quoting = true;
      _error = null;
    });
    try {
      final quote = await (repository as CheckoutQuoteRepository).quoteCheckout(
        addressId: address.id,
        cartItemIds: widget.cartController.selectedItems
            .map((item) => item.id)
            .toList(),
        voucherCode: voucherCode ?? _appliedVoucher,
      );
      if (!mounted) return;
      setState(() {
        _quote = quote;
        _appliedVoucher = quote.voucherCode;
        if (!quote.shippingOptions.any(
              (option) => option.serviceCode == _shippingMethod.name,
            ) &&
            quote.shippingOptions.isNotEmpty) {
          _shippingMethod = quote.shippingOptions.first.serviceCode == 'express'
              ? ShippingMethod.express
              : ShippingMethod.standard;
        }
      });
    } catch (exception) {
      if (mounted) setState(() => _error = _message(exception));
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _applyVoucher() async {
    final code = _voucherController.text.trim();
    if (code.isEmpty) return;
    await _refreshQuote(voucherCode: code);
  }

  Future<void> _removeVoucher() async {
    _voucherController.clear();
    setState(() => _appliedVoucher = null);
    await _refreshQuote(voucherCode: '');
  }

  Future<void> _placeOrder() async {
    if (widget.orderRepository != null) {
      final address = _selectedAddress;
      if (address == null) {
        setState(() => _error = 'Vui lòng thêm địa chỉ nhận hàng.');
        return;
      }
      setState(() {
        _submitting = true;
        _error = null;
      });
      try {
        final order = await widget.orderRepository!.createOrder(
          addressId: address.id,
          shippingMethod: _shippingMethod.name,
          paymentMethod: _paymentMethod.name,
          cartItemIds: widget.cartController.selectedItems
              .map((item) => item.id)
              .toList(),
          voucherCode: _appliedVoucher,
        );
        await widget.cartController.load();
        if (!mounted) return;
        if (order.paymentMethod == 'cod') {
          await _showSuccess(order.orderCode, order.paymentMethod);
        } else {
          final repository = widget.paymentRepository;
          if (repository == null) {
            throw StateError('PaymentRepository chưa được cấu hình.');
          }
          final controller = PaymentController(
            repository: repository,
            urlLauncher: widget.paymentUrlLauncher,
          );
          final payment = await controller.createAndOpen(
            orderId: order.id,
            provider: order.paymentMethod,
          );
          controller.dispose();
          if (payment == null) {
            throw StateError('Không thể mở trang thanh toán.');
          }
          if (!mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PaymentResultScreen(
                paymentId: payment.id,
                paymentRepository: repository,
                orderRepository: widget.orderRepository!,
              ),
            ),
          );
        }
      } catch (exception) {
        if (mounted) setState(() => _error = _message(exception));
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
      return;
    }
    await _showSuccess('LUME-DEMO', _paymentMethod.name);
  }

  Future<void> _showSuccess(String orderCode, String paymentMethod) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('order-success-dialog'),
        icon: const Icon(
          Icons.check_circle_rounded,
          color: AppTheme.success,
          size: 52,
        ),
        title: const Text('Đặt hàng thành công'),
        content: Text(
          'Mã đơn: $orderCode\n${paymentMethod == 'cod' ? 'Thanh toán khi nhận hàng' : 'Chờ thanh toán'}',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Hoàn tất'),
          ),
        ],
      ),
    );
  }

  String _message(Object exception) => exception is ApiException
      ? exception.error.message
      : 'Không thể đặt hàng. Vui lòng thử lại.';

  Future<void> _showAddressDialog() async {
    if (_addresses.isNotEmpty) {
      final selected = await showDialog<Address>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Chọn địa chỉ'),
          children: [
            for (final address in _addresses)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, address),
                child: Text('${address.receiverName} · ${address.addressLine}'),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
      if (selected != null && mounted) {
        setState(() => _selectedAddress = selected);
        await _refreshQuote();
      }
      return;
    }
    final name = TextEditingController();
    final phone = TextEditingController();
    final province = TextEditingController();
    final district = TextEditingController();
    final ward = TextEditingController();
    final line = TextEditingController();
    final create = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thêm địa chỉ'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Người nhận'),
              ),
              TextField(
                controller: phone,
                decoration: const InputDecoration(labelText: 'Số điện thoại'),
              ),
              TextField(
                controller: province,
                decoration: const InputDecoration(labelText: 'Tỉnh/Thành phố'),
              ),
              TextField(
                controller: district,
                decoration: const InputDecoration(labelText: 'Quận/Huyện'),
              ),
              TextField(
                controller: ward,
                decoration: const InputDecoration(labelText: 'Phường/Xã'),
              ),
              TextField(
                controller: line,
                decoration: const InputDecoration(labelText: 'Địa chỉ cụ thể'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (create == true) {
      try {
        final address = await widget.addressRepository!.createAddress(
          AddressInput(
            receiverName: name.text,
            phone: phone.text,
            province: province.text,
            district: district.text,
            ward: ward.text,
            addressLine: line.text,
            isDefault: true,
          ),
        );
        if (mounted) {
          setState(() {
            _addresses = [address];
            _selectedAddress = address;
            _error = null;
          });
          await _refreshQuote();
        }
      } catch (exception) {
        if (mounted) setState(() => _error = _message(exception));
      }
    }
    name.dispose();
    phone.dispose();
    province.dispose();
    district.dispose();
    ward.dispose();
    line.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('checkout-screen'),
      appBar: AppBar(title: const Text('Thanh toán')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _CheckoutSection(
                title: 'Địa chỉ nhận hàng',
                icon: Icons.location_on_outlined,
                trailing: widget.addressRepository == null
                    ? null
                    : TextButton(
                        onPressed: _showAddressDialog,
                        child: Text(_addresses.isEmpty ? 'Thêm' : 'Thay đổi'),
                      ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedAddress == null
                          ? 'Chưa có địa chỉ nhận hàng'
                          : '${_selectedAddress!.receiverName} · ${_selectedAddress!.phone}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _selectedAddress == null
                          ? 'Nhấn Thêm để tạo địa chỉ.'
                          : '${_selectedAddress!.addressLine}, ${_selectedAddress!.ward}, ${_selectedAddress!.district}, ${_selectedAddress!.province}',
                      style: const TextStyle(height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CheckoutSection(
                title: 'Sản phẩm',
                icon: Icons.shopping_bag_outlined,
                child: Column(
                  children: widget.cartController.selectedItems
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.medium,
                                ),
                                child: SizedBox.square(
                                  dimension: 58,
                                  child: NetworkMedia(
                                    url: item.product.imageUrl,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.product.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text('Số lượng: ${item.quantity}'),
                                  ],
                                ),
                              ),
                              Text(
                                formatVnd(item.lineTotal),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CheckoutSection(
                title: 'Vận chuyển',
                icon: Icons.local_shipping_outlined,
                child: _quoting
                    ? const Center(child: CircularProgressIndicator())
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 600;
                          final quoted = _quote?.shippingOptions;
                          final data = quoted != null && quoted.isNotEmpty
                              ? quoted
                              : widget.orderRepository
                                    is CheckoutQuoteRepository
                              ? const <ShippingOption>[]
                              : const [
                                  ShippingOption(
                                    serviceCode: 'standard',
                                    name: 'Tiêu chuẩn',
                                    totalFee: 30000,
                                    estimatedDays: '3–5',
                                    totalAmount: 0,
                                  ),
                                  ShippingOption(
                                    serviceCode: 'express',
                                    name: 'Nhanh',
                                    totalFee: 50000,
                                    estimatedDays: '1–2',
                                    totalAmount: 0,
                                  ),
                                ];
                          if (data.isEmpty) {
                            return const Text(
                              'Chọn địa chỉ để lấy phí và thời gian giao hàng từ máy chủ.',
                            );
                          }
                          final options = data
                              .map(
                                (option) => _SelectionOption(
                                  key: ValueKey(
                                    'shipping-${option.serviceCode}',
                                  ),
                                  title: option.name,
                                  subtitle:
                                      '${option.estimatedDays} ngày · ${formatVnd(option.totalFee)}',
                                  selected:
                                      _shippingMethod.name ==
                                      option.serviceCode,
                                  onTap: () => setState(
                                    () => _shippingMethod =
                                        option.serviceCode == 'express'
                                        ? ShippingMethod.express
                                        : ShippingMethod.standard,
                                  ),
                                ),
                              )
                              .toList();
                          return compact
                              ? Column(
                                  children: [
                                    for (
                                      var index = 0;
                                      index < options.length;
                                      index++
                                    ) ...[
                                      if (index > 0)
                                        const SizedBox(height: AppSpacing.sm),
                                      options[index],
                                    ],
                                  ],
                                )
                              : Row(
                                  children: [
                                    for (
                                      var index = 0;
                                      index < options.length;
                                      index++
                                    ) ...[
                                      if (index > 0)
                                        const SizedBox(width: AppSpacing.md),
                                      Expanded(child: options[index]),
                                    ],
                                  ],
                                );
                        },
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CheckoutSection(
                title: 'Mã giảm giá',
                icon: Icons.sell_outlined,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('voucher-code-field'),
                        controller: _voucherController,
                        enabled: _appliedVoucher == null && !_quoting,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          hintText: 'Nhập mã voucher',
                          helperText: _appliedVoucher == null
                              ? null
                              : 'Đã áp dụng: $_appliedVoucher',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (_appliedVoucher == null)
                      FilledButton(
                        onPressed: _quoting ? null : _applyVoucher,
                        child: const Text('Áp dụng'),
                      )
                    else
                      OutlinedButton(
                        onPressed: _quoting ? null : _removeVoucher,
                        child: const Text('Bỏ mã'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CheckoutSection(
                title: 'Phương thức thanh toán',
                icon: Icons.account_balance_wallet_outlined,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 640;
                    final options = [
                      _PaymentOption(
                        key: const ValueKey('payment-momo'),
                        label: 'MoMo',
                        icon: Icons.phone_android_rounded,
                        selected: _paymentMethod == PaymentMethod.momo,
                        onTap: () =>
                            setState(() => _paymentMethod = PaymentMethod.momo),
                      ),
                      _PaymentOption(
                        key: const ValueKey('payment-vnpay'),
                        label: 'VNPay',
                        icon: Icons.qr_code_rounded,
                        selected: _paymentMethod == PaymentMethod.vnpay,
                        onTap: () => setState(
                          () => _paymentMethod = PaymentMethod.vnpay,
                        ),
                      ),
                      _PaymentOption(
                        key: const ValueKey('payment-cod'),
                        label: 'COD',
                        icon: Icons.payments_outlined,
                        selected: _paymentMethod == PaymentMethod.cod,
                        onTap: () =>
                            setState(() => _paymentMethod = PaymentMethod.cod),
                      ),
                    ];
                    if (compact) {
                      return Column(
                        children: options
                            .map(
                              (option) => Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.sm,
                                ),
                                child: option,
                              ),
                            )
                            .toList(),
                      );
                    }
                    return Row(
                      children: [
                        for (
                          var index = 0;
                          index < options.length;
                          index++
                        ) ...[
                          if (index > 0) const SizedBox(width: AppSpacing.sm),
                          Expanded(child: options[index]),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CheckoutSection(
                title: 'Tổng thanh toán',
                icon: Icons.receipt_long_outlined,
                child: Column(
                  children: [
                    _PriceRow(
                      label: 'Tổng hàng',
                      value: formatVnd(
                        _quote?.subtotal ?? widget.cartController.subtotal,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _PriceRow(
                      label: 'Phí vận chuyển',
                      value: formatVnd(_shippingFee),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _PriceRow(
                      label: 'Giảm giá',
                      value: '-${formatVnd(_discount)}',
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Divider(height: 1),
                    ),
                    _PriceRow(
                      label: 'Tổng cộng',
                      value: formatVnd(_grandTotal),
                      emphasized: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null) ...[
                Text(
                  _error!,
                  key: const ValueKey('checkout-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              FilledButton.icon(
                key: const ValueKey('place-order-button'),
                onPressed:
                    _submitting ||
                        _quoting ||
                        (widget.orderRepository is CheckoutQuoteRepository &&
                            _quote == null)
                    ? null
                    : _placeOrder,
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('Đặt hàng'),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckoutSection extends StatelessWidget {
  const _CheckoutSection({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.extraLarge),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: .65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 21, color: colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (trailing case final Widget trailingWidget) trailingWidget,
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _SelectionOption extends StatelessWidget {
  const _SelectionOption({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.large),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primaryContainer.withValues(alpha: .5)
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.large),
          border: Border.all(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? colorScheme.primary : colorScheme.outline,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.large),
      child: AnimatedContainer(
        key: selected
            ? ValueKey('payment-selected-${label.toLowerCase()}')
            : null,
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primaryContainer.withValues(alpha: .5)
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.large),
          border: Border.all(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: selected ? colorScheme.primary : null),
            const SizedBox(width: AppSpacing.sm),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: emphasized ? Theme.of(context).colorScheme.primary : null,
            fontSize: emphasized ? 18 : null,
            fontWeight: emphasized ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
