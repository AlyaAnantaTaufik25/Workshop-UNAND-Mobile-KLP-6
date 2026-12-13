import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/config/app_info.dart';
import 'package:workshop_peserta/core/data/participant_models.dart';
import 'package:workshop_peserta/core/widgets/tur_aplikasi.dart';
import 'package:workshop_peserta/modules/profile/providers/profile_photo_provider.dart';
import 'package:workshop_peserta/modules/profile/views/photo_editor.dart';
import 'package:workshop_peserta/routing/app_router.dart';

import '../support/test_app.dart';

Future<ui.Image> _gambar(int w, int h) async {
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  c.drawRect(Rect.fromLTWH(0, 0, w / 2, h.toDouble()), Paint()..color = const Color(0xFFFF0000));
  c.drawRect(Rect.fromLTWH(w / 2, 0, w / 2, h.toDouble()), Paint()..color = const Color(0xFF0000FF));
  return recorder.endRecording().toImage(w, h);
}

void main() {
  testWidgets('kirim keluhan ke Humas & lihat riwayat beserta tanggapan', (tester) async {
    final app = await startApp(tester, signIn: true);
    appRouter.go('/profile');
    await tester.pumpAndSettle();
    await press(tester, 'Lapor ke Humas');
    expect(find.text('Buat laporan'), findsOneWidget);

    // Tombol kirim nonaktif sampai judul ≥5 & isi ≥10 karakter (aturan backend)
    final kirim = find.widgetWithText(FilledButton, 'Kirim Laporan');
    expect(tester.widget<FilledButton>(kirim).onPressed, isNull);
    await tester.enterText(find.byType(TextFormField).at(0), 'Nama salah ketik');
    await tester.enterText(find.byType(TextFormField).at(1), 'Nama seharusnya Aulia Rahmah.');
    await tester.pump();
    expect(tester.widget<FilledButton>(kirim).onPressed, isNotNull);
    await press(tester, 'Kirim Laporan');

    expect(app.backend.requests, contains('POST /keluhan'));
    expect(app.backend.keluhan.first['kategori'], 'data-peserta');
    expect(app.backend.keluhan.first['judul'], 'Nama salah ketik');
    // Pindah ke riwayat: laporan baru + laporan lama dengan tanggapan Humas
    expect(find.text('Laporan saya (2)'), findsOneWidget);
    expect(find.text('Nama salah ketik'), findsOneWidget);
    expect(find.text('Baru'), findsOneWidget);
    expect(find.text('Sudah kami perbaiki, silakan unduh ulang.'), findsOneWidget);
  });

  testWidgets('Tentang Aplikasi menampilkan versi; cek koneksi server sudah dihapus', (tester) async {
    await startApp(tester, signIn: true);
    appRouter.go('/profile');
    await tester.pumpAndSettle();
    expect(find.text('Cek koneksi server'), findsNothing);
    expect(find.text('SERTA UNAND · Versi ${AppInfo.versi}'), findsOneWidget);
    await press(tester, 'Tentang Aplikasi');
    expect(find.text('Sistem E-Registrasi & Tanda tangan Andalas'), findsOneWidget);
    expect(find.text('Versi ${AppInfo.versi} (build ${AppInfo.build})'), findsOneWidget);
    appRouter.go('/health');
    await tester.pumpAndSettle();
    expect(find.text('Halaman tidak ditemukan'), findsWidgets);
  });

  test('notifikasi tanggapan keluhan membuka riwayat laporan', () {
    expect(AppNotification.routeFor('/peserta/profil?keluhan=12'), '/profile/keluhan?id=12');
  });

  testWidgets('tur aplikasi tampil sekali setelah login dan bisa diulang dari profil',
      (tester) async {
    final app = await startApp(tester, signIn: true, turOtomatis: true);
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang di SERTA, Aulia!'), findsOneWidget);
    expect(find.text('Langkah 1 dari 7'), findsOneWidget);

    await press(tester, 'Lanjut');
    expect(find.text('Langkah 2 dari 7'), findsOneWidget);
    await press(tester, 'Lanjut');
    expect(find.text('Notifikasi'), findsWidgets);
    await press(tester, 'Kembali');
    expect(find.text('Langkah 2 dari 7'), findsOneWidget);
    for (var i = 2; i < 7; i++) {
      await press(tester, 'Lanjut');
    }
    expect(find.text('Siap digunakan!'), findsOneWidget);
    await press(tester, 'Selesai');
    expect(find.textContaining('Langkah'), findsNothing);
    expect(app.container.read(turProvider), isNull);

    // Sudah selesai → tidak muncul lagi untuk akun ini
    await app.container.read(turProvider.notifier).cekOtomatis(7);
    expect(app.container.read(turProvider), isNull);

    // Ulangi dari Profil
    appRouter.go('/profile');
    await tester.pumpAndSettle();
    await press(tester, 'Tur Aplikasi');
    expect(find.text('Langkah 1 dari 7'), findsOneWidget);
    await press(tester, 'Lewati');
    expect(find.textContaining('Langkah'), findsNothing);
  });

  testWidgets('editor foto: putar, cerminkan, zoom, lalu simpan posisi', (tester) async {
    final image = (await tester.runAsync(() => _gambar(400, 300)))!;
    HasilEditorFoto? hasil;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async => hasil = await Navigator.push<HasilEditorFoto>(
                    context,
                    MaterialPageRoute(
                        builder: (_) => PhotoEditorScreen(image: image, baru: false))),
                child: const Text('buka')))));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    // Foto lama tanpa perubahan belum bisa disimpan
    final simpan = find.widgetWithText(FilledButton, 'Simpan foto');
    expect(tester.widget<FilledButton>(simpan).onPressed, isNull);

    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putar kanan'));
    await tester.tap(find.text('Cerminkan'));
    await tester.tap(find.byTooltip('Perbesar'));
    await tester.pump();
    expect(find.text('125%'), findsOneWidget);
    // Seret foto ke kanan
    final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('area-atur-foto'))));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(10, 0));
      await tester.pump();
    }
    await g.up();
    await tester.pump();
    await tester.tap(simpan);
    await tester.pumpAndSettle();
    expect(hasil, isNotNull);
    expect(hasil!.posisi.putar, 90);
    expect(hasil!.posisi.cermin, isTrue);
    expect(hasil!.posisi.zoom, 1.25);
    expect(hasil!.posisi.x, greaterThan(0));
  });

  testWidgets('hasil potong JPEG 512×512 mengikuti putaran & cermin', (tester) async {
    await tester.runAsync(() async {
      final image = await _gambar(400, 300);
      // Dicerminkan: sisi kiri (merah) pindah ke kanan
      final url = await cropProfilePhoto(image, const PosisiFoto(cermin: true));
      expect(url, startsWith('data:image/jpeg;base64,'));
      final codec = await ui.instantiateImageCodec(base64Decode(url.split(',').last));
      final out = (await codec.getNextFrame()).image;
      expect(out.width, 512);
      expect(out.height, 512);
      final px = (await out.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      int merah(int x) => px.getUint8((256 * 512 + x) * 4);
      expect(merah(40), lessThan(80), reason: 'kiri jadi biru');
      expect(merah(470), greaterThan(180), reason: 'kanan jadi merah');
    });
  });

  testWidgets('geseran dibatasi agar foto tidak lepas dari lingkaran', (tester) async {
    final image = (await tester.runAsync(() => _gambar(400, 300)))!;
    final p = batasiGeser(image, editorView, const PosisiFoto(x: 9999, y: -9999));
    // cover: 400x300 → lebar 346.7; sisa (346.7-260)/2 = 43.3 < view/4 → bebas view/4 (sama dengan web)
    expect(p.x, editorView / 4);
    expect(p.y, -editorView / 4);
  });
}
