import 'dart:io';

import 'package:flutter/foundation.dart';

import 'api_service.dart';

/// Holds the live backend-backed inventory state used by every screen.
class InventoryController extends ChangeNotifier {
  final ApiService api;

  InventoryController(this.api);

  List<Product> _products = <Product>[];
  List<StockMovement> _movements = <StockMovement>[];
  bool loading = false;
  String? error;

  /// Wall-clock time of the last successful fetch, used by the sync panel so
  /// it no longer shows fabricated "LIVE" / "0 pending changes" values.
  DateTime? lastUpdated;

  List<Product> get products => List.unmodifiable(_products);
  List<StockMovement> get movements => List.unmodifiable(_movements);
  int get lowCount => _products.where((p) => p.status == 'low').length;
  int get outCount => _products.where((p) => p.status == 'out').length;
  int get pendingCount => 0; // Every change is written straight to the API.
  int get totalUnits => _products.fold(0, (sum, p) => sum + p.qty);
  double get stockValue =>
      _products.fold(0, (sum, p) => sum + p.stockValue);
  double get potentialSalesValue => _products.fold(
      0, (sum, p) => sum + p.qty * p.sellingPrice);
  int get totalMovements => _movements.length;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        api.getProducts(),
        api.getMovements(),
      ]);
      _products = results[0] as List<Product>;
      _movements = results[1] as List<StockMovement>;
      lastUpdated = DateTime.now();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Unable to load inventory data.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() => load();

  Product? findProduct(String value) {
    final term = value.trim().toLowerCase();
    if (term.isEmpty) return null;
    for (final product in _products) {
      if (product.sku.toLowerCase() == term ||
          product.barcode.toLowerCase() == term ||
          product.name.toLowerCase() == term) {
        return product;
      }
    }
    for (final product in _products) {
      if (product.name.toLowerCase().contains(term) ||
          product.sku.toLowerCase().contains(term)) {
        return product;
      }
    }
    return null;
  }

  Product? byId(String id) {
    for (final product in _products) {
      if (product.id == id) return product;
    }
    return null;
  }

  Future<bool> changeStock(
    Product product,
    int amount,
    String action, {
    String note = '',
  }) async {
    late final String apiAction;
    late final int quantity;
    if (action == 'Stock in') {
      apiAction = 'in';
      quantity = amount;
    } else if (action == 'Stock out') {
      apiAction = 'out';
      quantity = amount;
    } else {
      final delta = amount - product.qty;
      if (delta == 0) return true;
      apiAction = delta > 0 ? 'in' : 'out';
      quantity = delta.abs();
    }
    await api.recordMovement(
      productId: product.id,
      action: apiAction,
      quantity: quantity,
      note: note,
    );
    await load();
    return true;
  }

  Future<Product> addProduct({
    required String name,
    required String sku,
    required String barcode,
    required int quantity,
    required int reorderLevel,
    required double cost,
    required double selling,
    String? imageUrl,
  }) async {
    final created = await api.createProduct(
      name: name,
      sku: sku,
      barcode: barcode,
      qty: quantity,
      reorderLevel: reorderLevel,
      costPrice: cost,
      sellingPrice: selling,
      imageUrl: imageUrl,
    );
    await load();
    return created;
  }

  Future<void> updateProduct(String id, Map<String, dynamic> changes) async {
    await api.updateProduct(id, changes);
    await load();
  }

  Future<void> deleteProduct(String id) async {
    await api.deleteProduct(id);
    await load();
  }

  Future<Product> attachPhoto(String id, File file) async {
    final updated = await api.uploadProductImageForProduct(id, file);
    await load();
    return updated;
  }
}
