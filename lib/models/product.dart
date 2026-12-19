class ProductModel {
  final String id;
  final String name;
  final String description;
  final double price;
  final double? originalPrice;
  final String imageUrl;
  final List<String> images;
  final String supplierName;
  final String supplierCountry;
  final bool isVerified;
  final bool hasTradeAssurance;
  final double rating;
  final int reviewCount;
  final int minOrder;
  final String unit;
  final String category;
  final List<String> tags;
  final int stock;

  const ProductModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    this.originalPrice,
    required this.imageUrl,
    this.images = const [],
    required this.supplierName,
    required this.supplierCountry,
    this.isVerified = false,
    this.hasTradeAssurance = false,
    this.rating = 0.0,
    this.reviewCount = 0,
    this.minOrder = 1,
    this.unit = 'piece',
    required this.category,
    this.tags = const [],
    this.stock = 0,
  });

  double get discountPercent {
    if (originalPrice == null || originalPrice! <= price) return 0;
    return ((originalPrice! - price) / originalPrice! * 100).roundToDouble();
  }

  bool get isOnSale => originalPrice != null && originalPrice! > price;

  ProductModel copyWith({
    String? id,
    String? name,
    String? description,
    double? price,
    double? originalPrice,
    String? imageUrl,
    List<String>? images,
    String? supplierName,
    String? supplierCountry,
    bool? isVerified,
    bool? hasTradeAssurance,
    double? rating,
    int? reviewCount,
    int? minOrder,
    String? unit,
    String? category,
    List<String>? tags,
    int? stock,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      originalPrice: originalPrice ?? this.originalPrice,
      imageUrl: imageUrl ?? this.imageUrl,
      images: images ?? this.images,
      supplierName: supplierName ?? this.supplierName,
      supplierCountry: supplierCountry ?? this.supplierCountry,
      isVerified: isVerified ?? this.isVerified,
      hasTradeAssurance: hasTradeAssurance ?? this.hasTradeAssurance,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      minOrder: minOrder ?? this.minOrder,
      unit: unit ?? this.unit,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      stock: stock ?? this.stock,
    );
  }
}