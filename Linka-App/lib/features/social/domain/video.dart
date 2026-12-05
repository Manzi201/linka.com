class Video {
  final String id;
  final String userId;
  final String? username;
  final String? fullName;
  final String? location;
  final String? profileImage;
  final bool isVerified;
  final String videoUrl;
  final String thumbnail;
  final String caption;
  final int likes;
  final int views;
  final int comments;
  final String? songName;
  final String? link;
  final DateTime createdAt;

  Video({
    required this.id,
    required this.userId,
    this.username,
    this.fullName,
    this.location,
    this.profileImage,
    this.isVerified = false,
    required this.videoUrl,
    required this.thumbnail,
    required this.caption,
    required this.likes,
    required this.views,
    required this.comments,
    this.songName,
    this.link,
    required this.createdAt,
  });

  factory Video.fromJson(Map<String, dynamic> json) {
    final profileData = json['profiles'];
    Map<String, dynamic>? profile;

    if (profileData is List && profileData.isNotEmpty) {
      profile = profileData.first as Map<String, dynamic>;
    } else if (profileData is Map<String, dynamic>) {
      profile = profileData;
    }

    return Video(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      username: profile?['username'] as String?,
      fullName: profile?['full_name'] as String?,
      location: profile?['location'] as String?,
      profileImage: profile?['profile_image'] as String?,
      isVerified: profile?['is_verified'] as bool? ?? false,
      videoUrl: json['video_url'] as String,
      thumbnail: json['thumbnail'] ?? '',
      caption: json['caption'] ?? '',
      likes: json['likes'] as int? ?? 0,
      views: json['views'] as int? ?? 0,
      comments: json['comments'] as int? ?? 0,
      songName: json['song_name'] as String?,
      link: json['link'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

