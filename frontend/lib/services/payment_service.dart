import '../config/api_config.dart';
import '../models/order_model.dart';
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
  final int paidCount;
  final List<({String month, double revenue})> monthlyRevenue;

  RevenueStats({
    required this.totalRevenue,
    required this.totalOrders,
    required this.pendingCount,
    required this.paidCount,
    required this.monthlyRevenue,
  });

  factory RevenueStats.fromJson(Map<String, dynamic> json) {
    final rawMonthly = json['monthlyRevenue'] as List<dynamic>? ?? [];
    return RevenueStats(
      totalRevenue: double.tryParse((json['totalRevenue'] ?? 0).toString()) ?? 0,
      totalOrders: int.tryParse((json['totalOrders'] ?? 0).toString()) ?? 0,
      pendingCount: int.tryParse((json['pendingCount'] ?? 0).toString()) ?? 0,
      paidCount: int.tryParse((json['paidCount'] ?? 0).toString()) ?? 0,
      monthlyRevenue: rawMonthly
          .map((e) => (
                month: (e['month'] ?? '').toString(),
                revenue: double.tryParse((e['revenue'] ?? 0).toString()) ?? 0,
              ))
          .toList(),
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
    String paymentType = 'full_100',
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

  Future<List<OrderModel>> getAllOrdersAdmin() async {
    final res = await _dio.get(ApiConfig.allOrders);
    final raw = res.data['orders'] as List<dynamic>? ?? [];
    return raw.map((e) => OrderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> updateOrderStatusAdmin(String orderId, String status) async {
    await _dio.patch('${ApiConfig.orders}/$orderId/status', data: {'status': status});
  }

  Future<RevenueStats> getRevenueStatsAdmin() async {
    final res = await _dio.get(ApiConfig.revenueStats);
    return RevenueStats.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> createPackageAdmin({
    required String name,
    required String category,
    required String description,
    required double basePrice,
  }) async {
    await _dio.post(ApiConfig.packages, data: {
      'name': name,
      'category': category,
      'description': description,
      'base_price': basePrice,
    });
  }

  Future<void> deletePackageAdmin(String packageId) async {
    await _dio.delete('${ApiConfig.packages}/$packageId');
  }

  Future<QrPaymentResult> createQrPayment(String orderId) async {
    final res = await _dio.post(ApiConfig.createQr, data: {'orderId': orderId});
    return QrPaymentResult.fromJson(res.data as Map<String, dynamic>);
  }

  Future<String> getPaymentStatus(String orderId) async {
    final res = await _dio.get('${ApiConfig.paymentStatus}/$orderId');
    return (res.data['status'] ?? 'pending').toString();
  }
}
