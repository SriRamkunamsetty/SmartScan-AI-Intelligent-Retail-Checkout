import 'dart:math';
import 'package:flutter/foundation.dart';

/// Money is held in integer paise to avoid floating-point rounding errors.
String rupees(int p) {
  final neg = p < 0;
  final abs = p.abs();
  final whole = abs ~/ 100;
  final paise = (abs % 100).toString().padLeft(2, '0');
  return '${neg ? '-' : ''}₹${_indianGroup(whole)}.$paise';
}

String _indianGroup(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  final rest = s.substring(0, s.length - 3);
  final buf = StringBuffer();
  for (var i = 0; i < rest.length; i++) {
    final remaining = rest.length - i;
    buf.write(rest[i]);
    if (remaining > 1 && remaining % 2 == 1) buf.write(',');
  }
  return '${buf.toString()},$last3';
}

/// Mirrors the order state machine in the project plan.
enum OrderStatus {
  shopping, // SHOPPING
  requested, // CHECKOUT_REQUESTED / PENDING_VERIFICATION
  approved, // APPROVED / PAYMENT_PENDING (QR visible)
  paid, // PAID / COMPLETED
}

class Product {
  const Product(
    this.code,
    this.name,
    this.price,
    this.emoji, {
    required this.brand,
    required this.category,
    required this.subcategory,
    this.unit = '',
    this.off = 0,
    this.pairs,
  });

  final String code;
  final String name;
  final String brand;
  final String category;
  final String subcategory; // Used to match competing brands (e.g. sanitizer)
  final String unit;
  final String emoji;
  final int price; // In paise
  final int off; // Discount percent (0..100)
  final String? pairs; // Companion barcode often bought with this item

  int get net => price * (100 - off.clamp(0, 100)) ~/ 100;
  int get saving => price - net;
  String get fullName => unit.isEmpty ? name : '$name · $unit';
}

class BrandSwapSuggestion {
  const BrandSwapSuggestion({
    required this.inCart,
    required this.alternative,
    required this.qty,
  });

  final Product inCart;
  final Product alternative;
  final int qty;

  int get savingPerUnit => inCart.net - alternative.net;
  int get totalSaving => savingPerUnit * qty;
}

/// Sample supermarket catalogue across 5 categories. Replace with backend API lookup.
const List<Product> catalog = [
  // Bakery & Breakfast
  Product('890100', 'Bread', 4000, '🍞', brand: 'Harvest Gold', category: 'Bakery', subcategory: 'bread', unit: '400 g'),
  Product('890105', 'Brown Bread', 5000, '🥖', brand: 'Britannia', category: 'Bakery', subcategory: 'bread', unit: '400 g', off: 24, pairs: '890100'),
  Product('890101', 'Mixed Fruit Jam', 9000, '🍓', brand: 'Kissan', category: 'Bakery', subcategory: 'jam', unit: '500 g', off: 15, pairs: '890100'),
  Product('890106', 'Rolled Oats', 12000, '🥣', brand: 'Quaker', category: 'Bakery', subcategory: 'oats', unit: '500 g', off: 10, pairs: '890102'),

  // Dairy & Beverages
  Product('890102', 'Milk', 3000, '🥛', brand: 'Amul', category: 'Dairy & Drinks', subcategory: 'milk', unit: '500 ml'),
  Product('890103', 'Tea Powder', 14000, '🍵', brand: 'Tata Tea', category: 'Dairy & Drinks', subcategory: 'tea', unit: '250 g', off: 10, pairs: '890102'),
  Product('890107', 'Instant Coffee', 18000, '☕', brand: 'Nescafé', category: 'Dairy & Drinks', subcategory: 'coffee', unit: '100 g', off: 15, pairs: '890102'),
  Product('890108', 'Greek Yogurt', 6000, '🫙', brand: 'Epigamia', category: 'Dairy & Drinks', subcategory: 'yogurt', unit: '90 g', off: 12),

  // Personal Care & Hygiene (multiple sanitizer brands for AI comparison)
  Product('890200', 'Hand Sanitizer', 12000, '🧴', brand: 'PureGuard', category: 'Personal Care', subcategory: 'sanitizer', unit: '200 ml'),
  Product('890201', 'Hand Sanitizer', 12000, '🫧', brand: 'ShieldFresh', category: 'Personal Care', subcategory: 'sanitizer', unit: '200 ml', off: 25, pairs: '890200'),
  Product('890202', 'Hand Sanitizer', 11000, '💧', brand: 'CleanDrop', category: 'Personal Care', subcategory: 'sanitizer', unit: '200 ml', off: 15, pairs: '890200'),
  Product('890203', 'Herbal Soap Pack', 13500, '🧼', brand: 'Medimix', category: 'Personal Care', subcategory: 'soap', unit: '3×125 g', off: 20),
  Product('890204', 'Toothpaste', 15000, '🪥', brand: 'Sensodyne', category: 'Personal Care', subcategory: 'toothpaste', unit: '100 g', off: 10),

  // Snacks & Biscuits
  Product('890104', 'Butter Biscuits', 2000, '🍪', brand: 'Britannia', category: 'Snacks', subcategory: 'biscuits', unit: '150 g', off: 5, pairs: '890102'),
  Product('890300', 'Cream Cookies', 4000, '🍩', brand: 'Oreo', category: 'Snacks', subcategory: 'biscuits', unit: '120 g', off: 15, pairs: '890103'),
  Product('890301', 'Roasted Almonds', 26000, '🥜', brand: 'Happilo', category: 'Snacks', subcategory: 'nuts', unit: '200 g', off: 20),

  // Household & Cleaning (competing dishwash brands for AI comparison)
  Product('890400', 'Dishwash Gel', 12000, '🧽', brand: 'Vim', category: 'Household', subcategory: 'dishwash', unit: '500 ml'),
  Product('890401', 'Dishwash Gel', 12000, '✨', brand: 'Pril', category: 'Household', subcategory: 'dishwash', unit: '500 ml', off: 18, pairs: '890400'),
  Product('890402', 'Liquid Detergent', 24000, '🧺', brand: 'Surf Excel', category: 'Household', subcategory: 'detergent', unit: '1 L', off: 12),
];

final Map<String, Product> _catalogByCode = {for (final p in catalog) p.code: p};

class Cart extends ChangeNotifier {
  /// Demo staff verification password. Replace with backend employee auth.
  static const demoStaffPassword = '1234';

  /// Demo merchant UPI ID. Replace with the store's verified merchant UPI ID.
  static const merchantUpiId = 'smartscan@upi';

  final Map<String, int> _qty = {};
  String? customerPhone;
  OrderStatus status = OrderStatus.shopping;
  String paymentMethod = 'UPI';
  String orderId = _newOrderId();

  static String _newOrderId() {
    final r = Random();
    final digits = List.generate(6, (_) => r.nextInt(10)).join();
    return 'SS-$digits';
  }

  bool get isLoggedIn => customerPhone != null && customerPhone!.isNotEmpty;
  bool get locked => status != OrderStatus.shopping;

  Product? find(String code) => _catalogByCode[code];

  List<(Product, int)> get lines => [
        for (final e in _qty.entries)
          if (_catalogByCode[e.key] != null) (_catalogByCode[e.key]!, e.value),
      ];

  int get count => _qty.values.fold(0, (a, b) => a + b);

  int get subtotal => lines.fold(0, (a, l) => a + l.$1.price * l.$2);

  int get total => lines.fold(0, (a, l) => a + l.$1.net * l.$2);

  int get saved => lines.fold(0, (a, l) => a + l.$1.saving * l.$2);

  static List<String> get categories {
    final seen = <String>{};
    return [for (final p in catalog) if (seen.add(p.category)) p.category];
  }

  static List<Product> get allDiscounted => catalog.where((p) => p.off > 0).toList();

  static List<Product> offersInCategory(String category) {
    if (category == 'All') return allDiscounted;
    return catalog.where((p) => p.off > 0 && p.category == category).toList();
  }

  /// Competing-brand offers in the exact same subcategory that beat the price in the basket.
  List<BrandSwapSuggestion> get brandSwaps {
    final result = <BrandSwapSuggestion>[];
    for (final (inCart, qty) in lines) {
      final alternatives = catalog
          .where((p) =>
              p.code != inCart.code &&
              p.subcategory == inCart.subcategory &&
              p.off > 0 &&
              p.net < inCart.net &&
              !_qty.containsKey(p.code))
          .toList()
        ..sort((a, b) => a.net.compareTo(b.net));
      for (final alt in alternatives.take(2)) {
        result.add(BrandSwapSuggestion(inCart: inCart, alternative: alt, qty: qty));
      }
    }
    result.sort((a, b) => b.totalSaving.compareTo(a.totalSaving));
    return result;
  }

  /// Smart paired offers (max 3 per project plan rule), excluding competing-brand swaps already shown above.
  List<Product> get offers {
    final swapCodes = {for (final s in brandSwaps) s.alternative.code};
    return catalog
        .where((p) =>
            p.off > 0 &&
            p.pairs != null &&
            _qty.containsKey(p.pairs) &&
            !_qty.containsKey(p.code) &&
            !swapCodes.contains(p.code))
        .take(3)
        .toList();
  }

  /// Spec-compliant UPI QR URI for the exact approved amount.
  String get upiUri {
    final amt = (total / 100).toStringAsFixed(2);
    return 'upi://pay?pa=$merchantUpiId&pn=${Uri.encodeComponent('SmartScan AI')}&am=$amt&cu=INR&tn=${Uri.encodeComponent('Order $orderId')}';
  }

  /// Placeholder login until SMS OTP backend is integrated.
  void login(String phone) {
    customerPhone = phone.trim();
    status = OrderStatus.shopping;
    orderId = _newOrderId();
    notifyListeners();
  }

  /// Clears basket and customer data for shared-device privacy.
  void logout() {
    _qty.clear();
    customerPhone = null;
    status = OrderStatus.shopping;
    paymentMethod = 'UPI';
    orderId = _newOrderId();
    notifyListeners();
  }

  bool add(String code) => _change(code, 1);
  bool remove(String code) => _change(code, -1);

  bool _change(String code, int d) {
    if (locked || find(code) == null) return false;
    final current = _qty[code] ?? 0;
    final next = current + d;
    if (next == current) return false;
    if (d < 0 && current == 0) return false;
    next > 0 ? _qty[code] = next : _qty.remove(code);
    notifyListeners();
    return true;
  }

  /// Deletes the entire line item regardless of quantity.
  bool deleteItem(String code) {
    if (locked || !_qty.containsKey(code)) return false;
    _qty.remove(code);
    notifyListeners();
    return true;
  }

  /// Explicit customer-confirmed swap from an AI recommendation.
  bool swapItem(String oldCode, String newCode) {
    if (locked || !_qty.containsKey(oldCode) || find(newCode) == null) return false;
    final qty = _qty.remove(oldCode)!;
    _qty[newCode] = (_qty[newCode] ?? 0) + qty;
    notifyListeners();
    return true;
  }

  void requestCheckout() {
    if (count == 0 || status == OrderStatus.requested) return;
    status = OrderStatus.requested;
    notifyListeners();
  }

  void cancelCheckout() {
    if (status == OrderStatus.shopping) return;
    status = OrderStatus.shopping;
    notifyListeners();
  }

  /// Staff password verification unlocks payment QR code.
  bool verifyAndApprove(String password) {
    if (status != OrderStatus.requested) return false;
    if (password.trim() != demoStaffPassword) return false;
    status = OrderStatus.approved;
    notifyListeners();
    return true;
  }

  void markPaid(String method) {
    if (status != OrderStatus.approved) return;
    paymentMethod = method;
    status = OrderStatus.paid;
    notifyListeners();
  }

  /// Deletes every item in the basket and resets checkout state.
  void resetCheckout() {
    _qty.clear();
    status = OrderStatus.shopping;
    paymentMethod = 'UPI';
    orderId = _newOrderId();
    notifyListeners();
  }
}
