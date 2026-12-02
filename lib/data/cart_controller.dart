import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../core/repositories/commerce_repositories.dart';
import '../core/api/api_exception.dart';

class CartController extends ChangeNotifier {
  CartController([this.repository]);
  final CartRepository? repository;
  final List<CartItem> _items = [];
  bool isLoading = false;
  String? error;
  int? _serverSubtotal;

  UnmodifiableListView<CartItem> get items => UnmodifiableListView(_items);

  List<CartItem> get selectedItems => _items
      .where((item) => item.isSelected && item.isAvailable)
      .toList(growable: false);

  int get totalQuantity =>
      _items.fold(0, (total, item) => total + item.quantity);

  int get selectedQuantity =>
      selectedItems.fold(0, (total, item) => total + item.quantity);

  int get subtotal =>
      selectedItems.length == _items.length && _serverSubtotal != null
      ? _serverSubtotal!
      : selectedItems.fold(0, (total, item) => total + item.lineTotal);

  int get itemCount => totalQuantity;

  Future<void> load() async {
    if (repository == null) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      _apply(await repository!.getCart());
    } catch (exception) {
      error = _message(exception);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  bool get hasSelectedItems => selectedItems.isNotEmpty;

  int quantityFor(String productId) {
    for (final item in _items) {
      if (item.product.id == productId) return item.quantity;
    }
    return 0;
  }

  Future<void> addProduct(Product product) async {
    if (repository != null) {
      final backup = List<CartItem>.from(
        _items.map(
          (e) => CartItem(
            id: e.id,
            product: e.product,
            quantity: e.quantity,
            isSelected: e.isSelected,
            isAvailable: e.isAvailable,
          ),
        ),
      );
      _addLocal(product);
      notifyListeners();
      try {
        _apply(await repository!.addItem(product.id, 1));
        error = null;
      } catch (exception) {
        _restore(backup);
        error = _message(exception);
      }
      notifyListeners();
      return;
    }
    _addLocal(product);
    notifyListeners();
  }

  void _addLocal(Product product) {
    for (final item in _items) {
      if (item.product.id == product.id) {
        item.quantity++;
        item.isSelected = true;
        return;
      }
    }
    _items.add(CartItem(product: product));
  }

  Future<void> increment(String productId) async {
    final item = _find(productId);
    if (item == null) return;
    if (!item.isAvailable) return;
    final before = item.quantity;
    item.quantity++;
    notifyListeners();
    if (repository != null) {
      try {
        _apply(await repository!.updateQuantity(item.id, item.quantity));
        error = null;
      } catch (exception) {
        item.quantity = before;
        error = _message(exception);
      }
      notifyListeners();
    }
  }

  Future<void> decrement(String productId) async {
    final item = _find(productId);
    if (item == null || item.quantity <= 1) return;
    final before = item.quantity;
    item.quantity--;
    notifyListeners();
    if (repository != null) {
      try {
        _apply(await repository!.updateQuantity(item.id, item.quantity));
        error = null;
      } catch (exception) {
        item.quantity = before;
        error = _message(exception);
      }
      notifyListeners();
    }
  }

  void toggleSelected(String productId) {
    final item = _find(productId);
    if (item == null) return;
    item.isSelected = !item.isSelected;
    notifyListeners();
  }

  Future<void> remove(String productId) async {
    final item = _find(productId);
    if (item == null) return;
    final index = _items.indexOf(item);
    _items.removeAt(index);
    notifyListeners();
    if (repository != null) {
      try {
        _apply(await repository!.removeItem(item.id));
        error = null;
      } catch (exception) {
        _items.insert(index, item);
        error = _message(exception);
      }
      notifyListeners();
    }
  }

  void _apply(CartSnapshot snapshot) {
    _items
      ..clear()
      ..addAll(snapshot.items);
    _serverSubtotal = snapshot.subtotal;
  }

  void _restore(List<CartItem> items) {
    _items
      ..clear()
      ..addAll(items);
    _serverSubtotal = null;
  }

  String _message(Object exception) => exception is ApiException
      ? exception.error.message
      : 'Không thể cập nhật giỏ hàng. Vui lòng thử lại.';

  CartItem? _find(String productId) {
    for (final item in _items) {
      if (item.product.id == productId) return item;
    }
    return null;
  }
}
