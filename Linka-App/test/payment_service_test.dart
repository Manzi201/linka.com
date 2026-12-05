import 'package:flutter_test/flutter_test.dart';
import 'package:linka_app/features/payments/data/payment_service.dart';

void main() {
  group('PaymentService - Rwandan Mobile Money Validation', () {
    test('Valid MTN Number (078...) should return true', () async {
      final result = await PaymentService.processMobileMoneyPayment(
        phoneNumber: '0781234567',
        amount: 5000,
        provider: 'MTN',
      );
      expect(result, isTrue);
    });

    test('Valid Airtel Number (072...) should return true', () async {
      final result = await PaymentService.processMobileMoneyPayment(
        phoneNumber: '0721234567',
        amount: 5000,
        provider: 'Airtel',
      );
      expect(result, isTrue);
    });

    test('Invalid Prefix for MTN should return false', () async {
      final result = await PaymentService.processMobileMoneyPayment(
        phoneNumber: '0731234567', // Actually an Airtel prefix
        amount: 5000,
        provider: 'MTN',
      );
      expect(result, isFalse);
    });

    test('Short phone number should return false', () async {
      final result = await PaymentService.processMobileMoneyPayment(
        phoneNumber: '078123',
        amount: 5000,
        provider: 'MTN',
      );
      expect(result, isFalse);
    });

    test('Negative amount should return false', () async {
      final result = await PaymentService.processMobileMoneyPayment(
        phoneNumber: '0781234567',
        amount: -100,
        provider: 'MTN',
      );
      expect(result, isFalse);
    });
  });
}
