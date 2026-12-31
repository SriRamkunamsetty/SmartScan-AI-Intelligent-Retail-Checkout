import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'store.dart';

/// Backward-compatible base tokens (used for QR ink and static references).
class C {
  static const ink = Color(0xFF09090B);
  static const inkMid = Color(0xFF111114);
  static const inkSoft = Color(0xFF18181C);
  static const iris = Color(0xFFE4E4E7);
  static const orchid = Color(0xFFFFFFFF);
  static const apricot = Color(0xFFFFFFFF);
  static const mint = Color(0xFF4ADE80);
  static const rose = Color(0xFFF87171);
  static const mist = Color(0xFFF5F3FF);
  static const mistMuted = Color(0xFFA1A1AA);
}

/// Adaptive monochrome White (Light) & Obsidian (Dark) palette driven by mobile theme.
class Palette {
  const Palette._({
    required this.isDark,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.vignette,
    required this.surface,
    required this.cardBorder,
    required this.cardGrad,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.inputFill,
    required this.inputBorder,
    required this.divider,
    required this.mint,
    required this.rose,
    required this.fogBase,
    required this.shadowColor,
    required this.overlayStyle,
  });

  final bool isDark;
  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;
  final Color vignette;
  final Color surface;
  final Color cardBorder;
  final List<Color> cardGrad;
  final Color text;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color inputFill;
  final Color inputBorder;
  final Color divider;
  final Color mint;
  final Color rose;
  final Color fogBase;
  final Color shadowColor;
  final SystemUiOverlayStyle overlayStyle;

  static const dark = Palette._(
    isDark: true,
    bgTop: Color(0xFF000000),
    bgMid: Color(0xFF000000),
    bgBottom: Color(0xFF000000),
    vignette: Color(0x00000000),
    surface: Color(0xFF0A0A0C),
    cardBorder: Color(0x1EFFFFFF),
    cardGrad: [Color(0xFF0F0F12), Color(0xFF0A0A0C), Color(0xFF070709)],
    text: Color(0xFFFFFFFF),
    muted: Color(0xFF9A9AA3),
    primary: Color(0xFFFFFFFF),
    onPrimary: Color(0xFF000000),
    inputFill: Color(0x14FFFFFF),
    inputBorder: Color(0x26FFFFFF),
    divider: Color(0x22FFFFFF),
    mint: Color(0xFF4ADE80),
    rose: Color(0xFFF87171),
    fogBase: Color(0xFF000000),
    shadowColor: Color(0x00000000),
    overlayStyle: SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF000000),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  static const light = Palette._(
    isDark: false,
    bgTop: Color(0xFFFFFFFF),
    bgMid: Color(0xFFF5F5F7),
    bgBottom: Color(0xFFECECF0),
    vignette: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    cardBorder: Color(0x16000000),
    cardGrad: [Color(0xF5FFFFFF), Color(0xEBFFFFFF), Color(0xE0F9F9FC)],
    text: Color(0xFF09090B),
    muted: Color(0xFF63636B),
    primary: Color(0xFF09090B),
    onPrimary: Color(0xFFFFFFFF),
    inputFill: Color(0x0B000000),
    inputBorder: Color(0x1F000000),
    divider: Color(0x1A000000),
    mint: Color(0xFF059669),
    rose: Color(0xFFDC2626),
    fogBase: Color(0xFFF1F1F4),
    shadowColor: Color(0x1A000000),
    overlayStyle: SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Ultra-smooth adaptive monochrome surface panel.
/// Zero per-card BackdropFilter inside lists = silky 120 Hz scrolling in both modes.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = const EdgeInsets.all(16),
    this.tint,
    this.blur = 16,
    this.useBlur = false,
    this.elevated = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color? tint;
  final double blur;
  final bool useBlur;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isAccent = tint != null;
    final borderColor = isAccent ? tint!.withValues(alpha: p.isDark ? 0.30 : 0.34) : p.cardBorder;
    final br = BorderRadius.circular(radius);

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(color: borderColor, width: 0.9),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.5, 1.0],
          colors: isAccent
              ? p.isDark
                  ? [
                      tint!.withValues(alpha: 0.10),
                      const Color(0xFF09090B),
                      const Color(0xFF050506),
                    ]
                  : [
                      tint!.withValues(alpha: 0.08),
                      Colors.white.withValues(alpha: 0.96),
                      tint!.withValues(alpha: 0.04),
                    ]
              : p.cardGrad,
        ),
      ),
      child: child,
    );

    final content = useBlur
        ? ClipRRect(
            borderRadius: br,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: inner,
            ),
          )
        : inner;

    if (!elevated && p.isDark) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: p.isDark ? 24 : 18,
            spreadRadius: p.isDark ? -6 : -4,
            offset: Offset(0, p.isDark ? 10 : 6),
          ),
        ],
      ),
      child: content,
    );
  }
}

/// Clean adaptive background (pure OLED #000000 in dark mode, crisp white in light mode).
class Aurora extends StatelessWidget {
  const Aurora({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    if (p.isDark) {
      return const RepaintBoundary(child: ColoredBox(color: Colors.black));
    }
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.5, 1.0],
            colors: [p.bgTop, p.bgMid, p.bgBottom],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -1.1),
              radius: 1.0,
              colors: [
                p.vignette,
                p.vignette.withValues(alpha: 0.03),
                Colors.transparent,
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reference frosted PillNav over a soft bottom fog blur.
/// - Dark mode: frosted dark capsule + crisp solid white-mist active pill (exact reference).
/// - Light mode: frosted white capsule + crisp solid obsidian active pill.
class PillNav extends StatelessWidget {
  const PillNav({
    super.key,
    required this.index,
    required this.onTap,
    required this.items,
    this.badges = const {},
  });

  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;
  final Map<int, int> badges;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final denom = items.length > 1 ? items.length - 1 : 1;
    final alignX = items.length > 1 ? -1 + 2 * index / denom : 0.0;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    final capsuleBorder = p.isDark
        ? Colors.white.withValues(alpha: 0.24)
        : Colors.black.withValues(alpha: 0.10);
    final capsuleGrad = p.isDark
        ? [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.08)]
        : [Colors.white.withValues(alpha: 0.84), Colors.white.withValues(alpha: 0.68)];
    final activePill = p.isDark ? C.mist : const Color(0xFF09090B);
    final activeFg = p.isDark ? Colors.black : Colors.white;
    final inactiveFg = p.isDark ? C.mist : const Color(0xFF27272A);

    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        // Smooth atmospheric fog scrim matching current mode.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.35, 0.72, 1.0],
                  colors: [
                    p.fogBase.withValues(alpha: 0.0),
                    p.fogBase.withValues(alpha: p.isDark ? 0.45 : 0.55),
                    p.fogBase.withValues(alpha: p.isDark ? 0.82 : 0.86),
                    p.fogBase.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(18, 20, 18, bottomInset > 0 ? bottomInset + 8 : 14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40),
              boxShadow: p.isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  height: 68,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40),
                    border: Border.all(color: capsuleBorder, width: 1.0),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: capsuleGrad,
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Stack(
                      children: [
                        AnimatedAlign(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment(alignX, 0),
                          child: FractionallySizedBox(
                            widthFactor: 1 / items.length,
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: activePill,
                                borderRadius: BorderRadius.circular(34),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (final (i, item) in items.indexed)
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: i == index,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(34),
                                    splashColor: inactiveFg.withValues(alpha: 0.08),
                                    highlightColor: Colors.transparent,
                                    onTap: () => onTap(i),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Icon(
                                              item.$1,
                                              color: i == index ? activeFg : inactiveFg,
                                              size: 22,
                                            ),
                                            if ((badges[i] ?? 0) > 0)
                                              Positioned(
                                                right: -11,
                                                top: -6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                                  decoration: BoxDecoration(
                                                    color: i == index ? activeFg : inactiveFg,
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  child: Text(
                                                    '${badges[i]}',
                                                    style: TextStyle(
                                                      fontSize: 9.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: i == index ? activePill : (p.isDark ? C.ink : Colors.white),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.$2,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                            color: i == index ? activeFg : inactiveFg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact adaptive pill badge for discounts, categories, and AI status.
class GlassBadge extends StatelessWidget {
  const GlassBadge({
    super.key,
    required this.text,
    this.color,
    this.icon,
  });

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isMono = color == null;
    final fg = isMono ? p.text : color!;
    final bg = isMono
        ? (p.isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.06))
        : color!.withValues(alpha: p.isDark ? 0.14 : 0.10);
    final border = isMono
        ? (p.isDark ? Colors.white.withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.14))
        : color!.withValues(alpha: p.isDark ? 0.34 : 0.28);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

/// Clean adaptive category filter pill for the Offers view.
class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: selected
                ? p.primary
                : (p.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.85)),
            border: Border.all(
              color: selected ? p.primary : p.cardBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? p.onPrimary : p.text,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? p.onPrimary.withValues(alpha: 0.72) : p.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Smooth staggered fade + vertical glide micro-animation for cards and sections.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.offsetY = 12,
  });

  final Widget child;
  final int delayMs;
  final double offsetY;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _fade = curved;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100),
      end: Offset.zero,
    ).animate(curved);

    if (widget.delayMs <= 0) {
      _ctrl.forward();
    } else {
      Future.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _fade,
        child: SlideTransition(position: _slide, child: widget.child),
      );
}

/// Smoothly interpolates rupee amounts in paise when items are added, removed, or swapped.
class AnimatedRupees extends StatelessWidget {
  const AnimatedRupees({
    super.key,
    required this.paise,
    required this.style,
    this.prefix = '',
  });

  final int paise;
  final TextStyle style;
  final String prefix;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(end: paise.toDouble()),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (_, value, __) => Text('$prefix${rupees(value.round())}', style: style),
      );
}

/// Animated rotating sun/moon theme toggle icon with zero dead taps.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({
    super.key,
    required this.onToggle,
    this.size = 20,
  });

  final VoidCallback onToggle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: p.isDark ? 'Switch to Light mode' : 'Switch to Dark mode',
      onPressed: onToggle,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => RotationTransition(
          turns: Tween<double>(begin: 0.75, end: 1.0).animate(anim),
          child: ScaleTransition(scale: anim, child: child),
        ),
        child: Icon(
          p.isDark ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_fill,
          key: ValueKey(p.isDark),
          color: p.text,
          size: size,
        ),
      ),
    );
  }
}
