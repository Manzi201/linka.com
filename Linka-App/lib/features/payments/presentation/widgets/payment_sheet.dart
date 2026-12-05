// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/payment_service.dart';

/// Bottom sheet that handles the full Mobile Money payment flow:
/// 1. User enters phone number
/// 2. App sends RequestToPay to MTN/Airtel
/// 3. Sheet shows "waiting" UI while polling status
/// 4. Resolves with success/failure
class PaymentSheet extends StatefulWidget {
  final double amount;
  final String itemName;
  final String orderId;

  const PaymentSheet({
    super.key,
    required this.amount,
    required this.itemName,
    required this.orderId,
  });

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet>
    with TickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  _SheetState _state = _SheetState.input;
  String? _errorMessage;
  String? _detectedProvider;
  StreamSubscription<PaymentStatusResult>? _pollSubscription;

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _pollSubscription?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  // ─── Phone number detection ───────────────────────────────────────────────

  void _onPhoneChanged(String value) {
    final provider = PaymentService.detectProvider(value);
    if (mounted) setState(() => _detectedProvider = provider);
  }

  String? _validatePhone(String? value) {
    if (value == null || value.isEmpty) return 'Injiza nimero ya telefone';
    final provider = PaymentService.detectProvider(value);
    if (provider == null) {
      return 'Nimero ntabwo izi. Koresha MTN (078x/079x) cyangwa Airtel (072x/073x)';
    }
    return null;
  }

  // ─── Payment flow ─────────────────────────────────────────────────────────

  Future<void> _initiatePayment() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _state = _SheetState.processing;
      _errorMessage = null;
    });

    final phone = _phoneController.text.trim();
    final result = await PaymentService.initiatePayment(
      phone: phone,
      amount: widget.amount,
      orderId: widget.orderId,
    );

    if (!mounted) return;

    if (!result.success || result.referenceId == null) {
      setState(() {
        _state = _SheetState.input;
        _errorMessage = result.errorMessage ?? 'Hari ikibazo. Ongera ugerageze.';
      });
      return;
    }

    // Payment sent — now wait for user to approve on phone
    setState(() => _state = _SheetState.waiting);
    _startPolling(result.referenceId!);
  }

  void _startPolling(String referenceId) {
    _pollSubscription = PaymentService.pollPaymentStatus(
      referenceId: referenceId,
      pollInterval: const Duration(seconds: 5),
      timeout: const Duration(minutes: 3),
    ).listen(
      (statusResult) {
        if (!mounted) return;

        if (statusResult.status == PaymentStatus.successful) {
          setState(() => _state = _SheetState.success);
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) Navigator.pop(context, true); // return true = paid
          });
        } else if (statusResult.status == PaymentStatus.failed ||
            statusResult.status == PaymentStatus.cancelled) {
          setState(() {
            _state = _SheetState.failed;
            _errorMessage =
                statusResult.reason ?? 'Ubwishyu bunaniye. Ongera ugerageze.';
          });
        }
        // pending → keep showing waiting UI
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _state = _SheetState.failed;
            _errorMessage = 'Hari ikibazo cya network. Ongera ugerageze.';
          });
        }
      },
    );
  }

  void _resetToInput() {
    _pollSubscription?.cancel();
    setState(() {
      _state = _SheetState.input;
      _errorMessage = null;
    });
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 24,
        right: 24,
        top: 20,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: _buildCurrentState(theme),
      ),
    );
  }

  Widget _buildCurrentState(ThemeData theme) {
    switch (_state) {
      case _SheetState.input:
        return _buildInputState(theme);
      case _SheetState.processing:
        return _buildProcessingState(theme);
      case _SheetState.waiting:
        return _buildWaitingState(theme);
      case _SheetState.success:
        return _buildSuccessState(theme);
      case _SheetState.failed:
        return _buildFailedState(theme);
    }
  }

  // ── Input state ────────────────────────────────────────────────────────────
  Widget _buildInputState(ThemeData theme) {
    return Column(
      key: const ValueKey('input'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHandle(),
        const SizedBox(height: 16),
        _buildHeader(theme),
        const SizedBox(height: 24),
        _buildAmountBadge(theme),
        const SizedBox(height: 24),
        Form(
          key: _formKey,
          child: Column(
            children: [
              _buildPhoneField(theme),
              if (_detectedProvider != null) ...[
                const SizedBox(height: 8),
                _buildProviderChip(_detectedProvider!),
              ],
            ],
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _buildErrorBanner(_errorMessage!),
        ],
        const SizedBox(height: 24),
        _buildPayButton(theme),
        const SizedBox(height: 8),
        _buildSecureNote(),
      ],
    );
  }

  // ── Processing state ───────────────────────────────────────────────────────
  Widget _buildProcessingState(ThemeData theme) {
    return SizedBox(
      key: const ValueKey('processing'),
      height: 220,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            strokeWidth: 3,
            color: Color(0xFF1E3A8A),
          ),
          const SizedBox(height: 20),
          Text(
            'Twohereza ibisabwa...',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  // ── Waiting state (user must approve on phone) ─────────────────────────────
  Widget _buildWaitingState(ThemeData theme) {
    return Column(
      key: const ValueKey('waiting'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHandle(),
        const SizedBox(height: 24),
        AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            return Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1E3A8A)
                    .withOpacity(0.1 + 0.1 * _pulseController.value),
              ),
              child: const Icon(
                Icons.phone_android_rounded,
                size: 40,
                color: Color(0xFF1E3A8A),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Reba telefone yawe!',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Ibisabwa by\'ubwishyu byoherejwe kuri\n${_phoneController.text.trim()}.\nEmeza inyuma yo kwinjira kode yawe ya PIN.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 24),
        _buildAmountBadge(theme),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _resetToInput,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Guhagarika',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF7A00), Color(0xFFFF008A)],
                  ),
                ),
                child: ElevatedButton(
                  onPressed: null, // disabled while waiting
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('Gutekereza...',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  // ── Success state ──────────────────────────────────────────────────────────
  Widget _buildSuccessState(ThemeData theme) {
    return SizedBox(
      key: const ValueKey('success'),
      height: 280,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF10B981),
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
          ),
          const SizedBox(height: 20),
          const Text(
            'Ubwishyu Bwagenze Neza!',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFF10B981),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Urakoze. Itegeko lyawe ryemejwe.',
            style: TextStyle(
              fontSize: 14,
              color: theme.colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  // ── Failed state ───────────────────────────────────────────────────────────
  Widget _buildFailedState(ThemeData theme) {
    return Column(
      key: const ValueKey('failed'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHandle(),
        const SizedBox(height: 24),
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.red.withOpacity(0.1),
          ),
          child: const Icon(Icons.close_rounded, color: Colors.red, size: 40),
        ),
        const SizedBox(height: 16),
        const Text(
          'Ubwishyu Bunaniye',
          style: TextStyle(
              fontSize: 20, fontWeight: FontWeight.w900, color: Colors.red),
        ),
        const SizedBox(height: 8),
        Text(
          _errorMessage ?? 'Hari ikibazo. Ongera ugerageze.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: theme.colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7A00), Color(0xFFFF008A)],
              ),
            ),
            child: ElevatedButton(
              onPressed: _resetToInput,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Ongera Ugerageze',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  // ─── Shared widgets ────────────────────────────────────────────────────────

  Widget _buildHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.3),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Column(
      children: [
        Text(
          'Ishyura ${widget.itemName}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Mobile Money - MTN cyangwa Airtel',
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withOpacity(0.5),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildAmountBadge(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.payments_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Text(
            '${widget.amount.toStringAsFixed(0)} RWF',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneField(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return TextFormField(
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      onChanged: _onPhoneChanged,
      validator: _validatePhone,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        hintText: '078... cyangwa 072...',
        labelText: 'Nimero ya Mobile Money',
        prefixIcon: const Icon(Icons.phone_android_rounded),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 2),
        ),
      ),
    );
  }

  Widget _buildProviderChip(String provider) {
    final isMtn = provider == 'MTN';
    return Row(
      children: [
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: isMtn
                ? const Color(0xFFFFCC00).withOpacity(0.15)
                : const Color(0xFFFF0000).withOpacity(0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isMtn ? const Color(0xFFFFCC00) : const Color(0xFFFF4444),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: 13,
                color: isMtn ? const Color(0xFFD4A000) : const Color(0xFFCC0000),
              ),
              const SizedBox(width: 5),
              Text(
                isMtn ? 'MTN MoMo' : 'Airtel Money',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color:
                      isMtn ? const Color(0xFFD4A000) : const Color(0xFFCC0000),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                  fontSize: 12, color: Colors.red, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPayButton(ThemeData theme) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFFFF7A00), Color(0xFFFF008A)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF7A00).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _initiatePayment,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.payments_rounded, size: 20),
            SizedBox(width: 8),
            Text('Ishyura Ubu',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
      ),
    );
  }

  Widget _buildSecureNote() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline_rounded,
            size: 12, color: Colors.grey.withOpacity(0.6)),
        const SizedBox(width: 4),
        Text(
          'Umutekano wukinguye na Supabase & MTN/Airtel',
          style: TextStyle(
              fontSize: 11,
              color: Colors.grey.withOpacity(0.6),
              fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

enum _SheetState { input, processing, waiting, success, failed }
