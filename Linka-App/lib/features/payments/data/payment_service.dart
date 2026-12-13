import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Payment status returned after initiating a payment
enum PaymentStatus { pending, successful, failed, cancelled }

/// Result of a payment initiation
class PaymentInitResult {
  final bool success;
  final String? referenceId;
  final String? errorMessage;

  const PaymentInitResult({
    required this.success,
    this.referenceId,
    this.errorMessage,
  });
}

/// Result of a payment status poll
class PaymentStatusResult {
  final PaymentStatus status;
  final String? reason;
  final String? orderId;

  const PaymentStatusResult({
    required this.status,
    this.reason,
    this.orderId,
  });
}

class PaymentService {
  static final _supabase = Supabase.instance.client;

  // ─── Rwanda phone number validation ───────────────────────────────────────

  /// Returns true if the number belongs to MTN Rwanda (078x / 079x)
  static bool isMtnNumber(String phone) {
    final clean = _cleanPhone(phone);
    return clean.startsWith('78') || clean.startsWith('79');
  }

  /// Returns true if the number belongs to Airtel Rwanda (072x / 073x)
  static bool isAirtelNumber(String phone) {
    final clean = _cleanPhone(phone);
    return clean.startsWith('72') || clean.startsWith('73');
  }

  /// Detects provider from phone number ('MTN', 'AIRTEL', or null)
  static String? detectProvider(String phone) {
    if (isMtnNumber(phone)) return 'MTN';
    if (isAirtelNumber(phone)) return 'AIRTEL';
    return null;
  }

  /// Strips leading 0 or +250 to get local 9-digit number for prefix check
  static String _cleanPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('250')) return digits.substring(3);
    if (digits.startsWith('0')) return digits.substring(1);
    return digits;
  }

  // ─── Initiate payment ─────────────────────────────────────────────────────

  /// Initiates MTN MoMo RequestToPay.
  /// Returns a [PaymentInitResult] with referenceId if successful.
  static Future<PaymentInitResult> initiateMtnPayment({
    required String phone,
    required double amount,
    required String orderId,
    String currency = 'RWF',
  }) async {
    return _invokePaymentFunction(
      functionName: 'mtn-payment',
      phone: phone,
      amount: amount,
      orderId: orderId,
      currency: currency,
    );
  }

  /// Initiates Airtel Money payment request.
  static Future<PaymentInitResult> initiateAirtelPayment({
    required String phone,
    required double amount,
    required String orderId,
    String currency = 'RWF',
  }) async {
    return _invokePaymentFunction(
      functionName: 'airtel-payment',
      phone: phone,
      amount: amount,
      orderId: orderId,
      currency: currency,
    );
  }

  /// Auto-detects provider and calls the right function.
  static Future<PaymentInitResult> initiatePayment({
    required String phone,
    required double amount,
    required String orderId,
    String currency = 'RWF',
  }) async {
    final provider = detectProvider(phone);
    if (provider == null) {
      return const PaymentInitResult(
        success: false,
        errorMessage:
            'Invalid phone number. Use MTN (078x/079x) or Airtel (072x/073x).',
      );
    }
    if (provider == 'MTN') {
      return initiateMtnPayment(
          phone: phone, amount: amount, orderId: orderId, currency: currency);
    } else {
      return initiateAirtelPayment(
          phone: phone, amount: amount, orderId: orderId, currency: currency);
    }
  }

  // ─── Poll payment status ──────────────────────────────────────────────────

  /// Listens via Supabase Realtime + HTTP polling fallback.
  /// Instantly resolves when MTN/Airtel callback hits the DB.
  /// HTTP poll every [pollInterval] ensures sandbox reliability.
  static Stream<PaymentStatusResult> pollPaymentStatus({
    required String referenceId,
    Duration pollInterval = const Duration(seconds: 5),
    Duration timeout = const Duration(minutes: 3),
  }) {
    final controller = StreamController<PaymentStatusResult>();
    final deadline = DateTime.now().add(timeout);
    Timer? pollTimer;
    RealtimeChannel? realtimeChannel;
    bool resolved = false;

    void resolve(PaymentStatusResult result) {
      if (resolved) return;
      resolved = true;
      if (!controller.isClosed) controller.add(result);
      pollTimer?.cancel();
      realtimeChannel?.unsubscribe();
      Future.microtask(() {
        if (!controller.isClosed) controller.close();
      });
    }

    // ── 1. Supabase Realtime: fires instantly when callback updates DB ────────
    realtimeChannel = _supabase
        .channel('payment_$referenceId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'payments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: referenceId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final statusStr = row['status'] as String? ?? 'pending';
            final result = PaymentStatusResult(
              status: _parseStatus(statusStr),
              orderId: row['order_id'] as String?,
            );
            if (!controller.isClosed) controller.add(result);
            if (result.status != PaymentStatus.pending) resolve(result);
          },
        )
        .subscribe();

    // ── 2. HTTP polling every 5s (sandbox fallback) ───────────────────────────
    pollTimer = Timer.periodic(pollInterval, (_) async {
      if (resolved) return;
      if (DateTime.now().isAfter(deadline)) {
        resolve(const PaymentStatusResult(
          status: PaymentStatus.failed,
          reason: 'Igihe cyarangiye. Ongera ugerageze.',
        ));
        return;
      }
      try {
        final result = await checkPaymentStatus(referenceId: referenceId);
        if (!controller.isClosed) controller.add(result);
        if (result.status != PaymentStatus.pending) resolve(result);
      } catch (e) {
        debugPrint('Poll fallback error: $e');
      }
    });

    controller.onCancel = () {
      resolved = true;
      pollTimer?.cancel();
      realtimeChannel?.unsubscribe();
    };

    return controller.stream;
  }

  /// Single HTTP check of payment status via Edge Function.
  static Future<PaymentStatusResult> checkPaymentStatus({
    required String referenceId,
  }) async {
    try {
      final response = await _supabase.functions.invoke(
        'payment-status',
        method: HttpMethod.get,
        headers: {'Content-Type': 'application/json'},
        queryParameters: {'referenceId': referenceId},
      );

      final data = response.data as Map<String, dynamic>;
      final statusStr = data['status'] as String? ?? 'pending';

      return PaymentStatusResult(
        status: _parseStatus(statusStr),
        reason: data['reason'] as String?,
        orderId: data['orderId'] as String?,
      );
    } catch (e) {
      debugPrint('checkPaymentStatus error: $e');
      return const PaymentStatusResult(status: PaymentStatus.pending);
    }
  }

  // ─── Internal helpers ─────────────────────────────────────────────────────

  static Future<PaymentInitResult> _invokePaymentFunction({
    required String functionName,
    required String phone,
    required double amount,
    required String orderId,
    required String currency,
  }) async {
    try {
      final response = await _supabase.functions.invoke(
        functionName,
        body: {
          'phone': phone,
          'amount': amount,
          'orderId': orderId,
          'currency': currency,
          'payerMessage': 'Linka Purchase',
          'payeeNote': 'Order $orderId',
        },
      );

      final data = response.data as Map<String, dynamic>;

      if (data['success'] == true && data['referenceId'] != null) {
        return PaymentInitResult(
          success: true,
          referenceId: data['referenceId'] as String,
        );
      }

      return PaymentInitResult(
        success: false,
        errorMessage: data['error'] as String? ?? 'Unknown payment error',
      );
    } on FunctionException catch (e) {
      debugPrint('$functionName error: ${e.details}');
      return PaymentInitResult(
        success: false,
        errorMessage: e.details?.toString() ?? 'Payment service unavailable',
      );
    } catch (e) {
      debugPrint('$functionName unexpected error: $e');
      return PaymentInitResult(
        success: false,
        errorMessage: 'Unexpected error: $e',
      );
    }
  }

  static PaymentStatus _parseStatus(String status) {
    switch (status.toLowerCase()) {
      case 'successful':
      case 'success':
        return PaymentStatus.successful;
      case 'failed':
      case 'failure':
        return PaymentStatus.failed;
      case 'cancelled':
        return PaymentStatus.cancelled;
      default:
        return PaymentStatus.pending;
    }
  }

  // ─── Validation helper used by tests ──────────────────────────────────────

  /// Validates phone + amount + provider without hitting the network.
  /// Returns true only when:
  ///  - phone is 10 digits (Rwanda local format: 07xxxxxxxx)
  ///  - amount > 0
  ///  - provider prefix matches the given provider name
  static Future<bool> processMobileMoneyPayment({
    required String phoneNumber,
    required double amount,
    required String provider,
  }) async {
    // Amount must be positive
    if (amount <= 0) return false;

    // Phone must be exactly 10 digits
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) return false;

    // Validate provider prefix match
    final detectedProvider = detectProvider(phoneNumber);
    if (detectedProvider == null) return false;

    return detectedProvider.toUpperCase() == provider.toUpperCase();
  }
}
