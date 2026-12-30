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

/// Mirrors the order state machine in the project plan & Firestore rules.
enum OrderStatus {
  shopping, // SHOPPING
  requested, // CHECKOUT_REQUESTED / PENDING_VERIFICATION
  rejected, // REJECTED (returns shopper to basket with remarks, QR hidden)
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
    this.description = '',
  });

  final String code;
  final String name;
  final String brand;
  final String category;
  final String subcategory;
  final String unit;
  final String emoji;
  final int price; // In paise
  final int off; // Discount percent (0..100)
  final String? pairs;
  final String description;

  int get net => price * (100 - off.clamp(0, 100)) ~/ 100;
  int get saving => price - net;
  String get fullName => unit.isEmpty ? name : '$name · $unit';
}

/// Snapshots unit price & discount at scan time so later catalog edits never alter past bills.
class OrderLine {
  const OrderLine({
    required this.product,
    required this.qty,
    required this.unitPricePaise,
    required this.unitNetPaise,
    required this.discountPercent,
  });

  final Product product;
  final int qty;
  final int unitPricePaise;
  final int unitNetPaise;
  final int discountPercent;

  int get lineSubtotal => unitPricePaise * qty;
  int get lineTotal => unitNetPaise * qty;
  int get lineSaving => lineSubtotal - lineTotal;
}

class ReceiptRecord {
  const ReceiptRecord({
    required this.orderId,
    required this.customerPhone,
    required this.paymentMethod,
    required this.paidAt,
    required this.lines,
    required this.subtotalPaise,
    required this.totalPaise,
    required this.savedPaise,
  });

  final String orderId;
  final String customerPhone;
  final String paymentMethod;
  final DateTime paidAt;
  final List<OrderLine> lines;
  final int subtotalPaise;
  final int totalPaise;
  final int savedPaise;

  String toShareableText() {
    final ts =
        '${paidAt.day.toString().padLeft(2, '0')}/${paidAt.month.toString().padLeft(2, '0')}/${paidAt.year} '
        '${paidAt.hour.toString().padLeft(2, '0')}:${paidAt.minute.toString().padLeft(2, '0')}';
    final buf = StringBuffer()
      ..writeln('SmartScan AI — Digital Receipt')
      ..writeln('Order: $orderId')
      ..writeln('Customer: $customerPhone')
      ..writeln('Date: $ts')
      ..writeln('Payment: $paymentMethod')
      ..writeln('------------------------------');
    for (final l in lines) {
      buf.writeln('${l.product.brand} ${l.product.name} x${l.qty}  ${rupees(l.lineTotal)}');
    }
    buf
      ..writeln('------------------------------')
      ..writeln('Subtotal: ${rupees(subtotalPaise)}')
      ..writeln('Saved: -${rupees(savedPaise)}')
      ..writeln('TOTAL PAID: ${rupees(totalPaise)}')
      ..writeln('Thank you for shopping with SmartScan AI!');
    return buf.toString();
  }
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

/// Sample supermarket catalogue across 5 categories. Replace with Firestore `products` collection.
const List<Product> catalog = [
  // Bakery & Breakfast
  Product('890100', 'Bread', 4000, '🍞', brand: 'Harvest Gold', category: 'Bakery', subcategory: 'bread', unit: '400 g', description: 'Soft white sandwich loaf baked fresh daily.'),
  Product('890105', 'Brown Bread', 5000, '🥖', brand: 'Britannia', category: 'Bakery', subcategory: 'bread', unit: '400 g', off: 24, pairs: '890100', description: 'Whole-wheat fibre-rich brown bread slices.'),
  Product('890101', 'Mixed Fruit Jam', 9000, '🍓', brand: 'Kissan', category: 'Bakery', subcategory: 'jam', unit: '500 g', off: 15, pairs: '890100', description: 'Made with 100% real fruit pulp blend.'),
  Product('890106', 'Rolled Oats', 12000, '🥣', brand: 'Quaker', category: 'Bakery', subcategory: 'oats', unit: '500 g', off: 10, pairs: '890102', description: 'Heart-healthy wholegrain oats ready in 3 minutes.'),

  // Dairy & Beverages
  Product('890102', 'Milk', 3000, '🥛', brand: 'Amul', category: 'Dairy & Drinks', subcategory: 'milk', unit: '500 ml', description: 'Fresh pasteurised toned milk pouch.'),
  Product('890103', 'Tea Powder', 14000, '🍵', brand: 'Tata Tea', category: 'Dairy & Drinks', subcategory: 'tea', unit: '250 g', off: 10, pairs: '890102', description: 'Strong Assam CTC tea blend for rich aroma.'),
  Product('890107', 'Instant Coffee', 18000, '☕', brand: 'Nescafé', category: 'Dairy & Drinks', subcategory: 'coffee', unit: '100 g', off: 15, pairs: '890102', description: 'Classic roasted Arabica & Robusta instant coffee.'),
  Product('890108', 'Greek Yogurt', 6000, '🫙', brand: 'Epigamia', category: 'Dairy & Drinks', subcategory: 'yogurt', unit: '90 g', off: 12, description: 'Thick high-protein natural Greek yogurt cup.'),

  // Personal Care & Hygiene
  Product('890200', 'Hand Sanitizer', 12000, '🧴', brand: 'PureGuard', category: 'Personal Care', subcategory: 'sanitizer', unit: '200 ml', description: '70% alcohol instant hand sanitizer pump.'),
  Product('890201', 'Hand Sanitizer', 12000, '🫧', brand: 'ShieldFresh', category: 'Personal Care', subcategory: 'sanitizer', unit: '200 ml', off: 25, pairs: '890200', description: 'Moisturising aloe hand sanitizer — kills 99.9% germs.'),
  Product('890202', 'Hand Sanitizer', 11000, '💧', brand: 'CleanDrop', category: 'Personal Care', subcategory: 'sanitizer', unit: '200 ml', off: 15, pairs: '890200', description: 'Mild citrus quick-dry sanitizing gel.'),
  Product('890203', 'Herbal Soap Pack', 13500, '🧼', brand: 'Medimix', category: 'Personal Care', subcategory: 'soap', unit: '3×125 g', off: 20, description: 'Ayurvedic 18-herb bathing bar value pack.'),
  Product('890204', 'Toothpaste', 15000, '🪥', brand: 'Sensodyne', category: 'Personal Care', subcategory: 'toothpaste', unit: '100 g', off: 10, description: 'Daily sensitivity relief fluoride toothpaste.'),

  // Snacks & Biscuits
  Product('890104', 'Butter Biscuits', 2000, '🍪', brand: 'Britannia', category: 'Snacks', subcategory: 'biscuits', unit: '150 g', off: 5, pairs: '890102', description: 'Crispy golden Good Day style butter cookies.'),
  Product('890300', 'Cream Cookies', 4000, '🍩', brand: 'Oreo', category: 'Snacks', subcategory: 'biscuits', unit: '120 g', off: 15, pairs: '890103', description: 'Chocolate sandwich cookies with vanilla crème.'),
  Product('890301', 'Roasted Almonds', 26000, '🥜', brand: 'Happilo', category: 'Snacks', subcategory: 'nuts', unit: '200 g', off: 20, description: 'Premium California lightly salted roasted almonds.'),

  // Household & Cleaning
  Product('890400', 'Dishwash Gel', 12000, '🧽', brand: 'Vim', category: 'Household', subcategory: 'dishwash', unit: '500 ml', description: 'Lemon-power grease-cutting dishwash liquid.'),
  Product('890401', 'Dishwash Gel', 12000, '✨', brand: 'Pril', category: 'Household', subcategory: 'dishwash', unit: '500 ml', off: 18, pairs: '890400', description: 'Thick lime gel tough on burnt oil residue.'),
  Product('890402', 'Liquid Detergent', 24000, '🧺', brand: 'Surf Excel', category: 'Household', subcategory: 'detergent', unit: '1 L', off: 12, description: 'Front/top load stain removal laundry liquid.'),
];

final Map<String, Product> _catalogByCode = {for (final p in catalog) p.code: p};

class Cart extends ChangeNotifier {
  /// Demo staff PIN used ONLY when standalone demo panel is enabled.
  /// Set `--dart-define=DEMO_STAFF_PANEL=false` once connected to Firebase Employee Dashboard.
  static const demoStaffPassword = '1234';
  static const enableDemoStaffPanel = bool.fromEnvironment('DEMO_STAFF_PANEL', defaultValue: true);

  /// Pass real verified merchant UPI ID via `--dart-define=MERCHANT_UPI_ID=yourstore@bank`.
  static const merchantUpiId = String.fromEnvironment('MERCHANT_UPI_ID', defaultValue: 'smartscan@upi');
  static bool get isDemoUpi => merchantUpiId == 'smartscan@upi';

  /// Demo OTP code when Firebase Phone Auth is not yet configured.
  static const demoOtpCode = '123456';

  final Map<String, OrderLine> _lines = {};
  final List<ReceiptRecord> receiptHistory = [];

  String? customerPhone;
  OrderStatus status = OrderStatus.shopping;
  String? staffRemark;
  String paymentMethod = 'UPI';
  String orderId = _newOrderId();
  int? budgetPaise; // Optional shopper budget limit in paise
  String lastScannerMode = 'HID Ready';
  DateTime? lastScanAt;

  static String _newOrderId() {
    final r = Random();
    final digits = List.generate(6, (_) => r.nextInt(10)).join();
    return 'SS-$digits';
  }

  bool get isLoggedIn => customerPhone != null && customerPhone!.isNotEmpty;
  bool get locked => status == OrderStatus.requested || status == OrderStatus.approved || status == OrderStatus.paid;

  Product? find(String code) => _catalogByCode[code];

  List<(Product, int)> get lines => [for (final l in _lines.values) (l.product, l.qty)];
  List<OrderLine> get orderLines => _lines.values.toList(growable: false);
  int qtyOf(String code) => _lines[code]?.qty ?? 0;

  int get count => _lines.values.fold(0, (a, l) => a + l.qty);
  int get subtotal => _lines.values.fold(0, (a, l) => a + l.lineSubtotal);
  int get total => _lines.values.fold(0, (a, l) => a + l.lineTotal);
  int get saved => _lines.values.fold(0, (a, l) => a + l.lineSaving);

  double get budgetProgress =>
      (budgetPaise == null || budgetPaise! <= 0) ? 0.0 : (total / budgetPaise!).clamp(0.0, 1.5);
  bool get isNearBudget => budgetPaise != null && budgetPaise! > 0 && total >= (budgetPaise! * 0.8) && total <= budgetPaise!;
  bool get isOverBudget => budgetPaise != null && budgetPaise! > 0 && total > budgetPaise!;

  static List<String> get categories {
    final seen = <String>{};
    return [for (final p in catalog) if (seen.add(p.category)) p.category];
  }

  static List<Product> get allDiscounted => catalog.where((p) => p.off > 0).toList();

  static List<Product> offersInCategory(String category) {
    if (category == 'All') return allDiscounted;
    return catalog.where((p) => p.off > 0 && p.category == category).toList();
  }

  /// Competing-brand cheaper alternatives in the exact same subcategory.
  static List<Product> competingDealsFor(Product item) => catalog
      .where((p) => p.code != item.code && p.subcategory == item.subcategory && p.net < item.net)
      .toList()
    ..sort((a, b) => a.net.compareTo(b.net));

  /// Competing-brand offers for everything currently in the basket.
  List<BrandSwapSuggestion> get brandSwaps {
    final result = <BrandSwapSuggestion>[];
    for (final line in _lines.values) {
      final alternatives = catalog
          .where((p) =>
              p.code != line.product.code &&
              p.subcategory == line.product.subcategory &&
              p.off > 0 &&
              p.net < line.unitNetPaise &&
              !_lines.containsKey(p.code))
          .toList()
        ..sort((a, b) => a.net.compareTo(b.net));
      for (final alt in alternatives.take(2)) {
        result.add(BrandSwapSuggestion(inCart: line.product, alternative: alt, qty: line.qty));
      }
    }
    result.sort((a, b) => b.totalSaving.compareTo(a.totalSaving));
    return result;
  }

  /// Smart paired offers (max 3), excluding competing-brand swaps already shown.
  List<Product> get offers {
    final swapCodes = {for (final s in brandSwaps) s.alternative.code};
    return catalog
        .where((p) =>
            p.off > 0 &&
            p.pairs != null &&
            _lines.containsKey(p.pairs) &&
            !_lines.containsKey(p.code) &&
            !swapCodes.contains(p.code))
        .take(3)
        .toList();
  }

  String get upiUri {
    final amt = (total / 100).toStringAsFixed(2);
    return 'upi://pay?pa=$merchantUpiId&pn=${Uri.encodeComponent('SmartScan AI')}&am=$amt&cu=INR&tn=${Uri.encodeComponent('Order $orderId')}';
  }

  void setBudget(int? paise) {
    budgetPaise = (paise != null && paise > 0) ? paise : null;
    notifyListeners();
  }

  void login(String phone) {
    customerPhone = phone.trim();
    status = OrderStatus.shopping;
    staffRemark = null;
    orderId = _newOrderId();
    notifyListeners();
  }

  /// Clears basket & customer session data for shared-device privacy.
  void logout() {
    _lines.clear();
    customerPhone = null;
    status = OrderStatus.shopping;
    staffRemark = null;
    paymentMethod = 'UPI';
    budgetPaise = null;
    lastScannerMode = 'HID Ready';
    lastScanAt = null;
    orderId = _newOrderId();
    notifyListeners();
  }

  void markScanSource(String mode) {
    lastScannerMode = mode;
    lastScanAt = DateTime.now();
  }

  bool add(String code, {String source = 'HID Scanner'}) {
    final ok = _change(code, 1);
    if (ok) markScanSource(source);
    return ok;
  }

  bool remove(String code) => _change(code, -1);

  bool _change(String code, int d) {
    final product = find(code);
    if (locked || product == null) return false;
    final current = _lines[code]?.qty ?? 0;
    final next = current + d;
    if (d < 0 && current == 0) return false;
    if (next > 0) {
      _lines[code] = OrderLine(
        product: product,
        qty: next,
        unitPricePaise: product.price,
        unitNetPaise: product.net,
        discountPercent: product.off,
      );
    } else {
      _lines.remove(code);
    }
    if (status == OrderStatus.rejected) {
      status = OrderStatus.shopping;
      staffRemark = null;
    }
    notifyListeners();
    return true;
  }

  bool deleteItem(String code) {
    if (locked || !_lines.containsKey(code)) return false;
    _lines.remove(code);
    notifyListeners();
    return true;
  }

  bool swapItem(String oldCode, String newCode) {
    final newProd = find(newCode);
    if (locked || !_lines.containsKey(oldCode) || newProd == null) return false;
    final oldQty = _lines.remove(oldCode)!.qty;
    final existingQty = _lines[newCode]?.qty ?? 0;
    _lines[newCode] = OrderLine(
      product: newProd,
      qty: existingQty + oldQty,
      unitPricePaise: newProd.price,
      unitNetPaise: newProd.net,
      discountPercent: newProd.off,
    );
    notifyListeners();
    return true;
  }

  void requestCheckout() {
    if (count == 0 || status == OrderStatus.requested) return;
    status = OrderStatus.requested;
    staffRemark = null;
    notifyListeners();
  }

  void cancelCheckout() {
    if (status == OrderStatus.shopping) return;
    status = OrderStatus.shopping;
    staffRemark = null;
    notifyListeners();
  }

  /// Demo verification (replace with Firebase Employee Dashboard approval stream).
  bool verifyAndApprove(String password) {
    if (status != OrderStatus.requested) return false;
    if (password.trim() != demoStaffPassword) return false;
    status = OrderStatus.approved;
    staffRemark = null;
    notifyListeners();
    return true;
  }

  /// Simulates employee rejecting a basket with a remark (hides QR, returns to shopping).
  void rejectOrder(String remark) {
    if (status != OrderStatus.requested) return;
    status = OrderStatus.rejected;
    staffRemark = remark.trim().isEmpty ? 'Please re-check items with staff.' : remark.trim();
    notifyListeners();
  }

  void markPaid(String method) {
    if (status != OrderStatus.approved) return;
    paymentMethod = method;
    status = OrderStatus.paid;
    receiptHistory.insert(
      0,
      ReceiptRecord(
        orderId: orderId,
        customerPhone: customerPhone ?? 'Guest',
        paymentMethod: method,
        paidAt: DateTime.now(),
        lines: orderLines,
        subtotalPaise: subtotal,
        totalPaise: total,
        savedPaise: saved,
      ),
    );
    notifyListeners();
  }

  ReceiptRecord? get latestReceipt => receiptHistory.isNotEmpty ? receiptHistory.first : null;

  void resetCheckout() {
    _lines.clear();
    status = OrderStatus.shopping;
    staffRemark = null;
    paymentMethod = 'UPI';
    orderId = _newOrderId();
    notifyListeners();
  }
}
