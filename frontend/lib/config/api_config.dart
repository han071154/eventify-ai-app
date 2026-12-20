import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConfig {
  static String get baseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost:5000/api';
    return 'http://localhost:5000/api';
  }

  // Auth & Users
  static const String login = '/auth/login';
  static const String googleLogin = '/auth/google';
  static const String register = '/auth/register';
  static const String profile = '/auth/profile';
  static const String users = '/auth/users';
  static const String createStaff = '/auth/staff';

  // Packages, Items & Favorites
  static const String packages = '/packages';
  static const String serviceItems = '/packages/items/all';
  static const String myFavorites = '/packages/favorites/my';

  // AI Suggest & Timeline
  static const String aiSuggest = '/ai/suggest';
  static const String aiTimeline = '/ai/generate-timeline';

  // Orders, Vouchers, Reviews & Payments
  static const String orders = '/orders';
  static const String myOrders = '/orders/my';
  static const String staffAssigned = '/orders/staff/assigned';
  static const String staffChecklistBase = '/staff/orders';
  static const String adminStaffAvailability = '/admin/staff-availability';
  static const String allOrders = '/orders/all';
  static const String revenueStats = '/orders/stats/revenue';
  static const String activeVouchers = '/orders/vouchers/active';
  static const String validateVoucher = '/orders/vouchers/validate';
  static const String vouchers = '/orders/vouchers';
  static const String allReviews = '/orders/reviews/all';
  static const String createQr = '/payments/create-qr';
  static const String paymentStatus = '/payments/status';
}
