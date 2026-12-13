import 'package:flutter/material.dart';

/// Lebar maksimum seluruh aplikasi (web/desktop sangat lebar)
const lebarAplikasiMaks = 1100.0;

/// Lebar nyaman untuk konten bacaan (detail, profil, formulir)
const lebarBaca = 640.0;

/// Lebar konten halaman daftar (katalog, kegiatan saya, sertifikat)
const lebarDaftar = 940.0;

/// Mulai lebar ini daftar kartu ditampilkan dua kolom
const lebarDuaKolom = 620.0;

/// Padding [base] yang ditambah ruang kiri-kanan agar konten tetap terpusat
/// dengan lebar maksimum [maks] di tablet/lanskap, dan tidak berubah di HP.
EdgeInsets padTengah(BuildContext context, EdgeInsets base,
    {double maks = lebarBaca}) {
  final lebar = MediaQuery.sizeOf(context).width.clamp(0.0, lebarAplikasiMaks);
  final ekstra = ((lebar - maks) / 2).clamp(0.0, double.infinity);
  if (ekstra == 0) return base;
  return base.copyWith(left: base.left + ekstra, right: base.right + ekstra);
}

/// Daftar kartu: satu kolom di HP, dua kolom bila ruang cukup lebar.
class GridResponsif extends StatelessWidget {
  const GridResponsif(
      {super.key, required this.children, this.jarak = 12, this.jarakBaris});
  final List<Widget> children;
  final double jarak;
  final double? jarakBaris;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final dua = c.maxWidth >= lebarDuaKolom;
      final baris = jarakBaris ?? jarak;
      if (!dua) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in children.indexed) ...[
            if (i > 0) SizedBox(height: baris),
            w,
          ],
        ]);
      }
      // Dua kolom per baris (tanpa IntrinsicHeight: aman untuk kartu berisi
      // LayoutBuilder/gambar); kartu rata atas
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i += 2) ...[
          if (i > 0) SizedBox(height: baris),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: children[i]),
            SizedBox(width: jarak),
            Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink()),
          ]),
        ],
      ]);
    });
  }
}
