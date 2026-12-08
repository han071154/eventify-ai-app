import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/order_model.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../checkout/qr_payment_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final PaymentService _paymentService = PaymentService();
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadOrders();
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

  @override
  Widget build(BuildContext context) {
    final pendingOrders = _orders.where((o) => o.status == 'pending').toList();
    final confirmedOrders = _orders
        .where((o) => o.status == 'paid' || o.status == 'completed')
        .toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lịch sử đơn hàng'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Chờ thanh toán'),
              Tab(text: 'Đã xác nhận'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      _buildOrderList(pendingOrders, 'Không có đơn chờ thanh toán.'),
                      _buildOrderList(confirmedOrders, 'Chưa có đơn hàng đã xác nhận.'),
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
                  padding: const EdgeInsets.all(48),
                  child: Center(child: Text(emptyText)),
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
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isPending ? Colors.orange : Colors.green)
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isPending ? 'Chờ thanh toán' : 'Đã xác nhận',
                                style: TextStyle(
                                  color: isPending ? Colors.orange : Colors.green,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(order.packageName ?? 'Đơn dịch vụ tùy chỉnh'),
                        Text(
                          'Ngày: ${order.eventDate} (${order.eventTime}) • ${order.eventLocation}',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                        ),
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
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
