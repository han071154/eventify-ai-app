import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/order_model.dart';
import '../../providers/package_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final PaymentService _paymentService = PaymentService();
  RevenueStats? _stats;
  List<OrderModel> _allOrders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _paymentService.getRevenueStatsAdmin(),
        _paymentService.getAllOrdersAdmin(),
      ]);
      if (mounted) {
        setState(() {
          _stats = results[0] as RevenueStats;
          _allOrders = results[1] as List<OrderModel>;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showCreatePackageDialog() async {
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Sinh nhật');
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm gói sự kiện mới'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên gói')),
              const SizedBox(height: 8),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Danh mục')),
              const SizedBox(height: 8),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Giá gốc (VNĐ)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Mô tả'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
            onPressed: () async {
              await _paymentService.createPackageAdmin(
                name: nameCtrl.text.trim(),
                category: catCtrl.text.trim(),
                description: descCtrl.text.trim(),
                basePrice: double.tryParse(priceCtrl.text.trim()) ?? 0,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) context.read<PackageProvider>().fetchPackages();
            },
            child: const Text('Tạo gói'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quản lý hệ thống'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Doanh thu'),
              Tab(text: 'Duyệt đơn'),
              Tab(text: 'Gói sự kiện'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildRevenueTab(),
                  _buildOrdersTab(),
                  _buildPackagesTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildRevenueTab() {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final stats = _stats;
    if (stats == null) return const Center(child: Text('Không có dữ liệu thống kê.'));

    final maxRev = stats.monthlyRevenue.fold<double>(
      1,
      (max, e) => e.revenue > max ? e.revenue : max,
    );

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.monetization_on, color: Colors.green, size: 36),
              title: const Text('Tổng doanh thu đã thu'),
              subtitle: Text(
                currencyFormat.format(stats.totalRevenue),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Text('${stats.totalOrders}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const Text('Tổng đơn hàng'),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Text('${stats.pendingCount}',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold, color: Colors.orange)),
                        const Text('Chờ thanh toán'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Biểu đồ doanh thu theo tháng',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (stats.monthlyRevenue.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Chưa có giao dịch đã thanh toán.')),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 180,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: stats.monthlyRevenue.map((entry) {
                      final ratio = (entry.revenue / maxRev).clamp(0.1, 1.0);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${(entry.revenue / 1000000).toStringAsFixed(1)}M',
                            style: const TextStyle(fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 32,
                            height: 120 * ratio,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(entry.month, style: const TextStyle(fontSize: 11)),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab() {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _allOrders.length,
        itemBuilder: (_, index) {
          final order = _allOrders[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              title: Text('Đơn #${order.orderCode} • ${order.customerName ?? 'Khách'}'),
              subtitle: Text(
                '${currencyFormat.format(order.paidAmount)} • Trạng thái: ${order.status}',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (newStatus) async {
                  await _paymentService.updateOrderStatusAdmin(order.id, newStatus);
                  await _loadData();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'paid', child: Text('Xác nhận đã thanh toán')),
                  PopupMenuItem(value: 'completed', child: Text('Đánh dấu hoàn thành')),
                  PopupMenuItem(value: 'cancelled', child: Text('Hủy đơn')),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPackagesTab() {
    final pkgProvider = context.watch<PackageProvider>();
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreatePackageDialog,
        child: const Icon(Icons.add),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: pkgProvider.packages.length,
        itemBuilder: (_, index) {
          final pkg = pkgProvider.packages[index];
          return Card(
            child: ListTile(
              title: Text(pkg.name),
              subtitle: Text('${pkg.category} • ${currencyFormat.format(pkg.basePrice)}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () async {
                  await _paymentService.deletePackageAdmin(pkg.id);
                  if (mounted) pkgProvider.fetchPackages();
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
