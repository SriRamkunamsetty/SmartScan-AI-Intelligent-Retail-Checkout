import 'package:flutter_test/flutter_test.dart';
import 'package:smartscan_basket/store.dart';

void main() {
  test('Cart formats Indian rupees accurately from paise', () {
    expect(rupees(0), '₹0.00');
    expect(rupees(14650), '₹146.50');
    expect(rupees(123456), '₹1,234.56');
    expect(rupees(12345678), '₹1,23,456.78');
  });

  test('Cart login, add, deleteItem, and resetCheckout flow', () {
    final cart = Cart();
    expect(cart.isLoggedIn, isFalse);

    cart.login('+91 9876543210');
    expect(cart.isLoggedIn, isTrue);

    expect(cart.add('890100'), isTrue); // Bread ₹40
    expect(cart.add('890100'), isTrue); // Bread ×2
    expect(cart.count, 2);
    expect(cart.total, 8000);

    // Delete removes entire line regardless of qty.
    expect(cart.deleteItem('890100'), isTrue);
    expect(cart.count, 0);
    expect(cart.lines, isEmpty);

    // Competing-brand sanitizer swap detection.
    cart.add('890200'); // PureGuard Sanitizer ₹120 (0% off)
    final swaps = cart.brandSwaps;
    expect(swaps, isNotEmpty);
    expect(swaps.first.alternative.brand, 'ShieldFresh'); // 25% off → ₹90
    expect(swaps.first.totalSaving, 3000);

    // Explicit swap replaces old brand with discounted brand.
    expect(cart.swapItem('890200', swaps.first.alternative.code), isTrue);
    expect(cart.total, 9000);
    expect(cart.saved, 3000);

    // Reset clears basket and resets status.
    cart.requestCheckout();
    expect(cart.locked, isTrue);
    cart.resetCheckout();
    expect(cart.locked, isFalse);
    expect(cart.count, 0);
    expect(cart.status, OrderStatus.shopping);
  });

  test('Staff password strictly gates QR approval', () {
    final cart = Cart();
    cart.login('+91 9876543210');
    cart.add('890102'); // Milk

    cart.requestCheckout();
    expect(cart.status, OrderStatus.requested);

    // Wrong password rejected.
    expect(cart.verifyAndApprove('9999'), isFalse);
    expect(cart.status, OrderStatus.requested);

    // Correct demo password unlocks QR.
    expect(cart.verifyAndApprove(Cart.demoStaffPassword), isTrue);
    expect(cart.status, OrderStatus.approved);
    expect(cart.upiUri, contains('upi://pay?'));
    expect(cart.upiUri, contains('am=30.00'));

    // Mark paid & logout clears customer data.
    cart.markPaid('UPI');
    expect(cart.status, OrderStatus.paid);
    cart.logout();
    expect(cart.isLoggedIn, isFalse);
    expect(cart.count, 0);
  });
}
