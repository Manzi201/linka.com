class Post {
  final String id;
  final String userId;
  final String? username;
  final String? profileImage;
  final String? location;
  final bool isVerified;
  final bool isFeatured;
  final String? content;
  final List<String> mediaUrls;
  final String mediaType; // 'image', 'video', 'reel', 'live'
  final bool isLive;
  final int likesCount;
  final int commentsCount;
  final DateTime createdAt;

  Post({
    required this.id,
    required this.userId,
    this.username,
    this.profileImage,
    this.location,
    this.isVerified = false,
    this.isFeatured = false,
    this.content,
    required this.mediaUrls,
    required this.mediaType,
    this.isLive = false,
    this.likesCount = 0,
    this.commentsCount = 0,
    required this.createdAt,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'];
    return Post(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      username: profile?['username'] as String?,
      profileImage: profile?['profile_image'] as String?,
      location: profile?['location'] as String?,
      isVerified: profile?['is_verified'] as bool? ?? false,
      isFeatured:
          json['is_featured'] as bool? ?? false, // Post itself can be featured
      content: json['content'] as String?,
      mediaUrls: List<String>.from(json['media_urls'] as List? ?? []),
      mediaType: json['media_type'] as String? ?? 'image',
      isLive: json['is_live'] as bool? ?? false,
      likesCount: json['likes_count'] as int? ?? 0,
      commentsCount: json['comments_count'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'content': content,
        'media_urls': mediaUrls,
        'media_type': mediaType,
        'is_live': isLive,
        'likes_count': likesCount,
        'comments_count': commentsCount,
        'created_at': createdAt.toIso8601String(),
      };
}

