import 'dart:convert';
import 'package:http/http.dart' as http;
import 'store.dart';

class AiInsight {
  const AiInsight({
    required this.message,
    required this.source,
    this.isLiveGemini = false,
  });

  final String message;
  final String source;
  final bool isLiveGemini;
}

/// Gemini AI basket analyzer grounded strictly in the store's product catalogue.
///
/// Provide a key at build/run time via:
///   flutter run --dart-define=GEMINI_API_KEY=your_key_here
/// or paste one temporarily in the in-app AI settings sheet (stored in memory only).
/// Never commit API keys to source control.
class GeminiBasketAI {
  static const _envKey = String.fromEnvironment('GEMINI_API_KEY');
  static String _sessionKey = '';

  static String get activeKey => _sessionKey.isNotEmpty ? _sessionKey : _envKey;
  static bool get hasKey => activeKey.isNotEmpty;

  static void setSessionKey(String key) => _sessionKey = key.trim();

  static const _models = [
    ('gemini-3.5-flash-lite', 'Gemini 3.5 Flash-Lite'),
    ('gemini-3.8-flash', 'Gemini 3.8 Flash'),
  ];

  /// Automatically recommends the best products based on active offers, current basket, and budget.
  static Future<AiInsight> analyzeBasket(Cart cart) async {
    final fallback = _localAnalysis(cart);
    if (!hasKey) return fallback;

    final budgetNote = cart.budgetPaise == null
        ? 'No budget limit set.'
        : cart.isOverBudget
            ? 'Customer budget is ${rupees(cart.budgetPaise!)} and they are OVER BUDGET by ${rupees(cart.total - cart.budgetPaise!)}. Prioritize cheaper competing-brand swaps to bring them back under budget.'
            : 'Customer budget is ${rupees(cart.budgetPaise!)} with ${rupees(cart.budgetPaise! - cart.total)} remaining. Only recommend items that fit inside the remaining budget.';

    final prompt = cart.lines.isEmpty
        ? '$budgetNote The basket is empty. Recommend the top 3 best-value discounted products across different categories '
            'from the catalogue (mention exact brand, discount %, and final ₹ price). Keep it crisp, warm, and under 60 words.'
        : '$budgetNote Analyze this customer basket. First highlight any competing-brand offers in the same subcategory '
            '(e.g., if they picked one sanitizer brand, recommend discounted sanitizer brands and exact ₹ savings). '
            'Then suggest up to 2 best complementary or affordable offers not already in the basket that respect the budget. '
            'Keep it friendly, concise, and under 65 words.';

    return _queryGemini(cart: cart, prompt: prompt, fallback: fallback);
  }

  /// Answers a free-form customer question grounded strictly in catalog data.
  static Future<AiInsight> askQuestion(Cart cart, String question) async {
    final q = question.trim();
    if (q.isEmpty) return analyzeBasket(cart);
    final fallback = _localAnswer(cart, q);
    if (!hasKey) return fallback;

    return _queryGemini(
      cart: cart,
      prompt:
          'Customer question: "$q". Answer using ONLY the provided catalogue JSON. '
          'If a product or price is not in the catalogue, clearly say it is not available. '
          'Keep it helpful, accurate, and under 65 words.',
      fallback: fallback,
    );
  }

  static Future<AiInsight> _queryGemini({
    required Cart cart,
    required String prompt,
    required AiInsight fallback,
  }) async {
    final catalogLines = [
      for (final p in catalog)
        '${p.code}|${p.brand} ${p.name} (${p.unit})|${p.category}/${p.subcategory}|MRP ₹${(p.price / 100).toStringAsFixed(0)}|${p.off}% off -> ₹${(p.net / 100).toStringAsFixed(2)}${p.pairs != null ? '|pairs:${p.pairs}' : ''}',
    ].join('\n');

    final basketLines = cart.lines.isEmpty
        ? '(empty)'
        : [
            for (final (p, qty) in cart.lines)
              '${p.code}|${p.brand} ${p.name}|${p.subcategory}|qty:$qty|₹${(p.net / 100).toStringAsFixed(2)} (${p.off}% off)',
          ].join('\n');

    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {
            'text':
                'You are SmartScan AI, a concise Indian supermarket assistant. '
                    'Only cite products, brands, discounts, and ₹ prices from CATALOGUE. '
                    'Never invent prices. Reply in plain text (no markdown, no asterisks, no bullets), max 2-3 short sentences.',
          }
        ],
      },
      'contents': [
        {
          'parts': [
            {
              'text': 'CATALOGUE:\n$catalogLines\n\nBASKET:\n$basketLines\n\nTASK:\n$prompt',
            }
          ],
        }
      ],
      'generationConfig': {
        'temperature': 0.2,
        'maxOutputTokens': 240,
      },
    });

    for (final (modelId, label) in _models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$modelId:generateContent?key=$activeKey',
        );
        final res = await http
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(const Duration(seconds: 25));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final candidates = data['candidates'] as List<dynamic>?;
          final parts = (candidates?.firstOrNull as Map<String, dynamic>?)?['content']?['parts'] as List<dynamic>?;
          final text = (parts?.firstOrNull as Map<String, dynamic>?)?['text'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            return AiInsight(
              message: text.replaceAll('**', '').replaceAll('*', '').trim(),
              source: label,
              isLiveGemini: true,
            );
          }
        }
      } catch (_) {
        // Try next model or gracefully fall back so shopping never breaks.
      }
    }
    return fallback;
  }

  /// Highest-discount picks across distinct categories for instant discovery.
  static List<Product> topDeals({int limit = 3}) {
    final sorted = [...Cart.allDiscounted]..sort((a, b) => b.off.compareTo(a.off));
    final picked = <Product>[];
    final seenCats = <String>{};
    for (final p in sorted) {
      if (seenCats.add(p.category)) picked.add(p);
      if (picked.length >= limit) break;
    }
    return picked;
  }

  static AiInsight _localAnalysis(Cart cart) {
    final budgetPaise = cart.budgetPaise;
    final remaining = budgetPaise == null ? null : budgetPaise - cart.total;

    if (cart.lines.isEmpty) {
      final pool = remaining != null
          ? (Cart.allDiscounted.where((p) => p.net <= remaining).toList()..sort((a, b) => b.off.compareTo(a.off)))
          : topDeals();
      final picks = (pool.isNotEmpty ? pool.take(3) : topDeals())
          .map((p) => '${p.brand} ${p.name} (${p.off}% off, ${rupees(p.net)})')
          .join(' • ');
      final intro = remaining != null
          ? 'Best deals within your ${rupees(budgetPaise!)} budget:'
          : 'Top deals right now:';
      return AiInsight(
        message: '$intro $picks. Scan any item with your Bluetooth scanner to update totals automatically.',
        source: 'On-device smart engine',
      );
    }

    final swaps = cart.brandSwaps;
    final paired = cart.offers;
    final parts = <String>[];

    if (cart.isOverBudget) {
      parts.add('You are ${rupees(cart.total - budgetPaise!)} over your ${rupees(budgetPaise)} budget.');
    } else if (cart.isNearBudget) {
      parts.add('Close to your budget — ${rupees(remaining!)} left.');
    }

    if (swaps.isNotEmpty) {
      final s = swaps.first;
      parts.add(
        'Save ${rupees(s.totalSaving)}! Switch ${s.inCart.brand} ${s.inCart.name} (${rupees(s.inCart.net)}) '
        'for ${s.alternative.brand} ${s.alternative.name} at ${s.alternative.off}% off (${rupees(s.alternative.net)}).',
      );
    }

    if (paired.isNotEmpty) {
      final fit = remaining == null ? paired : paired.where((p) => p.net <= remaining).toList();
      if (fit.isNotEmpty) {
        final p = fit.first;
        parts.add('Fits nicely: ${p.brand} ${p.name} (${p.category}) is ${p.off}% off at ${rupees(p.net)}.');
      }
    }

    if (parts.isEmpty) {
      final bestNotInCart = Cart.allDiscounted
          .where((p) => cart.lines.every((l) => l.$1.code != p.code) && (remaining == null || p.net <= remaining))
          .toList()
        ..sort((a, b) => b.off.compareTo(a.off));
      if (bestNotInCart.isNotEmpty) {
        final top = bestNotInCart.first;
        parts.add(
          'Best extra deal${remaining != null ? ' under budget' : ''}: ${top.brand} ${top.name} in ${top.category} is ${top.off}% off at ${rupees(top.net)}.',
        );
      } else {
        parts.add('Great picks! Check the Offers tab to explore discounts across all 5 categories.');
      }
    }

    return AiInsight(
      message: parts.join(' '),
      source: hasKey ? 'Offline fallback' : 'On-device smart engine',
    );
  }

  static AiInsight _localAnswer(Cart cart, String question) {
    final lower = question.toLowerCase();
    final matches = catalog.where((p) {
      return p.name.toLowerCase().contains(lower) ||
          p.brand.toLowerCase().contains(lower) ||
          p.category.toLowerCase().contains(lower) ||
          p.subcategory.toLowerCase().contains(lower) ||
          (lower.contains('cheap') && p.off >= 15) ||
          (lower.contains('offer') && p.off > 0) ||
          (lower.contains('discount') && p.off > 0) ||
          (lower.contains('best') && p.off >= 20) ||
          (lower.contains('sanit') && p.subcategory == 'sanitizer') ||
          (lower.contains('biscuit') && p.subcategory == 'biscuits') ||
          (lower.contains('soap') && p.subcategory == 'soap') ||
          (lower.contains('bread') && p.subcategory == 'bread') ||
          (lower.contains('dish') && p.subcategory == 'dishwash');
    }).toList()
      ..sort((a, b) => b.off.compareTo(a.off));

    if (matches.isEmpty) {
      return const AiInsight(
        message:
            'I could not find a matching item in the store catalogue. Try asking about sanitizers, bread, biscuits, milk, dishwash, or top offers.',
        source: 'On-device smart engine',
      );
    }

    final top = matches.take(3).map((p) {
      final deal = p.off > 0 ? '${p.off}% off, now ${rupees(p.net)}' : rupees(p.net);
      return '${p.brand} ${p.name} ($deal)';
    }).join(' • ');

    return AiInsight(
      message: 'From the store catalogue: $top.',
      source: hasKey ? 'Offline fallback' : 'On-device smart engine',
    );
  }
}
