import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';

/// Warna kartu ringkasan — selaras dengan `.tone-*` di portal web
/// (biru = total, kuning = menunggu/terdaftar, hijau = selesai, merah = batal, ungu = lainnya).
enum KartuTone {
  biru(Color(0xFF1D5FA8), Color(0xFFE8F1FB), Color(0xFF4F8FD6), Color(0xFF17467C)),
  kuning(Color(0xFFA15C07), Color(0xFFFDF1D8), Color(0xFFE5A50A), Color(0xFF7C4A06)),
  hijau(Color(0xFF15803D), Color(0xFFE3F6EA), Color(0xFF22A05A), Color(0xFF14532D)),
  merah(Color(0xFFB42318), Color(0xFFFDE8E8), Color(0xFFEF6B62), Color(0xFF8F1D14)),
  ungu(Color(0xFF6D3FC0), Color(0xFFF0E9FD), Color(0xFF9A72E0), Color(0xFF4F2A93));

  const KartuTone(this.fg, this.bg, this.garis, this.nilai);
  final Color fg, bg, garis, nilai;
}

/// Kartu ringkasan yang sekaligus menjadi filter (garis aksen kiri, ikon, angka besar)
class KartuFilter extends StatelessWidget {
  const KartuFilter({
    super.key,
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.tone,
    this.aktif = false,
    this.onTap,
    this.satuan,
  });
  final String label;
  final int nilai;
  final IconData ikon;
  final KartuTone tone;
  final bool aktif;
  final VoidCallback? onTap;
  final String? satuan;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final kartu = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: aktif ? Colors.white : Colors.white.withAlpha(225),
        borderRadius: radius,
        border: Border.all(
            color: aktif ? tone.garis : const Color(0xFFE2E9E4),
            width: aktif ? 1.6 : 1),
        boxShadow: const [
          BoxShadow(color: Color(0x0F10291B), blurRadius: 14, offset: Offset(0, 4))
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 4, color: tone.garis),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 12, 10, 12),
                child: Row(children: [
                  Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                          color: tone.bg, borderRadius: BorderRadius.circular(10)),
                      child: Icon(ikon, size: 18, color: tone.fg)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, height: 1.25, color: AppColors.muted)),
                          const SizedBox(height: 2),
                          Text.rich(
                              TextSpan(text: '$nilai', children: [
                                if (satuan != null)
                                  TextSpan(
                                      text: ' $satuan',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.muted)),
                              ]),
                              style: TextStyle(
                                  fontSize: 21,
                                  height: 1.1,
                                  fontWeight: FontWeight.w800,
                                  color: tone.nilai)),
                        ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
    final isi = Semantics(button: onTap != null, selected: aktif, child: kartu);
    if (onTap == null) return isi;
    return Pressable(onTap: onTap!, borderRadius: radius, child: isi);
  }
}

/// Susunan kartu 2 kolom
class GridKartuFilter extends StatelessWidget {
  const GridKartuFilter({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const gap = 10.0;
        final kolom = c.maxWidth >= 640 ? 4 : 2;
        final lebar = (c.maxWidth - gap * (kolom - 1)) / kolom;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final k in children) SizedBox(width: lebar, child: k),
        ]);
      });
}

/// Pilihan bersegmen (mis. Semua mode / Online / Offline)
class SegmenPilihan<T> extends StatelessWidget {
  const SegmenPilihan(
      {super.key, required this.pilihan, required this.nilai, required this.onChanged});
  final List<(T, String)> pilihan;
  final T nilai;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border)),
        child: Row(children: [
          for (final (v, label) in pilihan)
            Expanded(
              child: Semantics(
                button: true,
                selected: v == nilai,
                child: GestureDetector(
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: v == nilai ? AppColors.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(9)),
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: v == nilai ? Colors.white : AppColors.muted)),
                  ),
                ),
              ),
            ),
        ]),
      );
}
