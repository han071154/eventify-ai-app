import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/payment_service.dart';
import '../../widgets/custom_button.dart';

class QrPaymentScreen extends StatefulWidget {
  final QrPaymentResult payment;

  const QrPaymentScreen({super.key, required this.payment});

  @override
  State<QrPaymentScreen> createState() => _QrPaymentScreenState();
}

class _QrPaymentScreenState extends State<QrPaymentScreen> {
  final PaymentService _paymentService = PaymentService();
  final GlobalKey _qrBoundaryKey = GlobalKey();

  Timer? _pollTimer;
  Timer? _countdownTimer;
  late String _status;
  int _remainingSeconds = 15 * 60; // 15 phút

  @override
  void initState() {
    super.initState();
    _status = widget.payment.status;
    if (_status != 'paid') {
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
      if (latest == 'paid') {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
      }
    } catch (_) {}
  }

  Future<void> _saveQrImage() async {
    try {
      final boundary =
          _qrBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      final file = File(
        '${Directory.systemTemp.path}/eventify_qr_${widget.payment.orderCode}.png',
      );
      await file.writeAsBytes(bytes);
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
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final isPaid = _status == 'paid';

    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán VietQR')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isPaid) ...[
                const Icon(Icons.check_circle, color: Colors.green, size: 88),
                const SizedBox(height: 16),
                const Text(
                  'Thanh toán thành công!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('Mã đơn hàng: #${widget.payment.orderCode}'),
                const SizedBox(height: 24),
                CustomButton(
                  label: 'Quay về trang chủ',
                  onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                ),
              ] else ...[
                const Text(
                  'Quét mã VietQR để thanh toán',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Hết hạn sau: ${_formatCountdown(_remainingSeconds)}',
                    style: TextStyle(
                      color: Colors.amber.shade900,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                RepaintBoundary(
                  key: _qrBoundaryKey,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
                    ),
                    child: widget.payment.qrCode != null && widget.payment.qrCode!.isNotEmpty
                        ? QrImageView(
                            data: widget.payment.qrCode!,
                            version: QrVersions.auto,
                            size: 240,
                          )
                        : const SizedBox(
                            width: 240,
                            height: 240,
                            child: Center(child: Text('Không có dữ liệu QR')),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  currencyFormat.format(widget.payment.amount),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Mã đơn: #${widget.payment.orderCode}',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('Đang chờ xác nhận tự động...'),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saveQrImage,
                      icon: const Icon(Icons.download),
                      label: const Text('Tải mã QR'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.tonalIcon(
                      onPressed: _checkStatus,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Kiểm tra ngay'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
