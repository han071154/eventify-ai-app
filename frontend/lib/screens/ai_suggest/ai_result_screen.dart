import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/format_utils.dart';
import '../../config/pdf_helper.dart';
import '../../providers/cart_provider.dart';
import '../../services/ai_service.dart';
import '../../services/api_client.dart';
import '../../widgets/empty_state_view.dart';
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
    this.style = 'Sang trọng',
  });

  Future<void> _showTimelineSheet(BuildContext context, String packageName) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final res = await AiService().generateTimeline(
        eventType: eventType,
        packageName: packageName,
        guestCount: guestCount,
        style: style,
      );
      if (!context.mounted) return;
      Navigator.pop(context);

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppTheme.creamBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.76,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(res.title, style: AppTheme.serifTitle(fontSize: 19)),
                  ),
                  FilledButton.icon(
                    onPressed: () => PdfHelper.exportTimelinePdf(
                      timeline: res,
                      packageName: packageName,
                      guestCount: guestCount,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Xuất PDF'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...res.slots.map(
                (s) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.creamYellow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.schedule, color: AppTheme.champagneGold, size: 18),
                    ),
                    title: Text('${s.time} — ${s.title}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text(s.description, style: const TextStyle(fontSize: 12.5)),
                  ),
                ),
              ),
              if (res.checklistPrep.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Việc cần chuẩn bị trước sự kiện',
                    style: AppTheme.serifTitle(fontSize: 16)),
                const SizedBox(height: 8),
                ...res.checklistPrep.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline,
                            size: 18, color: AppTheme.forestGreen),
                        const SizedBox(width: 8),
                        Expanded(child: Text(item, style: const TextStyle(fontSize: 13))),
                      ],
                    ),
                  ),
                ),
              ],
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
    return Scaffold(
      appBar: AppBar(title: const Text('Phương án từ AI')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (response.recommendations.isEmpty)
            const EmptyStateView(
              icon: Icons.auto_awesome_outlined,
              title: 'Chưa tìm thấy gói phù hợp',
              subtitle: 'Hãy thử tăng nhẹ ngân sách hoặc đổi loại sự kiện.',
            )
          else
            ...List.generate(response.recommendations.length, (index) {
              final rec = response.recommendations[index];
              final pkgName = rec.package?.name ?? 'Gói sự kiện đề xuất';
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppTheme.charcoal,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: AppTheme.champagneBright,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              pkgName,
                              style: AppTheme.serifTitle(fontSize: 18),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.creamYellow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.champagneGold.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LÝ DO AI ĐỀ XUẤT',
                              style: TextStyle(
                                fontSize: 10.5,
                                letterSpacing: 1.0,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.champagneGold,
                              ),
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
                            '• ${e.item.name} (x${e.quantity}) — ${FormatUtils.currency(e.item.unitPrice * e.quantity)}',
                            style: const TextStyle(fontSize: 12.5, color: AppTheme.warmGray),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _showTimelineSheet(context, pkgName),
                          icon: const Icon(Icons.timeline, size: 18),
                          label: const Text('Tạo kịch bản & Timeline chi tiết'),
                        ),
                      ),
                      const Divider(height: 22, color: AppTheme.stoneBorder),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Tổng ước tính',
                                  style: TextStyle(fontSize: 11.5, color: AppTheme.warmGray)),
                              Text(
                                FormatUtils.currency(rec.estimatedTotal),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.charcoal,
                                ),
                              ),
                            ],
                          ),
                          FilledButton.icon(
                            icon: const Icon(Icons.tune, size: 17),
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
            Text('Mẹo tối ưu từ AI', style: AppTheme.serifTitle(fontSize: 17)),
            const SizedBox(height: 8),
            ...response.tips.map(
              (tip) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline, size: 18, color: AppTheme.champagneGold),
                    const SizedBox(width: 8),
                    Expanded(child: Text(tip, style: const TextStyle(fontSize: 13))),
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
