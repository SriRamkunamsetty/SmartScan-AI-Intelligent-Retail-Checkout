import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'glass.dart';
import 'store.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, colorSchemeSeed: C.iris, platform: TargetPlatform.iOS),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final cart = Cart();
  final scan = TextEditingController();
  final focus = FocusNode();
  int tab = 0;

  @override
  void dispose() {
    cart.dispose();
    scan.dispose();
    focus.dispose();
    super.dispose();
  }

  void onScan(String code) {
    final ok = cart.add(code.trim());
    scan.clear();
    focus.requestFocus();
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(cart.locked ? 'Cancel checkout to add items.' : 'Barcode not found. Ask a staff member.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(children: [
          const Positioned.fill(child: Aurora()),
          SafeArea(
            child: ListenableBuilder(
              listenable: cart,
              builder: (_, __) => Column(children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.all(20), children: switch (tab) {
                    0 => cartView(),
                    1 => offerView(),
                    _ => checkoutView(),
                  }),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: PillNav(
                    index: tab,
                    onTap: (i) => setState(() => tab = i),
                    items: const [
                      (CupertinoIcons.cart_fill, 'Basket'),
                      (CupertinoIcons.sparkles, 'Offers'),
                      (CupertinoIcons.checkmark_seal_fill, 'Checkout'),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ]),
      );

  Widget title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(t, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
      );

  Widget row(Product p, String sub, Widget trailing) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Glass(
          child: Row(children: [
            Text(p.emoji, style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                Text(sub, style: const TextStyle(color: C.mint)),
              ]),
            ),
            trailing,
          ]),
        ),
      );

  List<Widget> cartView() => [
        title('Your basket'),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rupees(cart.total), style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800)),
            Text('${cart.count} items, you save ${rupees(cart.saved)}'),
            TextField(
              controller: scan,
              focusNode: focus,
              autofocus: true,
              keyboardType: TextInputType.none,
              onSubmitted: onScan,
              decoration: const InputDecoration(hintText: 'Ready to scan', border: InputBorder.none),
            ),
            Wrap(spacing: 8, children: [
              for (final p in [catalog[0], catalog[2]])
                ActionChip(label: Text('Sample scan: ${p.name}'), onPressed: () => onScan(p.code)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        if (cart.lines.isEmpty) const Text('Scan a product to start your basket.'),
        for (final (p, n) in cart.lines)
          row(
            p,
            rupees(p.net * n),
            Row(children: [
              IconButton(tooltip: 'Remove one', onPressed: () => cart.remove(p.code), icon: const Icon(CupertinoIcons.minus_circle)),
              Text('$n'),
              IconButton(tooltip: 'Add one', onPressed: () => cart.add(p.code), icon: const Icon(CupertinoIcons.plus_circle)),
            ]),
          ),
      ];

  List<Widget> offerView() => [
        title('Picked for your basket'),
        if (cart.offers.isEmpty) const Text('Offers appear as you scan. Try bread or milk.'),
        for (final p in cart.offers)
          row(p, '${p.off}% off, now ${rupees(p.net)}',
              const Text('Scan to add', style: TextStyle(color: C.apricot))),
      ];

  List<Widget> checkoutView() => [
        title('Checkout'),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('To pay ${rupees(cart.total)}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(cart.locked
                ? 'Waiting for a staff member to check your basket.'
                : 'A staff member checks your basket before you pay.'),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.apricot, foregroundColor: C.ink, minimumSize: const Size.fromHeight(54)),
              onPressed: cart.count == 0 ? null : () => cart.lock(!cart.locked),
              child: Text(cart.locked ? 'Cancel checkout' : 'Request checkout'),
            ),
          ]),
        ),
      ];
}
