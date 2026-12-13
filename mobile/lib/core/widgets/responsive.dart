import 'package:flutter/material.dart';

const lebarAplikasiMaks = 1100.0;

const lebarBaca = 640.0;

const lebarDaftar = 940.0;

const lebarDuaKolom = 620.0;

EdgeInsets padTengah(BuildContext context, EdgeInsets base,
    {double maks = lebarBaca}) {
  final lebar = MediaQuery.sizeOf(context).width.clamp(0.0, lebarAplikasiMaks);
  final ekstra = ((lebar - maks) / 2).clamp(0.0, double.infinity);
  if (ekstra == 0) return base;
  return base.copyWith(left: base.left + ekstra, right: base.right + ekstra);
}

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
