import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/event_package_model.dart';
import '../../providers/cart_provider.dart';
import '../../services/payment_service.dart';
import '../../widgets/custom_button.dart';
import '../checkout/customize_package_screen.dart';

class PackageDetailScreen extends StatefulWidget {
  final EventPackageModel package;

  const PackageDetailScreen({super.key, required this.package});

  @override
  State<PackageDetailScreen> createState() => _PackageDetailScreenState();
}

class _PackageDetailScreenState extends State<PackageDetailScreen> {
  int _imageIndex = 0;
  bool _isFavorite = false;

  Future<void> _toggleFavorite() async {
    try {
      final result = await PaymentService().toggleFavorite(widget.package.id);
      if (!mounted) return;
      setState(() => _isFavorite = result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result ? 'Đã lưu gói vào Yêu thích' : 'Đã bỏ khỏi Yêu thích'),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final images = <String>[
      if (widget.package.imageUrl != null && widget.package.imageUrl!.isNotEmpty)
        widget.package.imageUrl!,
      'https://images.unsplash.com/photo-1511795409834-ef04bbd61622?w=800',
      'https://images.unsplash.com/photo-1505236858219-8359eb29e329?w=800',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.package.name),
        actions: [
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? Colors.red : null,
            ),
            onPressed: _toggleFavorite,
          ),
        ],
      ),
      body: ListView(
        children: [
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              SizedBox(
                height: 240,
                width: double.infinity,
                child: PageView.builder(
                  itemCount: images.length,
                  onPageChanged: (i) => setState(() => _imageIndex = i),
                  itemBuilder: (_, index) => CachedNetworkImage(
                    imageUrl: images[index],
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                      color: Colors.indigo.shade50,
                      child: const Icon(Icons.celebration, size: 72, color: Colors.indigo),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    images.length,
                    (i) => Container(
                      width: _imageIndex == i ? 18 : 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: _imageIndex == i ? Colors.white : Colors.white54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Chip(
                      label: Text('${widget.package.category} • ${widget.package.guestRange}'),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 20),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.package.rating} (128 đánh giá)',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.package.name,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  currencyFormat.format(widget.package.basePrice),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(widget.package.description, style: const TextStyle(fontSize: 15)),
                const SizedBox(height: 20),
                const Text(
                  'Hạng mục có sẵn trong gói:',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (widget.package.defaultItems.isEmpty)
                  const Text('Bao gồm trang thiết bị tiêu chuẩn theo mô tả.')
                else
                  ...widget.package.defaultItems.map(
                    (item) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.check_circle, color: Colors.green),
                      title: Text(item.name),
                      subtitle: Text(item.description),
                      trailing: Text('x${item.defaultQuantity}'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CustomButton(
            label: 'Tùy chỉnh & Đặt gói này',
            icon: Icons.tune,
            onPressed: () {
              context.read<CartProvider>().selectPackage(widget.package);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CustomizePackageScreen()),
              );
            },
          ),
        ),
      ),
    );
  }
}
