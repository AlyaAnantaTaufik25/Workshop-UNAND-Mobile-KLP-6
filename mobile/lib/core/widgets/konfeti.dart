import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Efek konfeti ringan (tanpa paket tambahan) — sama dengan versi web:
/// dirayakan saat presensi tercatat hadir & saat sertifikat baru terbit.
/// Tidak dijalankan bila pengguna mematikan animasi (aksesibilitas).
const _warna = [
  Color(0xFF14532D),
  Color(0xFF16A34A),
  Color(0xFFFACC15),
  Color(0xFFF59E0B),
  Color(0xFF0EA5E9),
  Color(0xFFEC4899),
  Color(0xFFA855F7),
];

void showKonfeti(BuildContext context, {int jumlah = 120}) {
  if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => IgnorePointer(
          child: _Konfeti(jumlah: jumlah, onSelesai: () => entry.remove())));
  overlay.insert(entry);
}

// flutter_secure_storage 10: penyimpanan Android otomatis terenkripsi (opsi lama tidak diperlukan)
const _storage = FlutterSecureStorage();

/// Rayakan sekali saja per kunci (mis. kode sertifikat), diingat di perangkat.
Future<void> konfetiSekali(
    BuildContext context, String namespace, Iterable<String> kunci) async {
  final daftar = kunci.where((k) => k.isNotEmpty).toList();
  try {
    final key = 'konfeti_$namespace';
    final raw = await _storage.read(key: key);
    final sudah = <String>{
      if (raw != null) ...(jsonDecode(raw) as List).map((e) => e.toString())
    };
    final baru = daftar.where((k) => !sudah.contains(k)).toList();
    if (baru.isEmpty && raw != null) return;
    final semua = [...sudah, ...baru];
    await _storage.write(
        key: key,
        value: jsonEncode(
            semua.sublist(math.max(0, semua.length - 500))));
    // Pemasangan pertama di perangkat ini: catat saja tanpa merayakan sertifikat lama
    if (raw == null) return;
    if (context.mounted) showKonfeti(context);
  } catch (_) {
    // penyimpanan tidak tersedia — lewati perayaan
  }
}

class _Partikel {
  _Partikel(math.Random r, Size layar)
      : x = layar.width / 2,
        y = layar.height * 0.35,
        vx = 0,
        vy = 0,
        w = 6 + r.nextDouble() * 6,
        h = 8 + r.nextDouble() * 8,
        rot = r.nextDouble() * math.pi,
        vr = (r.nextDouble() - 0.5) * 0.35,
        warna = _warna[r.nextInt(_warna.length)],
        bulat = r.nextDouble() < 0.3 {
    final sudut = r.nextDouble() * math.pi + math.pi;
    final laju = 6 + r.nextDouble() * 9;
    vx = math.cos(sudut) * laju * (0.6 + r.nextDouble() * 0.8);
    vy = math.sin(sudut) * laju - r.nextDouble() * 3;
  }
  double x, y, vx, vy, rot;
  final double w, h, vr;
  final Color warna;
  final bool bulat;
}

class _Konfeti extends StatefulWidget {
  const _Konfeti({required this.jumlah, required this.onSelesai});
  final int jumlah;
  final VoidCallback onSelesai;
  @override
  State<_Konfeti> createState() => _KonfetiState();
}

class _KonfetiState extends State<_Konfeti>
    with SingleTickerProviderStateMixin {
  static const _durasi = Duration(milliseconds: 2600);
  late final AnimationController _c =
      AnimationController(vsync: this, duration: _durasi)
        ..addListener(_langkah)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onSelesai();
        });
  List<_Partikel>? _partikel;
  Duration _terakhir = Duration.zero;

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  void _langkah() {
    final p = _partikel;
    if (p == null) return;
    final sekarang = _durasi * _c.value;
    // Simulasi per ~16 ms agar kecepatan sama di layar 60/120 Hz
    final langkah = ((sekarang - _terakhir).inMicroseconds / 16667).round();
    if (langkah <= 0) return;
    _terakhir = sekarang;
    for (var i = 0; i < langkah; i++) {
      for (final q in p) {
        q.vy += 0.28;
        q.vx *= 0.99;
        q.x += q.vx;
        q.y += q.vy;
        q.rot += q.vr;
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layar = MediaQuery.sizeOf(context);
    final r = math.Random();
    _partikel ??= List.generate(widget.jumlah, (_) => _Partikel(r, layar));
    final t = _c.value * _durasi.inMilliseconds;
    final sisa = _durasi.inMilliseconds - t;
    final pudar = sisa < 700 ? (sisa / 700).clamp(0.0, 1.0) : 1.0;
    return CustomPaint(
        size: layar, painter: _Pelukis(_partikel!, pudar.toDouble()));
  }
}

class _Pelukis extends CustomPainter {
  _Pelukis(this.partikel, this.pudar);
  final List<_Partikel> partikel;
  final double pudar;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in partikel) {
      paint.color = p.warna.withValues(alpha: pudar);
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rot);
      if (p.bulat) {
        canvas.drawCircle(Offset.zero, p.w / 2, paint);
      } else {
        final tinggi = p.h * math.cos(p.rot * 2).abs() + 2;
        canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: p.w, height: tinggi),
            paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Pelukis old) => true;
}

/// Membungkus layar: bila muncul kunci baru (mis. sertifikat baru terbit), konfeti sekali.
class RayakanSekali extends StatefulWidget {
  const RayakanSekali(
      {super.key,
      required this.namespace,
      required this.kunci,
      this.aktif = true,
      required this.child});
  final String namespace;
  /// false selama data belum selesai dimuat (agar sertifikat lama tidak dianggap baru)
  final bool aktif;
  final List<String> kunci;
  final Widget child;
  @override
  State<RayakanSekali> createState() => _RayakanSekaliState();
}

class _RayakanSekaliState extends State<RayakanSekali> {
  String _terakhir = '';

  void _cek() {
    if (!widget.aktif) return;
    final tanda = '#${widget.kunci.join('|')}';
    if (tanda == _terakhir) return;
    _terakhir = tanda;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) konfetiSekali(context, widget.namespace, widget.kunci);
    });
  }

  @override
  void initState() {
    super.initState();
    _cek();
  }

  @override
  void didUpdateWidget(RayakanSekali oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cek();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
