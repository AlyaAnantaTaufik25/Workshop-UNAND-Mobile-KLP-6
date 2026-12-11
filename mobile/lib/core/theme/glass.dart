import 'dart:ui';

import 'package:flutter/material.dart';

import 'motion.dart';

/// Liquid glass — gaya kaca bening yang sama dengan portal web
/// (frontend/src/components/liquid-glass.css): latar gradasi lembut di belakang,
/// kotak transparan ber-blur, garis tepi terang, dan kilau di sisi atas.
class GlassStyle {
  GlassStyle._();
  static const radius = 18.0;
  /// Blur latar hanya untuk panel/popup (`strong`). Kartu biasa tanpa blur: latar aplikasi
  /// berupa gradasi halus sehingga hasil blur nyaris sama, tetapi biayanya besar di GPU.
  static const blur = 10.0;
  static const border = Color(0xC7FFFFFF); // putih 78%
  static const highlight = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xB8FFFFFF), Color(0x6BFFFFFF), Color(0x8FFFFFFF)],
    stops: [0, .48, 1],
  );
  static const strong = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xE6FFFFFF), Color(0xC7FFFFFF)],
  );
  static const shadow = [
    BoxShadow(color: Color(0x3310291B), offset: Offset(0, 12), blurRadius: 28, spreadRadius: -14),
    BoxShadow(color: Color(0x0F10291B), offset: Offset(0, 2), blurRadius: 6, spreadRadius: -2),
  ];
}

/// Latar gradasi lembut (hijau, emas, biru, tosca) di belakang seluruh aplikasi.
/// Ukuran noda warna mengikuti layar & memudar bertahap agar menyebar rata (tanpa "bulatan").
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});
  final Widget child;

  static Widget _wash(Alignment at, Color color, double radius) => Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: at,
                radius: radius,
                colors: [color, color.withValues(alpha: color.a / 2), color.withValues(alpha: color.a / 6), color.withValues(alpha: 0)],
                stops: const [0, .35, .7, 1],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Stack(children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFE6EFE9))),
        _wash(const Alignment(-1.0, -1.0), const Color(0x471A7F45), 1.25),
        _wash(const Alignment(1.0, -0.75), const Color(0x3DE5C35C), 1.0),
        _wash(const Alignment(0.3, 1.1), const Color(0x2E2A78D6), 1.3),
        _wash(const Alignment(-1.0, 0.45), const Color(0x3323A483), 1.0),
        _wash(const Alignment(1.0, 0.2), const Color(0x2E8CC8A0), 0.9),
        Positioned.fill(child: child),
      ]);
}

/// Kotak kaca: blur latar di belakangnya + gradasi putih transparan + garis tepi terang
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding,
    this.radius = GlassStyle.radius,
    this.strong = false,
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;

  /// Lebih pekat (popup, panel di atas konten)
  final bool strong;
  final VoidCallback? onTap;


  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final Widget body = Container(
      decoration: BoxDecoration(
        gradient: strong ? GlassStyle.strong : GlassStyle.highlight,
        borderRadius: shape,
        border: Border.all(color: GlassStyle.border),
      ),
      child: Stack(children: [
        Padding(padding: padding ?? EdgeInsets.zero, child: child),
        // Kilau tipis di tepi atas & cahaya lembut di bagian atas (seperti web)
        const Positioned(
          left: 0, right: 0, top: 0, height: 16,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
        ),
        const Positioned(
          left: 18, right: 18, top: 0, height: 1.2,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
        ),
      ]),
    );
    final clipped = ClipRRect(
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: strong
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: GlassStyle.blur, sigmaY: GlassStyle.blur),
              child: body,
            )
          : body,
    );
    // Bayangan hanya di luar kartu: kartu kaca setengah transparan, sehingga bayangan biasa
    // ikut tembus terlihat sebagai noda abu-abu di dalam kartu.
    final card = CustomPaint(painter: BayanganLuar(radius), child: clipped);
    if (onTap == null) return card;
    return Pressable(onTap: onTap, borderRadius: shape, child: card);
  }
}

/// Bayangan [GlassStyle.shadow] yang hanya dilukis di luar bentuk kartu
class BayanganLuar extends CustomPainter {
  const BayanganLuar(this.radius, {this.bayangan = GlassStyle.shadow});
  final double radius;
  final List<BoxShadow> bayangan;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final luar = Path()..addRect((Offset.zero & size).inflate(80));
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, luar, Path()..addRRect(rrect)));
    for (final s in bayangan) {
      canvas.drawRRect(rrect.shift(s.offset).inflate(s.spreadRadius), s.toPaint());
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BayanganLuar old) => old.radius != radius || old.bayangan != bayangan;
}

/// Kerangka memuat (skeleton) berkilau di atas kartu kaca
class GlassSkeleton extends StatefulWidget {
  const GlassSkeleton({super.key, this.count = 3, this.withImage = true, this.padding});
  final int count;
  final bool withImage;
  final EdgeInsetsGeometry? padding;
  @override
  State<GlassSkeleton> createState() => _GlassSkeletonState();
}

class _GlassSkeletonState extends State<GlassSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static Widget _bar({double? width, double height = 11}) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: const Color(0x2414532D),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Kerangka dibangun sekali; animasi hanya menggeser gradasi kilau (ShaderMask) — ringan
    final cards = RepaintBoundary(
      child: Column(
        children: List.generate(
          widget.count,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Glass(
              padding: const EdgeInsets.all(13),
              child: Row(children: [
                if (widget.withImage) ...[
                  _bar(width: 78, height: 78),
                  const SizedBox(width: 13),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _bar(width: 70, height: 9),
                    const SizedBox(height: 10),
                    _bar(height: 13),
                    const SizedBox(height: 8),
                    FractionallySizedBox(widthFactor: .65, child: _bar()),
                    const SizedBox(height: 8),
                    FractionallySizedBox(widthFactor: .4, child: _bar(height: 9)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      label: 'Memuat data',
      child: Padding(
        padding: widget.padding ?? EdgeInsets.zero,
        child: Motion.reduced(context)
            ? cards
            : AnimatedBuilder(
                animation: _c,
                child: cards,
                builder: (_, child) {
                  final t = _c.value;
                  return ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (rect) => LinearGradient(
                      begin: Alignment(-1.6 + t * 3.2, 0),
                      end: Alignment(-0.6 + t * 3.2, 0),
                      colors: const [Color(0x00FFFFFF), Color(0x47FFFFFF), Color(0x00FFFFFF)],
                    ).createShader(rect),
                    child: child,
                  );
                },
              ),
      ),
    );
  }
}
