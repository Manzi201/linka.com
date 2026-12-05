class House {
  final String id;
  final String ownerId;
  final String title;
  final double price;
  final String location;
  final double? latitude;
  final double? longitude;
  final List<String> images;
  final String description;
  final String category;
  final int? bedrooms;
  final int? bathrooms;
  final double? area;
  final String? sellerPhone;
  final String? paymentMethod;
  final String? paymentAccount;
  final String? bankName;
  final bool isNegotiable;
  final DateTime createdAt;

  House({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.price,
    required this.location,
    this.latitude,
    this.longitude,
    required this.images,
    required this.description,
    required this.category,
    this.bedrooms,
    this.bathrooms,
    this.area,
    this.sellerPhone,
    this.paymentMethod,
    this.paymentAccount,
    this.bankName,
    this.isNegotiable = false,
    required this.createdAt,
  });

  factory House.fromJson(Map<String, dynamic> json) {
    return House(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      title: json['title'] as String,
      price: (json['price'] is String)
          ? double.parse(json['price'] as String)
          : (json['price'] as num).toDouble(),
      location: json['location'] as String,
      latitude: json['latitude'] != null ? (json['latitude'] as num).toDouble() : null,
      longitude: json['longitude'] != null ? (json['longitude'] as num).toDouble() : null,
      images: List<String>.from(json['images'] as List),
      description: json['description'] as String,
      category: json['category'] as String? ?? 'General',
      bedrooms: json['bedrooms'] is String
          ? int.tryParse(json['bedrooms'] as String)
          : json['bedrooms'] as int?,
      bathrooms: json['bathrooms'] is String
          ? int.tryParse(json['bathrooms'] as String)
          : json['bathrooms'] as int?,
      area: json['area'] == null
          ? null
          : (json['area'] is String)
              ? double.tryParse(json['area'] as String)
              : (json['area'] as num).toDouble(),
      sellerPhone: json['seller_phone'] as String?,
      paymentMethod: json['payment_method'] as String?,
      paymentAccount: json['payment_account'] as String?,
      bankName: json['bank_name'] as String?,
      isNegotiable: json['is_negotiable'] == true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'owner_id': ownerId,
        'title': title,
        'price': price,
        'location': location,
        'latitude': latitude,
        'longitude': longitude,
        'images': images,
        'description': description,
        'category': category,
        'bedrooms': bedrooms,
        'bathrooms': bathrooms,
        'area': area,
        'seller_phone': sellerPhone,
        'payment_method': paymentMethod,
        'payment_account': paymentAccount,
        'bank_name': bankName,
        'is_negotiable': isNegotiable,
        'created_at': createdAt.toIso8601String(),
      };
}

