import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';

/// Initial customer phone entry screen (placeholder verification; OTP planned).
class PhoneLoginView extends StatefulWidget {
  const PhoneLoginView({
    super.key,
    required this.onVerified,
    this.onToggleTheme,
  });

  final ValueChanged<String> onVerified;
  final ValueChanged<Brightness>? onToggleTheme;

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
    final p = Palette.of(context);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Aurora()),
          SafeArea(
            child: Stack(
              children: [
                if (widget.onToggleTheme != null)
                  Positioned(
                    top: 6,
                    right: 12,
                    child: ThemeToggleButton(
                      size: 22,
                      onToggle: () => widget.onToggleTheme!(Theme.of(context).brightness),
                    ),
                  ),
                Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FadeSlideIn(
                          delayMs: 0,
                          child: Center(
                            child: Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: p.isDark
                                      ? Colors.white.withValues(alpha: 0.16)
                                      : Colors.black.withValues(alpha: 0.08),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: p.isDark ? 0.45 : 0.22),
                                    blurRadius: 22,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(23),
                                child: Image.asset('assets/logo.png', fit: BoxFit.cover),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        FadeSlideIn(
                          delayMs: 60,
                          child: Column(
                            children: [
                              Text(
                                'SmartScan AI',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.2,
                                  color: p.text,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Intelligent Retail Checkout',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 15, color: p.muted, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        FadeSlideIn(
                          delayMs: 120,
                          child: Glass(
                          radius: 30,
                          padding: const EdgeInsets.all(22),
                          elevated: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Start shopping',
                                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text),
                                    ),
                                  ),
                                  const GlassBadge(
                                    text: 'OTP Soon',
                                    icon: CupertinoIcons.lock_shield_fill,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Enter your mobile number to link this basket and view personalised offers.',
                                style: TextStyle(fontSize: 13.5, color: p.muted, height: 1.4),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                decoration: BoxDecoration(
                                  color: p.inputFill,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _error != null ? p.rose.withValues(alpha: 0.7) : p.inputBorder,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                                child: Row(
                                  children: [
                                    Text(
                                      '🇮🇳  +91',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 24,
                                      margin: const EdgeInsets.symmetric(horizontal: 12),
                                      color: p.divider,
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
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1.2,
                                          color: p.text,
                                        ),
                                        onChanged: (_) {
                                          if (_error != null) setState(() => _error = null);
                                        },
                                        onSubmitted: (_) => _submit(),
                                        decoration: InputDecoration(
                                          hintText: '98765 43210',
                                          hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.65), letterSpacing: 1.0),
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(_error!, style: TextStyle(color: p.rose, fontSize: 12.5)),
                              ],
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: p.primary,
                                  foregroundColor: p.onPrimary,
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
                              Text(
                                'Demo mode: accepts any 10-digit number. SMS OTP verification will be added with the backend.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11.5, color: p.muted, height: 1.35),
                              ),
                            ],
                          ),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
