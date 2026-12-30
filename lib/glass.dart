import 'dart:ui';
import 'package:flutter/material.dart';

/// "Ink orchid" palette.
class C {
  static const ink = Color(0xFF15102B);
  static const iris = Color(0xFF8E7BFF);
  static const apricot = Color(0xFFFFA36C);
  static const mint = Color(0xFF63E6BE);
  static const mist = Color(0xFFF3F0FF);
}

/// Frosted panel with a light-catching rim.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 28, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: Colors.white.withValues(alpha: .22)),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
                Colors.white.withValues(alpha: .20),
                Colors.white.withValues(alpha: .06),
              ]),
            ),
            child: child,
          ),
        ),
      );
}

/// Soft colour fields behind the glass, so there is something to refract.
class Aurora extends StatelessWidget {
  const Aurora({super.key});
  Widget _orb(Alignment a, Color c) => Align(
        alignment: a,
        child: Container(
          width: 420,
          height: 420,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [c.withValues(alpha: .55), c.withValues(alpha: 0)]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: C.ink,
        child: Stack(children: [
          _orb(const Alignment(-1.6, -.9), C.iris),
          _orb(const Alignment(1.7, -.1), C.apricot),
          _orb(const Alignment(-.8, 1.3), C.mint),
        ]),
      );
}

/// Floating pill navigation with a sliding lens.
class PillNav extends StatelessWidget {
  const PillNav({super.key, required this.index, required this.onTap, required this.items});
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) => Glass(
        radius: 40,
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          height: 58,
          child: Stack(children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              alignment: Alignment(-1 + 2 * index / (items.length - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / items.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: C.mist, borderRadius: BorderRadius.circular(34)),
                ),
              ),
            ),
            Row(children: [
              for (final (i, item) in items.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(34),
                      onTap: () => onTap(i),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(item.$1, color: i == index ? C.ink : C.mist, size: 22),
                        Text(item.$2, style: TextStyle(fontSize: 12, color: i == index ? C.ink : C.mist)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      );
}
