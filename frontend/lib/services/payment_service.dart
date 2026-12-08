import 'package:dio/dio.dart';
import '../config/api_config.dart';
import '../models/event_package_model.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import 'api_client.dart';

class QrPaymentResult {
  final String orderId;
  final int orderCode;
  final double amount;
  final String status;
  final String? qrCode;
  final String? checkoutUrl;

  QrPaymentResult({
    required this.orderId,
    required this.orderCode,
    required this.amount,
    required this.status,
    this.qrCode,
    this.checkoutUrl,
  });

  factory QrPaymentResult.fromJson(Map<String, dynamic> json) {
    return QrPaymentResult(
      orderId: (json['orderId'] ?? '').toString(),
      orderCode: int.tryParse((json['orderCode'] ?? 0).toString()) ?? 0,
      amount: double.tryParse((json['amount'] ?? 0).toString()) ?? 0,
      status: (json['status'] ?? 'pending').toString(),
      qrCode: json['qrCode']?.toString(),
      checkoutUrl: json['checkoutUrl']?.toString(),
    );
  }
}

class RevenueStats {
  final double totalRevenue;
  final int totalOrders;
  final int pendingCount;
  final int upcomingCount;
  final int totalCustomers;
  final int paidCount;
  final List<({String month, double revenue})> monthlyRevenue;
  final List<({String name, int count})> topPackages;

  RevenueStats({
    required this.totalRevenue,
    required this.totalOrders,
    required this.pendingCount,
    required this.upcomingCount,
    required this.totalCustomers,
    required this.paidCount,
    required this.monthlyRevenue,
    required this.topPackages,
  });

  factory RevenueStats.fromJson(Map<String, dynamic> json) {
    final rawMonthly = json['monthlyRevenue'] as List<dynamic>? ?? [];
    final rawTop = json['topPackages'] as List<dynamic>? ?? [];
    return RevenueStats(
      totalRevenue: double.tryParse((json['totalRevenue'] ?? 0).toString()) ?? 0,
      totalOrders: int.tryParse((json['totalOrders'] ?? 0).toString()) ?? 0,
      pendingCount: int.tryParse((json['pendingCount'] ?? 0).toString()) ?? 0,
      upcomingCount: int.tryParse((json['upcomingCount'] ?? 0).toString()) ?? 0,
      totalCustomers: int.tryParse((json['totalCustomers'] ?? 0).toString()) ?? 0,
      paidCount: int.tryParse((json['paidCount'] ?? 0).toString()) ?? 0,
      monthlyRevenue: rawMonthly
          .map((e) => (
                month: (e['month'] ?? '').toString(),
                revenue: double.tryParse((e['revenue'] ?? 0).toString()) ?? 0,
              ))
          .toList(),
      topPackages: rawTop
          .map((e) => (
                name: (e['name'] ?? '').toString(),
                count: int.tryParse((e['count'] ?? 0).toString()) ?? 0,
              ))
          .toList(),
    );
  }
}

class VoucherModel {
  final String id;
  final String code;
  final int discountPercent;
  final double maxDiscount;
  final String expiresAt;

  VoucherModel({
    required this.id,
    required this.code,
    required this.discountPercent,
    required this.maxDiscount,
    required this.expiresAt,
  });

  factory VoucherModel.fromJson(Map<String, dynamic> json) {
    return VoucherModel(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      discountPercent: int.tryParse((json['discount_percent'] ?? 0).toString()) ?? 0,
      maxDiscount: double.tryParse((json['max_discount'] ?? 0).toString()) ?? 0,
      expiresAt: (json['expires_at'] ?? '').toString(),
    );
  }
}

class PaymentService {
  final _dio = ApiClient.instance.dio;

  // Customer Orders & Vouchers & Reviews & Favorites
  Future<OrderModel> createOrder({
    String? packageId,
    required String eventDate,
    required String eventTime,
    required String eventLocation,
    required int guestCount,
    String paymentType = 'full_100',
    String? voucherCode,
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    final res = await _dio.post(ApiConfig.orders, data: {
      if (packageId != null) 'package_id': packageId,
      'event_date': eventDate,
      'event_time': eventTime,
      'event_location': eventLocation,
      'guest_count': guestCount,
      'payment_type': paymentType,
      if (voucherCode != null && voucherCode.isNotEmpty) 'voucher_code': voucherCode,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      'items': items,
    });
    return OrderModel.fromJson(res.data['order'] as Map<String, dynamic>);
  }

  Future<List<OrderModel>> getMyOrders() async {
    final res = await _dio.get(ApiConfig.myOrders);
    final raw = res.data['orders'] as List<dynamic>? ?? [];
    return raw.map((e) => OrderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<({VoucherModel voucher, double discountAmount})> validateVoucher(
      String code, double amount) async {
    final res = await _dio.post(ApiConfig.validateVoucher, data: {
      'code': code,
      'amount': amount,
    });
    return (
      voucher: VoucherModel.fromJson(res.data['voucher'] as Map<String, dynamic>),
      discountAmount: double.tryParse((res.data['discountAmount'] ?? 0).toString()) ?? 0,
    );
  }

  Future<List<VoucherModel>> getActiveVouchers() async {
    final res = await _dio.get(ApiConfig.activeVouchers);
    final raw = res.data['vouchers'] as List<dynamic>? ?? [];
    return raw.map((e) => VoucherModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> submitReview(String orderId, int rating, String comment) async {
    await _dio.post('${ApiConfig.orders}/$orderId/review', data: {
      'rating': rating,
      'comment': comment,
    });
  }

  Future<List<EventPackageModel>> getMyFavorites() async {
    final res = await _dio.get(ApiConfig.myFavorites);
    final raw = res.data['packages'] as List<dynamic>? ?? [];
    return raw.map((e) => EventPackageModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<bool> toggleFavorite(String packageId) async {
    final res = await _dio.post('${ApiConfig.packages}/$packageId/favorite');
    return res.data['isFavorite'] == true;
  }

  // Staff APIs
  Future<List<OrderModel>> getAssignedOrdersStaff() async {
    final res = await _dio.get(ApiConfig.staffAssigned);
    final raw = res.data['orders'] as List<dynamic>? ?? [];
    return raw.map((e) => OrderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<OrderModel> updateStaffProgress(
    String orderId, {
    required int progressStep,
    String? proofImagePath,
  }) async {
    final formData = FormData.fromMap({
      'progress_step': progressStep,
      if (proofImagePath != null && proofImagePath.isNotEmpty)
        'proof': await MultipartFile.fromFile(proofImagePath),
    });
    final res = await _dio.patch('${ApiConfig.orders}/$orderId/progress', data: formData);
    return OrderModel.fromJson(res.data['order'] as Map<String, dynamic>);
  }

  // Admin APIs
  Future<List<OrderModel>> getAllOrdersAdmin() async {
    final res = await _dio.get(ApiConfig.allOrders);
    final raw = res.data['orders'] as List<dynamic>? ?? [];
    return raw.map((e) => OrderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> updateOrderStatusAdmin(String orderId, String status) async {
    await _dio.patch('${ApiConfig.orders}/$orderId/status', data: {'status': status});
  }

  Future<void> assignStaffAdmin(String orderId, String staffId) async {
    await _dio.patch('${ApiConfig.orders}/$orderId/assign', data: {'staff_id': staffId});
  }

  Future<RevenueStats> getRevenueStatsAdmin({String range = 'month'}) async {
    final res = await _dio.get(ApiConfig.revenueStats, queryParameters: {'range': range});
    return RevenueStats.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<UserModel>> getUsersAdmin({String? role}) async {
    final res = await _dio.get(
      ApiConfig.users,
      queryParameters: {if (role != null) 'role': role},
    );
    final raw = res.data['users'] as List<dynamic>? ?? [];
    return raw.map((e) => UserModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createStaffAdmin({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    await _dio.post(ApiConfig.createStaff, data: {
      'full_name': fullName,
      'email': email,
      'password': password,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
    });
  }

  Future<void> toggleUserActiveAdmin(String userId) async {
    await _dio.patch('${ApiConfig.users}/$userId/toggle');
  }

  Future<void> createPackageAdmin({
    required String name,
    required String category,
    required String description,
    required double basePrice,
    String guestRange = '50–150 khách',
  }) async {
    await _dio.post(ApiConfig.packages, data: {
      'name': name,
      'category': category,
      'description': description,
      'base_price': basePrice,
      'guest_range': guestRange,
    });
  }

  Future<void> updatePackageAdmin(
    String packageId, {
    required String name,
    required String category,
    required String description,
    required double basePrice,
    required String guestRange,
  }) async {
    await _dio.put('${ApiConfig.packages}/$packageId', data: {
      'name': name,
      'category': category,
      'description': description,
      'base_price': basePrice,
      'guest_range': guestRange,
    });
  }

  Future<void> deletePackageAdmin(String packageId) async {
    await _dio.delete('${ApiConfig.packages}/$packageId');
  }

  Future<void> createServiceItemAdmin({
    required String name,
    required String category,
    required String description,
    required double unitPrice,
    String unit = 'gói',
  }) async {
    await _dio.post('${ApiConfig.packages}/items', data: {
      'name': name,
      'category': category,
      'description': description,
      'unit_price': unitPrice,
      'unit': unit,
    });
  }

  Future<void> deleteServiceItemAdmin(String itemId) async {
    await _dio.delete('${ApiConfig.packages}/items/$itemId');
  }

  Future<void> createVoucherAdmin({
    required String code,
    required int discountPercent,
    required double maxDiscount,
    required String expiresAt,
  }) async {
    await _dio.post(ApiConfig.vouchers, data: {
      'code': code,
      'discount_percent': discountPercent,
      'max_discount': maxDiscount,
      'expires_at': expiresAt,
    });
  }

  Future<void> deleteVoucherAdmin(String id) async {
    await _dio.delete('${ApiConfig.vouchers}/$id');
  }

  Future<List<Map<String, dynamic>>> getAllReviewsAdmin() async {
    final res = await _dio.get(ApiConfig.allReviews);
    final raw = res.data['reviews'] as List<dynamic>? ?? [];
    return raw.cast<Map<String, dynamic>>();
  }

  // Payments
  Future<QrPaymentResult> createQrPayment(String orderId) async {
    final res = await _dio.post(ApiConfig.createQr, data: {'orderId': orderId});
    return QrPaymentResult.fromJson(res.data as Map<String, dynamic>);
  }

  Future<String> getPaymentStatus(String orderId) async {
    final res = await _dio.get('${ApiConfig.paymentStatus}/$orderId');
    return (res.data['status'] ?? 'pending').toString();
  }
}
