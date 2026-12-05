class Product {
  final String id;
  final String sellerId;
  final String name;
  final double price;
  final double? oldPrice;
  final int? stockQuantity;
  final String description;
  final List<String> images;
  final String? location;
  final double? latitude;
  final double? longitude;
  final String category;
  final String? subcategory;
  final bool isFeatured;
  final DateTime createdAt;
  final String? sellerPhone;
  final String? paymentMethod;
  final String? paymentAccount;
  final String? bankName;
  final bool isNegotiable;
  final List<String> availableSizes;
  final List<String> deliveryOptions;

  Product({
    required this.id,
    required this.sellerId,
    required this.name,
    required this.price,
    this.oldPrice,
    this.stockQuantity,
    required this.description,
    required this.images,
    this.location,
    this.latitude,
    this.longitude,
    required this.category,
    this.subcategory,
    this.isFeatured = false,
    required this.createdAt,
    this.sellerPhone,
    this.paymentMethod,
    this.paymentAccount,
    this.bankName,
    this.isNegotiable = false,
    this.availableSizes = const [],
    this.deliveryOptions = const ['Delivery', 'Pickup'],
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      sellerId: json['seller_id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      oldPrice: json['old_price'] != null ? (json['old_price'] as num).toDouble() : null,
      stockQuantity: json['stock_quantity'] != null ? (json['stock_quantity'] as num).toInt() : null,
      description: json['description'] as String? ?? '',
      images: List<String>.from(json['images'] as List? ?? []),
      location: json['location'] as String?,
      latitude: json['latitude'] != null ? (json['latitude'] as num).toDouble() : null,
      longitude: json['longitude'] != null ? (json['longitude'] as num).toDouble() : null,
      category: json['category'] as String? ?? 'General',
      subcategory: json['subcategory'] as String?,
      isFeatured: json['is_featured'] == true,
      createdAt: DateTime.parse(json['created_at'] as String),
      sellerPhone: json['seller_phone'] as String?,
      paymentMethod: json['payment_method'] as String?,
      paymentAccount: json['payment_account'] as String?,
      bankName: json['bank_name'] as String?,
      isNegotiable: json['is_negotiable'] == true,
      availableSizes: List<String>.from(json['available_sizes'] as List? ?? []),
      deliveryOptions: List<String>.from(json['delivery_options'] as List? ?? ['Delivery', 'Pickup']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seller_id': sellerId,
        'name': name,
        'price': price,
        if (oldPrice != null) 'old_price': oldPrice,
        if (stockQuantity != null) 'stock_quantity': stockQuantity,
        'description': description,
        'images': images,
        'location': location,
        'latitude': latitude,
        'longitude': longitude,
        'category': category,
        'subcategory': subcategory,
        'is_featured': isFeatured,
        'created_at': createdAt.toIso8601String(),
        'seller_phone': sellerPhone,
        'payment_method': paymentMethod,
        'payment_account': paymentAccount,
        'bank_name': bankName,
        'is_negotiable': isNegotiable,
        'available_sizes': availableSizes,
        'delivery_options': deliveryOptions,
      };
}

