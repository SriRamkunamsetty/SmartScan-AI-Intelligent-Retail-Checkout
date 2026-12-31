import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'ai_service.dart';
import 'glass.dart';
import 'login_view.dart';
import 'product_detail_sheet.dart';
import 'store.dart';

void main() => runApp(const MyApp());

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _toggleTheme(Brightness visibleBrightness) {
    HapticFeedback.selectionClick();
    setState(() {
      _themeMode = visibleBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  ThemeData _buildTheme(Brightness brightness) {
    final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
    return ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: p.primary,
        onPrimary: p.onPrimary,
        secondary: p.text,
        onSecondary: p.bgTop,
        error: p.rose,
        onError: Colors.white,
        surface: p.surface,
        onSurface: p.text,
      ),
      platform: TargetPlatform.iOS,
      scaffoldBackgroundColor: p.bgBottom,
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        titleTextStyle: TextStyle(color: p.text, fontSize: 19, fontWeight: FontWeight.w700),
        contentTextStyle: TextStyle(color: p.muted, fontSize: 14, height: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SmartScan AI',
        themeMode: _themeMode,
        themeAnimationDuration: const Duration(milliseconds: 260),
        themeAnimationCurve: Curves.easeOutCubic,
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        home: SmartScanRoot(onToggleTheme: _toggleTheme),
      );
}

class SmartScanRoot extends StatefulWidget {
  const SmartScanRoot({super.key, required this.onToggleTheme});
  final ValueChanged<Brightness> onToggleTheme;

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
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.overlayStyle,
      child: ListenableBuilder(
        listenable: cart,
        builder: (context, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: cart.isLoggedIn
              ? Home(
                  key: const ValueKey('home'),
                  cart: cart,
                  onToggleTheme: widget.onToggleTheme,
                )
              : PhoneLoginView(
                  key: const ValueKey('login'),
                  onVerified: cart.login,
                  onToggleTheme: widget.onToggleTheme,
                ),
        ),
      ),
    );
  }
}

class Home extends StatefulWidget {
  const Home({
    super.key,
    required this.cart,
    required this.onToggleTheme,
  });

  final Cart cart;
  final ValueChanged<Brightness> onToggleTheme;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  // Idle auto-logout duration for shared supermarket basket phones.
  static const _idleTimeout = Duration(minutes: 2);

  final scanCtrl = TextEditingController();
  final scanFocus = FocusNode();
  final aiAskFocus = FocusNode();
  final staffPwdFocus = FocusNode();
  final staffRemarkFocus = FocusNode();
  final staffPwdCtrl = TextEditingController();
  final staffRemarkCtrl = TextEditingController();
  final aiAskCtrl = TextEditingController();

  // Global Bluetooth HID keyboard-wedge barcode buffer (works silently in background).
  final StringBuffer _hidBuffer = StringBuffer();
  DateTime? _lastHidKeyAt;
  bool _dialogOpen = false;

  int tab = 0;
  String selectedCategory = 'All';
  String? staffError;
  bool _showDemoStaffPanel = false;

  AiInsight _insight = const AiInsight(
    message: 'Finding the best active offers for you…',
    source: 'On-device smart engine',
  );
  bool _aiLoading = false;
  Timer? _aiDebounce;
  Timer? _idleTimer;
  bool _idleDialogOpen = false;
  String _lastBasketSignature = '';

  Cart get cart => widget.cart;

  @override
  void initState() {
    super.initState();
    cart.addListener(_onCartChanged);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    _lastBasketSignature = _basketSignature();
    _resetIdleTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        scanFocus.requestFocus();
        _refreshAiInsight();
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _aiDebounce?.cancel();
    _idleTimer?.cancel();
    cart.removeListener(_onCartChanged);
    scanCtrl.dispose();
    scanFocus.dispose();
    aiAskFocus.dispose();
    staffPwdFocus.dispose();
    staffRemarkFocus.dispose();
    staffPwdCtrl.dispose();
    staffRemarkCtrl.dispose();
    aiAskCtrl.dispose();
    super.dispose();
  }

  /// Captures Bluetooth / USB HID barcode scanner keystrokes silently in the background,
  /// auto-updating basket items, totals, budget, and AI insights with zero visible scan box.
  bool _onHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    // Do not intercept while user is intentionally typing inside a text dialog/field.
    if (_dialogOpen || aiAskFocus.hasFocus || staffPwdFocus.hasFocus || staffRemarkFocus.hasFocus) {
      return false;
    }

    final now = DateTime.now();
    if (_lastHidKeyAt != null && now.difference(_lastHidKeyAt!).inMilliseconds > 450) {
      _hidBuffer.clear();
    }
    _lastHidKeyAt = now;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      final code = _hidBuffer.toString().trim();
      _hidBuffer.clear();
      if (code.length >= 3) {
        onScan(code, source: 'Bluetooth HID');
        return true;
      }
      return false;
    }

    final ch = event.character;
    if (ch != null && ch.length == 1 && RegExp(r'[0-9A-Za-z\-]').hasMatch(ch)) {
      _hidBuffer.write(ch);
    }
    return false;
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_idleDialogOpen) return;
    _idleTimer = Timer(_idleTimeout, _showIdleWarning);
  }

  Future<void> _showIdleWarning() async {
    if (!mounted || _idleDialogOpen || !cart.isLoggedIn) return;
    _idleDialogOpen = true;
    int left = 15;
    Timer? tick;
    bool stayed = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          tick ??= Timer.periodic(const Duration(seconds: 1), (t) {
            if (!ctx.mounted) {
              t.cancel();
              return;
            }
            if (left <= 1) {
              t.cancel();
              if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
            } else {
              setLocal(() => left--);
            }
          });
          return AlertDialog(
            title: const Text('Still shopping?'),
            content: Text(
              'For your privacy on this shared basket, your session will auto-logout and clear the cart in ${left}s.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  tick?.cancel();
                  Navigator.of(ctx).pop();
                },
                child: Text('End now', style: TextStyle(color: Palette.of(ctx).rose)),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.of(ctx).primary,
                  foregroundColor: Palette.of(ctx).onPrimary,
                ),
                onPressed: () {
                  stayed = true;
                  tick?.cancel();
                  Navigator.of(ctx).pop();
                },
                child: const Text('Continue shopping'),
              ),
            ],
          );
        },
      ),
    );

    tick?.cancel();
    _idleDialogOpen = false;
    if (!mounted) return;
    if (stayed) {
      _resetIdleTimer();
    } else {
      cart.logout();
    }
  }

  String _basketSignature() =>
      '${cart.budgetPaise ?? 'none'}|${cart.lines.map((l) => '${l.$1.code}:${l.$2}').join(',')}';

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
    _resetIdleTimer();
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
    final p = Palette.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1800),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        backgroundColor: p.isDark
            ? (isError ? const Color(0xFF240B10) : const Color(0xFF101012))
            : (isError ? const Color(0xFFFEE2E2) : const Color(0xFF111114)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: (isError ? p.rose : p.divider).withValues(alpha: p.isDark ? 0.5 : 0.3)),
        ),
        content: Text(
          msg,
          style: TextStyle(
            color: p.isDark ? p.text : (isError ? const Color(0xFF991B1B) : Colors.white),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  void onScan(String raw, {String source = 'HID Scanner'}) {
    _resetIdleTimer();
    final code = raw.trim();
    scanCtrl.clear();
    if (tab == 0 || tab == 1) scanFocus.requestFocus();
    if (code.isEmpty) return;

    final product = cart.find(code);
    final ok = cart.add(code, source: source);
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

  Future<void> _openBudgetDialog() async {
    _resetIdleTimer();
    _dialogOpen = true;
    final initialRupees = cart.budgetPaise == null ? '' : (cart.budgetPaise! ~/ 100).toString();
    final result = await showDialog<int?>(
      context: context,
      builder: (_) => _BudgetDialog(
        initialText: initialRupees,
        hasExistingBudget: cart.budgetPaise != null,
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (result == -1) {
      cart.setBudget(null);
      _showSnack('Budget limit removed.');
    } else if (result != null && result > 0) {
      HapticFeedback.mediumImpact();
      cart.setBudget(result);
      _showSnack('Budget set to ${rupees(result)} — updating AI picks!');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (tab == 0 || tab == 1)) scanFocus.requestFocus();
    });
  }

  Future<void> _openReceiptHistory() async {
    _resetIdleTimer();
    final p = Palette.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Receipts'),
        content: cart.receiptHistory.isEmpty
            ? const Text('No completed receipts yet in this session.')
            : SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final r in cart.receiptHistory.take(4))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.inputFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${r.orderId} · ${r.paymentMethod}',
                                        style: TextStyle(fontWeight: FontWeight.w700, color: p.text, fontSize: 13.5)),
                                    Text('${rupees(r.totalPaise)} · Saved ${rupees(r.savedPaise)}',
                                        style: TextStyle(color: p.mint, fontSize: 12)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy receipt',
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: r.toShareableText()));
                                  Navigator.pop(ctx);
                                  _showSnack('Receipt ${r.orderId} copied to clipboard!');
                                },
                                icon: Icon(CupertinoIcons.doc_on_clipboard, size: 18, color: p.text),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: TextStyle(color: p.muted)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmResetCheckout() async {
    _resetIdleTimer();
    final p = Palette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset checkout?'),
        content: const Text(
          'This will delete all items from your basket and clear any checkout verification.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Keep items', style: TextStyle(color: p.muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.rose, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset all'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      HapticFeedback.mediumImpact();
      staffPwdCtrl.clear();
      staffRemarkCtrl.clear();
      setState(() {
        staffError = null;
        _showDemoStaffPanel = false;
      });
      cart.resetCheckout();
      _showSnack('Basket cleared and checkout reset.');
    }
  }

  Future<void> _confirmLogout() async {
    if (cart.count == 0) {
      cart.logout();
      return;
    }
    final p = Palette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End shopping session?'),
        content: const Text(
          'Logging out clears all items in the basket so the next shopper sees a clean screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Stay', style: TextStyle(color: p.muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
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

  void _openProductDetails(Product prod) {
    _resetIdleTimer();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductDetailSheet(
        product: prod,
        cart: cart,
        onNotify: _showSnack,
      ),
    );
  }

  Future<void> _openAiKeySheet() async {
    _resetIdleTimer();
    _dialogOpen = true;
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _AiKeyDialog(initialKey: GeminiBasketAI.activeKey),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (saved != null) {
      GeminiBasketAI.setSessionKey(saved);
      _showSnack(saved.isEmpty ? 'Switched to on-device smart AI.' : 'Gemini key set for this session.');
      _refreshAiInsight();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (tab == 0 || tab == 1)) scanFocus.requestFocus();
    });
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
    staffRemarkCtrl.clear();
    setState(() => staffError = null);
    FocusScope.of(context).unfocus();
    _showSnack('Basket verified! UPI QR code is now ready.');
  }

  void _rejectBasket() {
    HapticFeedback.mediumImpact();
    cart.rejectOrder(staffRemarkCtrl.text);
    staffPwdCtrl.clear();
    staffRemarkCtrl.clear();
    setState(() {
      staffError = null;
      _showDemoStaffPanel = false;
    });
    _showSnack('Basket returned for correction. QR remains hidden.', isError: true);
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
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _resetIdleTimer(),
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: Aurora()),
            // Invisible background IME sink for Bluetooth HID scanners that inject text via InputConnection.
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
                    onSubmitted: (v) => onScan(v, source: 'Bluetooth HID'),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: cart,
              builder: (_, __) {
                final swapAndOfferCount = cart.brandSwaps.length + cart.offers.length;
                return Stack(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          _topHeader(),
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: ListView(
                                key: ValueKey('tab-$tab'),
                                physics: const BouncingScrollPhysics(
                                  parent: AlwaysScrollableScrollPhysics(),
                                ),
                                padding: const EdgeInsets.fromLTRB(18, 4, 18, 128),
                                children: switch (tab) {
                                  0 => cartView(),
                                  1 => offerView(),
                                  _ => checkoutView(),
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: PillNav(
                        index: tab,
                        badges: {
                          if (cart.count > 0) 0: cart.count,
                          if (swapAndOfferCount > 0) 1: swapAndOfferCount,
                        },
                        onTap: (i) {
                          _resetIdleTimer();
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
          ],
        ),
      ),
    );
  }

  Widget _topHeader() {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 8, 2),
      child: Row(
        children: [
          Glass(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.person_crop_circle_fill, size: 15, color: p.mint),
                const SizedBox(width: 6),
                Text(
                  cart.customerPhone ?? '',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.text),
                ),
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Receipts history',
            onPressed: _openReceiptHistory,
            icon: Icon(CupertinoIcons.doc_text, size: 18, color: p.muted),
          ),
          ThemeToggleButton(
            size: 19,
            onToggle: () => widget.onToggleTheme(Theme.of(context).brightness),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'End session / Log out',
            onPressed: _confirmLogout,
            icon: Icon(CupertinoIcons.square_arrow_right, size: 19, color: p.muted),
          ),
        ],
      ),
    );
  }

  Widget _title(String t, {String? subtitle}) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t,
            style: TextStyle(fontSize: 31, fontWeight: FontWeight.w800, letterSpacing: -1, color: p.text),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(fontSize: 13.5, color: p.muted)),
          ],
        ],
      ),
    );
  }

  Widget _budgetCard() {
    final p = Palette.of(context);
    if (cart.budgetPaise == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _openBudgetDialog,
          child: Glass(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(CupertinoIcons.gauge, size: 17, color: p.muted),
                const SizedBox(width: 8),
                Text('Set a shopping budget limit', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text)),
                const Spacer(),
                Text('Set', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.mint)),
              ],
            ),
          ),
        ),
      );
    }

    final barColor = cart.isOverBudget
        ? p.rose
        : cart.isNearBudget
            ? const Color(0xFFF59E0B)
            : p.mint;
    final msg = cart.isOverBudget
        ? 'Over budget by ${rupees(cart.total - cart.budgetPaise!)} — check cheaper swaps below!'
        : cart.isNearBudget
            ? 'Near budget (${rupees(cart.budgetPaise! - cart.total)} left)'
            : '${rupees(cart.budgetPaise! - cart.total)} remaining of ${rupees(cart.budgetPaise!)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _openBudgetDialog,
        child: Glass(
          radius: 20,
          tint: cart.isOverBudget ? p.rose : (cart.isNearBudget ? const Color(0xFFF59E0B) : null),
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.gauge, size: 16, color: barColor),
                  const SizedBox(width: 6),
                  Text('Budget Helper', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                  const Spacer(),
                  Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.muted)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: cart.budgetProgress.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: p.inputFill,
                  valueColor: AlwaysStoppedAnimation(barColor),
                ),
              ),
              const SizedBox(height: 6),
              Text(msg, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: barColor)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aiCard() {
    final p = Palette.of(context);
    final swaps = cart.brandSwaps;
    final topPicks = cart.lines.isEmpty ? GeminiBasketAI.topDeals(limit: 3) : const <Product>[];
    return Glass(
      radius: 26,
      elevated: true,
      padding: const EdgeInsets.all(15),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(CupertinoIcons.sparkles, color: p.text, size: 18),
                const SizedBox(width: 6),
                Text('SmartScan AI', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(width: 8),
                GlassBadge(
                  text: _insight.isLiveGemini ? 'Gemini Live' : 'Smart Engine',
                  color: _insight.isLiveGemini ? p.mint : null,
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Configure Gemini API key',
                  onPressed: _openAiKeySheet,
                  icon: Icon(
                    GeminiBasketAI.hasKey ? CupertinoIcons.checkmark_shield_fill : CupertinoIcons.lock_fill,
                    size: 17,
                    color: GeminiBasketAI.hasKey ? p.mint : p.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _aiLoading
                  ? Padding(
                      key: const ValueKey('ai-loading'),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.mint)),
                          const SizedBox(width: 10),
                          Text('Finding the best deals for you…', style: TextStyle(fontSize: 13, color: p.muted)),
                        ],
                      ),
                    )
                  : Text(
                      _insight.message,
                      key: ValueKey(_insight.message),
                      style: TextStyle(fontSize: 13.5, color: p.text, height: 1.42),
                    ),
            ),
            if (topPicks.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Recommended top offers', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: p.muted)),
              const SizedBox(height: 6),
              for (final pick in topPicks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openProductDetails(pick),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.inputFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Text(pick.emoji, style: const TextStyle(fontSize: 20)),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${pick.brand} ${pick.name}',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text),
                                ),
                                Text(
                                  '${pick.off}% OFF · ${rupees(pick.net)} (${pick.category})',
                                  style: TextStyle(fontSize: 11.5, color: p.mint, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primary,
                              foregroundColor: p.onPrimary,
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                              minimumSize: const Size(0, 32),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                            ),
                            onPressed: cart.locked ? null : () => onScan(pick.code, source: 'AI Pick'),
                            child: const Text('+ Add', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
            if (swaps.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final s in swaps.take(2))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _openProductDetails(s.alternative),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: p.mint.withValues(alpha: p.isDark ? 0.11 : 0.08),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: p.mint.withValues(alpha: p.isDark ? 0.34 : 0.28)),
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
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.mint),
                                ),
                                Text(
                                  '${s.alternative.name} (${s.alternative.off}% off, ${rupees(s.alternative.net)}) instead of ${s.inCart.brand}',
                                  style: TextStyle(fontSize: 11.5, color: p.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.mint,
                              foregroundColor: p.isDark ? C.ink : Colors.white,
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
                ),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(left: 12, right: 4),
              decoration: BoxDecoration(
                color: p.inputFill,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.inputBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: aiAskCtrl,
                      focusNode: aiAskFocus,
                      style: TextStyle(fontSize: 13, color: p.text),
                      onSubmitted: (_) => _askAi(),
                      decoration: InputDecoration(
                        hintText: 'Ask AI: "Cheaper sanitizer?"',
                        hintStyle: TextStyle(fontSize: 12.5, color: p.muted.withValues(alpha: 0.7)),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ask AI',
                    onPressed: _askAi,
                    icon: Icon(CupertinoIcons.arrow_up_circle_fill, color: p.primary, size: 24),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _basketRow(Product prod, int qty) {
    final p = Palette.of(context);
    final disabled = cart.locked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey('cart-${prod.code}'),
        direction: disabled ? DismissDirection.none : DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 22),
          decoration: BoxDecoration(
            color: p.rose.withValues(alpha: p.isDark ? 0.22 : 0.14),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.rose.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Delete', style: TextStyle(color: p.rose, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              Icon(CupertinoIcons.trash_fill, color: p.rose, size: 20),
            ],
          ),
        ),
        onDismissed: (_) {
          HapticFeedback.mediumImpact();
          cart.deleteItem(prod.code);
          _showSnack('Removed ${prod.brand} ${prod.name}.');
        },
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _openProductDetails(prod),
          child: Glass(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: [
                Text(prod.emoji, style: const TextStyle(fontSize: 30)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(prod.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.text)),
                      Text('${prod.brand} · ${prod.unit}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.muted)),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Text(rupees(prod.net * qty), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.mint)),
                          if (prod.off > 0) ...[
                            const SizedBox(width: 6),
                            Text(rupees(prod.price * qty), style: TextStyle(fontSize: 11.5, color: p.muted, decoration: TextDecoration.lineThrough)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Opacity(
                  opacity: disabled ? 0.35 : 1.0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Remove one',
                        onPressed: disabled ? null : () {
                          HapticFeedback.selectionClick();
                          cart.remove(prod.code);
                        },
                        icon: Icon(CupertinoIcons.minus_circle, size: 22, color: p.text),
                      ),
                      Text('$qty', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: p.text)),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Add one',
                        onPressed: disabled ? null : () {
                          HapticFeedback.selectionClick();
                          cart.add(prod.code, source: 'Basket Stepper');
                        },
                        icon: Icon(CupertinoIcons.plus_circle, size: 22, color: p.text),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Delete item',
                        onPressed: disabled ? null : () {
                          HapticFeedback.mediumImpact();
                          cart.deleteItem(prod.code);
                          _showSnack('Deleted ${prod.brand} ${prod.name}.');
                        },
                        icon: Icon(CupertinoIcons.trash, size: 19, color: p.rose),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> cartView() {
    final p = Palette.of(context);
    final itemWord = cart.count == 1 ? 'item' : 'items';

    return [
      _title('Your basket'),
      if (cart.status == OrderStatus.rejected && cart.staffRemark != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Glass(
            radius: 20,
            tint: p.rose,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(CupertinoIcons.exclamationmark_triangle_fill, color: p.rose, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Returned by staff: ${cart.staffRemark}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text),
                  ),
                ),
              ],
            ),
          ),
        ),
      // Clean minimal hero card: price only — Bluetooth HID scanner runs silently in the background.
      Glass(
        radius: 28,
        elevated: true,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: AnimatedRupees(
                    paise: cart.total,
                    style: TextStyle(fontSize: 48, fontWeight: FontWeight.w800, letterSpacing: -1.6, color: p.text),
                  ),
                ),
                if (cart.locked)
                  GlassBadge(
                    text: 'Locked',
                    color: p.rose,
                    icon: CupertinoIcons.lock_fill,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text('${cart.count} $itemWord · You save ', style: TextStyle(fontSize: 14, color: p.mint, fontWeight: FontWeight.w600)),
                AnimatedRupees(paise: cart.saved, style: TextStyle(fontSize: 14, color: p.mint, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _budgetCard(),
      _aiCard(),
      const SizedBox(height: 16),
      if (cart.lines.isEmpty)
        Glass(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(CupertinoIcons.barcode, size: 28, color: p.muted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Scan any product with your Bluetooth barcode scanner — items and total update automatically.',
                  style: TextStyle(color: p.muted, height: 1.4),
                ),
              ),
            ],
          ),
        )
      else ...[
        Row(
          children: [
            Text('Basket items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
            const Spacer(),
            Text('Tap item for details', style: TextStyle(fontSize: 11.5, color: p.muted)),
          ],
        ),
        const SizedBox(height: 10),
        for (final (idx, line) in cart.lines.indexed)
          FadeSlideIn(delayMs: (idx * 35).clamp(0, 140), child: _basketRow(line.$1, line.$2)),
      ],
    ];
  }

  List<Widget> offerView() {
    final p = Palette.of(context);
    final cats = ['All', ...Cart.categories];
    final filtered = Cart.offersInCategory(selectedCategory);
    final grouped = <String, List<Product>>{};
    for (final prod in filtered) {
      grouped.putIfAbsent(prod.category, () => []).add(prod);
    }

    return [
      _title(
        'Offers by category',
        subtitle: '${Cart.allDiscounted.length} active deals across ${Cart.categories.length} categories',
      ),
      SizedBox(
        height: 42,
        child: ListView.separated(
          physics: const BouncingScrollPhysics(),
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
              Text(entry.key, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(width: 8),
              GlassBadge(text: '${entry.value.length} offers'),
            ],
          ),
        ),
        for (final prod in entry.value)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => _openProductDetails(prod),
              child: Glass(
                radius: 24,
                tint: prod.pairs != null && cart.lines.any((l) => l.$1.code == prod.pairs) ? p.mint : null,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Text(prod.emoji, style: const TextStyle(fontSize: 30)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(prod.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.text)),
                              ),
                              const SizedBox(width: 6),
                              GlassBadge(text: '${prod.off}% OFF', color: p.mint),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text('${prod.brand} · ${prod.unit}', style: TextStyle(fontSize: 12, color: p.muted)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(rupees(prod.net), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.mint)),
                              const SizedBox(width: 8),
                              Text(rupees(prod.price), style: TextStyle(fontSize: 12, color: p.muted, decoration: TextDecoration.lineThrough)),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text('Save ${rupees(prod.saving)}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.muted, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.isDark ? Colors.white.withValues(alpha: 0.14) : p.primary,
                        foregroundColor: p.isDark ? p.text : p.onPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: const Size(0, 38),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: p.cardBorder),
                        ),
                      ),
                      onPressed: cart.locked ? null : () => onScan(prod.code, source: 'Offers Tab'),
                      child: const Text('+ Add', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> checkoutView() {
    final p = Palette.of(context);
    final status = cart.status;
    return [
      _title('Checkout', subtitle: 'Order ${cart.orderId} · Verified supermarket checkout'),
      Glass(
        radius: 28,
        elevated: true,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Subtotal', style: TextStyle(color: p.muted)),
                const Spacer(),
                Text(rupees(cart.subtotal), style: TextStyle(color: p.text)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Total savings', style: TextStyle(color: p.mint)),
                const Spacer(),
                Text('-${rupees(cart.saved)}', style: TextStyle(color: p.mint, fontWeight: FontWeight.w700)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(color: p.divider, height: 1),
            ),
            Row(
              children: [
                Text('To pay', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
                const Spacer(),
                AnimatedRupees(
                  paise: cart.total,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.text),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('${cart.count} ${cart.count == 1 ? 'item' : 'items'} in basket', style: TextStyle(fontSize: 12.5, color: p.muted)),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (status == OrderStatus.shopping || status == OrderStatus.rejected) _checkoutShoppingCard(),
      if (status == OrderStatus.requested) _checkoutWaitingCard(),
      if (status == OrderStatus.approved) _checkoutQrCard(),
      if (status == OrderStatus.paid) _checkoutReceiptCard(),
      const SizedBox(height: 14),
      if (cart.count > 0 || status != OrderStatus.shopping)
        Glass(
          radius: 22,
          tint: p.rose,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(CupertinoIcons.trash_fill, color: p.rose, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Reset checkout & delete all basket items', style: TextStyle(fontSize: 13, color: p.text, fontWeight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: _confirmResetCheckout,
                child: Text('Reset', style: TextStyle(color: p.rose, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _checkoutShoppingCard() {
    final p = Palette.of(context);
    return Glass(
      radius: 26,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (cart.status == OrderStatus.rejected && cart.staffRemark != null) ...[
            GlassBadge(text: 'Rejected — Fix & Resubmit', color: p.rose, icon: CupertinoIcons.exclamationmark_circle_fill),
            const SizedBox(height: 8),
            Text(cart.staffRemark!, style: TextStyle(fontSize: 13, color: p.rose, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Icon(CupertinoIcons.shield_lefthalf_fill, color: p.text, size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text('Ready for staff verification?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Requesting checkout locks your basket and alerts the exit counter employee to inspect your items before unlocking your payment QR code.',
            style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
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
  }

  /// Customer-facing waiting screen; keeps employee approval strictly separated.
  Widget _checkoutWaitingCard() {
    final p = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Glass(
          radius: 26,
          elevated: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: p.text)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Waiting for staff inspection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Please show your basket and Order ${cart.orderId} to a staff member. Once approved on the Employee Dashboard, your UPI QR code will appear automatically.',
                style: TextStyle(color: p.muted, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.inputFill, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  children: [
                    for (final (prod, qty) in cart.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('${prod.emoji}  ${prod.brand} ${prod.name}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.text)),
                            ),
                            Text('×$qty', style: TextStyle(fontWeight: FontWeight.w700, color: p.mint)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  staffPwdCtrl.clear();
                  staffRemarkCtrl.clear();
                  setState(() {
                    staffError = null;
                    _showDemoStaffPanel = false;
                  });
                  cart.cancelCheckout();
                },
                child: Text('Cancel checkout & edit basket', style: TextStyle(color: p.muted)),
              ),
            ],
          ),
        ),
        if (Cart.enableDemoStaffPanel) ...[
          const SizedBox(height: 12),
          Glass(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () => setState(() => _showDemoStaffPanel = !_showDemoStaffPanel),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.lock_shield_fill, size: 17, color: p.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Demo Staff Console (hidden in production)',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.muted),
                        ),
                      ),
                      Icon(
                        _showDemoStaffPanel ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                        size: 16,
                        color: p.muted,
                      ),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: !_showDemoStaffPanel
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: staffPwdCtrl,
                                focusNode: staffPwdFocus,
                                obscureText: true,
                                keyboardType: TextInputType.number,
                                style: TextStyle(fontSize: 16, letterSpacing: 4, color: p.text),
                                onChanged: (_) {
                                  if (staffError != null) setState(() => staffError = null);
                                },
                                onSubmitted: (_) => _verifyStaffPassword(),
                                decoration: InputDecoration(
                                  prefixIcon: Icon(CupertinoIcons.padlock_solid, color: p.text, size: 18),
                                  hintText: 'Demo PIN: ${Cart.demoStaffPassword}',
                                  hintStyle: TextStyle(fontSize: 13, letterSpacing: 0, color: p.muted),
                                  filled: true,
                                  fillColor: p.inputFill,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(color: p.inputBorder),
                                  ),
                                ),
                              ),
                              if (staffError != null) ...[
                                const SizedBox(height: 6),
                                Text(staffError!, style: TextStyle(color: p.rose, fontSize: 12)),
                              ],
                              const SizedBox(height: 10),
                              TextField(
                                controller: staffRemarkCtrl,
                                focusNode: staffRemarkFocus,
                                style: TextStyle(fontSize: 13, color: p.text),
                                decoration: InputDecoration(
                                  hintText: 'Optional rejection remark…',
                                  hintStyle: TextStyle(fontSize: 12.5, color: p.muted),
                                  filled: true,
                                  fillColor: p.inputFill,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(color: p.inputBorder),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: p.rose,
                                        side: BorderSide(color: p.rose.withValues(alpha: 0.5)),
                                        minimumSize: const Size.fromHeight(46),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      ),
                                      onPressed: _rejectBasket,
                                      child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w700)),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: p.primary,
                                        foregroundColor: p.onPrimary,
                                        minimumSize: const Size.fromHeight(46),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      ),
                                      onPressed: _verifyStaffPassword,
                                      icon: const Icon(CupertinoIcons.qrcode, size: 17),
                                      label: const Text('Approve', style: TextStyle(fontWeight: FontWeight.w800)),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _checkoutQrCard() {
    final p = Palette.of(context);
    return Glass(
      radius: 28,
      tint: p.mint,
      elevated: true,
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          GlassBadge(text: 'Verified by Staff', color: p.mint, icon: CupertinoIcons.checkmark_seal_fill),
          const SizedBox(height: 12),
          Text('Scan to pay ${rupees(cart.total)}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 4),
          Text('UPI ID: ${Cart.merchantUpiId} · ${cart.orderId}', style: TextStyle(fontSize: 12.5, color: p.muted)),
          if (Cart.isDemoUpi) ...[
            const SizedBox(height: 6),
            GlassBadge(text: 'Demo UPI — set MERCHANT_UPI_ID for store use', color: const Color(0xFFF59E0B)),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: p.isDark ? 0.25 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: QrImageView(
              data: cart.upiUri,
              size: 205,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: C.ink),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.circle, color: C.ink),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Scan with GPay, PhonePe, or Paytm on your phone, or pay cash at the counter. Staff confirms payment on the dashboard.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4),
          ),
          if (Cart.enableDemoStaffPanel) ...[
            const SizedBox(height: 16),
            Text(
              'Demo staff confirmation (moved to Employee Dashboard in production)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: p.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.onPrimary,
                      minimumSize: const Size.fromHeight(48),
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
                      backgroundColor: p.inputFill,
                      foregroundColor: p.text,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: p.cardBorder),
                      ),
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
        ],
      ),
    );
  }

  Widget _checkoutReceiptCard() {
    final p = Palette.of(context);
    final receipt = cart.latestReceipt;
    return Glass(
      radius: 28,
      tint: p.mint,
      elevated: true,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Icon(CupertinoIcons.checkmark_seal_fill, size: 52, color: p.mint)),
          const SizedBox(height: 10),
          Text('Payment Complete', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 4),
          Text(
            'Paid ${rupees(cart.total)} via ${cart.paymentMethod} · Saved ${rupees(cart.saved)}',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.mint, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text('Order ${cart.orderId} · Customer ${cart.customerPhone}', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: p.muted)),
          const SizedBox(height: 16),
          if (receipt != null) ...[
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: p.text,
                side: BorderSide(color: p.cardBorder),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: receipt.toShareableText()));
                _showSnack('Digital receipt copied — ready to share!');
              },
              icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 18),
              label: const Text('Copy Digital Receipt', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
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
}

/// Stateful dialog so its TextEditingController is disposed ONLY after the route
/// finishes animating out (prevents `_dependents.isEmpty` assertion errors).
class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({
    required this.initialText,
    required this.hasExistingBudget,
  });

  final String initialText;
  final bool hasExistingBudget;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  static const _presets = [200, 350, 500, 1000, 2000];
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _apply() {
    final cleaned = _ctrl.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final value = double.tryParse(cleaned);
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter a valid amount greater than ₹0.');
      return;
    }
    if (value > 100000) {
      setState(() => _error = 'Maximum budget is ₹1,00,000.');
      return;
    }
    Navigator.pop(context, (value * 100).round());
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AlertDialog(
      title: const Text('Set shopping budget'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your target budget so SmartScan AI optimizes brand swaps and recommendations to help you stay under limit.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.text),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _apply(),
              decoration: InputDecoration(
                prefixText: '₹  ',
                prefixStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.text),
                hintText: 'e.g. 500',
                hintStyle: TextStyle(color: p.muted),
                filled: true,
                fillColor: p.inputFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.inputBorder),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(fontSize: 12, color: p.rose)),
            ],
            const SizedBox(height: 12),
            Text('Quick presets', style: TextStyle(fontSize: 11.5, color: p.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final amt in _presets)
                  GlassChip(
                    label: '₹$amt',
                    selected: _ctrl.text.trim() == '$amt',
                    onTap: () => setState(() {
                      _ctrl.text = '$amt';
                      _error = null;
                    }),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        if (widget.hasExistingBudget)
          TextButton(
            onPressed: () => Navigator.pop(context, -1),
            child: Text('Clear limit', style: TextStyle(color: p.rose)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: p.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
          onPressed: _apply,
          child: const Text('Apply Budget'),
        ),
      ],
    );
  }
}

/// Stateful dialog so its TextEditingController disposes cleanly after exit animation.
class _AiKeyDialog extends StatefulWidget {
  const _AiKeyDialog({required this.initialKey});
  final String initialKey;

  @override
  State<_AiKeyDialog> createState() => _AiKeyDialogState();
}

class _AiKeyDialogState extends State<_AiKeyDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialKey);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AlertDialog(
      title: const Text('Gemini AI API Key'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stored in memory for this session only (never saved in git). In production, proxy Gemini calls through Firebase Functions / FastAPI.',
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            obscureText: true,
            style: TextStyle(color: p.text),
            decoration: InputDecoration(
              hintText: 'Key...',
              filled: true,
              fillColor: p.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: p.inputBorder),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, ''),
          child: Text('Clear key', style: TextStyle(color: p.rose)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: p.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
