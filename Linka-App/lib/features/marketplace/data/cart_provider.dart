import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../marketplace/domain/product.dart';

class CartItem {
  final Product product;
  final int quantity;
  final String? selectedSize;

  CartItem({required this.product, required this.quantity, this.selectedSize});
}

class CartNotifier extends StateNotifier<List<CartItem>> {
  CartNotifier() : super([]);

  void addToCart(Product product, {String? selectedSize}) {
    state = [...state, CartItem(product: product, quantity: 1, selectedSize: selectedSize)];
  }

  void removeFromCart(String productId) {
    state = state.where((item) => item.product.id != productId).toList();
  }

  void clearCart() {
    state = [];
  }

  int get totalCount => state.length;
}

final cartProvider = StateNotifierProvider<CartNotifier, List<CartItem>>((ref) {
  return CartNotifier();
});

