import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// "Ink orchid" palette tuned for iOS 27 Fluid Liquid Glass.
class C {
  static const ink = Color(0xFF0D091D);
  static const inkSoft = Color(0xFF171130);
  static const iris = Color(0xFF8E7BFF);
  static const orchid = Color(0xFFC47BFF);
  static const apricot = Color(0xFFFFA36C);
  static const mint = Color(0xFF5EE8BE);
  static const sky = Color(0xFF66C7FF);
  static const rose = Color(0xFFFF6B8B);
  static const mist = Color(0xFFF5F2FF);
  static const mistMuted = Color(0xFFB9B1D6);
}

/// Multi-layered iOS 27 Fluid Liquid Glass panel with specular top sheen and glowing rim.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 28,
    this.padding = const EdgeInsets.all(16),
    this.tint,
    this.blur = 20,
    this.elevated = false,
    this.borderAlpha = 0.24,
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color? tint;
  final double blur;
  final bool elevated;
  final double borderAlpha;

  @override
  Widget build(BuildContext context) {
    final accent = tint ?? Colors.white;
    final br = BorderRadius.circular(radius);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: (tint ?? Colors.black).withValues(alpha: tint != null ? 0.22 : 0.34),
                  blurRadius: 28,
                  spreadRadius: -4,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: br,
              border: Border.all(
                color: accent.withValues(alpha: tint != null ? 0.42 : borderAlpha),
                width: 1.0,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [0.0, 0.35, 1.0],
                colors: [
                  accent.withValues(alpha: tint != null ? 0.22 : 0.21),
                  Colors.white.withValues(alpha: tint != null ? 0.09 : 0.08),
                  Colors.white.withValues(alpha: 0.04),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Fluid ambient colour fields behind the glass that stay anchored on all screen sizes.
class Aurora extends StatefulWidget {
  const Aurora({super.key});

  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _orb({required double size, required Color color}) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color.withValues(alpha: .52), color.withValues(alpha: .16), color.withValues(alpha: 0)],
              stops: const [0.0, 0.48, 1.0],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ColoredBox(
        color: C.ink,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value * 2 * math.pi;
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: -130 + 26 * math.sin(t),
                  top: -90 + 18 * math.cos(t),
                  child: _orb(size: 400, color: C.iris),
                ),
                Positioned(
                  right: -150 + 24 * math.cos(t * 0.9),
                  top: 210 + 36 * math.sin(t * 0.8),
                  child: _orb(size: 430, color: C.apricot),
                ),
                Positioned(
                  left: -90 + 30 * math.sin(t + 1.8),
                  bottom: -110 + 22 * math.cos(t * 1.1),
                  child: _orb(size: 410, color: C.mint),
                ),
                Positioned(
                  right: -60 + 20 * math.cos(t + 2.4),
                  bottom: 180 + 26 * math.sin(t),
                  child: _orb(size: 280, color: C.orchid),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Floating Liquid Glass pill navigation with a luminous spring-animated lens.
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
    final denom = items.length > 1 ? items.length - 1 : 1;
    final alignX = items.length > 1 ? -1 + 2 * index / denom : 0.0;

    return Glass(
      radius: 40,
      padding: const EdgeInsets.all(6),
      blur: 24,
      elevated: true,
      borderAlpha: 0.28,
      child: SizedBox(
        height: 60,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                alignment: Alignment(alignX, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / items.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(34),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFFFFF), Color(0xFFE9E4FF)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.32),
                          blurRadius: 14,
                          spreadRadius: -2,
                        ),
                      ],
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
                          onTap: () => onTap(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    item.$1,
                                    color: i == index ? C.ink : C.mist,
                                    size: 22,
                                  ),
                                  if ((badges[i] ?? 0) > 0)
                                    Positioned(
                                      right: -10,
                                      top: -6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: i == index ? C.iris : C.apricot,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          '${badges[i]}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: i == index ? C.mist : C.ink,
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
                                  fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                                  color: i == index ? C.ink : C.mistMuted,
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
    );
  }
}

/// Compact pill badge used for discounts, categories, and AI status.
class GlassBadge extends StatelessWidget {
  const GlassBadge({
    super.key,
    required this.text,
    this.color = C.mint,
    this.icon,
  });

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.42)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              text,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      );
}

/// Luminous category filter pill for the Offers view.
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
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: selected ? C.mist : Colors.white.withValues(alpha: 0.08),
            border: Border.all(
              color: selected ? C.mist : Colors.white.withValues(alpha: 0.2),
            ),
            boxShadow: selected
                ? [BoxShadow(color: C.iris.withValues(alpha: 0.3), blurRadius: 12, spreadRadius: -2)]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? C.ink : C.mist,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? C.iris : C.mint,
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
