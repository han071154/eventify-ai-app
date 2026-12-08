import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/ai_service.dart';
import '../checkout/customize_package_screen.dart';

class AiResultScreen extends StatelessWidget {
  final AiSuggestionResponse response;

  const AiResultScreen({super.key, required this.response});

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Scaffold(
      appBar: AppBar(title: const Text('Đề xuất từ AI')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (response.recommendations.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('AI chưa tìm thấy gói phù hợp. Hãy thử điều chỉnh ngân sách.')),
            )
          else
            ...List.generate(response.recommendations.length, (index) {
              final rec = response.recommendations[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              rec.package?.name ?? 'Phương án tùy chỉnh',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primaryContainer
                              .withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Lý do AI đề xuất:',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            Text(rec.reason, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      if (rec.extraItems.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Hạng mục gợi ý thêm:',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        ...rec.extraItems.map(
                          (e) => Text(
                            '• ${e.item.name} (x${e.quantity}) - ${currencyFormat.format(e.item.unitPrice * e.quantity)}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Tổng ước tính', style: TextStyle(fontSize: 12)),
                              Text(
                                currencyFormat.format(rec.estimatedTotal),
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                          FilledButton.icon(
                            icon: const Icon(Icons.tune, size: 18),
                            label: const Text('Tùy chỉnh gói này'),
                            onPressed: () {
                              context.read<CartProvider>().applyAiRecommendation(rec);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const CustomizePackageScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          if (response.tips.isNotEmpty) ...[
            const Text(
              'Mẹo tối ưu sự kiện từ AI',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...response.tips.map(
              (tip) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline, size: 18, color: Colors.amber),
                    const SizedBox(width: 8),
                    Expanded(child: Text(tip)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
