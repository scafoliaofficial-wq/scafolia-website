import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../catalog/catalog_models.dart';
import '../cart_item.dart';
import '../cart_notifier.dart';

enum AddButtonMode {
  /// Has a price: add to the cart.
  add,

  /// No public price: add as an enquiry line, price confirmed on WhatsApp.
  askPrice,

  /// Cannot be bought right now.
  soldOut,
}

/// What the button should do for [item] with the chosen [variant] (if any).
AddButtonMode addButtonMode(CatalogItem item, Variant? variant) {
  final stock = variant?.stockStatus ?? item.stockStatus;
  if (stock == StockStatus.outOfStock) return AddButtonMode.soldOut;
  final onRequest =
      item.priceOnRequest ||
      (variant?.priceOnRequest ?? false) ||
      (variant?.price ?? item.basePrice) == null;
  return onRequest ? AddButtonMode.askPrice : AddButtonMode.add;
}

/// "Add to Cart" for priced items, "Ask Price" for price-on-request ones, and
/// a disabled "Out of stock" when sold out.
class AddToCartButton extends ConsumerWidget {
  const AddToCartButton({
    super.key,
    required this.item,
    this.variant,
    this.imagePath,
  });

  final CatalogItem item;
  final Variant? variant;
  final String? imagePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = addButtonMode(item, variant);

    final (label, icon) = switch (mode) {
      AddButtonMode.add => ('Add to Cart', Icons.add_shopping_cart),
      AddButtonMode.askPrice => ('Ask Price', Icons.chat_outlined),
      AddButtonMode.soldOut => ('Out of stock', Icons.block),
    };

    return FilledButton.icon(
      onPressed: mode == AddButtonMode.soldOut
          ? null
          : () => _add(context, ref, mode),
      icon: Icon(icon),
      label: Text(label),
    );
  }

  void _add(BuildContext context, WidgetRef ref, AddButtonMode mode) {
    final line = CartItem.from(item, variant: variant, imagePath: imagePath);
    ref.read(cartProvider.notifier).add(line);

    final inCart = ref
        .read(cartProvider)
        .firstWhere((l) => l.key == line.key)
        .quantity;
    final text = mode == AddButtonMode.askPrice
        ? 'Added. We will confirm the price with you on WhatsApp.'
        : inCart > 1
        ? 'Added to cart ($inCart of this in your cart)'
        : 'Added to cart';
    final router = GoRouter.maybeOf(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: router == null
              ? null
              : SnackBarAction(
                  label: 'View cart',
                  onPressed: () => router.go('/cart'),
                ),
        ),
      );
  }
}
