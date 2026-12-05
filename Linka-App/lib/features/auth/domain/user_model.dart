class LinkaUser {
  final String id;
  final String username;
  final String phone;
  final String email;
  final String? profileImageUrl;
  final int followersCount;
  final int followingCount;
  final DateTime createdAt;

  LinkaUser({
    required this.id,
    required this.username,
    required this.phone,
    required this.email,
    this.profileImageUrl,
    this.followersCount = 0,
    this.followingCount = 0,
    required this.createdAt,
  });

  factory LinkaUser.fromJson(Map<String, dynamic> json) {
    return LinkaUser(
      id: json['id'] as String,
      username: json['username'] as String,
      phone: json['phone'] as String,
      email: json['email'] as String,
      profileImageUrl: json['profile_image'] as String?,
      followersCount: json['followers_count'] ?? 0,
      followingCount: json['following_count'] ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'phone': phone,
        'email': email,
        'profile_image': profileImageUrl,
        'followers_count': followersCount,
        'following_count': followingCount,
        'created_at': createdAt.toIso8601String(),
      };
}

