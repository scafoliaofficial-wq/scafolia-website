import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../shared/app_network_image.dart';
import '../../shared/state_views.dart';
import 'cart_item.dart';
import 'cart_notifier.dart';
import 'widgets/send_on_whatsapp.dart';

const unpricedNote =
    'Items marked TBD are price on request. We will confirm their prices with you on WhatsApp, '
    'so the subtotal above does not include them.';

class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(cartProvider);

    if (items.isEmpty) {
      return EmptyView(
        message: 'Your cart is empty.',
        icon: Icons.shopping_cart_outlined,
        action: FilledButton(
          onPressed: () => context.go('/catalog'),
          child: const Text('Browse the catalog'),
        ),
      );
    }

    return SingleChildScrollView(
      child: ResponsiveContainer(
        maxWidth: 800,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your cart',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.read(cartProvider.notifier).clear(),
                    child: const Text('Clear cart'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final line in items) CartLineTile(line: line),
              const Divider(height: 32),
              CartSummary(items: items),
              const SizedBox(height: 24),
              const SendOnWhatsApp(),
            ],
          ),
        ),
      ),
    );
  }
}

/// One cart line: photo, name, size, price, quantity stepper, remove.
class CartLineTile extends ConsumerWidget {
  const CartLineTile({super.key, required this.line});

  final CartItem line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(cartProvider.notifier);
    final mediaUrl = ref.watch(mediaUrlProvider);
    final textTheme = Theme.of(context).textTheme;
    final total = line.lineTotal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AppNetworkImage(
                  url: line.imagePath == null
                      ? null
                      : mediaUrl(line.imagePath!),
                  semanticLabel: line.name,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (line.variantLabel != null)
                    Text(line.variantLabel!, style: textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    line.unitPrice == null
                        ? 'Price on request'
                        : '${formatInr(line.unitPrice!)} each',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: 'Decrease quantity',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: line.quantity > 1
                            ? () => notifier.setQty(line.key, line.quantity - 1)
                            : null,
                      ),
                      Text('${line.quantity}', style: textTheme.titleMedium),
                      IconButton(
                        tooltip: 'Increase quantity',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: line.quantity < maxLineQuantity
                            ? () => notifier.setQty(line.key, line.quantity + 1)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              // Big totals shrink to fit instead of pushing the row wider.
              constraints: const BoxConstraints(maxWidth: 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      total == null ? 'TBD' : formatInr(total),
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove ${line.name}',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => notifier.remove(line.key),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CartSummary extends StatelessWidget {
  const CartSummary({super.key, required this.items});

  final List<CartItem> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final unpriced = hasUnpricedLines(items);
    final subtotal = cartSubtotal(items);
    final anyPriced = items.any((i) => i.isPriced);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Subtotal', style: textTheme.titleMedium)),
            Text(
              anyPriced ? formatInr(subtotal) : 'TBD',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (unpriced) ...[
          const SizedBox(height: 8),
          Text(unpricedNote, style: textTheme.bodySmall),
        ],
      ],
    );
  }
}
