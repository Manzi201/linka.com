class SellerStats {
  final double totalEarnings;
  final double rewardEarnings;
  final int activeProducts;
  final int activeHouses;
  final int totalViews;
  final int totalAdClicks;
  final String role;
  final bool isVerified;
  final bool hasPendingApplication;
  final bool hasRejectedApplication;
  final String? lastApplicationStatus;

  SellerStats({
    required this.totalEarnings,
    this.rewardEarnings = 0,
    required this.activeProducts,
    required this.activeHouses,
    required this.totalViews,
    required this.totalAdClicks,
    this.role = 'user',
    this.isVerified = false,
    this.hasPendingApplication = false,
    this.hasRejectedApplication = false,
    this.lastApplicationStatus,
  });

  double get combinedEarnings => totalEarnings + rewardEarnings;
}

