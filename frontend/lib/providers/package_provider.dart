import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../models/event_package_model.dart';
import '../models/service_item_model.dart';
import '../services/api_client.dart';

class PackageProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  List<EventPackageModel> _packages = [];
  List<ServiceItemModel> _serviceItems = [];
  String _selectedCategory = 'Tất cả';
  bool _isLoading = false;
  String? _error;

  List<EventPackageModel> get packages => _packages;
  List<ServiceItemModel> get serviceItems => _serviceItems;
  String get selectedCategory => _selectedCategory;
  bool get isLoading => _isLoading;
  String? get error => _error;

  List<String> get categories => [
        'Tất cả',
        'Sinh nhật',
        'Hội thảo',
        'Tiệc cưới',
        'Doanh nghiệp',
      ];

  Future<void> fetchPackages({String? category, String? search}) async {
    _isLoading = true;
    _error = null;
    if (category != null) _selectedCategory = category;
    notifyListeners();

    try {
      final res = await _dio.get(
        ApiConfig.packages,
        queryParameters: {
          if (_selectedCategory != 'Tất cả') 'category': _selectedCategory,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final raw = res.data['packages'] as List<dynamic>? ?? [];
      _packages = raw
          .map((e) => EventPackageModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      _error = ApiClient.extractErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchServiceItems() async {
    try {
      final res = await _dio.get(ApiConfig.serviceItems);
      final raw = res.data['items'] as List<dynamic>? ?? [];
      _serviceItems = raw
          .map((e) => ServiceItemModel.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (e) {
      _error = ApiClient.extractErrorMessage(e);
    }
  }
}
