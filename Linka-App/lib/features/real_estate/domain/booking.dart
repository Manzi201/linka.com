class Booking {
  final String id;
  final String userId;
  final String ownerId;
  final String houseId;
  final String status;
  final String userPhone;
  final double? lat;
  final double? lng;
  final String? address;
  final DateTime createdAt;

  Booking({
    required this.id,
    required this.userId,
    required this.ownerId,
    required this.houseId,
    this.status = 'pending',
    required this.userPhone,
    this.lat,
    this.lng,
    this.address,
    required this.createdAt,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'],
      userId: json['user_id'],
      ownerId: json['owner_id'],
      houseId: json['house_id'],
      status: json['status'],
      userPhone: json['user_phone'],
      lat: (json['user_location_lat'] as num?)?.toDouble(),
      lng: (json['user_location_lng'] as num?)?.toDouble(),
      address: json['user_address'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'owner_id': ownerId,
        'house_id': houseId,
        'status': status,
        'user_phone': userPhone,
        'user_location_lat': lat,
        'user_location_lng': lng,
        'user_address': address,
      };
}

