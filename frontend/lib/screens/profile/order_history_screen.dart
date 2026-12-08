import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/status_badge.dart';
import '../auth/login_screen.dart';
import '../checkout/qr_payment_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  final VoidCallback? onExplorePackages;

  const OrderHistoryScreen({super.key, this.onExplorePackages});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final PaymentService _paymentService = PaymentService();
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _error;

  static const List<String> _progressLabels = [
    'Đã cọc / Tiếp nhận đơn',
    'Khảo sát địa điểm',
    'Vận chuyển thiết bị',
    'Setup hoàn tất',
    'Test âm thanh & ánh sáng',
    'Hoàn tất sự kiện',
  ];

  @override
  void initState() {
    super.initState();
    if (context.read<AuthProvider>().isAuthenticated) {
      _loadOrders();
    } else {
      _isLoading = false;
    }
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await _paymentService.getMyOrders();
      if (mounted) setState(() => _orders = list);
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.extractErrorMessage(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showReviewDialog(OrderModel order) async {
    int selectedStars = 5;
    final commentCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Đánh giá đơn #${order.orderCode}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  return IconButton(
                    icon: Icon(
                      i < selectedStars ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 32,
                    ),
                    onPressed: () => setDialogState(() => selectedStars = i + 1),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Chia sẻ cảm nhận của bạn về dịch vụ...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                await _paymentService.submitReview(
                  order.id,
                  selectedStars,
                  commentCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadOrders();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Cảm ơn bạn đã gửi đánh giá!')),
                  );
                }
              },
              child: const Text('Gửi đánh giá'),
            ),
          ],
        ),
      ),
    );
  }

  void _showOrderDetailSheet(OrderModel order) {
    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Chi tiết đơn #${order.orderCode}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text('${order.packageName ?? 'Đơn dịch vụ tùy chỉnh'} • ${order.guestCount} khách'),
            Text('Thời gian: ${order.eventDate} lúc ${order.eventTime}'),
            Text('Địa điểm: ${order.eventLocation}'),
            if (order.staffName != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Điều phối viên phụ trách: ${order.staffName} (${order.staffPhone ?? 'Đang cập nhật'})',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.indigo),
                ),
              ),
            const Divider(height: 24),
            const Text(
              'Tiến độ thực hiện sự kiện',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...List.generate(_progressLabels.length, (i) {
              final done = order.progressStep >= i && order.status != 'pending' && order.status != 'cancelled';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: done ? Colors.green : Colors.grey,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _progressLabels[i],
                      style: TextStyle(
                        fontWeight: done ? FontWeight.w600 : FontWeight.normal,
                        color: done ? null : Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (order.proofImages.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Ảnh nghiệm thu hiện trường',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: order.proofImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(order.proofImages[idx], width: 100, height: 100, fit: BoxFit.cover),
                  ),
                ),
              ),
            ],
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Số tiền thanh toán:', style: TextStyle(fontSize: 15)),
                Text(
                  fmt.format(order.paidAmount),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            if (order.status == 'completed' && !order.hasReview) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _showReviewDialog(order);
                },
                icon: const Icon(Icons.star),
                label: const Text('Đánh giá sao dịch vụ'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = context.watch<AuthProvider>().isAuthenticated;
    if (!isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lịch sử đơn hàng')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 72, color: Colors.indigo.shade300),
                const SizedBox(height: 16),
                const Text(
                  'Đăng nhập để xem đơn hàng của bạn',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Theo dõi tiến độ chuẩn bị sự kiện và thanh toán VietQR.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  icon: const Icon(Icons.login),
                  label: const Text('Đăng nhập ngay'),
                  onPressed: () async {
                    final ok = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen(popOnSuccess: true)),
                    );
                    if (ok == true && mounted) _loadOrders();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pendingOrders = _orders.where((o) => o.status == 'pending').toList();
    final confirmedOrders = _orders
        .where((o) => ['paid', 'confirmed', 'in_progress'].contains(o.status))
        .toList();
    final completedOrders = _orders.where((o) => o.status == 'completed').toList();
    final cancelledOrders = _orders.where((o) => o.status == 'cancelled').toList();

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lịch sử đơn hàng'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Chờ thanh toán'),
              Tab(text: 'Đã xác nhận'),
              Tab(text: 'Hoàn thành'),
              Tab(text: 'Đã hủy'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      _buildOrderList(pendingOrders, 'Chưa có đơn chờ thanh toán.'),
                      _buildOrderList(confirmedOrders, 'Chưa có đơn đang xác nhận / thực hiện.'),
                      _buildOrderList(completedOrders, 'Chưa có sự kiện nào hoàn thành.'),
                      _buildOrderList(cancelledOrders, 'Không có đơn hàng đã hủy.'),
                    ],
                  ),
      ),
    );
  }

  Widget _buildOrderList(List<OrderModel> list, String emptyText) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: list.isEmpty
          ? ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
                  child: Column(
                    children: [
                      Icon(Icons.event_busy_outlined, size: 72, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        emptyText,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 16),
                      if (widget.onExplorePackages != null)
                        FilledButton.icon(
                          onPressed: widget.onExplorePackages,
                          icon: const Icon(Icons.explore_outlined),
                          label: const Text('Khám phá gói sự kiện'),
                        ),
                    ],
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              itemBuilder: (_, index) {
                final order = list[index];
                final isPending = order.status == 'pending';
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showOrderDetailSheet(order),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Đơn #${order.orderCode}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              StatusBadge(status: order.status),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(order.packageName ?? 'Đơn dịch vụ tùy chỉnh'),
                          Text(
                            'Ngày: ${order.eventDate} (${order.eventTime}) • ${order.eventLocation}',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          if (['paid', 'confirmed', 'in_progress'].contains(order.status)) ...[
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Tiến độ: ${order.progressStep}/5 bước — ${_progressLabels[order.progressStep.clamp(0, 5)]}',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF7C3AED)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (order.progressStep / 5).clamp(0.08, 1.0),
                                minHeight: 6,
                                backgroundColor: const Color(0xFFEDE9FE),
                                color: const Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    currencyFormat.format(order.paidAmount),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                  if (order.paymentType == 'deposit_30')
                                    Text(
                                      'Cọc 30% / Tổng ${currencyFormat.format(order.totalAmount)}',
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                    ),
                                ],
                              ),
                              if (isPending)
                                TextButton.icon(
                                  icon: const Icon(Icons.qr_code_2),
                                  label: const Text('Thanh toán'),
                                  onPressed: () async {
                                    final qr =
                                        await _paymentService.createQrPayment(order.id);
                                    if (!context.mounted) return;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => QrPaymentScreen(payment: qr),
                                      ),
                                    );
                                  },
                                )
                              else if (order.status == 'completed' && !order.hasReview)
                                TextButton.icon(
                                  icon: const Icon(Icons.star_outline, color: Colors.amber),
                                  label: const Text('Đánh giá'),
                                  onPressed: () => _showReviewDialog(order),
                                )
                              else
                                const Text('Xem tiến độ →', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
