import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConfig {
  /// Mặc định dùng http://localhost:5000/api (hoạt động trên Web, Windows, iOS
  /// và điện thoại Android thật qua `adb reverse tcp:5000 tcp:5000`).
  /// Nếu dùng Android Emulator chưa reverse port, chạy với:
  /// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api
  static String get baseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost:5000/api';
    return 'http://localhost:5000/api';
  }

  // Auth
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String profile = '/auth/profile';

  // Packages & Service Items
  static const String packages = '/packages';
  static const String serviceItems = '/packages/items/all';

  // AI Suggest
  static const String aiSuggest = '/ai/suggest';

  // Orders & Payments
  static const String orders = '/orders';
  static const String myOrders = '/orders/my';
  static const String allOrders = '/orders/all';
  static const String revenueStats = '/orders/stats/revenue';
  static const String createQr = '/payments/create-qr';
  static const String paymentStatus = '/payments/status';
}
