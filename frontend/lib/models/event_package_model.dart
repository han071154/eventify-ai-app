import 'service_item_model.dart';

class EventPackageModel {
  final String id;
  final String name;
  final String category;
  final String description;
  final double basePrice;
  final double rating;
  final String guestRange;
  final String? imageUrl;
  final List<ServiceItemModel> defaultItems;

  EventPackageModel({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.basePrice,
    this.rating = 4.9,
    this.guestRange = '50–150 khách',
    this.imageUrl,
    this.defaultItems = const [],
  });

  factory EventPackageModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['default_items'] as List<dynamic>? ?? [];
    return EventPackageModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      basePrice: double.tryParse((json['base_price'] ?? 0).toString()) ?? 0,
      rating: double.tryParse((json['rating'] ?? 4.9).toString()) ?? 4.9,
      guestRange: (json['guest_range'] ?? '50–150 khách').toString(),
      imageUrl: json['image_url']?.toString(),
      defaultItems: rawItems
          .map((e) => ServiceItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
