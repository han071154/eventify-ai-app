import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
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
  final Set<String> _selectedStyles = {'Sang trọng'};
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
      duration: const Duration(milliseconds: 1100),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.stoneBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _stepItem('1. Nhu cầu', !_isLoading),
          const Icon(Icons.chevron_right, size: 16, color: AppTheme.mutedIcon),
          _stepItem('2. AI Phân tích', _isLoading),
          const Icon(Icons.chevron_right, size: 16, color: AppTheme.mutedIcon),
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
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? AppTheme.charcoal : AppTheme.mutedIcon,
      ),
    );
  }

  Widget _selectionCard({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.creamYellow : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.charcoal : AppTheme.stoneBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: AppTheme.charcoal,
          ),
        ),
      ),
    );
  }

  Widget _buildShimmerLoading() {
    final guests = _guestCtrl.text.trim().isEmpty ? '50' : _guestCtrl.text.trim();
    return AnimatedBuilder(
      animation: _shimmerCtrl,
      builder: (_, __) {
        final opacity = 0.35 + (_shimmerCtrl.value * 0.45);
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStepBar(),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppTheme.champagneGold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AI đang tối ưu ngân sách ${FormatUtils.currency(_budget)} cho $guests khách...',
                      style: AppTheme.serifTitle(fontSize: 17),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ...List.generate(
                3,
                (_) => Container(
                  height: 118,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.stoneBorder.withValues(alpha: opacity),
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
    return Scaffold(
      appBar: AppBar(title: const Text('AI Tư vấn sự kiện')),
      body: _isLoading
          ? _buildShimmerLoading()
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStepBar(),
                    const SizedBox(height: 20),
                    Text('Loại sự kiện', style: AppTheme.serifTitle(fontSize: 18)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _eventTypes
                          .map((type) => _selectionCard(
                                label: type,
                                selected: _eventType == type,
                                onTap: () => setState(() => _eventType = type),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text('Ngân sách dự kiến', style: AppTheme.serifTitle(fontSize: 18)),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            FormatUtils.currency(_budget),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.champagneGold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: AppTheme.charcoal,
                        thumbColor: AppTheme.champagneGold,
                        inactiveTrackColor: AppTheme.stoneBorder,
                      ),
                      child: Slider(
                        value: _budget,
                        min: 5000000,
                        max: 60000000,
                        divisions: 55,
                        onChanged: (v) => setState(() => _budget = v),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Số lượng khách', style: AppTheme.serifTitle(fontSize: 18)),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _guestCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: 'Nhập số lượng khách dự kiến',
                        prefixIcon: Icon(Icons.groups_outlined, color: AppTheme.mutedIcon),
                      ),
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        if (n == null || n <= 0) return 'Vui lòng nhập số khách hợp lệ';
                        return null;
                      },
                    ),
                    const SizedBox(height: 22),
                    Text('Phong cách mong muốn', style: AppTheme.serifTitle(fontSize: 18)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _styles.map((style) {
                        final isSelected = _selectedStyles.contains(style);
                        return _selectionCard(
                          label: style,
                          selected: isSelected,
                          onTap: () {
                            setState(() {
                              if (isSelected && _selectedStyles.length > 1) {
                                _selectedStyles.remove(style);
                              } else {
                                _selectedStyles.add(style);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú thêm (MC, ban nhạc, teabreak...)',
                        prefixIcon: Icon(Icons.notes_outlined, color: AppTheme.mutedIcon),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      // Ghim cố định nút CTA ở đáy màn hình, nằm gọn phía trên Floating Pill Bottom Bar
      bottomNavigationBar: _isLoading
          ? null
          : Container(
              color: AppTheme.creamBg,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.charcoal,
                    foregroundColor: AppTheme.champagneBright,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _submit,
                  icon: const Icon(Icons.auto_awesome, color: AppTheme.champagneBright),
                  label: const Text(
                    'Phân tích & Gợi ý bằng AI',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
    );
  }
}
