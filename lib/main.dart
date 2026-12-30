import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'ai_service.dart';
import 'glass.dart';
import 'login_view.dart';
import 'store.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SmartScan AI',
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: C.iris,
          platform: TargetPlatform.iOS,
          scaffoldBackgroundColor: C.ink,
          dialogTheme: DialogThemeData(
            backgroundColor: C.inkSoft,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          ),
        ),
        home: const SmartScanRoot(),
      );
}

class SmartScanRoot extends StatefulWidget {
  const SmartScanRoot({super.key});

  @override
  State<SmartScanRoot> createState() => _SmartScanRootState();
}

class _SmartScanRootState extends State<SmartScanRoot> {
  final cart = Cart();

  @override
  void dispose() {
    cart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cart,
        builder: (context, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: cart.isLoggedIn
              ? Home(key: const ValueKey('home'), cart: cart)
              : PhoneLoginView(
                  key: const ValueKey('login'),
                  onVerified: cart.login,
                ),
        ),
      );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.cart});
  final Cart cart;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final scanCtrl = TextEditingController();
  final scanFocus = FocusNode();
  final staffPwdCtrl = TextEditingController();
  final aiAskCtrl = TextEditingController();
  int tab = 0;
  String selectedCategory = 'All';
  String? staffError;

  AiInsight _insight = const AiInsight(
    message:
        'Scan items like Bread, Milk, or Hand Sanitizer and I will compare brands across categories to find you better offers.',
    source: 'On-device smart engine',
  );
  bool _aiLoading = false;
  Timer? _aiDebounce;
  String _lastBasketSignature = '';

  Cart get cart => widget.cart;

  @override
  void initState() {
    super.initState();
    cart.addListener(_onCartChanged);
    _lastBasketSignature = _basketSignature();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) scanFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _aiDebounce?.cancel();
    cart.removeListener(_onCartChanged);
    scanCtrl.dispose();
    scanFocus.dispose();
    staffPwdCtrl.dispose();
    aiAskCtrl.dispose();
    super.dispose();
  }

  String _basketSignature() => cart.lines.map((l) => '${l.$1.code}:${l.$2}').join(',');

  void _onCartChanged() {
    final sig = _basketSignature();
    if (sig != _lastBasketSignature) {
      _lastBasketSignature = sig;
      _scheduleAiRefresh();
    }
  }

  void _scheduleAiRefresh() {
    _aiDebounce?.cancel();
    _aiDebounce = Timer(const Duration(milliseconds: 350), _refreshAiInsight);
  }

  Future<void> _refreshAiInsight() async {
    if (!mounted) return;
    setState(() => _aiLoading = true);
    final res = await GeminiBasketAI.analyzeBasket(cart);
    if (!mounted) return;
    setState(() {
      _insight = res;
      _aiLoading = false;
    });
  }

  Future<void> _askAi() async {
    final q = aiAskCtrl.text.trim();
    if (q.isEmpty) return;
    aiAskCtrl.clear();
    FocusScope.of(context).unfocus();
    setState(() => _aiLoading = true);
    final res = await GeminiBasketAI.askQuestion(cart, q);
    if (!mounted) return;
    setState(() {
      _insight = res;
      _aiLoading = false;
    });
    if (tab == 0 || tab == 1) scanFocus.requestFocus();
  }

  void _showSnack(String msg, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1800),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 88),
        backgroundColor: isError ? const Color(0xFF3E1928) : C.inkSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: (isError ? C.rose : C.mint).withValues(alpha: 0.45)),
        ),
        content: Text(msg, style: const TextStyle(color: C.mist, fontWeight: FontWeight.w500)),
      ),
    );
  }

  void onScan(String raw) {
    final code = raw.trim();
    scanCtrl.clear();
    if (tab == 0 || tab == 1) scanFocus.requestFocus();
    if (code.isEmpty) return;

    final product = cart.find(code);
    final ok = cart.add(code);
    if (!ok) {
      HapticFeedback.heavyImpact();
      _showSnack(
        cart.locked ? 'Checkout is locked. Cancel checkout to add items.' : 'Barcode "$code" not found.',
        isError: true,
      );
      return;
    }

    HapticFeedback.lightImpact();
    if (product != null) {
      _showSnack('Added ${product.brand} ${product.name} (${rupees(product.net)})');
    }
  }

  Future<void> _confirmResetCheckout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset checkout?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'This will delete all items from your basket and clear any checkout verification.',
          style: TextStyle(color: C.mistMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep items', style: TextStyle(color: C.mistMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.rose, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset all'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      HapticFeedback.mediumImpact();
      staffPwdCtrl.clear();
      setState(() => staffError = null);
      cart.resetCheckout();
      _showSnack('Basket cleared and checkout reset.');
    }
  }

  Future<void> _confirmLogout() async {
    if (cart.count == 0) {
      cart.logout();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End shopping session?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'Logging out clears all items in the basket so the next shopper sees a clean screen.',
          style: TextStyle(color: C.mistMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay', style: TextStyle(color: C.mistMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.apricot, foregroundColor: C.ink),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      cart.logout();
    }
  }

  Future<void> _openAiKeySheet() async {
    final ctrl = TextEditingController(text: GeminiBasketAI.activeKey);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gemini AI API Key', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stored in memory for this session only (never saved in git). Leave blank to use the built-in grounded smart engine.',
              style: TextStyle(fontSize: 12.5, color: C.mistMuted, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              obscureText: true,
              style: const TextStyle(color: C.mist),
              decoration: InputDecoration(
                hintText: 'AIza...',
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Clear key', style: TextStyle(color: C.rose)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: C.mistMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.iris, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null && mounted) {
      GeminiBasketAI.setSessionKey(saved);
      _showSnack(saved.isEmpty ? 'Switched to on-device smart AI.' : 'Gemini key set for this session.');
      _refreshAiInsight();
    }
  }

  void _verifyStaffPassword() {
    final ok = cart.verifyAndApprove(staffPwdCtrl.text);
    if (!ok) {
      HapticFeedback.heavyImpact();
      setState(() => staffError = 'Incorrect password. Basket remains locked (demo PIN: ${Cart.demoStaffPassword}).');
      return;
    }
    HapticFeedback.mediumImpact();
    staffPwdCtrl.clear();
    setState(() => staffError = null);
    FocusScope.of(context).unfocus();
    _showSnack('Basket verified! UPI QR code is now ready.');
  }

  String _categoryEmoji(String category) => switch (category) {
        'Bakery' => '🥖',
        'Dairy & Drinks' => '🥛',
        'Personal Care' => '🧴',
        'Snacks' => '🍪',
        'Household' => '🧹',
        _ => '🏷️',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Aurora()),
          // Tiny always-mounted HID scanner sink when viewing Offers so "Scan to add" works.
          if (tab == 1)
            Positioned(
              left: 0,
              top: 0,
              child: SizedBox(
                width: 1,
                height: 1,
                child: Opacity(
                  opacity: 0.0,
                  child: TextField(
                    controller: scanCtrl,
                    focusNode: scanFocus,
                    autofocus: true,
                    keyboardType: TextInputType.none,
                    onSubmitted: onScan,
                  ),
                ),
              ),
            ),
          SafeArea(
            child: ListenableBuilder(
              listenable: cart,
              builder: (_, __) {
                final swapAndOfferCount = cart.brandSwaps.length + cart.offers.length;
                return Column(
                  children: [
                    _topHeader(),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        switchInCurve: Curves.easeOutCubic,
                        child: ListView(
                          key: ValueKey('tab-$tab'),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          children: switch (tab) {
                            0 => cartView(),
                            1 => offerView(),
                            _ => checkoutView(),
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: PillNav(
                        index: tab,
                        badges: {
                          if (cart.count > 0) 0: cart.count,
                          if (swapAndOfferCount > 0) 1: swapAndOfferCount,
                        },
                        onTap: (i) {
                          HapticFeedback.selectionClick();
                          setState(() => tab = i);
                          if (i == 0 || i == 1) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) scanFocus.requestFocus();
                            });
                          }
                        },
                        items: const [
                          (CupertinoIcons.cart_fill, 'Basket'),
                          (CupertinoIcons.sparkles, 'Offers'),
                          (CupertinoIcons.checkmark_seal_fill, 'Checkout'),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _topHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
        child: Row(
          children: [
            Glass(
              radius: 20,
              blur: 14,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.person_crop_circle_fill, size: 15, color: C.mint),
                  const SizedBox(width: 6),
                  Text(
                    cart.customerPhone ?? '',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: C.mist),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Text(
              cart.orderId,
              style: const TextStyle(fontSize: 11.5, color: C.mistMuted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'End session / Log out',
              onPressed: _confirmLogout,
              icon: const Icon(CupertinoIcons.square_arrow_right, size: 20, color: C.mistMuted),
            ),
          ],
        ),
      );

  Widget _title(String t, {String? subtitle}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t,
              style: const TextStyle(
                fontSize: 33,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                color: C.mist,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 13.5, color: C.mistMuted)),
            ],
          ],
        ),
      );

  Widget _aiCard() {
    final swaps = cart.brandSwaps;
    final badgeColor = _insight.isLiveGemini ? C.mint : C.iris;
    return Glass(
      radius: 26,
      tint: C.iris,
      elevated: true,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.sparkles, color: C.orchid, size: 18),
              const SizedBox(width: 6),
              const Text(
                'SmartScan AI',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.mist),
              ),
              const SizedBox(width: 8),
              GlassBadge(
                text: _insight.isLiveGemini ? 'Gemini Live' : 'Smart Engine',
                color: badgeColor,
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Configure Gemini API key',
                onPressed: _openAiKeySheet,
                icon: Icon(
                  GeminiBasketAI.hasKey ? CupertinoIcons.checkmark_shield_fill : CupertinoIcons.lock_fill,
                  size: 17,
                  color: GeminiBasketAI.hasKey ? C.mint : C.mistMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_aiLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: C.mint)),
                  SizedBox(width: 10),
                  Text('Analysing basket & brand offers…', style: TextStyle(fontSize: 13, color: C.mistMuted)),
                ],
              ),
            )
          else
            Text(
              _insight.message,
              style: const TextStyle(fontSize: 13.5, color: C.mist, height: 1.4),
            ),
          if (swaps.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final s in swaps.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: C.mint.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: C.mint.withValues(alpha: 0.38)),
                  ),
                  child: Row(
                    children: [
                      Text(s.alternative.emoji, style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Save ${rupees(s.totalSaving)} · ${s.alternative.brand}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.mint),
                            ),
                            Text(
                              '${s.alternative.name} (${s.alternative.off}% off, ${rupees(s.alternative.net)}) instead of ${s.inCart.brand}',
                              style: const TextStyle(fontSize: 11.5, color: C.mistMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: C.mint,
                          foregroundColor: C.ink,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: cart.locked
                            ? null
                            : () {
                                HapticFeedback.mediumImpact();
                                cart.swapItem(s.inCart.code, s.alternative.code);
                                _showSnack('Swapped to ${s.alternative.brand} ${s.alternative.name}!');
                              },
                        child: const Text('Swap', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.only(left: 12, right: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: aiAskCtrl,
                    style: const TextStyle(fontSize: 13, color: C.mist),
                    onSubmitted: (_) => _askAi(),
                    decoration: const InputDecoration(
                      hintText: 'Ask AI: "Cheaper sanitizer?"',
                      hintStyle: TextStyle(fontSize: 12.5, color: Colors.white38),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ask AI',
                  onPressed: _askAi,
                  icon: const Icon(CupertinoIcons.arrow_up_circle_fill, color: C.iris, size: 24),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _basketRow(Product p, int qty) {
    final disabled = cart.locked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey('cart-${p.code}'),
        direction: disabled ? DismissDirection.none : DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 22),
          decoration: BoxDecoration(
            color: C.rose.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: C.rose.withValues(alpha: 0.5)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Delete', style: TextStyle(color: C.rose, fontWeight: FontWeight.w700)),
              SizedBox(width: 6),
              Icon(CupertinoIcons.trash_fill, color: C.rose, size: 20),
            ],
          ),
        ),
        onDismissed: (_) {
          HapticFeedback.mediumImpact();
          cart.deleteItem(p.code);
          _showSnack('Removed ${p.brand} ${p.name}.');
        },
        child: Glass(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Text(p.emoji, style: const TextStyle(fontSize: 32)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.mist),
                    ),
                    Text(
                      '${p.brand} · ${p.unit}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: C.mistMuted),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          rupees(p.net * qty),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.mint),
                        ),
                        if (p.off > 0) ...[
                          const SizedBox(width: 6),
                          Text(
                            rupees(p.price * qty),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: C.mistMuted,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Opacity(
                opacity: disabled ? 0.4 : 1.0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Remove one',
                      onPressed: disabled
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              cart.remove(p.code);
                            },
                      icon: const Icon(CupertinoIcons.minus_circle, size: 22),
                    ),
                    Text('$qty', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Add one',
                      onPressed: disabled
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              cart.add(p.code);
                            },
                      icon: const Icon(CupertinoIcons.plus_circle, size: 22),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Delete item',
                      onPressed: disabled
                          ? null
                          : () {
                              HapticFeedback.mediumImpact();
                              cart.deleteItem(p.code);
                              _showSnack('Deleted ${p.brand} ${p.name}.');
                            },
                      icon: const Icon(CupertinoIcons.trash, size: 19, color: C.rose),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> cartView() {
    final itemWord = cart.count == 1 ? 'item' : 'items';
    final sampleItems = [
      catalog.firstWhere((p) => p.code == '890100'), // Bread
      catalog.firstWhere((p) => p.code == '890102'), // Milk
      catalog.firstWhere((p) => p.code == '890200'), // PureGuard Sanitizer (triggers AI swap!)
      catalog.firstWhere((p) => p.code == '890400'), // Vim Dishwash (triggers AI swap!)
    ];

    return [
      _title('Your basket'),
      Glass(
        radius: 30,
        elevated: true,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    rupees(cart.total),
                    style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, letterSpacing: -1.5),
                  ),
                ),
                if (cart.locked)
                  GlassBadge(
                    text: cart.status == OrderStatus.approved
                        ? 'Approved'
                        : cart.status == OrderStatus.paid
                            ? 'Paid'
                            : 'Locked',
                    color: cart.status == OrderStatus.approved || cart.status == OrderStatus.paid
                        ? C.mint
                        : C.apricot,
                    icon: CupertinoIcons.lock_fill,
                  ),
              ],
            ),
            Text(
              '${cart.count} $itemWord · You save ${rupees(cart.saved)}',
              style: const TextStyle(fontSize: 14, color: C.mint, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: TextField(
                controller: scanCtrl,
                focusNode: scanFocus,
                autofocus: true,
                keyboardType: TextInputType.none,
                onSubmitted: onScan,
                decoration: const InputDecoration(
                  icon: Icon(CupertinoIcons.barcode_viewfinder, color: C.mistMuted, size: 20),
                  hintText: 'Ready for barcode scanner…',
                  hintStyle: TextStyle(color: Colors.white54, fontSize: 14),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Quick sample scan',
              style: TextStyle(fontSize: 11.5, color: C.mistMuted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in sampleItems)
                  ActionChip(
                    avatar: Text(p.emoji, style: const TextStyle(fontSize: 14)),
                    label: Text(
                      p.name == 'Hand Sanitizer' || p.name == 'Dishwash Gel'
                          ? '${p.brand} ${p.name}'
                          : p.name,
                      style: const TextStyle(fontSize: 12),
                    ),
                    backgroundColor: Colors.white.withValues(alpha: 0.09),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                    onPressed: cart.locked ? null : () => onScan(p.code),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _aiCard(),
      const SizedBox(height: 16),
      if (cart.lines.isEmpty)
        Glass(
          padding: const EdgeInsets.all(20),
          child: const Row(
            children: [
              Icon(CupertinoIcons.barcode, size: 28, color: C.mistMuted),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Scan a product or tap a sample chip above to start your basket.',
                  style: TextStyle(color: C.mistMuted, height: 1.4),
                ),
              ),
            ],
          ),
        )
      else ...[
        Row(
          children: [
            const Text(
              'Basket items',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.mist),
            ),
            const Spacer(),
            Text(
              'Swipe left or tap trash to delete',
              style: const TextStyle(fontSize: 11.5, color: C.mistMuted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final (p, qty) in cart.lines) _basketRow(p, qty),
      ],
    ];
  }

  List<Widget> offerView() {
    final cats = ['All', ...Cart.categories];
    final filtered = Cart.offersInCategory(selectedCategory);
    final grouped = <String, List<Product>>{};
    for (final p in filtered) {
      grouped.putIfAbsent(p.category, () => []).add(p);
    }

    return [
      _title(
        'Offers by category',
        subtitle: '${Cart.allDiscounted.length} active deals across ${Cart.categories.length} categories',
      ),
      SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: cats.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final c = cats[i];
            return GlassChip(
              label: c,
              count: Cart.offersInCategory(c).length,
              selected: selectedCategory == c,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => selectedCategory = c);
              },
            );
          },
        ),
      ),
      const SizedBox(height: 16),
      for (final entry in grouped.entries) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 6),
          child: Row(
            children: [
              Text(_categoryEmoji(entry.key), style: const TextStyle(fontSize: 19)),
              const SizedBox(width: 8),
              Text(
                entry.key,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.mist),
              ),
              const SizedBox(width: 8),
              GlassBadge(
                text: '${entry.value.length} offers',
                color: C.apricot,
              ),
            ],
          ),
        ),
        for (final p in entry.value)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Glass(
              radius: 26,
              tint: p.pairs != null && cart.find(p.pairs!) != null && cart.lines.any((l) => l.$1.code == p.pairs)
                  ? C.mint
                  : null,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Text(p.emoji, style: const TextStyle(fontSize: 32)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.mist),
                              ),
                            ),
                            const SizedBox(width: 6),
                            GlassBadge(text: '${p.off}% OFF', color: C.mint),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${p.brand} · ${p.unit}',
                          style: const TextStyle(fontSize: 12, color: C.mistMuted),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              rupees(p.net),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: C.mint),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              rupees(p.price),
                              style: const TextStyle(
                                fontSize: 12,
                                color: C.mistMuted,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Save ${rupees(p.saving)}',
                              style: const TextStyle(fontSize: 11.5, color: C.apricot, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      foregroundColor: C.mist,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: const Size(0, 38),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                      ),
                    ),
                    onPressed: cart.locked ? null : () => onScan(p.code),
                    child: const Text('+ Add', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> checkoutView() {
    final status = cart.status;
    return [
      _title('Checkout', subtitle: 'Order ${cart.orderId} · Verified supermarket checkout'),
      Glass(
        radius: 30,
        elevated: true,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text('Subtotal', style: TextStyle(color: C.mistMuted)),
                const Spacer(),
                Text(rupees(cart.subtotal), style: const TextStyle(color: C.mist)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('Total savings', style: TextStyle(color: C.mint)),
                const Spacer(),
                Text('-${rupees(cart.saved)}', style: const TextStyle(color: C.mint, fontWeight: FontWeight.w700)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(color: Colors.white.withValues(alpha: 0.14), height: 1),
            ),
            Row(
              children: [
                const Text('To pay', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(
                  rupees(cart.total),
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: C.mist),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${cart.count} ${cart.count == 1 ? 'item' : 'items'} in basket',
              style: const TextStyle(fontSize: 12.5, color: C.mistMuted),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (status == OrderStatus.shopping) _checkoutShoppingCard(),
      if (status == OrderStatus.requested) _checkoutStaffVerifyCard(),
      if (status == OrderStatus.approved) _checkoutQrCard(),
      if (status == OrderStatus.paid) _checkoutReceiptCard(),
      const SizedBox(height: 14),
      if (cart.count > 0 || status != OrderStatus.shopping)
        Glass(
          radius: 24,
          tint: C.rose,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(CupertinoIcons.trash_fill, color: C.rose, size: 19),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Reset checkout & delete all basket items',
                  style: TextStyle(fontSize: 13, color: C.mist, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: _confirmResetCheckout,
                child: const Text('Reset', style: TextStyle(color: C.rose, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _checkoutShoppingCard() => Glass(
        radius: 28,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(CupertinoIcons.shield_lefthalf_fill, color: C.apricot, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ready for staff verification?',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Requesting checkout locks your basket. A supermarket staff member checks all items and enters their password to unlock the payment QR code.',
              style: TextStyle(color: C.mistMuted, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: C.apricot,
                foregroundColor: C.ink,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
              onPressed: cart.count == 0
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      cart.requestCheckout();
                    },
              icon: const Icon(CupertinoIcons.lock_fill, size: 19),
              label: const Text('Request Checkout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );

  Widget _checkoutStaffVerifyCard() => Glass(
        radius: 28,
        tint: C.apricot,
        elevated: true,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(CupertinoIcons.lock_shield_fill, color: C.apricot, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Staff Verification Required',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Staff member: verify every physical item matches the list below, then enter your password to reveal the payment QR code.',
              style: TextStyle(color: C.mistMuted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  for (final (p, qty) in cart.lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Text('${p.emoji}  ${p.brand} ${p.name}', style: const TextStyle(fontSize: 13)),
                          const Spacer(),
                          Text('×$qty', style: const TextStyle(fontWeight: FontWeight.w700, color: C.mint)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: staffPwdCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 17, letterSpacing: 4, color: C.mist),
              onChanged: (_) {
                if (staffError != null) setState(() => staffError = null);
              },
              onSubmitted: (_) => _verifyStaffPassword(),
              decoration: InputDecoration(
                prefixIcon: const Icon(CupertinoIcons.padlock_solid, color: C.apricot, size: 20),
                hintText: 'Staff password (demo: ${Cart.demoStaffPassword})',
                hintStyle: const TextStyle(fontSize: 13.5, letterSpacing: 0, color: Colors.white54),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.09),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                ),
              ),
            ),
            if (staffError != null) ...[
              const SizedBox(height: 8),
              Text(staffError!, style: const TextStyle(color: C.rose, fontSize: 12.5)),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: C.mint,
                foregroundColor: C.ink,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _verifyStaffPassword,
              icon: const Icon(CupertinoIcons.qrcode, size: 20),
              label: const Text('Verify & Show QR Code', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                staffPwdCtrl.clear();
                setState(() => staffError = null);
                cart.cancelCheckout();
              },
              child: const Text('Cancel checkout & edit basket', style: TextStyle(color: C.mistMuted)),
            ),
          ],
        ),
      );

  Widget _checkoutQrCard() => Glass(
        radius: 30,
        tint: C.mint,
        elevated: true,
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            const GlassBadge(
              text: 'Verified by Staff',
              color: C.mint,
              icon: CupertinoIcons.checkmark_seal_fill,
            ),
            const SizedBox(height: 12),
            Text(
              'Scan to pay ${rupees(cart.total)}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.mist),
            ),
            const SizedBox(height: 4),
            Text(
              'UPI ID: ${Cart.merchantUpiId} · ${cart.orderId}',
              style: const TextStyle(fontSize: 12.5, color: C.mistMuted),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: C.mint.withValues(alpha: 0.25), blurRadius: 24, spreadRadius: -2),
                ],
              ),
              child: QrImageView(
                data: cart.upiUri,
                size: 210,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: C.ink),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.circle,
                  color: C.ink,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Scan with GPay, PhonePe, or Paytm on your phone, or pay cash at the counter.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: C.mistMuted, height: 1.4),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: C.mint,
                      foregroundColor: C.ink,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      cart.markPaid('UPI');
                    },
                    icon: const Icon(CupertinoIcons.checkmark_alt_circle_fill, size: 18),
                    label: const Text('UPI Paid', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: C.apricot,
                      foregroundColor: C.ink,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      cart.markPaid('Cash');
                    },
                    icon: const Icon(CupertinoIcons.money_dollar_circle_fill, size: 18),
                    label: const Text('Cash Paid', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _checkoutReceiptCard() => Glass(
        radius: 30,
        tint: C.mint,
        elevated: true,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: Icon(CupertinoIcons.checkmark_seal_fill, size: 52, color: C.mint)),
            const SizedBox(height: 10),
            const Text(
              'Payment Complete',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Paid ${rupees(cart.total)} via ${cart.paymentMethod} · Saved ${rupees(cart.saved)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: C.mint, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Order ${cart.orderId} · Customer ${cart.customerPhone}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: C.mistMuted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: C.mist,
                foregroundColor: C.ink,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () {
                HapticFeedback.mediumImpact();
                cart.logout();
              },
              icon: const Icon(CupertinoIcons.person_crop_circle_badge_plus, size: 20),
              label: const Text('Done & New Shopper', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
}
