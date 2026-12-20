import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../models/event_package_model.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/package_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/floating_pill_nav.dart';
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
      backgroundColor: isDark ? const Color(0xFF09090B) : AppTheme.creamBg,
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: FloatingPillNav(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        activeColor: AppTheme.adminGold,
        items: const [
          FloatingNavItem(icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard, label: 'Tổng quan'),
          FloatingNavItem(icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long, label: 'Đơn hàng'),
          FloatingNavItem(icon: Icons.design_services_outlined, activeIcon: Icons.design_services, label: 'Dịch vụ'),
          FloatingNavItem(icon: Icons.settings_outlined, activeIcon: Icons.settings, label: 'Hệ thống'),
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
      final res = await PaymentService().getRevenueStatsAdmin(range: _range);
      if (mounted) setState(() => _stats = res);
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
    final stats = _stats;

    return Scaffold(
      appBar: AppBar(title: const Text('Command Center')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadStats,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: AppTheme.adminGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TỔNG DOANH THU',
                          style: TextStyle(
                            color: AppTheme.adminGold,
                            fontSize: 10.5,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          FormatUtils.currency(stats?.totalRevenue ?? 0),
                          style: AppTheme.serifTitle(fontSize: 28, color: AppTheme.adminGold),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Tiền cọc đã thu',
                                      style: TextStyle(color: Colors.white60, fontSize: 11.5)),
                                  Text(FormatUtils.currency(stats?.depositRevenue ?? 0),
                                      style: const TextStyle(
                                          color: Colors.white, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Hoàn tất 100%',
                                      style: TextStyle(color: Colors.white60, fontSize: 11.5)),
                                  Text(FormatUtils.currency(stats?.completedRevenue ?? 0),
                                      style: const TextStyle(
                                          color: Color(0xFF4ADE80), fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SegmentedButton<String>(
                          style: ButtonStyle(
                            backgroundColor: WidgetStateProperty.resolveWith((states) {
                              if (states.contains(WidgetState.selected)) return AppTheme.adminGold;
                              return Colors.white12;
                            }),
                            foregroundColor: WidgetStateProperty.resolveWith((states) {
                              if (states.contains(WidgetState.selected)) return AppTheme.charcoal;
                              return Colors.white;
                            }),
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
                        _horizontalKpiCard('Chờ duyệt cọc', '${stats.pendingCount}',
                            Icons.hourglass_top_outlined, const Color(0xFFD97706)),
                        _horizontalKpiCard('Sự kiện sắp tới', '${stats.upcomingCount}',
                            Icons.event_available_outlined, AppTheme.forestGreen),
                        _horizontalKpiCard('Tổng đơn hàng', '${stats.totalOrders}',
                            Icons.receipt_long_outlined, AppTheme.charcoal),
                        _horizontalKpiCard('Khách hàng', '${stats.totalCustomers}',
                            Icons.people_outline, AppTheme.champagneGold),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text('Cần xử lý ngay', style: AppTheme.serifTitle(fontSize: 18)),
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
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E))),
                              trailing: const Icon(Icons.arrow_forward_ios,
                                  size: 13, color: Color(0xFFD97706)),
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
                              title: Text('${stats.unassignedCount} đơn',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                              subtitle: const Text('Chưa phân công',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF1E40AF))),
                              trailing: const Icon(Icons.arrow_forward_ios,
                                  size: 13, color: Color(0xFF2563EB)),
                              onTap: () => widget.onJumpToOrders(1),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (stats.pendingRefundCount > 0) ...[
                      const SizedBox(height: 8),
                      Card(
                        color: const Color(0xFFFEE2E2),
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
                          title: Text('${stats.pendingRefundCount} yêu cầu hủy & hoàn cọc',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 13, color: Color(0xFFDC2626)),
                          onTap: () => widget.onJumpToOrders(5),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text('Biểu đồ doanh thu (Cọc vs Hoàn tất)',
                        style: AppTheme.serifTitle(fontSize: 17)),
                    const SizedBox(height: 10),
                    _buildRevenueChartCard(stats.monthlyRevenue),
                    if (stats.topPackages.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text('Top gói được đặt nhiều nhất',
                          style: AppTheme.serifTitle(fontSize: 17)),
                      const SizedBox(height: 8),
                      ...List.generate(stats.topPackages.length, (i) {
                        final p = stats.topPackages[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.creamYellow,
                              child: Text('#${i + 1}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, color: AppTheme.champagneGold)),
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

  Widget _buildRevenueChartCard(List<RevenueBucket> series) {
    if (series.isEmpty) {
      return const Card(
        child: EmptyStateView(
          icon: Icons.bar_chart_outlined,
          title: 'Chưa có dữ liệu doanh thu trong kỳ này',
          subtitle: 'Biểu đồ sẽ hiển thị khi có đơn đã cọc hoặc hoàn tất.',
        ),
      );
    }

    final maxVal = series.fold<double>(
      1000000,
      (m, e) {
        final top = e.deposit > e.completed ? e.deposit : e.completed;
        return top > m ? top : m;
      },
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 16, 12),
        child: Column(
          children: [
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxVal * 1.25,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: AppTheme.stoneBorder, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                        getTitlesWidget: (val, _) => Text(
                          '${(val / 1000000).toStringAsFixed(0)}M',
                          style: const TextStyle(fontSize: 10, color: AppTheme.warmGray),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= series.length) return const SizedBox.shrink();
                          final raw = series[idx].label;
                          final short = raw.length >= 7 ? raw.substring(5) : raw;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(short,
                                style: const TextStyle(fontSize: 11, color: AppTheme.warmGray)),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(series.length, (i) {
                    final item = series[i];
                    return BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: item.deposit,
                          color: AppTheme.adminGold,
                          width: 12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: item.completed,
                          color: AppTheme.charcoal,
                          width: 12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendDot(color: AppTheme.adminGold, label: 'Tiền cọc đã thu'),
                SizedBox(width: 18),
                _LegendDot(color: AppTheme.charcoal, label: 'Doanh thu hoàn tất'),
              ],
            ),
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
              child: Icon(icon, color: color, size: 20),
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
                    style: const TextStyle(fontSize: 11, color: AppTheme.warmGray),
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

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppTheme.warmGray)),
      ],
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
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final orders = await _service.getAllOrdersAdmin();
      if (mounted) setState(() => _orders = orders);
    } catch (_) {} finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showAssignStaffSheet(OrderModel order) async {
    List<StaffAvailabilityModel> staffList = [];
    try {
      staffList = await _service.getStaffAvailabilityAdmin(order.eventDate);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
      return;
    }

    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.creamBg,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Phân công Staff (#${order.orderCode})',
            style: AppTheme.serifTitle(fontSize: 18),
          ),
          Text(
            'Ngày tổ chức: ${FormatUtils.dateVi(order.eventDate)}',
            style: const TextStyle(fontSize: 12.5, color: AppTheme.warmGray),
          ),
          const SizedBox(height: 12),
          if (staffList.isEmpty)
            const EmptyStateView(
              icon: Icons.person_off_outlined,
              title: 'Chưa có tài khoản Staff',
              subtitle: 'Hãy tạo nhân viên mới trong tab Hệ thống.',
            )
          else
            ...staffList.map((staff) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: staff.isBusy
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFDCFCE7),
                    child: Icon(
                      staff.isBusy ? Icons.block : Icons.person_outline,
                      color: staff.isBusy ? const Color(0xFFDC2626) : AppTheme.forestGreen,
                    ),
                  ),
                  title: Text(FormatUtils.capitalizeWords(staff.fullName),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    staff.isBusy
                        ? 'Đã có lịch đơn #${staff.assignedOrderCode}'
                        : 'Đang rảnh ngày ${FormatUtils.dateVi(order.eventDate)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: staff.isBusy ? const Color(0xFFDC2626) : AppTheme.forestGreen,
                    ),
                  ),
                  trailing: staff.isBusy
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Đã có lịch',
                            style: TextStyle(
                                color: Color(0xFFDC2626),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700),
                          ),
                        )
                      : FilledButton(
                          onPressed: () async {
                            try {
                              await _service.assignStaffAdmin(order.id, staff.id);
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _loadData();
                            } catch (e) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
                                );
                              }
                            }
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
    final pending = _orders.where((o) => o.status == 'pending_deposit' || o.status == 'pending').toList();
    final deposited = _orders.where((o) => o.status == 'deposited' || o.status == 'paid' || o.status == 'confirmed').toList();
    final inProgress = _orders.where((o) => o.status == 'in_progress').toList();
    final waitingFinal = _orders.where((o) => o.status == 'waiting_final_payment').toList();
    final completed = _orders.where((o) => o.status == 'completed').toList();
    final cancelled = _orders
        .where((o) => o.status == 'cancelled' || o.refundStatus == 'pending_refund')
        .toList();

    return DefaultTabController(
      length: 6,
      initialIndex: widget.initialTabIndex.clamp(0, 5),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quản lý Đơn hàng'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Chờ cọc'),
              Tab(text: 'Đã cọc 30%'),
              Tab(text: 'Đang Setup'),
              Tab(text: 'Chờ tất toán'),
              Tab(text: 'Hoàn thành'),
              Tab(text: 'Hủy / Hoàn cọc'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildOrderList(pending),
                  _buildOrderList(deposited),
                  _buildOrderList(inProgress),
                  _buildOrderList(waitingFinal),
                  _buildOrderList(completed),
                  _buildOrderList(cancelled),
                ],
              ),
      ),
    );
  }

  Widget _buildOrderList(List<OrderModel> list) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: list.isEmpty
          ? ListView(
              children: const [
                EmptyStateView(
                  icon: Icons.inbox_outlined,
                  title: 'Không có đơn hàng nào ở mục này',
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              itemCount: list.length,
              itemBuilder: (_, idx) {
                final o = list[idx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Đơn #${o.orderCode}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                            ),
                            StatusBadge(status: o.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${FormatUtils.capitalizeWords(o.customerName)} • ${o.packageName ?? 'Tùy chỉnh'}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'Ngày: ${FormatUtils.dateVi(o.eventDate)} • NV: ${o.staffName != null ? FormatUtils.capitalizeWords(o.staffName) : 'Chưa phân công'}',
                          style: const TextStyle(color: AppTheme.warmGray, fontSize: 12.5),
                        ),
                        Text(
                          'Đã thu: ${FormatUtils.currency(o.paidAmount)} / ${FormatUtils.currency(o.totalAmount)}',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        if (o.refundStatus == 'pending_refund') ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Yêu cầu hoàn cọc (${o.cancelReason ?? ''}) — Đề xuất: ${FormatUtils.currency(o.refundAmount)}',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (o.status == 'pending_deposit' || o.status == 'pending')
                              FilledButton.tonal(
                                onPressed: () async {
                                  await _service.updateOrderStatusAdmin(o.id, 'deposited');
                                  _loadData();
                                },
                                child: const Text('Xác nhận đã cọc'),
                              ),
                            if (o.status == 'deposited' && (o.staffId == null || o.staffId!.isEmpty))
                              FilledButton(
                                onPressed: () => _showAssignStaffSheet(o),
                                child: const Text('Phân công Staff'),
                              ),
                            if (o.status == 'waiting_final_payment')
                              FilledButton(
                                onPressed: () async {
                                  await _service.updateOrderStatusAdmin(o.id, 'completed');
                                  _loadData();
                                },
                                child: const Text('Xác nhận tất toán 100%'),
                              ),
                            if (o.refundStatus == 'pending_refund') ...[
                              FilledButton(
                                onPressed: () async {
                                  await _service.reviewRefundAdmin(o.id, 'approve_50');
                                  _loadData();
                                },
                                child: const Text('Hoàn 50% cọc'),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await _service.reviewRefundAdmin(o.id, 'no_refund');
                                  _loadData();
                                },
                                child: const Text('Hủy (0% hoàn)'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await _service.reviewRefundAdmin(o.id, 'reject');
                                  _loadData();
                                },
                                child: const Text('Từ chối'),
                              ),
                            ],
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
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Mô tả')),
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
            backgroundColor: AppTheme.charcoal,
            foregroundColor: AppTheme.adminGold,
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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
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
                                  errorWidget: (_, __, ___) => const Icon(Icons.celebration),
                                )
                              : Container(
                                  color: AppTheme.creamYellow,
                                  child: const Icon(Icons.celebration, color: AppTheme.adminGold),
                                ),
                        ),
                      ),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${p.category} • ${FormatUtils.currency(p.basePrice)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: AppTheme.charcoal),
                            onPressed: () => _showPackageDialog(context, existing: p),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
                itemCount: pkgProvider.serviceItems.length,
                itemBuilder: (_, idx) {
                  final item = pkgProvider.serviceItems[idx];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppTheme.creamYellow,
                        child: Icon(Icons.speaker_group_outlined, color: AppTheme.champagneGold),
                      ),
                      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${item.category} • ${FormatUtils.currency(item.unitPrice)}/${item.unit}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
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
      backgroundColor: AppTheme.creamBg,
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
                Text('Quản lý Tài khoản', style: AppTheme.serifTitle(fontSize: 18)),
                FilledButton.icon(
                  icon: const Icon(Icons.person_add, size: 17),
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
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(FormatUtils.capitalizeWords(u.fullName)),
                  subtitle: Text('${u.email} • ${u.role}'),
                  trailing: IconButton(
                    icon: Icon(
                      u.isActive ? Icons.lock_open : Icons.lock,
                      color: u.isActive ? AppTheme.forestGreen : const Color(0xFFDC2626),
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
      backgroundColor: AppTheme.creamBg,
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
                Text('Quản lý Voucher', style: AppTheme.serifTitle(fontSize: 18)),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 17),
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
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${v.code} (-${v.discountPercent}%)',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Hết hạn: ${FormatUtils.dateVi(v.expiresAt.split('T').first)}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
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
      backgroundColor: AppTheme.creamBg,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Đánh giá của khách hàng', style: AppTheme.serifTitle(fontSize: 18)),
          const SizedBox(height: 12),
          if (reviews.isEmpty)
            const EmptyStateView(
              icon: Icons.star_border,
              title: 'Chưa có đánh giá nào',
            )
          else
            ...reviews.map(
              (r) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.creamYellow,
                    child: Text('${r['rating']}★',
                        style: const TextStyle(
                            color: AppTheme.champagneGold, fontWeight: FontWeight.bold)),
                  ),
                  title: Text(FormatUtils.capitalizeWords((r['users']?['full_name'] ?? 'Khách').toString())),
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
    final user = auth.user;
    final displayName = FormatUtils.capitalizeWords(user?.fullName);

    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý Hệ thống')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          // Admin Profile Card (đồng bộ bố cục với Customer & Staff)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.adminGradient,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white12,
                  child: Icon(Icons.admin_panel_settings_outlined,
                      color: AppTheme.adminGold, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName.isNotEmpty ? displayName : 'Quản trị viên',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.serifTitle(fontSize: 18, color: Colors.white),
                      ),
                      Text(
                        user?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.adminGold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'admin',
                    style: TextStyle(
                      color: AppTheme.adminGold,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined, color: AppTheme.charcoal),
                  title: const Text('Quản lý Tài khoản (Staff / Customer)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showUsersSheet(context),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined, color: AppTheme.adminGold),
                  title: const Text('Quản lý Voucher'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showVouchersSheet(context),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                ListTile(
                  leading: const Icon(Icons.reviews_outlined, color: AppTheme.forestGreen),
                  title: const Text('Đánh giá của khách'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showReviewsSheet(context),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Chế độ tối (Dark Mode)'),
                  value: auth.isDarkMode,
                  onChanged: (_) => auth.toggleTheme(),
                ),
                const Divider(height: 1, color: AppTheme.stoneBorder),
                ListTile(
                  leading: const Icon(Icons.logout, color: Color(0xFFDC2626)),
                  title: const Text('Đăng xuất', style: TextStyle(color: Color(0xFFDC2626))),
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
