import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/ai_service.dart';
import '../../services/api_client.dart';
import '../auth/login_screen.dart';
import 'ai_result_screen.dart';

class AiFormScreen extends StatefulWidget {
  const AiFormScreen({super.key});

  @override
  State<AiFormScreen> createState() => _AiFormScreenState();
}

class _AiFormScreenState extends State<AiFormScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _guestCtrl = TextEditingController(text: '50');
  final _notesCtrl = TextEditingController();
  late final AnimationController _shimmerCtrl;

  double _budget = 15000000;
  String _eventType = 'Sinh nhật';
  final Set<String> _selectedStyles = {'Hiện đại'};
  bool _isLoading = false;

  final List<String> _eventTypes = [
    'Sinh nhật',
    'Hội thảo',
    'Tiệc cưới',
    'Doanh nghiệp',
    'Tiệc kỷ niệm',
  ];

  final List<String> _styles = [
    'Tối giản',
    'Sang trọng',
    'Ngoài trời',
    'Hiện đại',
    'Ấm cúng',
  ];

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    _guestCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!context.read<AuthProvider>().isAuthenticated) {
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen(popOnSuccess: true)),
      );
      if (loggedIn != true || !mounted) return;
    }

    setState(() => _isLoading = true);
    try {
      final guests = int.parse(_guestCtrl.text.trim());
      final result = await AiService().suggestPackage(
        eventType: _eventType,
        budget: _budget,
        guestCount: guests,
        style: _selectedStyles.join(', '),
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AiResultScreen(
            response: result,
            eventType: _eventType,
            guestCount: guests,
            style: _selectedStyles.join(', '),
          ),
        ),
      );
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

  Widget _buildStepBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.customerPrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _stepItem('1. Nhu cầu', !_isLoading),
          const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
          _stepItem('2. AI Phân tích', _isLoading),
          const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
          _stepItem('3. Chọn gói', false),
        ],
      ),
    );
  }

  Widget _stepItem(String label, bool active) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: active ? FontWeight.bold : FontWeight.w500,
        color: active ? AppTheme.customerPrimary : Colors.grey.shade600,
      ),
    );
  }

  Widget _buildShimmerLoading() {
    final fmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final guests = _guestCtrl.text.trim().isEmpty ? '50' : _guestCtrl.text.trim();

    return AnimatedBuilder(
      animation: _shimmerCtrl,
      builder: (_, __) {
        final alpha = 0.25 + (_shimmerCtrl.value * 0.45);
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStepBar(),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppTheme.customerViolet),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AI đang tối ưu ngân sách ${fmt.format(_budget)} cho $guests khách...',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ...List.generate(
                3,
                (_) => Container(
                  height: 120,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.indigo.withValues(alpha: alpha * 0.25),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Scaffold(
      appBar: AppBar(title: const Text('AI Gợi ý gói sự kiện')),
      body: _isLoading
          ? _buildShimmerLoading()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStepBar(),
                    const SizedBox(height: 18),
                    const Text(
                      '1. Chọn loại sự kiện',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _eventTypes.map((type) {
                        return ChoiceChip(
                          label: Text(type),
                          selected: _eventType == type,
                          onSelected: (_) => setState(() => _eventType = type),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '2. Ngân sách dự kiến',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          currencyFormat.format(_budget),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _budget,
                      min: 5000000,
                      max: 60000000,
                      divisions: 55,
                      label: currencyFormat.format(_budget),
                      onChanged: (v) => setState(() => _budget = v),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _guestCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '3. Số lượng khách dự kiến',
                        prefixIcon: Icon(Icons.groups_outlined),
                      ),
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        if (n == null || n <= 0) return 'Vui lòng nhập số khách hợp lệ';
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      '4. Phong cách mong muốn',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _styles.map((style) {
                        final isSelected = _selectedStyles.contains(style);
                        return FilterChip(
                          label: Text(style),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedStyles.add(style);
                              } else if (_selectedStyles.length > 1) {
                                _selectedStyles.remove(style);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Yêu cầu thêm (MC, ban nhạc, teabreak...)',
                        prefixIcon: Icon(Icons.notes),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: AppTheme.customerGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _submit,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text(
                          'Phân tích & Gợi ý bằng AI',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}
