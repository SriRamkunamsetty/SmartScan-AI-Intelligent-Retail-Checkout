import 'package:flutter/foundation.dart';

/// Money is held in paise to avoid rounding errors.
String rupees(int p) => '₹${(p / 100).toStringAsFixed(2)}';

class Product {
  const Product(this.code, this.name, this.price, this.emoji, {this.off = 0, this.pairs});
  final String code, name, emoji;
  final int price, off; // off = discount percent
  final String? pairs; // barcode this item is often bought with
  int get net => price * (100 - off) ~/ 100;
}

/// Sample catalogue. Replace with the backend lookup.
const catalog = [
  Product('890100', 'Bread', 4000, '🍞'),
  Product('890101', 'Mixed fruit jam', 9000, '🍓', off: 15, pairs: '890100'),
  Product('890102', 'Milk 500 ml', 3000, '🥛'),
  Product('890103', 'Tea powder 250 g', 14000, '🍵', off: 10, pairs: '890102'),
  Product('890104', 'Biscuits', 2000, '🍪', off: 5, pairs: '890102'),
];

class Cart extends ChangeNotifier {
  final Map<String, int> _qty = {};
  bool locked = false; // true while waiting for staff

  Product? find(String code) => catalog.where((p) => p.code == code).firstOrNull;
  List<(Product, int)> get lines => [for (final e in _qty.entries) (find(e.key)!, e.value)];
  int get count => _qty.values.fold(0, (a, b) => a + b);
  int get total => lines.fold(0, (a, l) => a + l.$1.net * l.$2);
  int get saved => lines.fold(0, (a, l) => a + (l.$1.price - l.$1.net) * l.$2);
  List<Product> get offers => catalog
      .where((p) => p.off > 0 && _qty.containsKey(p.pairs) && !_qty.containsKey(p.code))
      .take(3)
      .toList();

  bool add(String code) => _change(code, 1);
  bool remove(String code) => _change(code, -1);

  bool _change(String code, int d) {
    if (locked || find(code) == null) return false;
    final n = (_qty[code] ?? 0) + d;
    n > 0 ? _qty[code] = n : _qty.remove(code);
    notifyListeners();
    return true;
  }

  void lock(bool v) {
    locked = v;
    notifyListeners();
  }
}
