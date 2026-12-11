import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../../core/theme/app_theme.dart';

/// Pratinjau halaman pertama PDF resmi sertifikat (dibuat server dari template
/// Humas/Mitra), sehingga tampilan di aplikasi sama persis dengan berkas yang diunduh.
/// Bila PDF gagal dimuat/dirender, [fallback] yang ditampilkan.
class CertificatePdfPreview extends StatefulWidget {
  const CertificatePdfPreview(
      {super.key,
      required this.cacheKey,
      required this.load,
      required this.fallback});

  /// Dimatikan di uji widget (plugin render PDF native tidak tersedia).
  static bool aktif = true;

  /// Kunci unik (kode sertifikat) — pratinjau dimuat ulang bila berubah.
  final String cacheKey;
  final Future<Uint8List> Function() load;
  final Widget fallback;

  @override
  State<CertificatePdfPreview> createState() => _CertificatePdfPreviewState();
}

class _CertificatePdfPreviewState extends State<CertificatePdfPreview> {
  static final Map<String, _Halaman> _memo = {};
  late Future<_Halaman> _future;

  @override
  void initState() {
    super.initState();
    _future = _render();
  }

  @override
  void didUpdateWidget(CertificatePdfPreview old) {
    super.didUpdateWidget(old);
    if (old.cacheKey != widget.cacheKey) _future = _render();
  }

  Future<_Halaman> _render() async {
    if (!CertificatePdfPreview.aktif) throw StateError('Pratinjau PDF dimatikan');
    final ada = _memo[widget.cacheKey];
    if (ada != null) return ada;
    final doc = await PdfDocument.openData(
        await widget.load().timeout(const Duration(seconds: 30)));
    try {
      final page = await doc.getPage(1);
      try {
        // Resolusi 2x agar teks tajam di layar HP
        final img = await page.render(
            width: page.width * 2,
            height: page.height * 2,
            format: PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF');
        if (img == null) throw StateError('Render PDF gagal');
        final hasil = _Halaman(img.bytes, page.width / page.height);
        _memo[widget.cacheKey] = hasil;
        return hasil;
      } finally {
        await page.close();
      }
    } finally {
      await doc.close();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Halaman>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return widget.fallback;
        final h = snap.data;
        if (h == null) {
          return AspectRatio(
              aspectRatio: 297 / 210,
              child: Container(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFE2E8F0))),
                  alignment: Alignment.center,
                  child:
                      const Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4)),
                    SizedBox(height: 8),
                    Text('Memuat pratinjau sertifikat…',
                        style: TextStyle(fontSize: 11, color: AppColors.muted)),
                  ])));
        }
        return Semantics(
            label: 'Pratinjau sertifikat',
            image: true,
            child: AspectRatio(
                aspectRatio: h.rasio,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x1A0F172A),
                              blurRadius: 12,
                              offset: Offset(0, 4))
                        ]),
                    child: Image.memory(h.png,
                        fit: BoxFit.contain, gaplessPlayback: true))));
      });
}

class _Halaman {
  const _Halaman(this.png, this.rasio);
  final Uint8List png;
  final double rasio;
}
