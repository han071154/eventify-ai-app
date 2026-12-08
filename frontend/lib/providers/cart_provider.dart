import 'package:flutter/material.dart';
import '../models/event_package_model.dart';
import '../models/service_item_model.dart';
import '../services/ai_service.dart';

class CartExtraItem {
  final ServiceItemModel item;
  int quantity;

  CartExtraItem({required this.item, this.quantity = 1});
}

class CartProvider extends ChangeNotifier {
  EventPackageModel? _selectedPackage;
  final Map<String, CartExtraItem> _extraItems = {};

  EventPackageModel? get selectedPackage => _selectedPackage;
  List<CartExtraItem> get extraItems => _extraItems.values.toList();

  double get totalAmount {
    final pkgPrice = _selectedPackage?.basePrice ?? 0;
    final extrasPrice = _extraItems.values.fold<double>(
      0,
      (sum, entry) => sum + (entry.item.unitPrice * entry.quantity),
    );
    return pkgPrice + extrasPrice;
  }

  void selectPackage(EventPackageModel? package) {
    _selectedPackage = package;
    _extraItems.clear();
    notifyListeners();
  }

  void applyAiRecommendation(AiRecommendation rec) {
    _selectedPackage = rec.package;
    _extraItems.clear();
    for (final extra in rec.extraItems) {
      _extraItems[extra.item.id] = CartExtraItem(
        item: extra.item,
        quantity: extra.quantity,
      );
    }
    notifyListeners();
  }

  int getItemQuantity(String itemId) {
    return _extraItems[itemId]?.quantity ?? 0;
  }

  void addOrIncrementItem(ServiceItemModel item) {
    if (_extraItems.containsKey(item.id)) {
      _extraItems[item.id]!.quantity += 1;
    } else {
      _extraItems[item.id] = CartExtraItem(item: item, quantity: 1);
    }
    notifyListeners();
  }

  void decrementOrRemoveItem(String itemId) {
    if (!_extraItems.containsKey(itemId)) return;
    if (_extraItems[itemId]!.quantity > 1) {
      _extraItems[itemId]!.quantity -= 1;
    } else {
      _extraItems.remove(itemId);
    }
    notifyListeners();
  }

  List<Map<String, dynamic>> toOrderItemsPayload() {
    return _extraItems.values
        .map((e) => {'item_id': e.item.id, 'quantity': e.quantity})
        .toList();
  }

  void clear() {
    _selectedPackage = null;
    _extraItems.clear();
    notifyListeners();
  }
}
