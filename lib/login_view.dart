import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'store.dart';

/// Two-step mobile number + 6-digit OTP verification flow.
/// Ready to plug straight into Firebase Phone Auth once `google-services.json` is linked.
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
  final _otpCtrl = TextEditingController();
  bool _awaitingOtp = false;
  bool _sending = false;
  int _resendSec = 0;
  Timer? _resendTimer;
  String? _error;
  String _normalizedPhone = '';

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSec = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSec <= 1) {
        t.cancel();
        setState(() => _resendSec = 0);
      } else {
        setState(() => _resendSec--);
      }
    });
  }

  Future<void> _sendOtp() async {
    final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) {
      HapticFeedback.lightImpact();
      setState(() => _error = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    // Demo delay mirroring Firebase Phone Auth `verifyPhoneNumber` round-trip.
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    _normalizedPhone = '+91 $digits';
    setState(() {
      _sending = false;
      _awaitingOtp = true;
      _otpCtrl.clear();
    });
    _startResendCountdown();
  }

  void _verifyOtp() {
    final code = _otpCtrl.text.trim();
    if (code != Cart.demoOtpCode) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Invalid OTP. Enter demo code ${Cart.demoOtpCode}.');
      return;
    }
    HapticFeedback.mediumImpact();
    _resendTimer?.cancel();
    widget.onVerified(_normalizedPhone);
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
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              child: _awaitingOtp ? _otpStep(p) : _phoneStep(p),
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

  Widget _phoneStep(Palette p) => Column(
        key: const ValueKey('step-phone'),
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
                text: 'Firebase OTP',
                icon: CupertinoIcons.lock_shield_fill,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Enter your mobile number to receive a 6-digit verification code and start scanning.',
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
                Text('🇮🇳  +91', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text)),
                Container(
                  width: 1,
                  height: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: p.divider,
                ),
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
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
                    onSubmitted: (_) => _sendOtp(),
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
            onPressed: _sending ? null : _sendOtp,
            icon: _sending
                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                : const Icon(CupertinoIcons.arrow_right_circle_fill, size: 20),
            label: Text(
              _sending ? 'Sending OTP…' : 'Send OTP',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Demo OTP mode until Firebase Phone Auth is linked (test code: ${Cart.demoOtpCode}).',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: p.muted, height: 1.35),
          ),
        ],
      );

  Widget _otpStep(Palette p) => Column(
        key: const ValueKey('step-otp'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Enter OTP',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text),
                ),
              ),
              TextButton(
                onPressed: () {
                  _resendTimer?.cancel();
                  setState(() {
                    _awaitingOtp = false;
                    _error = null;
                  });
                },
                child: Text('Change', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          Text(
            'Sent a 6-digit code to $_normalizedPhone',
            style: TextStyle(fontSize: 13.5, color: p.muted),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: p.inputFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _error != null ? p.rose.withValues(alpha: 0.7) : p.inputBorder,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              controller: _otpCtrl,
              autofocus: true,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: 10,
                color: p.text,
              ),
              onChanged: (v) {
                if (_error != null) setState(() => _error = null);
                if (v.length == 6) _verifyOtp();
              },
              onSubmitted: (_) => _verifyOtp(),
              decoration: InputDecoration(
                hintText: '••••••',
                hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.5), letterSpacing: 10),
                border: InputBorder.none,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.rose, fontSize: 12.5)),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            ),
            onPressed: _verifyOtp,
            icon: const Icon(CupertinoIcons.checkmark_shield_fill, size: 20),
            label: const Text('Verify & Start Shopping', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: _resendSec > 0 ? null : _sendOtp,
              child: Text(
                _resendSec > 0 ? 'Resend code in ${_resendSec}s' : 'Resend OTP (demo: ${Cart.demoOtpCode})',
                style: TextStyle(color: _resendSec > 0 ? p.muted : p.mint, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      );
}
