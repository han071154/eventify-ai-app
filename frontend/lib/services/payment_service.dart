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
  final String stage;
  final String status;
  final String? qrCode;
  final String? checkoutUrl;
  final bool isDemo;

  QrPaymentResult({
    required this.orderId,
    required this.orderCode,
    required this.amount,
    this.stage = 'deposit',
    required this.status,
    this.qrCode,
    this.checkoutUrl,
    this.isDemo = false,
  });

  factory QrPaymentResult.fromJson(Map<String, dynamic> json) {
    return QrPaymentResult(
      orderId: (json['orderId'] ?? '').toString(),
      orderCode: int.tryParse((json['orderCode'] ?? 0).toString()) ?? 0,
      amount: double.tryParse((json['amount'] ?? 0).toString()) ?? 0,
      stage: (json['stage'] ?? 'deposit').toString(),
      status: (json['status'] ?? 'pending_deposit').toString(),
      qrCode: json['qrCode']?.toString(),
      checkoutUrl: json['checkoutUrl']?.toString(),
      isDemo: json['isDemo'] == true,
    );
  }
}

class StaffAvailabilityModel {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final bool isBusy;
  final int? assignedOrderCode;
  final String? assignedEventTime;

  StaffAvailabilityModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.isBusy,
    this.assignedOrderCode,
    this.assignedEventTime,
  });

  factory StaffAvailabilityModel.fromJson(Map<String, dynamic> json) {
    return StaffAvailabilityModel(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: json['phone']?.toString(),
      isBusy: json['is_busy'] == true,
      assignedOrderCode: int.tryParse((json['assigned_order_code'] ?? '').toString()),
      assignedEventTime: json['assigned_event_time']?.toString(),
    );
  }
}

class RevenueBucket {
  final String label;
  final double deposit;
  final double completed;
  final double total;

  RevenueBucket({
    required this.label,
    required this.deposit,
    required this.completed,
    required this.total,
  });

  factory RevenueBucket.fromJson(Map<String, dynamic> json) {
    return RevenueBucket(
      label: (json['month'] ?? '').toString(),
      deposit: double.tryParse((json['deposit'] ?? 0).toString()) ?? 0,
      completed: double.tryParse((json['completed'] ?? 0).toString()) ?? 0,
      total: double.tryParse((json['revenue'] ?? 0).toString()) ?? 0,
    );
  }
}

class RevenueStats {
  final double totalRevenue;
  final double depositRevenue;
  final double completedRevenue;
  final int totalOrders;
  final int pendingCount;
  final int unassignedCount;
  final int pendingRefundCount;
  final int upcomingCount;
  final int totalCustomers;
  final int paidCount;
  final List<RevenueBucket> monthlyRevenue;
  final List<({String name, int count})> topPackages;

  RevenueStats({
    required this.totalRevenue,
    required this.depositRevenue,
    required this.completedRevenue,
    required this.totalOrders,
    required this.pendingCount,
    required this.unassignedCount,
    required this.pendingRefundCount,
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
      depositRevenue: double.tryParse((json['depositRevenue'] ?? 0).toString()) ?? 0,
      completedRevenue: double.tryParse((json['completedRevenue'] ?? 0).toString()) ?? 0,
      totalOrders: int.tryParse((json['totalOrders'] ?? 0).toString()) ?? 0,
      pendingCount: int.tryParse((json['pendingCount'] ?? 0).toString()) ?? 0,
      unassignedCount: int.tryParse((json['unassignedCount'] ?? 0).toString()) ?? 0,
      pendingRefundCount: int.tryParse((json['pendingRefundCount'] ?? 0).toString()) ?? 0,
      upcomingCount: int.tryParse((json['upcomingCount'] ?? 0).toString()) ?? 0,
      totalCustomers: int.tryParse((json['totalCustomers'] ?? 0).toString()) ?? 0,
      paidCount: int.tryParse((json['paidCount'] ?? 0).toString()) ?? 0,
      monthlyRevenue: rawMonthly
          .map((e) => RevenueBucket.fromJson(e as Map<String, dynamic>))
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

  Future<OrderModel> createOrder({
    String? packageId,
    required String eventDate,
    required String eventTime,
    required String eventLocation,
    required int guestCount,
    String paymentType = 'deposit_30',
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

  Future<QrPaymentResult> createFinalPaymentQr(String orderId) async {
    final res = await _dio.post('${ApiConfig.orders}/$orderId/final-payment');
    return QrPaymentResult.fromJson(res.data as Map<String, dynamic>);
  }

  Future<OrderModel> confirmFinalPayment(String orderId) async {
    final res = await _dio.post(
      '${ApiConfig.orders}/$orderId/final-payment',
      data: {'confirm': true},
    );
    return OrderModel.fromJson(res.data['order'] as Map<String, dynamic>);
  }

  Future<String> cancelOrder(String orderId, {String? reason}) async {
    final res = await _dio.post(
      '${ApiConfig.orders}/$orderId/cancel',
      data: {if (reason != null && reason.isNotEmpty) 'reason': reason},
    );
    return (res.data['message'] ?? 'Đã xử lý yêu cầu hủy đơn.').toString();
  }

  Future<List<OrderChecklistItem>> getOrderChecklist(String orderId) async {
    final res = await _dio.get('${ApiConfig.orders}/$orderId/checklist');
    final raw = res.data['checklist'] as List<dynamic>? ?? [];
    return raw
        .map((e) => OrderChecklistItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<OrderNoteModel>> getOrderNotes(String orderId) async {
    final res = await _dio.get('${ApiConfig.orders}/$orderId/notes');
    final raw = res.data['notes'] as List<dynamic>? ?? [];
    return raw
        .map((e) => OrderNoteModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<OrderNoteModel> addOrderNote(String orderId, String message) async {
    final res = await _dio.post(
      '${ApiConfig.orders}/$orderId/notes',
      data: {'message': message},
    );
    return OrderNoteModel.fromJson(res.data['note'] as Map<String, dynamic>);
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

  Future<({OrderModel order, List<OrderChecklistItem> checklist, String message})>
      updateChecklistStep(
    String orderId, {
    required int stepNumber,
    required bool isDone,
    String? proofImagePath,
  }) async {
    final formData = FormData.fromMap({
      'step_number': stepNumber,
      'is_done': isDone,
      if (proofImagePath != null && proofImagePath.isNotEmpty)
        'proof': await MultipartFile.fromFile(proofImagePath),
    });
    final res = await _dio.patch(
      '${ApiConfig.staffChecklistBase}/$orderId/checklist',
      data: formData,
    );
    final rawChecklist = res.data['checklist'] as List<dynamic>? ?? [];
    return (
      order: OrderModel.fromJson(res.data['order'] as Map<String, dynamic>),
      checklist: rawChecklist
          .map((e) => OrderChecklistItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      message: (res.data['message'] ?? 'Đã cập nhật checklist.').toString(),
    );
  }

  // Admin APIs
  Future<List<OrderModel>> getAllOrdersAdmin() async {
    final res = await _dio.get(ApiConfig.allOrders);
    final raw = res.data['orders'] as List<dynamic>? ?? [];
    return raw.map((e) => OrderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<StaffAvailabilityModel>> getStaffAvailabilityAdmin(String date) async {
    final res = await _dio.get(
      ApiConfig.adminStaffAvailability,
      queryParameters: {'date': date},
    );
    final raw = res.data['staff'] as List<dynamic>? ?? [];
    return raw
        .map((e) => StaffAvailabilityModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> updateOrderStatusAdmin(String orderId, String status) async {
    await _dio.patch('${ApiConfig.orders}/$orderId/status', data: {'status': status});
  }

  Future<void> reviewRefundAdmin(String orderId, String action) async {
    await _dio.patch('${ApiConfig.orders}/$orderId/refund', data: {'action': action});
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

  Future<QrPaymentResult> createQrPayment(String orderId) async {
    final res = await _dio.post(ApiConfig.createQr, data: {'orderId': orderId});
    return QrPaymentResult.fromJson(res.data as Map<String, dynamic>);
  }

  Future<String> getPaymentStatus(String orderId) async {
    final res = await _dio.get('${ApiConfig.paymentStatus}/$orderId');
    return (res.data['status'] ?? 'pending_deposit').toString();
  }

  Future<String> demoConfirmPayment(String orderId) async {
    final res = await _dio.post('/payments/demo-confirm/$orderId');
    return (res.data['status'] ?? '').toString();
  }
}
