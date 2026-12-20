import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_theme.dart';
import '../config/format_utils.dart';
import '../models/order_model.dart';
import '../services/api_client.dart';
import '../services/payment_service.dart';
import 'empty_state_view.dart';

class OrderNotesSheet extends StatefulWidget {
  final OrderModel order;
  final String currentUserId;

  const OrderNotesSheet({
    super.key,
    required this.order,
    required this.currentUserId,
  });

  static Future<void> show(
    BuildContext context, {
    required OrderModel order,
    required String currentUserId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.creamBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => OrderNotesSheet(order: order, currentUserId: currentUserId),
    );
  }

  @override
  State<OrderNotesSheet> createState() => _OrderNotesSheetState();
}

class _OrderNotesSheetState extends State<OrderNotesSheet> {
  final PaymentService _service = PaymentService();
  final TextEditingController _msgCtrl = TextEditingController();
  List<OrderNoteModel> _notes = [];
  bool _isLoading = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    try {
      final list = await _service.getOrderNotes(widget.order.id);
      if (mounted) setState(() => _notes = list);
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

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _isSending = true);
    try {
      final created = await _service.addOrderNote(widget.order.id, text);
      if (!mounted) return;
      _msgCtrl.clear();
      setState(() => _notes.add(created));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.stoneBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  const Icon(Icons.forum_outlined, color: AppTheme.charcoal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Trao đổi đơn #${widget.order.orderCode}',
                      style: AppTheme.serifTitle(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppTheme.stoneBorder),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _notes.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.chat_bubble_outline,
                          title: 'Chưa có trao đổi nào',
                          subtitle: 'Gửi ghi chú nhanh cho điều phối viên hoặc khách hàng.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _notes.length,
                          itemBuilder: (_, idx) {
                            final n = _notes[idx];
                            final isMe = n.senderId == widget.currentUserId;
                            return Align(
                              alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                constraints: const BoxConstraints(maxWidth: 270),
                                decoration: BoxDecoration(
                                  color: isMe ? AppTheme.charcoal : Colors.white,
                                  border: Border.all(
                                    color: isMe ? AppTheme.charcoal : AppTheme.stoneBorder,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${FormatUtils.capitalizeWords(n.senderName)} (${n.senderRole})',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isMe ? AppTheme.champagneBright : AppTheme.warmGray,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      n.message,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: isMe ? Colors.white : AppTheme.charcoal,
                                      ),
                                    ),
                                    if (n.createdAt != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        DateFormat('HH:mm dd/MM').format(n.createdAt!.toLocal()),
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isMe ? Colors.white60 : AppTheme.mutedIcon,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            const Divider(height: 1, color: AppTheme.stoneBorder),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Nhập ghi chú hoặc yêu cầu...',
                          isDense: true,
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.charcoal,
                        foregroundColor: AppTheme.champagneBright,
                      ),
                      onPressed: _isSending ? null : _send,
                      icon: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
