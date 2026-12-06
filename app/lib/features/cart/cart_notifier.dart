import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cart_codec.dart';
import 'cart_item.dart';
import 'cart_storage.dart';

/// The shopping cart. State is the list of lines, in the order they were added.
class CartNotifier extends Notifier<List<CartItem>> {
  @override
  List<CartItem> build() {
    final storage = ref.watch(cartStorageProvider);
    // Save after every change (not for the initial load itself).
    listenSelf((previous, next) {
      if (previous != null) storage.write(encodeCart(next));
    });
    return decodeCart(storage.read());
  }

  /// Adds [item]. If the same item+size is already in the cart its quantity
  /// goes up instead of creating a second line. Quantity is capped at
  /// [maxLineQuantity].
  void add(CartItem item) {
    final qty = item.quantity.clamp(1, maxLineQuantity);
    final i = state.indexWhere((l) => l.key == item.key);
    if (i == -1) {
      state = [...state, item.copyWith(quantity: qty)];
    } else {
      final merged = (state[i].quantity + qty).clamp(1, maxLineQuantity);
      state = [
        for (var j = 0; j < state.length; j++)
          if (j == i) state[j].copyWith(quantity: merged) else state[j],
      ];
    }
  }

  void remove(String key) => state = state.where((l) => l.key != key).toList();

  /// Sets a line's quantity. Zero or less removes the line; more than
  /// [maxLineQuantity] is capped. Unknown keys are ignored.
  void setQty(String key, int quantity) {
    if (quantity <= 0) {
      remove(key);
      return;
    }
    final q = quantity > maxLineQuantity ? maxLineQuantity : quantity;
    state = [
      for (final l in state)
        if (l.key == key) l.copyWith(quantity: q) else l,
    ];
  }

  void clear() => state = const [];
}

final cartStorageProvider = Provider<CartStorage>(
  (ref) => createDefaultCartStorage(),
);

final cartProvider = NotifierProvider<CartNotifier, List<CartItem>>(
  CartNotifier.new,
);

/// Total pieces, for the badge on the cart button.
final cartCountProvider = Provider<int>(
  (ref) => cartPieceCount(ref.watch(cartProvider)),
);

/// Sum of priced lines.
final cartSubtotalProvider = Provider<double>(
  (ref) => cartSubtotal(ref.watch(cartProvider)),
);
