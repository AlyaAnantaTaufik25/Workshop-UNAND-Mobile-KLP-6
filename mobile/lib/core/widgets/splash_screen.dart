import 'package:flutter/material.dart';

import '../config/app_info.dart';
import '../theme/app_theme.dart';

/// Latar splash — sama dengan `@color/splash_background` di Android agar transisi
/// dari splash sistem ke splash Flutter tidak berkedip.
const warnaLatarSplash = Color(0xFFF4F7F5);

/// Splash animasi saat aplikasi dibuka. Ditumpuk di atas aplikasi selama ±2 detik
/// (sementara sesi tersimpan dipulihkan di bawahnya), lalu memudar.
///
/// Logo mulai di posisi & ukuran yang sama dengan splash Android (128 dp di tengah),
/// lalu naik sedikit sementara nama aplikasi, tagline, dan indikator muncul.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;

  /// Dimatikan di uji widget agar tidak menutupi layar yang diuji
  static bool aktif = true;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with TickerProviderStateMixin {
  late final AnimationController _masuk =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final AnimationController _keluar =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  bool _tampil = SplashGate.aktif;

  @override
  void initState() {
    super.initState();
    if (!_tampil) return;
    _masuk.forward().whenComplete(() {
      if (!mounted) return;
      _keluar.forward().whenComplete(() {
        if (mounted) setState(() => _tampil = false);
      });
    });
  }

  @override
  void dispose() {
    _masuk.dispose();
    _keluar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_tampil) return widget.child;
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: AnimatedBuilder(
          animation: Listenable.merge([_masuk, _keluar]),
          builder: (context, _) {
            final keluar = Curves.easeIn.transform(_keluar.value);
            return Opacity(
              opacity: 1 - keluar,
              child: Transform.scale(
                scale: 1 + keluar * 0.04,
                child: _SplashIsi(t: _masuk.value),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _SplashIsi extends StatelessWidget {
  const _SplashIsi({required this.t});
  final double t;

  /// Nilai 0→1 dari bagian [a, b] timeline, dengan kurva
  double _seg(double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final naik = _seg(0.05, 0.4);
    final judul = _seg(0.25, 0.55);
    final tagline = _seg(0.38, 0.7);
    final bawah = _seg(0.5, 0.8);
    final progres = _seg(0.45, 1, Curves.easeInOut);
    final cahaya = _seg(0, 0.6, Curves.easeOut);

    return Material(
      color: warnaLatarSplash,
      child: Stack(children: [
        // Cahaya hijau lembut di belakang logo
        Positioned.fill(
          child: Opacity(
            opacity: cahaya,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.22),
                  radius: 0.85,
                  colors: [Color(0x2E228B45), Color(0x00F4F7F5)],
                ),
              ),
            ),
          ),
        ),
        Center(
          child: Transform.translate(
            offset: Offset(0, -64 * naik),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Transform.scale(
                scale: 1 - 0.12 * naik,
                child: Container(
                  width: 128,
                  height: 128,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.16 * naik),
                          blurRadius: 28,
                          offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Image.asset('assets/images/serta-logo.png',
                      key: const Key('splash-logo')),
                ),
              ),
              // Ruang teks ikut "terbuka" agar logo tetap di tengah saat awal
              SizedBox(height: 22 * naik),
              ClipRect(
                child: Align(
                  heightFactor: naik,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _Muncul(
                      nilai: judul,
                      child: const Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'SERTA', style: TextStyle(color: AppColors.primary)),
                          TextSpan(text: ' UNAND', style: TextStyle(color: Color(0xFFD59E0B))),
                        ]),
                        style: TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _Muncul(
                      nilai: tagline,
                      child: const Text(
                        'Sistem E-Registrasi & Tanda tangan Andalas',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        // Bagian bawah: indikator memuat + identitas
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.paddingOf(context).bottom + 36,
          child: Opacity(
            opacity: bawah,
            child: Column(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: SizedBox(
                  width: 120,
                  height: 4,
                  child: Stack(children: [
                    const Positioned.fill(child: ColoredBox(color: Color(0xFFDCE7DF))),
                    FractionallySizedBox(
                      widthFactor: progres,
                      child: const ColoredBox(color: AppColors.green),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Universitas Andalas',
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.heading)),
              const SizedBox(height: 2),
              const Text('Versi ${AppInfo.versi}',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Teks muncul: memudar masuk sambil naik sedikit
class _Muncul extends StatelessWidget {
  const _Muncul({required this.nilai, required this.child});
  final double nilai;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: nilai,
        child: Transform.translate(offset: Offset(0, 10 * (1 - nilai)), child: child),
      );
}
