import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/package_provider.dart';
import '../../services/api_client.dart';
import '../../services/payment_service.dart';
import '../../widgets/custom_button.dart';
import '../auth/login_screen.dart';
import 'qr_payment_screen.dart';

class CustomizePackageScreen extends StatefulWidget {
  const CustomizePackageScreen({super.key});

  @override
  State<CustomizePackageScreen> createState() => _CustomizePackageScreenState();
}

class _CustomizePackageScreenState extends State<CustomizePackageScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationCtrl = TextEditingController();
  final _guestCtrl = TextEditingController(text: '50');
  final _notesCtrl = TextEditingController();
  final _voucherCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 7));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 18, minute: 0);
  String _paymentType = 'deposit_30';
  String? _appliedVoucherCode;
  double _discountAmount = 0;
  bool _isValidatingVoucher = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pkgProvider = context.read<PackageProvider>();
      if (pkgProvider.serviceItems.isEmpty) {
        pkgProvider.fetchServiceItems();
      }
    });
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _guestCtrl.dispose();
    _notesCtrl.dispose();
    _voucherCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _selectedTime);
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _applyVoucher(double rawTotal) async {
    final code = _voucherCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() => _isValidatingVoucher = true);
    try {
      final res = await PaymentService().validateVoucher(code, rawTotal);
      if (!mounted) return;
      setState(() {
        _appliedVoucherCode = res.voucher.code;
        _discountAmount = res.discountAmount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã áp dụng mã ${res.voucher.code} (-${res.voucher.discountPercent}%)')),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _appliedVoucherCode = null;
          _discountAmount = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isValidatingVoucher = false);
    }
  }

  Future<void> _createOrderAndPay() async {
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen(popOnSuccess: true)),
      );
      if (loggedIn != true || !mounted) return;
    }

    final cart = context.read<CartProvider>();
    if (cart.totalAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ít nhất 1 gói hoặc hạng mục.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final paymentService = PaymentService();
      final formattedTime =
          '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}';

      final order = await paymentService.createOrder(
        packageId: cart.selectedPackage?.id,
        eventDate: DateFormat('yyyy-MM-dd').format(_selectedDate),
        eventTime: formattedTime,
        eventLocation: _locationCtrl.text.trim(),
        guestCount: int.tryParse(_guestCtrl.text.trim()) ?? 50,
        paymentType: _paymentType,
        voucherCode: _appliedVoucherCode,
        notes: _notesCtrl.text.trim(),
        items: cart.toOrderItemsPayload(),
      );

      final qrResult = await paymentService.createQrPayment(order.id);
      if (!mounted) return;
      cart.clear();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => QrPaymentScreen(payment: qrResult)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final pkgProvider = context.watch<PackageProvider>();
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final finalTotal = (cart.totalAmount - _discountAmount).clamp(0, double.infinity).toDouble();
    final payableNow = _paymentType == 'deposit_30' ? finalTotal * 0.3 : finalTotal;

    return Scaffold(
      appBar: AppBar(title: const Text('Tùy chỉnh & Đặt dịch vụ')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (cart.selectedPackage != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.celebration, color: Colors.indigo),
                  title: Text(
                    cart.selectedPackage!.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text('Gói sự kiện chính'),
                  trailing: Text(
                    currencyFormat.format(cart.selectedPackage!.basePrice),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Text(
              'Thêm/bớt hạng mục dịch vụ lẻ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...pkgProvider.serviceItems.map((item) {
              final qty = cart.getItemQuantity(item.id);
              final isChecked = qty > 0;
              return Card(
                child: ListTile(
                  leading: Checkbox(
                    value: isChecked,
                    onChanged: (checked) {
                      if (checked == true && qty == 0) {
                        cart.addOrIncrementItem(item);
                      } else if (checked == false && qty > 0) {
                        while (cart.getItemQuantity(item.id) > 0) {
                          cart.decrementOrRemoveItem(item.id);
                        }
                      }
                    },
                  ),
                  title: Text(item.name),
                  subtitle: Text('${currencyFormat.format(item.unitPrice)} / ${item.unit}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed:
                            isChecked ? () => cart.decrementOrRemoveItem(item.id) : null,
                      ),
                      Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => cart.addOrIncrementItem(item),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            const Text(
              'Thông tin tổ chức',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ListTile(
                    tileColor: Theme.of(context).cardColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: const Icon(Icons.calendar_today, size: 20),
                    title: const Text('Ngày', style: TextStyle(fontSize: 12)),
                    subtitle: Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ListTile(
                    tileColor: Theme.of(context).cardColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: const Icon(Icons.access_time, size: 20),
                    title: const Text('Giờ', style: TextStyle(fontSize: 12)),
                    subtitle: Text(_selectedTime.format(context)),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _locationCtrl,
              decoration: const InputDecoration(
                labelText: 'Địa điểm tổ chức',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Vui lòng nhập địa điểm' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _guestCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Số lượng khách',
                prefixIcon: Icon(Icons.groups_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _voucherCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Mã giảm giá (VD: EVENTIFY10)',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _isValidatingVoucher
                      ? null
                      : () => _applyVoucher(cart.totalAmount),
                  child: _isValidatingVoucher
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Áp dụng'),
                ),
              ],
            ),
            if (_discountAmount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Giảm giá ($_appliedVoucherCode): -${currencyFormat.format(_discountAmount)}',
                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú cho ban tổ chức',
                prefixIcon: Icon(Icons.note_outlined),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Mức thanh toán',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'deposit_30', label: Text('Đặt cọc 30%')),
                ButtonSegment(value: 'full_100', label: Text('Thanh toán 100%')),
              ],
              selected: {_paymentType},
              onSelectionChanged: (set) => setState(() => _paymentType = set.first),
            ),
            const SizedBox(height: 90),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _paymentType == 'deposit_30' ? 'Cọc 30% ngay:' : 'Tổng thanh toán:',
                    style: const TextStyle(fontSize: 15),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        currencyFormat.format(payableNow),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      if (_paymentType == 'deposit_30')
                        Text(
                          'Tổng sau giảm: ${currencyFormat.format(finalTotal)}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Tạo đơn & Thanh toán QR',
                icon: Icons.qr_code_2,
                isLoading: _isSubmitting,
                onPressed: _createOrderAndPay,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
