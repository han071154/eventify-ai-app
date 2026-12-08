import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/ai_service.dart';
import '../../services/api_client.dart';
import '../checkout/customize_package_screen.dart';

class AiResultScreen extends StatelessWidget {
  final AiSuggestionResponse response;
  final String eventType;
  final int guestCount;
  final String style;

  const AiResultScreen({
    super.key,
    required this.response,
    this.eventType = 'Sự kiện',
    this.guestCount = 50,
    this.style = 'Hiện đại',
  });

  Future<void> _showTimelineSheet(BuildContext context, String packageName) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final slots = await AiService().generateTimeline(
        eventType: eventType,
        packageName: packageName,
        guestCount: guestCount,
        style: style,
      );
      if (!context.mounted) return;
      Navigator.pop(context); // close loader

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Kịch bản & Timeline gợi ý (AI)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (slots.isEmpty)
                const Text('Không có dữ liệu lịch trình.')
              else
                ...slots.map(
                  (s) => ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.indigo.shade50,
                      child: const Icon(Icons.schedule, color: Colors.indigo, size: 18),
                    ),
                    title: Text('${s.time} — ${s.title}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(s.description),
                  ),
                ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractErrorMessage(e))),
        );
      }
    }
  }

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
              child: Center(
                  child: Text('AI chưa tìm thấy gói phù hợp. Hãy thử điều chỉnh ngân sách.')),
            )
          else
            ...List.generate(response.recommendations.length, (index) {
              final rec = response.recommendations[index];
              final pkgName = rec.package?.name ?? 'Gói sự kiện';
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
                              pkgName,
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
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => _showTimelineSheet(context, pkgName),
                        icon: const Icon(Icons.timeline, size: 18),
                        label: const Text('Xem kịch bản & Timeline gợi ý'),
                      ),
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
