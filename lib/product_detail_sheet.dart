import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'store.dart';

/// Adaptive product details modal sheet with brand alternatives, barcode, and cart controls.
class ProductDetailSheet extends StatelessWidget {
  const ProductDetailSheet({
    super.key,
    required this.product,
    required this.cart,
    required this.onNotify,
  });

  final Product product;
  final Cart cart;
  final void Function(String msg, {bool isError}) onNotify;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: cart,
      builder: (_, __) {
        final qty = cart.qtyOf(product.code);
        final alternatives = Cart.competingDealsFor(product);
        final disabled = cart.locked;

        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border.all(color: p.cardBorder),
          ),
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewPaddingOf(context).bottom + 20),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.divider,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.inputFill,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: p.cardBorder),
                      ),
                      child: Text(product.emoji, style: const TextStyle(fontSize: 38)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              GlassBadge(text: product.category),
                              if (product.off > 0) GlassBadge(text: '${product.off}% OFF', color: p.mint),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            product.name,
                            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: p.text),
                          ),
                          Text(
                            '${product.brand} · ${product.unit}',
                            style: TextStyle(fontSize: 13.5, color: p.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (product.description.isNotEmpty) ...[
                  Text(
                    product.description,
                    style: TextStyle(fontSize: 13.5, color: p.muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                ],
                Glass(
                  radius: 20,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Price', style: TextStyle(fontSize: 11.5, color: p.muted)),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                rupees(product.net),
                                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.text),
                              ),
                              if (product.off > 0) ...[
                                const SizedBox(width: 8),
                                Text(
                                  rupees(product.price),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: p.muted,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (product.off > 0)
                            Text(
                              'You save ${rupees(product.saving)} per unit',
                              style: TextStyle(fontSize: 12, color: p.mint, fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: p.inputFill,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.cardBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.barcode, size: 16, color: p.muted),
                            const SizedBox(width: 5),
                            Text(
                              product.code,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (alternatives.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Cheaper brands in ${product.subcategory}',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text),
                  ),
                  const SizedBox(height: 8),
                  for (final alt in alternatives.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: p.mint.withValues(alpha: p.isDark ? 0.10 : 0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.mint.withValues(alpha: 0.32)),
                        ),
                        child: Row(
                          children: [
                            Text(alt.emoji, style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${alt.brand} ${alt.name}',
                                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text),
                                  ),
                                  Text(
                                    '${rupees(alt.net)} · Save ${rupees(product.net - alt.net)} vs ${product.brand}',
                                    style: TextStyle(fontSize: 11.5, color: p.mint, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: p.mint,
                                foregroundColor: p.isDark ? C.ink : Colors.white,
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: disabled
                                  ? null
                                  : () {
                                      HapticFeedback.mediumImpact();
                                      if (qty > 0) {
                                        cart.swapItem(product.code, alt.code);
                                        onNotify('Swapped to ${alt.brand} ${alt.name}!');
                                      } else {
                                        cart.add(alt.code, source: 'Details View');
                                        onNotify('Added ${alt.brand} ${alt.name}!');
                                      }
                                      Navigator.pop(context);
                                    },
                              child: Text(qty > 0 ? 'Swap' : '+ Add',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                if (qty == 0)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.onPrimary,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    onPressed: disabled
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            cart.add(product.code, source: 'Details View');
                            onNotify('Added ${product.brand} ${product.name}');
                            Navigator.pop(context);
                          },
                    icon: const Icon(CupertinoIcons.cart_badge_plus, size: 20),
                    label: Text('Add to Basket · ${rupees(product.net)}',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: p.inputFill,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.cardBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              IconButton(
                                onPressed: disabled
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        cart.remove(product.code);
                                      },
                                icon: Icon(CupertinoIcons.minus_circle, color: p.text),
                              ),
                              Text('$qty in basket',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: p.text)),
                              IconButton(
                                onPressed: disabled
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        cart.add(product.code, source: 'Details View');
                                      },
                                icon: Icon(CupertinoIcons.plus_circle, color: p.text),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: p.rose.withValues(alpha: 0.14),
                          foregroundColor: p.rose,
                          minimumSize: const Size(52, 52),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        tooltip: 'Delete item',
                        onPressed: disabled
                            ? null
                            : () {
                                HapticFeedback.mediumImpact();
                                cart.deleteItem(product.code);
                                onNotify('Deleted ${product.brand} ${product.name}');
                                Navigator.pop(context);
                              },
                        icon: const Icon(CupertinoIcons.trash_fill, size: 20),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
