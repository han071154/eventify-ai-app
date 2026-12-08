class ServiceItemModel {
  final String id;
  final String name;
  final String category;
  final String description;
  final double unitPrice;
  final String unit;
  final String? imageUrl;
  final int defaultQuantity;

  ServiceItemModel({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.unitPrice,
    required this.unit,
    this.imageUrl,
    this.defaultQuantity = 1,
  });

  factory ServiceItemModel.fromJson(Map<String, dynamic> json) {
    return ServiceItemModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      unitPrice: double.tryParse((json['unit_price'] ?? 0).toString()) ?? 0,
      unit: (json['unit'] ?? 'gói').toString(),
      imageUrl: json['image_url']?.toString(),
      defaultQuantity: int.tryParse((json['quantity'] ?? 1).toString()) ?? 1,
    );
  }
}
