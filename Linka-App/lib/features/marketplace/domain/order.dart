class Order {
  final String id;
  final String buyerId;
  final String sellerId;
  final String productId;
  final String status;
  final String buyerPhone;
  final double? lat;
  final double? lng;
  final String? address;
  final DateTime createdAt;
  final int quantity;
  final String? selectedImage;
  final String? selectedSize;
  final String? deliveryChoice;
  // Payment fields
  final String? paymentId;
  final String paymentStatus;

  Order({
    required this.id,
    required this.buyerId,
    required this.sellerId,
    required this.productId,
    this.status = 'pending',
    required this.buyerPhone,
    this.lat,
    this.lng,
    this.address,
    required this.createdAt,
    this.quantity = 1,
    this.selectedImage,
    this.selectedSize,
    this.deliveryChoice,
    this.paymentId,
    this.paymentStatus = 'unpaid',
  });

  bool get isPaid => paymentStatus == 'paid' || status == 'paid';

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'],
      buyerId: json['buyer_id'],
      sellerId: json['seller_id'],
      productId: json['product_id'],
      status: json['status'] ?? 'pending',
      buyerPhone: json['buyer_phone'] ?? '',
      lat: (json['buyer_location_lat'] as num?)?.toDouble(),
      lng: (json['buyer_location_lng'] as num?)?.toDouble(),
      address: json['buyer_address'],
      createdAt: DateTime.parse(json['created_at']),
      quantity: json['quantity'] ?? 1,
      selectedImage: json['selected_image'],
      selectedSize: json['selected_size'],
      deliveryChoice: json['delivery_choice'],
      paymentId: json['payment_id'],
      paymentStatus: json['payment_status'] ?? 'unpaid',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'buyer_id': buyerId,
        'seller_id': sellerId,
        'product_id': productId,
        'status': status,
        'buyer_phone': buyerPhone,
        'buyer_location_lat': lat,
        'buyer_location_lng': lng,
        'buyer_address': address,
        'quantity': quantity,
        'selected_image': selectedImage,
        'selected_size': selectedSize,
        'delivery_choice': deliveryChoice,
        'payment_status': paymentStatus,
      };

  Order copyWith({String? status, String? paymentStatus, String? paymentId}) {
    return Order(
      id: id,
      buyerId: buyerId,
      sellerId: sellerId,
      productId: productId,
      status: status ?? this.status,
      buyerPhone: buyerPhone,
      lat: lat,
      lng: lng,
      address: address,
      createdAt: createdAt,
      quantity: quantity,
      selectedImage: selectedImage,
      selectedSize: selectedSize,
      deliveryChoice: deliveryChoice,
      paymentId: paymentId ?? this.paymentId,
      paymentStatus: paymentStatus ?? this.paymentStatus,
    );
  }
}

