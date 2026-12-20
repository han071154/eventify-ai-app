import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../config/pdf_helper.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/order_notes_sheet.dart';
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
    'Khảo sát mặt bằng',
    'Vận chuyển thiết bị',
    'Setup không gian',
    'Test âm thanh / ánh sáng',
    'Nghiệm thu & Bàn giao',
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

  Future<void> _callPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      await Clipboard.setData(ClipboardData(text: phone));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã sao chép SĐT: $phone')),
        );
      }
    }
  }

  Future<void> _handleCancelOrder(OrderModel order) async {
    final reasonCtrl = TextEditingController();
    final isDeposited = order.status != 'pending_deposit' && order.status != 'pending';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isDeposited ? 'Yêu cầu hủy & hoàn cọc' : 'Hủy đơn hàng'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isDeposited)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'Chính sách hoàn cọc: hủy trước 7 ngày hoàn 50% tiền cọc, dưới 7 ngày không hoàn cọc. Yêu cầu sẽ được Admin xét duyệt.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.warmGray),
                ),
              ),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'Lý do hủy đơn (không bắt buộc)...'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Quay lại')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isDeposited ? 'Gửi yêu cầu' : 'Xác nhận hủy'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final msg = await _paymentService.cancelOrder(order.id, reason: reasonCtrl.text.trim());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        _loadOrders();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _handleFinalPayment(OrderModel order) async {
    try {
      final qr = await _paymentService.createFinalPaymentQr(order.id);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QrPaymentScreen(payment: qr, order: order)),
      );
      _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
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
                      color: AppTheme.champagneGold,
                      size: 32,
                    ),
                    onPressed: () => setDialogState(() => selectedStars = i + 1),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Chia sẻ cảm nhận của bạn...'),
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
    final currentUserId = context.read<AuthProvider>().user?.id ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.creamBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Đơn #${order.orderCode}', style: AppTheme.serifTitle(fontSize: 20)),
                StatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: 6),
            Text('${order.packageName ?? 'Đơn dịch vụ tùy chỉnh'} • ${order.guestCount} khách'),
            Text('Thời gian: ${FormatUtils.dateVi(order.eventDate)} lúc ${order.eventTime}',
                style: const TextStyle(color: AppTheme.warmGray)),
            Text('Địa điểm: ${order.eventLocation}',
                style: const TextStyle(color: AppTheme.warmGray)),
            if (order.staffName != null) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ĐIỀU PHỐI VIÊN PHỤ TRÁCH',
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        FormatUtils.capitalizeWords(order.staffName),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(order.staffPhone ?? 'Đang cập nhật SĐT',
                          style: const TextStyle(fontSize: 12.5, color: AppTheme.warmGray)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (order.staffPhone != null && order.staffPhone!.isNotEmpty)
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _callPhone(order.staffPhone!),
                                icon: const Icon(Icons.call, size: 16),
                                label: const Text('Gọi điện'),
                              ),
                            ),
                          if (order.staffPhone != null && order.staffPhone!.isNotEmpty)
                            const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                OrderNotesSheet.show(
                                  context,
                                  order: order,
                                  currentUserId: currentUserId,
                                );
                              },
                              icon: const Icon(Icons.forum_outlined, size: 16),
                              label: const Text('Trao đổi'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const Divider(height: 24, color: AppTheme.stoneBorder),
            Text('Tiến độ sự kiện', style: AppTheme.serifTitle(fontSize: 17)),
            const SizedBox(height: 8),
            ...List.generate(_progressLabels.length, (i) {
              final done = order.progressStep >= i &&
                  order.status != 'pending_deposit' &&
                  order.status != 'cancelled';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: done ? AppTheme.forestGreen : AppTheme.mutedIcon,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _progressLabels[i],
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: done ? FontWeight.w600 : FontWeight.normal,
                        color: done ? AppTheme.charcoal : AppTheme.warmGray,
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (order.proofImages.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Ảnh nghiệm thu hiện trường', style: AppTheme.serifTitle(fontSize: 16)),
              const SizedBox(height: 8),
              SizedBox(
                height: 105,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: order.proofImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(order.proofImages[idx], width: 105, height: 105, fit: BoxFit.cover),
                  ),
                ),
              ),
            ],
            const Divider(height: 24, color: AppTheme.stoneBorder),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Tổng giá trị đơn:'),
                Text(FormatUtils.currency(order.totalAmount),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Đã thanh toán:'),
                Text(FormatUtils.currency(order.paidAmount),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.forestGreen)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Còn lại cần tất toán:'),
                Text(FormatUtils.currency(order.remainingAmount),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.champagneGold)),
              ],
            ),
            const SizedBox(height: 18),
            if (order.status == 'waiting_final_payment' && order.remainingAmount > 0)
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _handleFinalPayment(order);
                },
                icon: const Icon(Icons.qr_code_2),
                label: Text('Tất toán 70% (${FormatUtils.currency(order.remainingAmount)})'),
              ),
            if (order.status == 'completed') ...[
              OutlinedButton.icon(
                onPressed: () => PdfHelper.exportOrderReceiptPdf(order),
                icon: const Icon(Icons.receipt_outlined),
                label: const Text('Tải biên lai / Hóa đơn PDF'),
              ),
              if (!order.hasReview) ...[
                const SizedBox(height: 8),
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
            if ((order.status == 'pending_deposit' || order.status == 'deposited') &&
                order.refundStatus != 'pending_refund') ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _handleCancelOrder(order);
                },
                child: Text(
                  order.status == 'pending_deposit'
                      ? 'Hủy đơn hàng'
                      : 'Yêu cầu hủy & hoàn cọc',
                  style: const TextStyle(color: Color(0xFFDC2626)),
                ),
              ),
            ],
            if (order.refundStatus == 'pending_refund')
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Yêu cầu hủy / hoàn cọc của bạn đang chờ Admin xét duyệt.',
                  style: TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w600),
                ),
              ),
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
        body: EmptyStateView(
          icon: Icons.lock_outline,
          title: 'Đăng nhập để xem đơn hàng',
          subtitle: 'Theo dõi tiến độ setup, trao đổi với ekip và tất toán VietQR.',
          actionLabel: 'Đăng nhập ngay',
          onAction: () async {
            final ok = await Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen(popOnSuccess: true)),
            );
            if (ok == true && mounted) _loadOrders();
          },
        ),
      );
    }

    final pendingOrders = _orders
        .where((o) => o.status == 'pending_deposit' || o.status == 'pending')
        .toList();
    final activeOrders = _orders
        .where((o) => ['deposited', 'paid', 'confirmed', 'in_progress', 'waiting_final_payment']
            .contains(o.status))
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
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Chờ cọc'),
              Tab(text: 'Đã cọc / Setup'),
              Tab(text: 'Hoàn thành'),
              Tab(text: 'Đã hủy'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? EmptyStateView(
                    icon: Icons.error_outline,
                    title: 'Không thể tải đơn hàng',
                    subtitle: _error,
                    actionLabel: 'Thử lại',
                    onAction: _loadOrders,
                  )
                : TabBarView(
                    children: [
                      _buildOrderList(pendingOrders, 'Chưa có đơn chờ thanh toán cọc.'),
                      _buildOrderList(activeOrders, 'Chưa có sự kiện đang triển khai.'),
                      _buildOrderList(completedOrders, 'Chưa có sự kiện nào hoàn thành.'),
                      _buildOrderList(cancelledOrders, 'Không có đơn hàng đã hủy.'),
                    ],
                  ),
      ),
    );
  }

  Widget _buildOrderList(List<OrderModel> list, String emptyText) {
    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: list.isEmpty
          ? ListView(
              children: [
                EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: emptyText,
                  subtitle: 'Khám phá các gói sự kiện hoặc nhờ AI gợi ý ngay.',
                  actionLabel: widget.onExplorePackages != null ? 'Khám phá gói sự kiện' : null,
                  onAction: widget.onExplorePackages,
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              itemCount: list.length,
              itemBuilder: (_, index) {
                final order = list[index];
                final isPending = order.status == 'pending_deposit' || order.status == 'pending';
                final isWaitingFinal = order.status == 'waiting_final_payment';

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _showOrderDetailSheet(order),
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Đơn #${order.orderCode}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                              StatusBadge(status: order.status),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            order.packageName ?? 'Đơn dịch vụ tùy chỉnh',
                            style: AppTheme.serifTitle(fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${FormatUtils.dateVi(order.eventDate)} (${order.eventTime}) • ${order.eventLocation}',
                            style: const TextStyle(fontSize: 12.5, color: AppTheme.warmGray),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (['deposited', 'in_progress', 'waiting_final_payment']
                              .contains(order.status)) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Tiến độ: ${order.progressStep}/5 bước — ${_progressLabels[order.progressStep.clamp(0, 5)]}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.forestGreen,
                              ),
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (order.progressStep / 5).clamp(0.08, 1.0),
                                minHeight: 5,
                                backgroundColor: AppTheme.stoneBorder,
                                color: AppTheme.forestGreen,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    FormatUtils.currency(
                                      isWaitingFinal
                                          ? order.remainingAmount
                                          : isPending
                                              ? order.depositAmount
                                              : order.totalAmount,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: AppTheme.charcoal,
                                    ),
                                  ),
                                  Text(
                                    isWaitingFinal
                                        ? 'Còn lại 70% cần tất toán'
                                        : isPending
                                            ? 'Tiền cọc cần thanh toán'
                                            : 'Đã trả ${FormatUtils.currency(order.paidAmount)}',
                                    style: const TextStyle(fontSize: 11, color: AppTheme.warmGray),
                                  ),
                                ],
                              ),
                              if (isPending)
                                FilledButton.icon(
                                  icon: const Icon(Icons.qr_code_2, size: 17),
                                  label: const Text('Cọc ngay'),
                                  onPressed: () async {
                                    final qr = await _paymentService.createQrPayment(order.id);
                                    if (!context.mounted) return;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => QrPaymentScreen(payment: qr, order: order),
                                      ),
                                    );
                                  },
                                )
                              else if (isWaitingFinal)
                                FilledButton.icon(
                                  icon: const Icon(Icons.payments_outlined, size: 17),
                                  label: const Text('Tất toán 70%'),
                                  onPressed: () => _handleFinalPayment(order),
                                )
                              else if (order.status == 'completed' && !order.hasReview)
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.star_outline, color: AppTheme.champagneGold, size: 17),
                                  label: const Text('Đánh giá'),
                                  onPressed: () => _showReviewDialog(order),
                                )
                              else
                                const Text('Chi tiết →',
                                    style: TextStyle(fontSize: 12.5, color: AppTheme.warmGray)),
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
