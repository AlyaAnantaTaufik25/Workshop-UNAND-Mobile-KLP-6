import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/glass.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../providers/profile_photo_provider.dart';

/// Hasil editor: gambar sumber + posisi akhir (dipotong oleh pemanggil)
class HasilEditorFoto {
  const HasilEditorFoto(this.image, this.posisi);
  final ui.Image image;
  final PosisiFoto posisi;
}

/// Atur foto profil seperti di web: seret untuk menggeser, cubit/slider untuk
/// memperbesar, putar, cerminkan, atur ulang, dengan pratinjau langsung.
class PhotoEditorScreen extends StatefulWidget {
  const PhotoEditorScreen({super.key, required this.image, this.baru = true, this.pilihLain});
  final ui.Image image;

  /// Foto baru dari berkas (boleh langsung disimpan); false = mengatur ulang foto lama
  final bool baru;
  final Future<ui.Image?> Function()? pilihLain;
  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  late ui.Image _image = widget.image;
  late bool _baru = widget.baru;
  PosisiFoto _pos = const PosisiFoto();
  PosisiFoto? _awalGestur;
  Offset _titikAwal = Offset.zero;
  bool _menggeser = false, _memuat = false;

  bool get _diubah => _baru || !_pos.awal;

  void _set(PosisiFoto p) => setState(() => _pos = batasiGeser(_image, editorView, p));

  void _zoom(double z) => _set(_pos.copyWith(
      zoom: (z.clamp(PosisiFoto.zoomMin, PosisiFoto.zoomMaks) * 100).roundToDouble() / 100));

  void _putar(int arah) => _set(_pos.copyWith(putar: (_pos.putar + arah + 360) % 360));

  void _cerminkan() => _set(_pos.copyWith(cermin: !_pos.cermin, x: -_pos.x));

  Future<void> _gantiFoto() async {
    final pilih = widget.pilihLain;
    if (pilih == null) return;
    setState(() => _memuat = true);
    try {
      final img = await pilih();
      if (img != null && mounted) {
        setState(() {
          _image = img;
          _baru = true;
          _pos = const PosisiFoto();
        });
      }
    } on FormatException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width;
    final view = (lebar - 48).clamp(200.0, 320.0);
    final k = view / editorView;
    return Scaffold(
      appBar: AppBar(title: const PageTitle('Atur foto profil')),
      body: ListView(
        padding: padTengah(context, const EdgeInsets.fromLTRB(20, 8, 20, 24), maks: 520),
        children: [
          const Text(
              'Seret foto untuk menggeser, cubit atau pakai slider untuk memperbesar. Putar atau cerminkan bila perlu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted)),
          const SizedBox(height: 16),
          Center(
            child: Semantics(
              label: 'Area atur posisi foto. Seret untuk menggeser, cubit untuk memperbesar.',
              child: GestureDetector(
                key: const Key('area-atur-foto'),
                onScaleStart: (d) {
                  _awalGestur = _pos;
                  _titikAwal = d.focalPoint;
                  setState(() => _menggeser = true);
                },
                onScaleUpdate: (d) {
                  final a = _awalGestur ?? _pos;
                  final geser = (d.focalPoint - _titikAwal) / k;
                  _set(a.copyWith(
                      zoom: (a.zoom * d.scale).clamp(PosisiFoto.zoomMin, PosisiFoto.zoomMaks),
                      x: a.x + geser.dx,
                      y: a.y + geser.dy));
                },
                onScaleEnd: (_) => setState(() => _menggeser = false),
                child: SizedBox.square(
                  dimension: view,
                  child: Stack(children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: ColoredBox(
                          color: Colors.white,
                          child: CustomPaint(painter: _FotoPainter(_image, _pos, sorot: true)),
                        ),
                      ),
                    ),
                    if (!_menggeser)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 10,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                                color: const Color(0x99101A14), borderRadius: BorderRadius.circular(99)),
                            child: const Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.open_with_rounded, size: 13, color: Colors.white),
                              SizedBox(width: 5),
                              Text('Seret untuk menggeser',
                                  style: TextStyle(fontSize: 11, color: Colors.white)),
                            ]),
                          ),
                        ),
                      ),
                    if (_memuat)
                      const Positioned.fill(
                          child: ColoredBox(
                              color: Color(0x88FFFFFF),
                              child: Center(child: CircularProgressIndicator()))),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            IconButton(
                tooltip: 'Perkecil',
                onPressed: _pos.zoom <= PosisiFoto.zoomMin ? null : () => _zoom(_pos.zoom - .25),
                icon: const Icon(Icons.zoom_out_rounded)),
            Expanded(
              child: Slider(
                value: _pos.zoom,
                min: PosisiFoto.zoomMin,
                max: PosisiFoto.zoomMaks,
                label: '${(_pos.zoom * 100).round()}%',
                semanticFormatterCallback: (v) => 'Perbesar ${(v * 100).round()} persen',
                onChanged: _zoom,
              ),
            ),
            IconButton(
                tooltip: 'Perbesar',
                onPressed: _pos.zoom >= PosisiFoto.zoomMaks ? null : () => _zoom(_pos.zoom + .25),
                icon: const Icon(Icons.zoom_in_rounded)),
            SizedBox(
              width: 42,
              child: Text('${(_pos.zoom * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text)),
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            _Alat(ikon: Icons.rotate_left_rounded, label: 'Putar kiri', onTap: () => _putar(-90)),
            _Alat(ikon: Icons.rotate_right_rounded, label: 'Putar kanan', onTap: () => _putar(90)),
            _Alat(ikon: Icons.flip_rounded, label: 'Cerminkan', aktif: _pos.cermin, onTap: _cerminkan),
            _Alat(
                ikon: Icons.undo_rounded,
                label: 'Atur ulang',
                onTap: _pos.awal ? null : () => setState(() => _pos = const PosisiFoto())),
          ]),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Pratinjau',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted)),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final (size, label) in const [(72.0, 'Profil'), (40.0, 'Menu atas'), (28.0, 'Daftar')])
                  Column(children: [
                    ClipOval(
                      child: SizedBox.square(
                        dimension: size,
                        child: ColoredBox(
                          color: Colors.white,
                          child: CustomPaint(painter: _FotoPainter(_image, _pos)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                  ]),
              ]),
            ]),
          ),
          if (widget.pilihLain != null) ...[
            const SizedBox(height: 12),
            AppButton('Pilih foto lain',
                secondary: true,
                icon: Icons.add_photo_alternate_outlined,
                onPressed: _memuat ? null : _gantiFoto),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Row(children: [
              Expanded(
                  child: AppButton('Batal', secondary: true, onPressed: () => Navigator.pop(context))),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton('Simpan foto',
                    icon: Icons.check_rounded,
                    onPressed: _diubah && !_memuat
                        ? () => Navigator.pop(context, HasilEditorFoto(_image, _pos))
                        : null),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Alat extends StatelessWidget {
  const _Alat({required this.ikon, required this.label, required this.onTap, this.aktif = false});
  final IconData ikon;
  final String label;
  final VoidCallback? onTap;
  final bool aktif;
  @override
  Widget build(BuildContext context) {
    final warna = onTap == null
        ? AppColors.muted.withAlpha(110)
        : aktif
            ? Colors.white
            : AppColors.primary;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Semantics(
          button: true,
          toggled: label == 'Cerminkan' ? aktif : null,
          child: Material(
            color: aktif ? AppColors.primary : const Color(0x9EFFFFFF),
            shape: RoundedRectangleBorder(
                side: BorderSide(color: aktif ? AppColors.primary : GlassStyle.border),
                borderRadius: BorderRadius.circular(12)),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(children: [
                  Icon(ikon, size: 20, color: warna),
                  const SizedBox(height: 4),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: warna)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto pada posisi editor, diskalakan ke ukuran kotak; [sorot] menambahkan
/// lingkaran panduan + kisi sepertiga seperti di web
class _FotoPainter extends CustomPainter {
  _FotoPainter(this.image, this.pos, {this.sorot = false});
  final ui.Image image;
  final PosisiFoto pos;
  final bool sorot;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / editorView);
    lukisFoto(canvas, image, pos, editorView);
    canvas.restore();
    if (!sorot) return;
    final r = size.width / 2;
    final c = Offset(r, r);
    // Luar lingkaran diredupkan: bagian ini tidak tampil di avatar
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size),
            Path()..addOval(Rect.fromCircle(center: c, radius: r))),
        Paint()..color = const Color(0x8C101A14));
    canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white);
    final kisi = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 1;
    for (final t in [1 / 3, 2 / 3]) {
      canvas.drawLine(Offset(size.width * t, 0), Offset(size.width * t, size.height), kisi);
      canvas.drawLine(Offset(0, size.height * t), Offset(size.width, size.height * t), kisi);
    }
  }

  @override
  bool shouldRepaint(_FotoPainter old) => old.image != image || old.pos != pos || old.sorot != sorot;
}
