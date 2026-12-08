import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/status_badge.dart';

class StaffNavigation extends StatefulWidget {
  const StaffNavigation({super.key});

  @override
  State<StaffNavigation> createState() => _StaffNavigationState();
}

class _StaffNavigationState extends State<StaffNavigation> {
  int _currentIndex = 0;
  List<OrderModel> _assignedOrders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAssigned();
  }

  Future<void> _loadAssigned() async {
    setState(() => _isLoading = true);
    try {
      final orders = await PaymentService().getAssignedOrdersStaff();
      if (mounted) setState(() => _assignedOrders = orders);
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
    final isDark = context.watch<AuthProvider>().isDarkMode;
    final pages = [
      _StaffOrdersTab(
        orders: _assignedOrders,
        isLoading: _isLoading,
        onRefresh: _loadAssigned,
      ),
      _StaffCalendarTab(orders: _assignedOrders),
      _StaffProfileTab(
        completedCount: _assignedOrders.where((o) => o.status == 'completed').length,
        upcomingCount: _assignedOrders.where((o) => o.status != 'completed').length,
      ),
    ];

    final content = Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.assignment_outlined), label: 'Việc của tôi'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Lịch trình'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Cá nhân'),
        ],
      ),
    );

    if (isDark) return content;
    return Theme(data: AppTheme.staffLightTheme, child: content);
  }
}

class _StaffOrdersTab extends StatelessWidget {
  final List<OrderModel> orders;
  final bool isLoading;
  final Future<void> Function() onRefresh;

  const _StaffOrdersTab({
    required this.orders,
    required this.isLoading,
    required this.onRefresh,
  });

  String _countdownLabel(String eventDate) {
    final dt = DateTime.tryParse(eventDate);
    if (dt == null) return eventDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(dt.year, dt.month, dt.day).difference(today).inDays;
    if (diff < 0) return 'Đã qua ${-diff} ngày';
    if (diff == 0) return 'Diễn ra hôm nay!';
    if (diff == 1) return 'Ngày mai';
    return 'Còn $diff ngày nữa';
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = orders.where((o) => o.status != 'completed').toList();
    final completed = orders.where((o) => o.status == 'completed').toList();
    final nextEvent = upcoming.isNotEmpty ? upcoming.first : null;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Điều phối hiện trường'),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Sắp diễn ra (${upcoming.length})'),
              Tab(text: 'Đã hoàn thành (${completed.length})'),
            ],
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildUpcomingView(context, nextEvent, upcoming),
                  _buildList(context, completed, 'Chưa có sự kiện nào hoàn thành.'),
                ],
              ),
      ),
    );
  }

  Widget _buildUpcomingView(
      BuildContext context, OrderModel? nextEvent, List<OrderModel> upcoming) {
    if (upcoming.isEmpty) {
      return _buildList(context, upcoming, 'Hiện chưa có sự kiện nào được phân công.');
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (nextEvent != null) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.staffGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.staffPrimary.withValues(alpha: 0.28),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'SỰ KIỆN TIẾP THEO',
                          style: TextStyle(
                              color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        _countdownLabel(nextEvent.eventDate),
                        style: const TextStyle(
                            color: Color(0xFFFDE68A), fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    nextEvent.packageName ?? 'Sự kiện #${nextEvent.orderCode}',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${nextEvent.eventDate} • ${nextEvent.eventTime}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                  Text(
                    nextEvent.eventLocation,
                    style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppTheme.staffPrimary,
                          ),
                          icon: const Icon(Icons.call, size: 17),
                          label: const Text('Gọi khách'),
                          onPressed: () {
                            final phone = nextEvent.customerPhone ?? 'Chưa có SĐT';
                            Clipboard.setData(ClipboardData(text: phone));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Đã sao chép SĐT khách: $phone')),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                          icon: const Icon(Icons.map_outlined, size: 17),
                          label: const Text('Mở bản đồ'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: nextEvent.eventLocation));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text('Đã sao chép địa điểm: ${nextEvent.eventLocation}')),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text('Danh sách công việc',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
          ],
          ...upcoming.map((o) => _buildOrderCard(context, o)),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context, List<OrderModel> list, String emptyText) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: list.isEmpty
          ? ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 24),
                  child: Column(
                    children: [
                      Icon(Icons.assignment_turned_in_outlined,
                          size: 72, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(emptyText,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              itemBuilder: (_, index) => _buildOrderCard(context, list[index]),
            ),
    );
  }

  Widget _buildOrderCard(BuildContext context, OrderModel o) {
    final isDone = o.status == 'completed';
    final accent = isDone ? const Color(0xFF16A34A) : AppTheme.staffPrimary;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => StaffOrderDetailScreen(order: o)),
          );
          onRefresh();
        },
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: accent, width: 5)),
          ),
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      o.packageName ?? 'Sự kiện #${o.orderCode}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  StatusBadge(status: o.status),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: o.progressStep / 5,
                  minHeight: 6,
                  backgroundColor: Colors.grey.shade200,
                  color: accent,
                ),
              ),
              const SizedBox(height: 8),
              Text('${o.eventDate} • ${o.eventTime} | Bước ${o.progressStep}/5',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              Text(o.eventLocation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
            ],
          ),
        ),
      ),
    );
  }
}

class StaffOrderDetailScreen extends StatefulWidget {
  final OrderModel order;

  const StaffOrderDetailScreen({super.key, required this.order});

  @override
  State<StaffOrderDetailScreen> createState() => _StaffOrderDetailScreenState();
}

class _StaffOrderDetailScreenState extends State<StaffOrderDetailScreen> {
  late int _currentStep;
  late List<String> _proofImages;
  bool _isSaving = false;

  static const List<String> _steps = [
    'Khảo sát địa điểm',
    'Vận chuyển thiết bị',
    'Setup không gian',
    'Test âm thanh / ánh sáng',
    'Nghiệm thu & Hoàn tất',
  ];

  @override
  void initState() {
    super.initState();
    _currentStep = widget.order.progressStep;
    _proofImages = List.from(widget.order.proofImages);
  }

  Future<void> _updateStep(int step, {String? proofPath}) async {
    setState(() => _isSaving = true);
    try {
      final updated = await PaymentService().updateStaffProgress(
        widget.order.id,
        progressStep: step,
        proofImagePath: proofPath,
      );
      if (!mounted) return;
      setState(() {
        _currentStep = updated.progressStep;
        _proofImages = updated.proofImages;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(step == 5
              ? 'Đã hoàn tất sự kiện! Doanh thu & đánh giá đã được mở khóa.'
              : 'Đã cập nhật tiến độ lên hệ thống!'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickAndUploadProof() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      await _updateStep(_currentStep, proofPath: file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: context.watch<AuthProvider>().isDarkMode
          ? AppTheme.darkTheme
          : AppTheme.staffLightTheme,
      child: Scaffold(
        appBar: AppBar(title: Text('Đơn #${widget.order.orderCode}')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.staffGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.order.packageName ?? 'Sự kiện tùy chỉnh',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text('Thời gian: ${widget.order.eventDate} • ${widget.order.eventTime}',
                      style: const TextStyle(color: Colors.white70)),
                  Text('Địa điểm: ${widget.order.eventLocation}',
                      style: const TextStyle(color: Colors.white70)),
                  Text('Khách: ${widget.order.customerName ?? 'N/A'} (${widget.order.guestCount} khách)',
                      style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            if (widget.order.items.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Hạng mục cần chuẩn bị',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 6),
                      ...widget.order.items
                          .map((i) => Text('• ${i.itemName} (x${i.quantity})')),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Checklist tiến độ hiện trường (5 bước)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...List.generate(_steps.length, (i) {
              final stepNumber = i + 1;
              final checked = _currentStep >= stepNumber;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: CheckboxListTile(
                  value: checked,
                  activeColor: AppTheme.staffPrimary,
                  title: Text(
                    '$stepNumber. ${_steps[i]}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  onChanged: _isSaving
                      ? null
                      : (val) {
                          final target = (val == true) ? stepNumber : stepNumber - 1;
                          _updateStep(target);
                        },
                ),
              );
            }),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _pickAndUploadProof,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Tải ảnh nghiệm thu hiện trường'),
              ),
            ),
            if (_proofImages.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Ảnh đã tải lên:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _proofImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(_proofImages[idx], width: 110, height: 110, fit: BoxFit.cover),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StaffCalendarTab extends StatefulWidget {
  final List<OrderModel> orders;

  const _StaffCalendarTab({required this.orders});

  @override
  State<_StaffCalendarTab> createState() => _StaffCalendarTabState();
}

class _StaffCalendarTabState extends State<_StaffCalendarTab> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekday = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday;
    final eventDates = widget.orders.map((o) => o.eventDate).toSet();

    final selectedIso = DateFormat('yyyy-MM-dd').format(_selectedDay);
    final selectedDisplay = DateFormat('dd/MM/yyyy').format(_selectedDay);
    final dayOrders = widget.orders.where((o) => o.eventDate == selectedIso).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch trình công tác')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => setState(() {
                          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
                        }),
                      ),
                      Text(
                        'Tháng ${_focusedMonth.month.toString().padLeft(2, '0')} / ${_focusedMonth.year}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => setState(() {
                          _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']
                        .map((d) => Text(d,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade600)))
                        .toList(),
                  ),
                  const SizedBox(height: 6),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: (firstWeekday - 1) + daysInMonth,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      childAspectRatio: 1,
                    ),
                    itemBuilder: (_, idx) {
                      if (idx < firstWeekday - 1) return const SizedBox.shrink();
                      final day = idx - (firstWeekday - 1) + 1;
                      final dateObj = DateTime(_focusedMonth.year, _focusedMonth.month, day);
                      final dateStr = DateFormat('yyyy-MM-dd').format(dateObj);
                      final hasEvent = eventDates.contains(dateStr);
                      final isSelected = dateStr == selectedIso;

                      return GestureDetector(
                        onTap: () => setState(() => _selectedDay = dateObj),
                        child: Container(
                          margin: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppTheme.staffPrimary
                                : hasEvent
                                    ? AppTheme.staffPrimary.withValues(alpha: 0.1)
                                    : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$day',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: isSelected ? Colors.white : null,
                                ),
                              ),
                              if (hasEvent)
                                Container(
                                  width: 6,
                                  height: 6,
                                  margin: const EdgeInsets.only(top: 2),
                                  decoration: BoxDecoration(
                                    color: isSelected ? Colors.amber : AppTheme.staffPrimary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Sự kiện ngày $selectedDisplay',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (dayOrders.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('Không có sự kiện nào trong ngày này.'),
              ),
            )
          else
            ...dayOrders.map(
              (o) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.staffPrimary.withValues(alpha: 0.12),
                    child: const Icon(Icons.event, color: AppTheme.staffPrimary),
                  ),
                  title: Text(o.packageName ?? 'Đơn #${o.orderCode}'),
                  subtitle: Text('${o.eventTime} • ${o.eventLocation}'),
                  trailing: StatusBadge(status: o.status),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StaffProfileTab extends StatelessWidget {
  final int completedCount;
  final int upcomingCount;

  const _StaffProfileTab({required this.completedCount, required this.upcomingCount});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ nhân viên')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.staffGradient,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.engineering, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.fullName ?? 'Điều phối viên',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        user?.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('staff',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text('$upcomingCount',
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.staffPrimary)),
                        const Text('Đang phụ trách'),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text('$completedCount',
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF16A34A))),
                        const Text('Đã hoàn thành'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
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
