enum AdType { banner, video, sponsoredPost, featuredListing }

class Ad {
  final String id;
  final String userId;
  final String title;
  final String imageUrl;
  final String? targetUrl;
  final AdType type;
  final double budget;
  final DateTime startDate;
  final DateTime endDate;
  final bool isActive;

  Ad({
    required this.id,
    required this.userId,
    required this.title,
    required this.imageUrl,
    this.targetUrl,
    required this.type,
    required this.budget,
    required this.startDate,
    required this.endDate,
    this.isActive = true,
  });

  factory Ad.fromJson(Map<String, dynamic> json) {
    return Ad(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      imageUrl: json['image_url'] as String,
      targetUrl: json['target_url'] as String?,
      type: AdType.values
          .firstWhere((e) => e.toString().split('.').last == json['type']),
      budget: (json['budget'] as num).toDouble(),
      startDate: DateTime.parse(json['start_date'] as String).toLocal(),
      endDate: DateTime.parse(json['end_date'] as String).toLocal(),
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'title': title,
        'image_url': imageUrl,
        'target_url': targetUrl,
        'type': type.toString().split('.').last,
        'budget': budget,
        'start_date': startDate.toUtc().toIso8601String(),
        'end_date': endDate.toUtc().toIso8601String(),
        'is_active': isActive,
      };
}

