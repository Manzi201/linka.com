class Withdrawal {
  final String id;
  final String userId;
  final double amount;
  final String method; // 'momo' or 'airtel'
  final String status; // 'pending', 'completed', 'failed', 'paid', 'rejected'
  final String phone;
  final String source; // 'earnings', 'rewards'
  final List<String>? claimIds;
  final DateTime createdAt;

  Withdrawal({
    required this.id,
    required this.userId,
    required this.amount,
    required this.method,
    required this.status,
    required this.phone,
    this.source = 'earnings',
    this.claimIds,
    required this.createdAt,
  });

  factory Withdrawal.fromJson(Map<String, dynamic> json) {
    return Withdrawal(
      id: json['id'],
      userId: json['user_id'],
      amount: (json['amount'] as num).toDouble(),
      method: json['method'],
      status: json['status'],
      phone: json['phone'] ?? '',
      source: json['source'] ?? 'earnings',
      claimIds: json['claim_ids'] != null
          ? List<String>.from(json['claim_ids'])
          : null,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'amount': amount,
      'method': method,
      'status': status,
      'phone': phone,
      'source': source,
      'claim_ids': claimIds,
    };
  }
}

