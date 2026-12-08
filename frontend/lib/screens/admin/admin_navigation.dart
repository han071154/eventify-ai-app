import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../models/event_package_model.dart';
import '../../models/order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/package_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/status_badge.dart';

class AdminNavigation extends StatefulWidget {
  const AdminNavigation({super.key});

  @override
  State<AdminNavigation> createState() => _AdminNavigationState();
}

class _AdminNavigationState extends State<AdminNavigation> {
  int _currentIndex = 0;
  int _initialOrderTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pkgProvider = context.read<PackageProvider>();
      pkgProvider.fetchPackages();
      pkgProvider.fetchServiceItems();
    });
  }

  void _jumpToOrdersTab(int orderTabIndex) {
    setState(() {
      _initialOrderTab = orderTabIndex;
      _currentIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthProvider>().isDarkMode;
    final pages = [
      _AdminDashboardTab(onJumpToOrders: _jumpToOrdersTab),
      _AdminOrdersTab(key: ValueKey(_initialOrderTab), initialTabIndex: _initialOrderTab),
      const _AdminServicesTab(),
      const _AdminSystemTab(),
    ];

    final content = Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Tổng quan'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Đơn hàng'),
          NavigationDestination(icon: Icon(Icons.design_services_outlined), label: 'Dịch vụ'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Hệ thống'),
        ],
      ),
    );

    if (isDark) return content;
    return Theme(data: AppTheme.adminLightTheme, child: content);
  }
}

class _AdminDashboardTab extends StatefulWidget {
  final void Function(int orderTabIndex) onJumpToOrders;

  const _AdminDashboardTab({required this.onJumpToOrders});

  @override
  State<_AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<_AdminDashboardTab> {
  RevenueStats? _stats;
  int _unassignedCount = 0;
  String _range = 'month';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    try {
      final service = PaymentService();
      final results = await Future.wait([
        service.getRevenueStatsAdmin(range: _range),
        service.getAllOrdersAdmin(),
      ]);
      if (mounted) {
        final allOrders = results[1] as List<OrderModel>;
        final unassigned = allOrders
            .where((o) =>
                (o.status == 'paid' || o.status == 'confirmed') &&
                (o.staffId == null || o.staffId!.isEmpty))
            .length;
        setState(() {
          _stats = results[0] as RevenueStats;
          _unassignedCount = unassigned;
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

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final stats = _stats;

    return Scaffold(
      appBar: AppBar(title: const Text('Eventify Command Center')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadStats,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: AppTheme.adminGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.adminNavy.withValues(alpha: 0.25),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tổng doanh thu đã thu',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          fmt.format(stats?.totalRevenue ?? 0),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 14),
                        SegmentedButton<String>(
                          style: ButtonStyle(
                            backgroundColor: WidgetStateProperty.resolveWith((states) {
                              if (states.contains(WidgetState.selected)) return AppTheme.adminBlue;
                              return Colors.white12;
                            }),
                            foregroundColor: WidgetStateProperty.all(Colors.white),
                          ),
                          segments: const [
                            ButtonSegment(value: 'week', label: Text('Tuần')),
                            ButtonSegment(value: 'month', label: Text('Tháng')),
                            ButtonSegment(value: 'year', label: Text('Năm')),
                          ],
                          selected: {_range},
                          onSelectionChanged: (s) {
                            setState(() => _range = s.first);
                            _loadStats();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (stats != null) ...[
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 2.2,
                      children: [
                        _horizontalKpiCard('Đơn chờ duyệt', '${stats.pendingCount}',
                            Icons.hourglass_top, Colors.orange),
                        _horizontalKpiCard('Sự kiện sắp tới', '${stats.upcomingCount}',
                            Icons.event_available, AppTheme.adminBlue),
                        _horizontalKpiCard('Tổng đơn hàng', '${stats.totalOrders}',
                            Icons.receipt_long, Colors.teal),
                        _horizontalKpiCard('Khách hàng', '${stats.totalCustomers}',
                            Icons.people, Colors.indigo),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Cần xử lý ngay',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            color: const Color(0xFFFEF3C7),
                            child: ListTile(
                              dense: true,
                              title: Text('${stats.pendingCount} đơn',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, color: Color(0xFFD97706))),
                              subtitle: const Text('Chờ duyệt cọc',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF92400E))),
                              trailing: const Icon(Icons.arrow_forward_ios,
                                  size: 14, color: Color(0xFFD97706)),
                              onTap: () => widget.onJumpToOrders(0),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Card(
                            color: const Color(0xFFDBEAFE),
                            child: ListTile(
                              dense: true,
                              title: Text('$_unassignedCount đơn',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                              subtitle: const Text('Chưa phân công',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF))),
                              trailing: const Icon(Icons.arrow_forward_ios,
                                  size: 14, color: Color(0xFF2563EB)),
                              onTap: () => widget.onJumpToOrders(1),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Biểu đồ doanh thu theo tháng',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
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
                            height: 185,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: stats.monthlyRevenue.map((entry) {
                                final maxRev = stats.monthlyRevenue.fold<double>(
                                    1, (m, e) => e.revenue > m ? e.revenue : m);
                                final ratio = (entry.revenue / maxRev).clamp(0.12, 1.0);
                                return Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text('${(entry.revenue / 1000000).toStringAsFixed(1)}M',
                                        style: const TextStyle(
                                            fontSize: 11, fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 4),
                                    Container(
                                      width: 30,
                                      height: 120 * ratio,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [AppTheme.adminBlue, AppTheme.adminNavy],
                                        ),
                                        borderRadius: BorderRadius.circular(8),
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
                    if (stats.topPackages.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Top gói được đặt nhiều nhất',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...List.generate(stats.topPackages.length, (i) {
                        final p = stats.topPackages[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.amber.shade100,
                              child: Text('#${i + 1}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
                            ),
                            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            trailing: Text('${p.count} đơn',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        );
                      }),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _horizontalKpiCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminOrdersTab extends StatefulWidget {
  final int initialTabIndex;

  const _AdminOrdersTab({super.key, this.initialTabIndex = 0});

  @override
  State<_AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<_AdminOrdersTab> {
  final PaymentService _service = PaymentService();
  List<OrderModel> _orders = [];
  List<UserModel> _staffList = [];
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
        _service.getAllOrdersAdmin(),
        _service.getUsersAdmin(role: 'staff'),
      ]);
      if (mounted) {
        setState(() {
          _orders = results[0] as List<OrderModel>;
          _staffList = results[1] as List<UserModel>;
        });
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showAssignStaffSheet(OrderModel order) async {
    final busyStaffIds = _orders
        .where((o) =>
            o.eventDate == order.eventDate &&
            o.status != 'cancelled' &&
            o.staffId != null)
        .map((o) => o.staffId!)
        .toSet();

    await showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Phân công Staff (#${order.orderCode} • ${order.eventDate})',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (_staffList.isEmpty)
            const Text('Chưa có tài khoản Staff nào. Hãy tạo trong tab Hệ thống.')
          else
            ..._staffList.map((staff) {
              final isBusy = busyStaffIds.contains(staff.id);
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        isBusy ? Colors.orange.shade100 : Colors.green.shade100,
                    child: Icon(
                      Icons.person,
                      color: isBusy ? Colors.orange : Colors.green,
                    ),
                  ),
                  title: Text(staff.fullName),
                  subtitle: Text(isBusy ? 'Đang có lịch ngày ${order.eventDate}' : 'Đang rảnh'),
                  trailing: FilledButton(
                    onPressed: () async {
                      await _service.assignStaffAdmin(order.id, staff.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadData();
                    },
                    child: const Text('Chọn'),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = _orders.where((o) => o.status == 'pending').toList();
    final paid = _orders.where((o) => o.status == 'paid' || o.status == 'confirmed').toList();
    final inProgress = _orders.where((o) => o.status == 'in_progress').toList();
    final completed = _orders.where((o) => o.status == 'completed').toList();

    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quản lý Đơn hàng'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Chờ thanh toán'),
              Tab(text: 'Đã cọc'),
              Tab(text: 'Đang thực hiện'),
              Tab(text: 'Hoàn thành'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildOrderList(pending),
                  _buildOrderList(paid),
                  _buildOrderList(inProgress),
                  _buildOrderList(completed),
                ],
              ),
      ),
    );
  }

  Widget _buildOrderList(List<OrderModel> list) {
    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    return RefreshIndicator(
      onRefresh: _loadData,
      child: list.isEmpty
          ? ListView(
              children: const [
                Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: Text('Không có đơn hàng nào.')),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              itemBuilder: (_, idx) {
                final o = list[idx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Đơn #${o.orderCode}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            StatusBadge(status: o.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${o.customerName ?? 'Khách'} • ${o.packageName ?? 'Tùy chỉnh'} (${fmt.format(o.paidAmount)})',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Ngày: ${o.eventDate} • NV: ${o.staffName ?? 'Chưa phân công'}',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (o.status == 'pending')
                              FilledButton.tonal(
                                onPressed: () async {
                                  await _service.updateOrderStatusAdmin(o.id, 'paid');
                                  _loadData();
                                },
                                child: const Text('Xác nhận đã cọc'),
                              ),
                            if ((o.status == 'paid' || o.status == 'confirmed') &&
                                (o.staffId == null || o.staffId!.isEmpty))
                              FilledButton(
                                onPressed: () => _showAssignStaffSheet(o),
                                child: const Text('Phân công Staff'),
                              )
                            else if (o.status != 'cancelled' && o.status != 'completed')
                              OutlinedButton(
                                onPressed: () => _showAssignStaffSheet(o),
                                child: const Text('Đổi Staff'),
                              ),
                            if (o.status != 'cancelled' && o.status != 'completed')
                              TextButton(
                                onPressed: () async {
                                  await _service.updateOrderStatusAdmin(o.id, 'cancelled');
                                  _loadData();
                                },
                                child: const Text('Hủy', style: TextStyle(color: Colors.red)),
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

class _AdminServicesTab extends StatelessWidget {
  const _AdminServicesTab();

  Future<void> _showPackageDialog(BuildContext context, {EventPackageModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'Sinh nhật');
    final priceCtrl = TextEditingController(
        text: existing != null ? existing.basePrice.toInt().toString() : '');
    final guestCtrl = TextEditingController(text: existing?.guestRange ?? '50–150 khách');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Thêm gói sự kiện' : 'Sửa gói sự kiện'),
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
              TextField(controller: guestCtrl, decoration: const InputDecoration(labelText: 'Quy mô khách')),
              const SizedBox(height: 8),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Mô tả')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
            onPressed: () async {
              final basePrice = double.tryParse(priceCtrl.text.trim()) ?? 0;
              if (existing == null) {
                await PaymentService().createPackageAdmin(
                  name: nameCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  basePrice: basePrice,
                  guestRange: guestCtrl.text.trim(),
                );
              } else {
                await PaymentService().updatePackageAdmin(
                  existing.id,
                  name: nameCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  basePrice: basePrice,
                  guestRange: guestCtrl.text.trim(),
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) context.read<PackageProvider>().fetchPackages();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateItemDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Âm thanh');
    final priceCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'gói');
    final descCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm hạng mục lẻ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên dịch vụ')),
              const SizedBox(height: 8),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Danh mục')),
              const SizedBox(height: 8),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Đơn giá (VNĐ)'),
              ),
              const SizedBox(height: 8),
              TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Đơn vị')),
              const SizedBox(height: 8),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Mô tả')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
            onPressed: () async {
              await PaymentService().createServiceItemAdmin(
                name: nameCtrl.text.trim(),
                category: catCtrl.text.trim(),
                description: descCtrl.text.trim(),
                unitPrice: double.tryParse(priceCtrl.text.trim()) ?? 0,
                unit: unitCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) context.read<PackageProvider>().fetchServiceItems();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pkgProvider = context.watch<PackageProvider>();
    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return DefaultTabController(
      length: 2,
      child: Builder(
        builder: (tabContext) => Scaffold(
          appBar: AppBar(
            title: const Text('Quản lý Dịch vụ'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Gói sự kiện'),
                Tab(text: 'Hạng mục lẻ'),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              final tabIdx = DefaultTabController.of(tabContext).index;
              if (tabIdx == 0) {
                _showPackageDialog(context);
              } else {
                _showCreateItemDialog(context);
              }
            },
            child: const Icon(Icons.add),
          ),
          body: TabBarView(
            children: [
              ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: pkgProvider.packages.length,
                itemBuilder: (_, idx) {
                  final p = pkgProvider.packages[idx];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: (p.imageUrl != null && p.imageUrl!.isNotEmpty)
                              ? CachedNetworkImage(
                                  imageUrl: p.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      const Icon(Icons.celebration),
                                )
                              : Container(
                                  color: Colors.blue.shade50,
                                  child: const Icon(Icons.celebration, color: AppTheme.adminBlue),
                                ),
                        ),
                      ),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${p.category} • ${fmt.format(p.basePrice)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: AppTheme.adminBlue),
                            onPressed: () => _showPackageDialog(context, existing: p),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () async {
                              await PaymentService().deletePackageAdmin(p.id);
                              pkgProvider.fetchPackages();
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: pkgProvider.serviceItems.length,
                itemBuilder: (_, idx) {
                  final item = pkgProvider.serviceItems[idx];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.blue.shade50,
                        child: const Icon(Icons.speaker_group, color: AppTheme.adminBlue),
                      ),
                      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${item.category} • ${fmt.format(item.unitPrice)}/${item.unit}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () async {
                          await PaymentService().deleteServiceItemAdmin(item.id);
                          pkgProvider.fetchServiceItems();
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminSystemTab extends StatelessWidget {
  const _AdminSystemTab();

  Future<void> _showUsersSheet(BuildContext context) async {
    final service = PaymentService();
    final users = await service.getUsersAdmin();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Quản lý Tài khoản',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                FilledButton.icon(
                  icon: const Icon(Icons.person_add, size: 18),
                  label: const Text('Tạo Staff'),
                  onPressed: () async {
                    final nameCtrl = TextEditingController();
                    final emailCtrl = TextEditingController();
                    final passCtrl = TextEditingController();
                    await showDialog(
                      context: ctx,
                      builder: (dCtx) => AlertDialog(
                        title: const Text('Tạo tài khoản Nhân viên'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Họ tên')),
                            const SizedBox(height: 8),
                            TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                            const SizedBox(height: 8),
                            TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Mật khẩu')),
                          ],
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Hủy')),
                          FilledButton(
                            onPressed: () async {
                              await service.createStaffAdmin(
                                fullName: nameCtrl.text.trim(),
                                email: emailCtrl.text.trim(),
                                password: passCtrl.text,
                              );
                              if (dCtx.mounted) Navigator.pop(dCtx);
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: const Text('Tạo'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...users.map(
              (u) => Card(
                child: ListTile(
                  title: Text(u.fullName),
                  subtitle: Text('${u.email} • ${u.role}'),
                  trailing: IconButton(
                    icon: Icon(
                      u.isActive ? Icons.lock_open : Icons.lock,
                      color: u.isActive ? Colors.green : Colors.red,
                    ),
                    onPressed: () async {
                      await service.toggleUserActiveAdmin(u.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showVouchersSheet(BuildContext context) async {
    final service = PaymentService();
    final vouchers = await service.getActiveVouchers();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Quản lý Voucher',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tạo mã'),
                  onPressed: () async {
                    final codeCtrl = TextEditingController();
                    final pctCtrl = TextEditingController(text: '15');
                    await showDialog(
                      context: ctx,
                      builder: (dCtx) => AlertDialog(
                        title: const Text('Tạo Voucher mới'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Mã (VD: SALE15)')),
                            const SizedBox(height: 8),
                            TextField(controller: pctCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Phần trăm giảm (%)')),
                          ],
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Hủy')),
                          FilledButton(
                            onPressed: () async {
                              await service.createVoucherAdmin(
                                code: codeCtrl.text.trim(),
                                discountPercent: int.tryParse(pctCtrl.text.trim()) ?? 10,
                                maxDiscount: 3000000,
                                expiresAt: DateTime.now().add(const Duration(days: 60)).toIso8601String(),
                              );
                              if (dCtx.mounted) Navigator.pop(dCtx);
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: const Text('Lưu'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...vouchers.map(
              (v) => Card(
                child: ListTile(
                  title: Text('${v.code} (-${v.discountPercent}%)'),
                  subtitle: Text('Hết hạn: ${v.expiresAt.split('T').first}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      await service.deleteVoucherAdmin(v.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReviewsSheet(BuildContext context) async {
    final reviews = await PaymentService().getAllReviewsAdmin();
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Đánh giá của khách hàng',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (reviews.isEmpty)
            const Text('Chưa có đánh giá nào.')
          else
            ...reviews.map(
              (r) => Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${r['rating']}★')),
                  title: Text((r['users']?['full_name'] ?? 'Khách').toString()),
                  subtitle: Text((r['comment'] ?? '').toString()),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý Hệ thống')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.manage_accounts, color: AppTheme.adminBlue),
                  title: const Text('Quản lý Tài khoản (Staff / Customer)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showUsersSheet(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.confirmation_number, color: Colors.amber),
                  title: const Text('Quản lý Voucher'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showVouchersSheet(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.reviews, color: Colors.green),
                  title: const Text('Đánh giá của khách'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showReviewsSheet(context),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Chế độ tối (Dark Mode)'),
                  value: auth.isDarkMode,
                  onChanged: (_) => auth.toggleTheme(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Đăng xuất', style: TextStyle(color: Colors.red)),
                  onTap: () => auth.logout(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
