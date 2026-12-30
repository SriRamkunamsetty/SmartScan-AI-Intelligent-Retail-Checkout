import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';

/// Initial customer phone entry screen (placeholder verification; OTP planned).
class PhoneLoginView extends StatefulWidget {
  const PhoneLoginView({super.key, required this.onVerified});

  final ValueChanged<String> onVerified;

  @override
  State<PhoneLoginView> createState() => _PhoneLoginViewState();
}

class _PhoneLoginViewState extends State<PhoneLoginView> {
  final _phoneCtrl = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) {
      HapticFeedback.lightImpact();
      setState(() => _error = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    HapticFeedback.mediumImpact();
    widget.onVerified('+91 $digits');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Aurora()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Glass(
                        radius: 30,
                        padding: const EdgeInsets.all(20),
                        tint: C.iris,
                        elevated: true,
                        child: const Icon(CupertinoIcons.cart_fill, size: 44, color: C.mist),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'SmartScan AI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                        color: C.mist,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Intelligent Retail Checkout',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: C.mistMuted, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 28),
                    Glass(
                      radius: 32,
                      padding: const EdgeInsets.all(22),
                      elevated: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Start shopping',
                                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: C.mist),
                                ),
                              ),
                              const GlassBadge(
                                text: 'OTP Soon',
                                color: C.apricot,
                                icon: CupertinoIcons.lock_shield_fill,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Enter your mobile number to link this basket and view personalised offers.',
                            style: TextStyle(fontSize: 13.5, color: C.mistMuted, height: 1.4),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _error != null
                                    ? C.rose.withValues(alpha: 0.7)
                                    : Colors.white.withValues(alpha: 0.22),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            child: Row(
                              children: [
                                const Text(
                                  '🇮🇳  +91',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.mist),
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  margin: const EdgeInsets.symmetric(horizontal: 12),
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _phoneCtrl,
                                    focusNode: _focus,
                                    keyboardType: TextInputType.phone,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(10),
                                    ],
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.2,
                                      color: C.mist,
                                    ),
                                    onChanged: (_) {
                                      if (_error != null) setState(() => _error = null);
                                    },
                                    onSubmitted: (_) => _submit(),
                                    decoration: const InputDecoration(
                                      hintText: '98765 43210',
                                      hintStyle: TextStyle(color: Colors.white38, letterSpacing: 1.0),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            Text(_error!, style: const TextStyle(color: C.rose, fontSize: 12.5)),
                          ],
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: C.apricot,
                              foregroundColor: C.ink,
                              minimumSize: const Size.fromHeight(54),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                            ),
                            onPressed: _submit,
                            icon: const Icon(CupertinoIcons.arrow_right_circle_fill, size: 20),
                            label: const Text(
                              'Verify & Proceed',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Demo mode: accepts any 10-digit number. SMS OTP verification will be added with the backend.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11.5, color: C.mistMuted, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
