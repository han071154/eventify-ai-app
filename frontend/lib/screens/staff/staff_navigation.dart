import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/floating_pill_nav.dart';
import '../../widgets/order_notes_sheet.dart';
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
      backgroundColor: isDark ? const Color(0xFF09090B) : AppTheme.creamBg,
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: FloatingPillNav(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        activeColor: const Color(0xFF4ADE80),
        items: const [
          FloatingNavItem(icon: Icons.assignment_outlined, activeIcon: Icons.assignment, label: 'Điều phối'),
          FloatingNavItem(icon: Icons.calendar_month_outlined, activeIcon: Icons.calendar_month, label: 'Lịch trình'),
          FloatingNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Cá nhân'),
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
    if (dt == null) return FormatUtils.dateVi(eventDate);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(dt.year, dt.month, dt.day).difference(today).inDays;
    if (diff < 0) return 'Đã qua ${-diff} ngày';
    if (diff == 0) return 'Diễn ra hôm nay!';
    if (diff == 1) return 'Ngày mai';
    return 'Còn $diff ngày';
  }

  Future<void> _callCustomer(BuildContext context, String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      await Clipboard.setData(ClipboardData(text: phone));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã sao chép SĐT khách: $phone')),
        );
      }
    }
  }

  Future<void> _openMaps(BuildContext context, String location) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(location)}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      await Clipboard.setData(ClipboardData(text: location));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã sao chép địa điểm: $location')),
        );
      }
    }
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
            isScrollable: true,
            tabAlignment: TabAlignment.start,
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          if (nextEvent != null) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.editorialDarkGradient,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.forestGreen.withValues(alpha: 0.4)),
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
                          color: AppTheme.forestGreen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'SỰ KIỆN TIẾP THEO',
                          style: TextStyle(
                              color: Colors.white, fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        _countdownLabel(nextEvent.eventDate),
                        style: const TextStyle(
                            color: AppTheme.champagneBright, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    nextEvent.packageName ?? 'Sự kiện #${nextEvent.orderCode}',
                    style: AppTheme.serifTitle(fontSize: 20, color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${FormatUtils.dateVi(nextEvent.eventDate)} • ${nextEvent.eventTime}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  Text(
                    nextEvent.eventLocation,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.forestGreen,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.call, size: 16),
                          label: const Text('Gọi khách'),
                          onPressed: () {
                            final phone = nextEvent.customerPhone ?? '';
                            if (phone.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Khách hàng chưa cập nhật SĐT.')),
                              );
                            } else {
                              _callCustomer(context, phone);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                          ),
                          icon: const Icon(Icons.map_outlined, size: 16),
                          label: const Text('Mở Maps'),
                          onPressed: () => _openMaps(context, nextEvent.eventLocation),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('Danh sách công việc', style: AppTheme.serifTitle(fontSize: 18)),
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
                EmptyStateView(
                  icon: Icons.assignment_turned_in_outlined,
                  title: emptyText,
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              itemCount: list.length,
              itemBuilder: (_, index) => _buildOrderCard(context, list[index]),
            ),
    );
  }

  Widget _buildOrderCard(BuildContext context, OrderModel o) {
    final accent = AppTheme.forestGreen;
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
            border: Border(left: BorderSide(color: accent, width: 4)),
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
                      style: AppTheme.serifTitle(fontSize: 16),
                    ),
                  ),
                  StatusBadge(status: o.status),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (o.progressStep / 5).clamp(0.05, 1.0),
                  minHeight: 5,
                  backgroundColor: AppTheme.stoneBorder,
                  color: accent,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${FormatUtils.dateVi(o.eventDate)} • ${o.eventTime}  |  Bước ${o.progressStep}/5',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              Text(
                o.eventLocation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: AppTheme.warmGray),
              ),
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
  final PaymentService _service = PaymentService();
  List<OrderChecklistItem> _checklist = [];
  bool _isLoading = true;
  bool _isSaving = false;
  late String _status;

  static const List<String> _defaultTitles = [
    'Khảo sát mặt bằng',
    'Vận chuyển thiết bị',
    'Setup không gian',
    'Test âm thanh/ánh sáng',
    'Nghiệm thu & Bàn giao',
  ];

  @override
  void initState() {
    super.initState();
    _status = widget.order.status;
    _loadChecklist();
  }

  Future<void> _loadChecklist() async {
    setState(() => _isLoading = true);
    try {
      final list = await _service.getOrderChecklist(widget.order.id);
      if (mounted) {
        setState(() {
          _checklist = list.isNotEmpty
              ? list
              : List.generate(
                  5,
                  (i) => OrderChecklistItem(
                    stepNumber: i + 1,
                    title: _defaultTitles[i],
                    isDone: widget.order.progressStep >= i + 1,
                  ),
                );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _checklist = List.generate(
            5,
            (i) => OrderChecklistItem(
              stepNumber: i + 1,
              title: _defaultTitles[i],
              isDone: widget.order.progressStep >= i + 1,
            ),
          );
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleStep(OrderChecklistItem item, bool newVal, {String? proofPath}) async {
    setState(() => _isSaving = true);
    try {
      final res = await _service.updateChecklistStep(
        widget.order.id,
        stepNumber: item.stepNumber,
        isDone: newVal,
        proofImagePath: proofPath,
      );
      if (!mounted) return;
      setState(() {
        _checklist = res.checklist;
        _status = res.order.status;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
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

  Future<void> _uploadProofForStep(OrderChecklistItem item) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file != null) {
      await _toggleStep(item, true, proofPath: file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.read<AuthProvider>().user?.id ?? '';

    return Theme(
      data: context.watch<AuthProvider>().isDarkMode
          ? AppTheme.darkTheme
          : AppTheme.staffLightTheme,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Đơn #${widget.order.orderCode}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.forum_outlined),
              tooltip: 'Trao đổi với khách hàng',
              onPressed: () => OrderNotesSheet.show(
                context,
                order: widget.order,
                currentUserId: currentUserId,
              ),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: AppTheme.editorialDarkGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                widget.order.packageName ?? 'Sự kiện tùy chỉnh',
                                style: AppTheme.serifTitle(fontSize: 19, color: Colors.white),
                              ),
                            ),
                            StatusBadge(status: _status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${FormatUtils.dateVi(widget.order.eventDate)} • ${widget.order.eventTime}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        Text(widget.order.eventLocation,
                            style: const TextStyle(color: Colors.white70)),
                        Text(
                          'Khách: ${FormatUtils.capitalizeWords(widget.order.customerName)} (${widget.order.guestCount} khách)',
                          style: const TextStyle(color: Colors.white70),
                        ),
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
                            Text('Hạng mục cần chuẩn bị',
                                style: AppTheme.serifTitle(fontSize: 16)),
                            const SizedBox(height: 6),
                            ...widget.order.items
                                .map((i) => Text('• ${i.itemName} (x${i.quantity})')),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text('Checklist 5 bước & Ảnh nghiệm thu',
                      style: AppTheme.serifTitle(fontSize: 17)),
                  const SizedBox(height: 8),
                  ..._checklist.map((item) {
                    final supportsPhoto = item.stepNumber == 3 || item.stepNumber == 5;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CheckboxListTile(
                              value: item.isDone,
                              activeColor: AppTheme.forestGreen,
                              title: Text(
                                '${item.stepNumber}. ${item.title}',
                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                              ),
                              subtitle: item.stepNumber == 4
                                  ? const Text(
                                      'Hoàn thành bước này sẽ mở nút Tất toán 70% cho khách',
                                      style: TextStyle(fontSize: 11.5, color: AppTheme.warmGray),
                                    )
                                  : null,
                              onChanged: _isSaving
                                  ? null
                                  : (val) => _toggleStep(item, val ?? false),
                            ),
                            if (supportsPhoto)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                                child: Row(
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _isSaving
                                          ? null
                                          : () => _uploadProofForStep(item),
                                      icon: const Icon(Icons.camera_alt_outlined, size: 16),
                                      label: Text(item.proofImageUrl != null
                                          ? 'Đổi ảnh nghiệm thu'
                                          : 'Tải ảnh hiện trường'),
                                    ),
                                    if (item.proofImageUrl != null) ...[
                                      const SizedBox(width: 10),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          item.proofImageUrl!,
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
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
                        style: AppTheme.serifTitle(fontSize: 17),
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
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.warmGray)))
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
                                ? AppTheme.charcoal
                                : hasEvent
                                    ? AppTheme.forestGreen.withValues(alpha: 0.1)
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
                                  color: isSelected ? Colors.white : AppTheme.charcoal,
                                ),
                              ),
                              if (hasEvent)
                                Container(
                                  width: 6,
                                  height: 6,
                                  margin: const EdgeInsets.only(top: 2),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppTheme.champagneBright : AppTheme.forestGreen,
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
          Text('Sự kiện ngày $selectedDisplay', style: AppTheme.serifTitle(fontSize: 17)),
          const SizedBox(height: 8),
          if (dayOrders.isEmpty)
            const EmptyStateView(
              icon: Icons.event_available_outlined,
              title: 'Không có sự kiện trong ngày này',
            )
          else
            ...dayOrders.map(
              (o) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.forestGreen.withValues(alpha: 0.12),
                    child: const Icon(Icons.event, color: AppTheme.forestGreen),
                  ),
                  title: Text(o.packageName ?? 'Đơn #${o.orderCode}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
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
    final displayName = FormatUtils.capitalizeWords(user?.fullName);

    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ nhân viên')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.editorialDarkGradient,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white12,
                  child: Icon(Icons.engineering_outlined, color: Color(0xFF4ADE80), size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName.isNotEmpty ? displayName : 'Điều phối viên',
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
                    color: AppTheme.forestGreen,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('staff',
                      style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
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
                            style: AppTheme.serifTitle(fontSize: 26, color: AppTheme.charcoal)),
                        const Text('Đang phụ trách', style: TextStyle(fontSize: 12, color: AppTheme.warmGray)),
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
                            style: AppTheme.serifTitle(fontSize: 26, color: AppTheme.forestGreen)),
                        const Text('Đã hoàn thành', style: TextStyle(fontSize: 12, color: AppTheme.warmGray)),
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
