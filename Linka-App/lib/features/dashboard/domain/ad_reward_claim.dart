enum AdRewardStatus { pending, approved, rejected, withdrawn, paid }

class AdRewardClaim {
  final String id;
  final String userId;
  final String adId;
  final String screenshotUrl;
  final AdRewardStatus status;
  final double amount;
  final String ipAddress;
  final DateTime createdAt;
  final DateTime? verifiedAt;
  final String? adminNotes;
  final String? username; // Joined from profiles
  final String? adTitle; // Joined from ads

  AdRewardClaim({
    required this.id,
    required this.userId,
    required this.adId,
    required this.screenshotUrl,
    required this.status,
    required this.amount,
    required this.ipAddress,
    required this.createdAt,
    this.verifiedAt,
    this.adminNotes,
    this.username,
    this.adTitle,
  });

  factory AdRewardClaim.fromJson(Map<String, dynamic> json) {
    return AdRewardClaim(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      adId: json['ad_id'] as String,
      screenshotUrl: json['screenshot_url'] as String,
      status: AdRewardStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => AdRewardStatus.pending,
      ),
      amount: (json['amount'] as num).toDouble(),
      ipAddress: json['ip_address'] as String? ?? '0.0.0.0',
      createdAt: DateTime.parse(json['created_at'] as String),
      verifiedAt: json['verified_at'] != null
          ? DateTime.parse(json['verified_at'] as String)
          : null,
      adminNotes: json['admin_notes'] as String?,
      username: json['profiles']?['username'] as String?,
      adTitle: json['ads']?['title'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'ad_id': adId,
        'screenshot_url': screenshotUrl,
        'status': status.name,
        'amount': amount,
        'ip_address': ipAddress,
        'created_at': createdAt.toIso8601String(),
        'verified_at': verifiedAt?.toIso8601String(),
        'admin_notes': adminNotes,
      };
}

