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
/// Provide a key at runtime via:
///   flutter run --dart-define=GEMINI_API_KEY=your_key_here
/// or paste one temporarily in the in-app AI settings sheet (stored in memory only).
/// Never hardcode API keys in source control.
class GeminiBasketAI {
  static const _envKey = String.fromEnvironment('GEMINI_API_KEY');
  static String _sessionKey = '';

  static String get activeKey => _sessionKey.isNotEmpty ? _sessionKey : _envKey;
  static bool get hasKey => activeKey.isNotEmpty;

  static void setSessionKey(String key) => _sessionKey = key.trim();

  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  /// Generates a concise basket recommendation (competing brands + paired offers).
  static Future<AiInsight> analyzeBasket(Cart cart) async {
    final fallback = _localAnalysis(cart);
    if (!hasKey || cart.lines.isEmpty) return fallback;

    return _queryGemini(
      cart: cart,
      prompt:
          'Analyze this customer basket. First highlight any competing-brand offers in the same subcategory '
          '(for example, if they picked one sanitizer brand, point out discounted sanitizer brands and exact savings). '
          'Then suggest up to 2 relevant paired offers across categories. Keep it friendly and under 65 words.',
      fallback: fallback,
    );
  }

  /// Answers a free-form customer question grounded strictly in catalog data.
  static Future<AiInsight> askQuestion(Cart cart, String question) async {
    final q = question.trim();
    if (q.isEmpty) return _localAnalysis(cart);
    final fallback = _localAnswer(cart, q);
    if (!hasKey) return fallback;

    return _queryGemini(
      cart: cart,
      prompt:
          'Customer question: "$q". Answer using ONLY the provided catalogue JSON. '
          'If a product or price is not in the catalogue, clearly say it is not available. '
          'Keep it friendly, accurate, and under 65 words.',
      fallback: fallback,
    );
  }

  static Future<AiInsight> _queryGemini({
    required Cart cart,
    required String prompt,
    required AiInsight fallback,
  }) async {
    try {
      final catalogJson = jsonEncode([
        for (final p in catalog)
          {
            'code': p.code,
            'name': p.name,
            'brand': p.brand,
            'category': p.category,
            'subcategory': p.subcategory,
            'unit': p.unit,
            'mrp_rupees': (p.price / 100).toStringAsFixed(2),
            'discount_percent': p.off,
            'final_rupees': (p.net / 100).toStringAsFixed(2),
            if (p.pairs != null) 'pairs_with': p.pairs,
          },
      ]);

      final basketJson = jsonEncode([
        for (final (p, qty) in cart.lines)
          {
            'code': p.code,
            'brand': p.brand,
            'name': p.name,
            'subcategory': p.subcategory,
            'qty': qty,
            'final_rupees': (p.net / 100).toStringAsFixed(2),
            'discount_percent': p.off,
          },
      ]);

      final body = jsonEncode({
        'system_instruction': {
          'parts': [
            {
              'text':
                  'You are SmartScan AI, a helpful Indian supermarket shopping assistant. '
                      'STRICT RULES: Only mention products, brands, discounts, and prices that exist in the provided catalogue JSON. '
                      'Never invent prices or discounts. Show prices in ₹. Be concise and scannable (plain text, no markdown tables).',
            }
          ],
        },
        'contents': [
          {
            'parts': [
              {
                'text':
                    'CATALOGUE:\n$catalogJson\n\nCURRENT_BASKET:\n$basketJson\n\nTASK:\n$prompt',
              }
            ],
          }
        ],
        'generationConfig': {
          'temperature': 0.2,
          'maxOutputTokens': 180,
        },
      });

      final res = await http
          .post(
            Uri.parse('$_endpoint?key=$activeKey'),
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final candidates = data['candidates'] as List<dynamic>?;
        final text = candidates?.firstOrNull?['content']?['parts']?.firstOrNull?['text'] as String?;
        if (text != null && text.trim().isNotEmpty) {
          return AiInsight(
            message: text.trim(),
            source: 'Gemini 2.5 Flash',
            isLiveGemini: true,
          );
        }
      }
    } catch (_) {
      // Gracefully fall back so shopping & billing never break when AI is unavailable.
    }
    return fallback;
  }

  static AiInsight _localAnalysis(Cart cart) {
    if (cart.lines.isEmpty) {
      return const AiInsight(
        message:
            'Scan items like Bread, Milk, or Hand Sanitizer and I will compare brands across categories to find you better offers.',
        source: 'On-device smart engine',
      );
    }

    final swaps = cart.brandSwaps;
    final paired = cart.offers;
    final parts = <String>[];

    if (swaps.isNotEmpty) {
      final s = swaps.first;
      parts.add(
        'Save ${rupees(s.totalSaving)}! Switch ${s.inCart.brand} ${s.inCart.name} (${rupees(s.inCart.net)}) '
        'for ${s.alternative.brand} ${s.alternative.name} at ${s.alternative.off}% off (${rupees(s.alternative.net)}).',
      );
    }

    if (paired.isNotEmpty) {
      final p = paired.first;
      parts.add(
        'Pairs well: ${p.brand} ${p.name} (${p.category}) is ${p.off}% off at ${rupees(p.net)}.',
      );
    }

    if (parts.isEmpty) {
      final categoriesInCart = {for (final (p, _) in cart.lines) p.category}.join(', ');
      parts.add(
        'Great picks in $categoriesInCart! Check the Offers tab to explore discounts across all 5 categories.',
      );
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
