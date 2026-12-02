import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_exception.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../core/repositories/shop_repository.dart';
import '../../core/repositories/media_repository.dart';
import '../../data/media_upload_controller.dart';
import '../../models/media_asset.dart';
import '../../models/commerce.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../models/shop_category.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';

class SellerCenterScreen extends StatefulWidget {
  const SellerCenterScreen({
    super.key,
    required this.shopRepository,
    this.orderRepository,
    this.mediaRepository,
    this.shipmentRepository,
  });

  final ShopRepository shopRepository;
  final SellerOrderRepository? orderRepository;
  final MediaRepository? mediaRepository;
  final ShipmentRepository? shipmentRepository;

  @override
  State<SellerCenterScreen> createState() => _SellerCenterScreenState();
}

class _SellerCenterScreenState extends State<SellerCenterScreen> {
  Seller? _shop;
  List<Product> _products = const [];
  List<CommerceOrder> _orders = const [];
  List<ShopCategory> _categories = const [];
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
      final shop = await widget.shopRepository.getMyShop();
      final results = await Future.wait<Object>([
        widget.shopRepository.getSellerProducts(),
        widget.shopRepository.getCategories(),
        if (widget.orderRepository case final repository?)
          repository.getSellerOrders(),
      ]);
      if (!mounted) return;
      setState(() {
        _shop = shop;
        _products = (results[0] as dynamic).items as List<Product>;
        _categories = results[1] as List<ShopCategory>;
        _orders = results.length > 2
            ? results[2] as List<CommerceOrder>
            : const [];
      });
    } catch (exception) {
      if (!mounted) return;
      if (exception is ApiException &&
          exception.error.code == 'SHOP_NOT_FOUND') {
        setState(() => _shop = null);
      } else {
        setState(
          () => _error = exception is ApiException
              ? exception.error.message
              : 'Không thể tải kênh người bán.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createShop() async {
    final input = await showDialog<ShopInput>(
      context: context,
      builder: (_) => const _ShopDialog(),
    );
    if (input == null) return;
    try {
      await widget.shopRepository.createShop(input);
      await _load();
    } catch (exception) {
      _showError(exception);
    }
  }

  Future<void> _editShop() async {
    final shop = _shop;
    if (shop == null) return;
    final input = await showDialog<ShopInput>(
      context: context,
      builder: (_) => _ShopDialog(initial: shop),
    );
    if (input == null) return;
    try {
      await widget.shopRepository.updateShop(shop.id, input);
      await _load();
    } catch (exception) {
      _showError(exception);
    }
  }

  Future<void> _createProduct() async {
    if (_categories.isEmpty) return;
    final input = await showDialog<ProductInput>(
      context: context,
      builder: (_) => _ProductDialog(
        categories: _categories,
        mediaRepository: widget.mediaRepository,
      ),
    );
    if (input == null) return;
    try {
      await widget.shopRepository.createProduct(input);
      await _load();
    } catch (exception) {
      _showError(exception);
    }
  }

  Future<void> _editProduct(Product product) async {
    if (_categories.isEmpty) return;
    final input = await showDialog<ProductInput>(
      context: context,
      builder: (_) => _ProductDialog(
        categories: _categories,
        initial: product,
        mediaRepository: widget.mediaRepository,
      ),
    );
    if (input == null) return;
    try {
      await widget.shopRepository.updateProduct(product.id, input);
      await _load();
    } catch (exception) {
      _showError(exception);
    }
  }

  Future<void> _changeStatus(CommerceOrder order, String status) async {
    String? reason;
    if (status == 'cancelled') {
      reason = await _textDialog('Hủy đơn', 'Lý do hủy');
      if (reason == null) return;
    }
    try {
      await widget.orderRepository?.updateSellerOrderStatus(
        order.id,
        status,
        reason: reason,
      );
      await _load();
    } catch (exception) {
      _showError(exception);
    }
  }

  Future<void> _createShipment(CommerceOrder order) async {
    try {
      await widget.shipmentRepository?.createShipment(order.id);
      await _load();
    } catch (exception) {
      _showError(exception);
    }
  }

  void _showError(Object exception) {
    if (!mounted) return;
    final message = exception is ApiException
        ? exception.error.message
        : 'Thao tác không thành công.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _textDialog(String title, String label) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kênh người bán')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: FilledButton(onPressed: _load, child: Text(_error!)),
          )
        : _shop == null
        ? Center(
            child: FilledButton.icon(
              onPressed: _createShop,
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('Bắt đầu bán hàng'),
            ),
          )
        : DefaultTabController(
            length: 2,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.storefront_rounded),
                  title: Text(_shop!.name),
                  subtitle: Text('Trạng thái: ${_shop!.status}'),
                  trailing: Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      IconButton(
                        tooltip: 'Sửa gian hàng',
                        onPressed: _editShop,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      FilledButton.icon(
                        onPressed: _shop!.status == 'active'
                            ? _createProduct
                            : null,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Sản phẩm'),
                      ),
                    ],
                  ),
                ),
                const TabBar(
                  tabs: [
                    Tab(text: 'Sản phẩm'),
                    Tab(text: 'Đơn bán'),
                  ],
                ),
                Expanded(
                  child: TabBarView(children: [_productList(), _orderList()]),
                ),
              ],
            ),
          ),
  );

  Widget _productList() => _products.isEmpty
      ? const Center(child: Text('Chưa có sản phẩm'))
      : ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: _products.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (_, index) {
            final product = _products[index];
            return ListTile(
              title: Text(product.name),
              subtitle: Text(
                '${formatVnd(product.price)} · Kho ${product.stock} · ${product.status}',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (status) async {
                  try {
                    if (status == 'edit') {
                      await _editProduct(product);
                      return;
                    }
                    if (status == 'delete') {
                      await widget.shopRepository.deleteProduct(product.id);
                    } else {
                      await widget.shopRepository.updateProduct(
                        product.id,
                        ProductInput(
                          categoryId: product.categoryId.isNotEmpty
                              ? product.categoryId
                              : _categories.first.id,
                          name: product.name,
                          description: product.description,
                          price: product.price,
                          stock: product.stock,
                          status: status,
                          mediaIds: product.mediaIds,
                          primaryMediaId: product.mediaIds.firstOrNull,
                        ),
                      );
                    }
                    await _load();
                  } catch (exception) {
                    _showError(exception);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
                  PopupMenuItem(value: 'active', child: Text('Đăng bán')),
                  PopupMenuItem(value: 'inactive', child: Text('Ẩn sản phẩm')),
                  PopupMenuItem(value: 'delete', child: Text('Lưu trữ')),
                ],
              ),
            );
          },
        );

  Widget _orderList() => _orders.isEmpty
      ? const Center(child: Text('Chưa có đơn bán'))
      : ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: _orders.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (_, index) {
            final order = _orders[index];
            final next = switch (order.status) {
              'pending' => 'confirmed',
              'confirmed' => 'processing',
              'shipping' => 'delivered',
              _ => null,
            };
            return ListTile(
              title: Text(order.orderCode),
              subtitle: Text(
                '${order.status} · ${formatVnd(order.totalAmount)}',
              ),
              trailing: Wrap(
                children: [
                  if (next != null)
                    TextButton(
                      onPressed: () => _changeStatus(order, next),
                      child: const Text('Tiếp tục'),
                    ),
                  if (widget.shipmentRepository != null &&
                      ['confirmed', 'processing'].contains(order.status) &&
                      order.shipment == null)
                    TextButton.icon(
                      key: ValueKey('create-shipment-${order.id}'),
                      onPressed: () => _createShipment(order),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Tạo vận đơn'),
                    ),
                  if ([
                    'pending',
                    'confirmed',
                    'processing',
                  ].contains(order.status))
                    IconButton(
                      onPressed: () => _changeStatus(order, 'cancelled'),
                      icon: const Icon(Icons.cancel_outlined),
                    ),
                ],
              ),
            );
          },
        );
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({
    required this.categories,
    this.initial,
    this.mediaRepository,
  });
  final List<ShopCategory> categories;
  final Product? initial;
  final MediaRepository? mediaRepository;
  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final name = TextEditingController();
  final description = TextEditingController();
  final price = TextEditingController();
  final stock = TextEditingController();
  late String category;
  late final List<String> mediaIds;
  String? primaryMediaId;
  bool uploading = false;
  String? uploadError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    name.text = initial?.name ?? '';
    description.text = initial?.description ?? '';
    price.text = initial == null ? '' : initial.price.toString();
    stock.text = initial == null ? '' : initial.stock.toString();
    category = initial?.categoryId.isNotEmpty == true
        ? initial!.categoryId
        : widget.categories.first.id;
    mediaIds = [...?initial?.mediaIds];
    primaryMediaId = mediaIds.firstOrNull;
  }

  Future<void> _pickImages() async {
    final repository = widget.mediaRepository;
    if (repository == null || mediaIds.length >= 10) return;
    final files = await ImagePicker().pickMultiImage(imageQuality: 92);
    if (files.isEmpty || !mounted) return;
    setState(() {
      uploading = true;
      uploadError = null;
    });
    final uploader = MediaUploadController(repository);
    try {
      for (final file in files.take(10 - mediaIds.length)) {
        final asset = await uploader.upload(
          SelectedMedia(file: file, type: MediaType.image),
        );
        if (asset == null) {
          uploadError = uploader.error;
          break;
        }
        mediaIds.add(asset.id);
        primaryMediaId ??= asset.id;
      }
    } finally {
      uploader.dispose();
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    price.dispose();
    stock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.initial == null ? 'Thêm sản phẩm' : 'Chỉnh sửa sản phẩm',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Tên'),
          ),
          TextField(
            controller: description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Mô tả'),
          ),
          TextField(
            controller: price,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Giá'),
          ),
          TextField(
            controller: stock,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Tồn kho'),
          ),
          DropdownButtonFormField<String>(
            initialValue: category,
            items: widget.categories
                .map(
                  (item) =>
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                )
                .toList(),
            onChanged: (value) => category = value ?? category,
          ),
          const SizedBox(height: AppSpacing.sm),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.photo_library_outlined),
            title: Text('${mediaIds.length}/10 ảnh'),
            subtitle: uploadError == null ? null : Text(uploadError!),
            trailing: widget.mediaRepository == null
                ? null
                : TextButton(
                    onPressed: uploading ? null : _pickImages,
                    child: Text(uploading ? 'Đang tải…' : 'Chọn ảnh'),
                  ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          ProductInput(
            categoryId: category,
            name: name.text.trim(),
            description: description.text.trim(),
            price: int.tryParse(price.text) ?? 0,
            stock: int.tryParse(stock.text) ?? 0,
            status: widget.initial?.status ?? 'active',
            mediaIds: mediaIds,
            primaryMediaId: primaryMediaId,
          ),
        ),
        child: Text(widget.initial == null ? 'Tạo' : 'Lưu'),
      ),
    ],
  );
}

class _ShopDialog extends StatefulWidget {
  const _ShopDialog({this.initial});
  final Seller? initial;

  @override
  State<_ShopDialog> createState() => _ShopDialogState();
}

class _ShopDialogState extends State<_ShopDialog> {
  late final name = TextEditingController(text: widget.initial?.name ?? '');
  late final description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
  late final logo = TextEditingController(
    text: widget.initial?.avatarUrl ?? '',
  );
  late final cover = TextEditingController(
    text: widget.initial?.coverUrl ?? '',
  );
  late final phone = TextEditingController(text: widget.initial?.phone ?? '');
  late final address = TextEditingController(
    text: widget.initial?.address ?? '',
  );

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    logo.dispose();
    cover.dispose();
    phone.dispose();
    address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Bắt đầu bán hàng' : 'Sửa gian hàng'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Tên gian hàng'),
          ),
          TextField(
            controller: description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Mô tả'),
          ),
          TextField(
            controller: logo,
            decoration: const InputDecoration(labelText: 'URL logo'),
          ),
          TextField(
            controller: cover,
            decoration: const InputDecoration(labelText: 'URL ảnh bìa'),
          ),
          TextField(
            controller: phone,
            decoration: const InputDecoration(labelText: 'Điện thoại'),
          ),
          TextField(
            controller: address,
            decoration: const InputDecoration(labelText: 'Địa chỉ'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          ShopInput(
            name: name.text.trim(),
            description: description.text.trim(),
            logoUrl: logo.text.trim().isEmpty ? null : logo.text.trim(),
            coverUrl: cover.text.trim().isEmpty ? null : cover.text.trim(),
            phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
            address: address.text.trim().isEmpty ? null : address.text.trim(),
          ),
        ),
        child: const Text('Lưu'),
      ),
    ],
  );
}
