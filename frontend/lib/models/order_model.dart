class OrderItemModel {
  final String id;
  final String? itemId;
  final String itemName;
  final int quantity;
  final double unitPrice;

  OrderItemModel({
    required this.id,
    this.itemId,
    required this.itemName,
    required this.quantity,
    required this.unitPrice,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: (json['id'] ?? '').toString(),
      itemId: json['item_id']?.toString(),
      itemName: (json['item_name'] ?? '').toString(),
      quantity: int.tryParse((json['quantity'] ?? 1).toString()) ?? 1,
      unitPrice: double.tryParse((json['unit_price'] ?? 0).toString()) ?? 0,
    );
  }
}

class OrderModel {
  final String id;
  final int orderCode;
  final String? packageId;
  final String? packageName;
  final String? customerName;
  final String? customerEmail;
  final String? customerPhone;
  final String? staffId;
  final String? staffName;
  final String? staffPhone;
  final String eventDate;
  final String eventTime;
  final String eventLocation;
  final int guestCount;
  final String? notes;
  final String? voucherCode;
  final double discountAmount;
  final double totalAmount;
  final String paymentType;
  final double paidAmount;
  final String status;
  final int progressStep;
  final List<String> proofImages;
  final bool hasReview;
  final String? qrCode;
  final String? checkoutUrl;
  final DateTime? createdAt;
  final List<OrderItemModel> items;

  OrderModel({
    required this.id,
    required this.orderCode,
    this.packageId,
    this.packageName,
    this.customerName,
    this.customerEmail,
    this.customerPhone,
    this.staffId,
    this.staffName,
    this.staffPhone,
    required this.eventDate,
    this.eventTime = '18:00',
    required this.eventLocation,
    required this.guestCount,
    this.notes,
    this.voucherCode,
    this.discountAmount = 0,
    required this.totalAmount,
    this.paymentType = 'full_100',
    required this.paidAmount,
    required this.status,
    this.progressStep = 0,
    this.proofImages = const [],
    this.hasReview = false,
    this.qrCode,
    this.checkoutUrl,
    this.createdAt,
    this.items = const [],
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final pkg = json['event_packages'] as Map<String, dynamic>?;
    final customer = (json['customer'] ?? json['users']) as Map<String, dynamic>?;
    final staff = json['staff'] as Map<String, dynamic>?;
    final rawItems = json['order_items'] as List<dynamic>? ?? [];
    final rawProofs = json['proof_images'] as List<dynamic>? ?? [];
    final rawReviews = json['reviews'] as List<dynamic>? ?? [];
    final total = double.tryParse((json['total_amount'] ?? 0).toString()) ?? 0;

    return OrderModel(
      id: (json['id'] ?? '').toString(),
      orderCode: int.tryParse((json['order_code'] ?? 0).toString()) ?? 0,
      packageId: json['package_id']?.toString(),
      packageName: pkg?['name']?.toString(),
      customerName: customer?['full_name']?.toString(),
      customerEmail: customer?['email']?.toString(),
      customerPhone: customer?['phone']?.toString(),
      staffId: json['staff_id']?.toString(),
      staffName: staff?['full_name']?.toString(),
      staffPhone: staff?['phone']?.toString(),
      eventDate: (json['event_date'] ?? '').toString(),
      eventTime: (json['event_time'] ?? '18:00').toString(),
      eventLocation: (json['event_location'] ?? '').toString(),
      guestCount: int.tryParse((json['guest_count'] ?? 50).toString()) ?? 50,
      notes: json['notes']?.toString(),
      voucherCode: json['voucher_code']?.toString(),
      discountAmount: double.tryParse((json['discount_amount'] ?? 0).toString()) ?? 0,
      totalAmount: total,
      paymentType: (json['payment_type'] ?? 'full_100').toString(),
      paidAmount: double.tryParse((json['paid_amount'] ?? total).toString()) ?? total,
      status: (json['status'] ?? 'pending').toString(),
      progressStep: int.tryParse((json['progress_step'] ?? 0).toString()) ?? 0,
      proofImages: rawProofs.map((e) => e.toString()).toList(),
      hasReview: rawReviews.isNotEmpty,
      qrCode: json['qr_code']?.toString(),
      checkoutUrl: json['checkout_url']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      items: rawItems
          .map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
