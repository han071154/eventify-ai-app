import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../config/pdf_helper.dart';
import '../../models/order_model.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/custom_button.dart';

class QrPaymentScreen extends StatefulWidget {
  final QrPaymentResult payment;
  final OrderModel? order;

  const QrPaymentScreen({super.key, required this.payment, this.order});

  @override
  State<QrPaymentScreen> createState() => _QrPaymentScreenState();
}

class _QrPaymentScreenState extends State<QrPaymentScreen> {
  final PaymentService _paymentService = PaymentService();
  final GlobalKey _qrBoundaryKey = GlobalKey();

  Timer? _pollTimer;
  Timer? _countdownTimer;
  late String _status;
  int _remainingSeconds = 15 * 60;
  bool _isConfirming = false;

  bool get _isFinalStage => widget.payment.stage == 'final';
  bool get _isPaidSuccess =>
      _isFinalStage ? _status == 'completed' : (_status == 'deposited' || _status == 'completed');

  @override
  void initState() {
    super.initState();
    _status = widget.payment.status;
    if (!_isPaidSuccess) {
      _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _checkStatus());
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_remainingSeconds > 0) {
          setState(() => _remainingSeconds--);
        } else {
          _countdownTimer?.cancel();
        }
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    try {
      final latest = await _paymentService.getPaymentStatus(widget.payment.orderId);
      if (!mounted) return;
      if (latest != _status) {
        setState(() => _status = latest);
      }
      if (_isPaidSuccess) {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
      }
    } catch (_) {}
  }

  Future<void> _demoConfirm() async {
    setState(() => _isConfirming = true);
    try {
      final nextStatus = await _paymentService.demoConfirmPayment(widget.payment.orderId);
      if (!mounted) return;
      setState(() {
        _status = nextStatus.isNotEmpty
            ? nextStatus
            : (_isFinalStage ? 'completed' : 'deposited');
      });
      _pollTimer?.cancel();
      _countdownTimer?.cancel();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  Future<void> _saveQrImage() async {
    try {
      final boundary =
          _qrBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final file = File(
        '${Directory.systemTemp.path}/eventify_qr_${widget.payment.orderCode}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu ảnh mã QR tại: ${file.path}')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể lưu mã QR: $e')),
        );
      }
    }
  }

  String _formatCountdown(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isFinalStage ? 'Tất toán 70% còn lại' : 'Thanh toán VietQR'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isPaidSuccess) ...[
                const Icon(Icons.check_circle, color: AppTheme.forestGreen, size: 88),
                const SizedBox(height: 16),
                Text(
                  _isFinalStage ? 'Tất toán thành công!' : 'Đã nhận thanh toán cọc!',
                  style: AppTheme.serifTitle(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text('Mã đơn hàng: #${widget.payment.orderCode}'),
                const SizedBox(height: 24),
                if (widget.order != null) ...[
                  OutlinedButton.icon(
                    onPressed: () => PdfHelper.exportOrderReceiptPdf(widget.order!),
                    icon: const Icon(Icons.receipt_outlined),
                    label: const Text('Tải biên lai xác nhận PDF'),
                  ),
                  const SizedBox(height: 12),
                ],
                CustomButton(
                  label: 'Quay về trang chủ',
                  onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                ),
              ] else ...[
                Text(
                  _isFinalStage
                      ? 'Quét mã VietQR tất toán phần còn lại'
                      : 'Quét mã VietQR để thanh toán',
                  style: AppTheme.serifTitle(fontSize: 19),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.creamYellow,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.champagneGold.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'Hết hạn sau: ${_formatCountdown(_remainingSeconds)}',
                    style: const TextStyle(
                      color: AppTheme.charcoal,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (widget.payment.isDemo) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.science_outlined, size: 15, color: Color(0xFFB45309)),
                        SizedBox(width: 6),
                        Text(
                          'Chế độ Demo VietQR (không trừ tiền thật)',
                          style: TextStyle(
                            color: Color(0xFF92400E),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                RepaintBoundary(
                  key: _qrBoundaryKey,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.stoneBorder),
                    ),
                    child: widget.payment.qrCode != null && widget.payment.qrCode!.isNotEmpty
                        ? QrImageView(
                            data: widget.payment.qrCode!,
                            version: QrVersions.auto,
                            size: 235,
                          )
                        : const SizedBox(
                            width: 235,
                            height: 235,
                            child: Center(child: Text('Không có dữ liệu QR')),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  FormatUtils.currency(widget.payment.amount),
                  style: AppTheme.serifTitle(fontSize: 26, color: AppTheme.charcoal),
                ),
                const SizedBox(height: 4),
                Text(
                  'Mã giao dịch: #${widget.payment.orderCode}',
                  style: const TextStyle(color: AppTheme.warmGray),
                ),
                const SizedBox(height: 14),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('Đang chờ xác nhận thanh toán tự động...'),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saveQrImage,
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Tải mã QR'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _checkStatus,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Kiểm tra'),
                    ),
                  ],
                ),
                if (widget.payment.isDemo || _isFinalStage) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.charcoal,
                        foregroundColor: const Color(0xFFE5C17B),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isConfirming ? null : _demoConfirm,
                      icon: _isConfirming
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFE5C17B),
                              ),
                            )
                          : const Icon(Icons.verified_outlined, size: 18),
                      label: Text(
                        _isConfirming
                            ? 'Đang xác nhận...'
                            : 'Giả lập thanh toán thành công (Demo)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
