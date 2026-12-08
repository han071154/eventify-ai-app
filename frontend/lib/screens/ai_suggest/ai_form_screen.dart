import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/ai_service.dart';
import '../../services/api_client.dart';
import '../../widgets/custom_button.dart';
import 'ai_result_screen.dart';

class AiFormScreen extends StatefulWidget {
  const AiFormScreen({super.key});

  @override
  State<AiFormScreen> createState() => _AiFormScreenState();
}

class _AiFormScreenState extends State<AiFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _guestCtrl = TextEditingController(text: '50');
  final _notesCtrl = TextEditingController();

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
  void dispose() {
    _guestCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final result = await AiService().suggestPackage(
        eventType: _eventType,
        budget: _budget,
        guestCount: int.parse(_guestCtrl.text.trim()),
        style: _selectedStyles.join(', '),
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AiResultScreen(response: result)),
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

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Scaffold(
      appBar: AppBar(title: const Text('AI Gợi ý gói sự kiện')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              CustomButton(
                label: 'Phân tích & Gợi ý bằng AI',
                icon: Icons.auto_awesome,
                isLoading: _isLoading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
