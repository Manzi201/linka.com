import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/cart_provider.dart';


class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartItems = ref.watch(cartProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    double subtotal = cartItems.fold(
        0, (sum, item) => sum + (item.product.price * item.quantity));
    double serviceFee = subtotal * 0.02;
    double total = subtotal + serviceFee;

    return Scaffold(
      appBar: AppBar(
        
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              size: 20, color: theme.colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('My Cart',
            style: TextStyle(
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onSurface,
                fontSize: 18,
                letterSpacing: -0.5)),
        centerTitle: true,
        actions: [
          if (cartItems.isNotEmpty)
            TextButton(
              onPressed: () => ref.read(cartProvider.notifier).clearCart(),
              child: const Text('Clear',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: cartItems.isEmpty
          ? _buildEmptyState(theme)
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(20),
                    physics: const BouncingScrollPhysics(),
                    itemCount: cartItems.length,
                    itemBuilder: (context, index) {
                      final item = cartItems[index];
                      return _buildCartItem(
                          context, ref, item, theme, isDark);
                    },
                  ),
                ),
                _buildOrderSummary(context, ref, subtotal, serviceFee, total,
                    cartItems, theme, isDark),
              ],
            ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_cart_outlined,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.1)),
          const SizedBox(height: 24),
          Text('Your cart is empty',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.onSurface)),
          const SizedBox(height: 8),
          Text('Looks like you haven\'t added any items yet.',
              style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
        ],
      ),
    );
  }

  Widget _buildCartItem(BuildContext context, WidgetRef ref, CartItem item,
      ThemeData theme, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.5)
            : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
              imageUrl: item.product.images.isNotEmpty
                  ? item.product.images.first
                  : '',
              width: 80,
              height: 80,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.product.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14)),
                if (item.selectedSize != null) ...[
                  const SizedBox(height: 2),
                  Text('Size: ${item.selectedSize}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6))),
                ],
                const SizedBox(height: 4),
                Text('${item.product.price.toStringAsFixed(0)} RWF',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: theme.colorScheme.primary)),
                const SizedBox(height: 4),
                if (item.product.sellerPhone != null &&
                    item.product.sellerPhone!.isNotEmpty)
                  Row(
                    children: [
                      const Icon(Icons.phone_rounded,
                          size: 10, color: Colors.green),
                      const SizedBox(width: 4),
                      Text(item.product.sellerPhone!,
                          style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.5))),
                    ],
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () =>
                ref.read(cartProvider.notifier).removeFromCart(item.product.id),
            icon: const Icon(Icons.delete_outline_rounded,
                color: Colors.red, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummary(
      BuildContext context,
      WidgetRef ref,
      double subtotal,
      double serviceFee,
      double total,
      List<CartItem> items,
      ThemeData theme,
      bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.3)
            : Colors.white.withValues(alpha: 0.8),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, -5))
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            _buildSummaryRow(
                'Subtotal', '${subtotal.toStringAsFixed(0)} RWF', theme),
            const SizedBox(height: 8),
            _buildSummaryRow('Service Fee (2%)',
                '${serviceFee.toStringAsFixed(0)} RWF', theme),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Amount',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                Text('${total.toStringAsFixed(0)} RWF',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary)),
              ],
            ),
            const SizedBox(height: 24),
            _buildCheckoutButton(context, ref, total, items, theme),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                fontWeight: FontWeight.w600)),
        Text(value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
      ],
    );
  }

  Widget _buildCheckoutButton(BuildContext context, WidgetRef ref, double total,
      List<CartItem> items, ThemeData theme) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
            colors: [Color(0xFFFF7A00), Color(0xFFFF008A)]),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFFFF008A).withValues(alpha: 0.3),
              blurRadius: 15,
              offset: const Offset(0, 8))
        ],
      ),
      child: ElevatedButton(
        onPressed: () {
          ref.read(cartProvider.notifier).clearCart();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Order placed successfully! Pending payment.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.green,
          ));
          Navigator.pop(context);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          shadowColor: Colors.transparent,
          minimumSize: const Size(double.infinity, 60),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: const Text('Confirm & Pay Securely',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      ),
    );
  }
}

