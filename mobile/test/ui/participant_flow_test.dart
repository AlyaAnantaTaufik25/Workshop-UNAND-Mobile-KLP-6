import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:workshop_peserta/core/data/participant_store.dart';
import 'package:workshop_peserta/core/network/network_providers.dart';
import 'package:workshop_peserta/core/theme/glass.dart';
import 'package:workshop_peserta/modules/attendance/providers/attendance_provider.dart';
import 'package:workshop_peserta/modules/attendance/providers/screenshot_provider.dart';
import 'package:workshop_peserta/routing/app_router.dart';

import '../support/fake_backend.dart';
import '../support/test_app.dart';

// Kegiatan offline dengan titik lokasi (geofence) agar posisi perangkat dibaca
void _geofence(FakeBackend b) {
  final w = b.workshops.firstWhere((w) => w['slug'] == 'kuliah-umum-ai');
  w['latitude'] = -0.9145;
  w['longitude'] = 100.4602;
}

void main() {
  testWidgets('login menolak akun non-peserta, sandi salah, lalu berhasil',
      (tester) async {
    final app = await startApp(tester, size: const Size(320, 740));
    expect(find.text('Selamat Datang'), findsOneWidget);
    await press(tester, 'Masuk');
    expect(find.text('NIM harus 10 digit angka.'), findsOneWidget);
    expect(find.text('Bagian ini wajib diisi.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '2011511001');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();
    expect(find.byTooltip('Sembunyikan kata sandi'), findsOneWidget);
    await press(tester, 'Masuk');
    expect(find.text('Akun ini bukan akun peserta. Silakan gunakan aplikasi web.'),
        findsOneWidget);
    expect(signedIn.value, isFalse);
    expect(app.state.profile, isNull);

    await tester.enterText(
        find.byType(TextFormField).at(0), '2211521007');
    await tester.enterText(find.byType(TextFormField).at(1), 'salah-sandi');
    await press(tester, 'Masuk');
    expect(find.text('Email/NIM atau kata sandi salah'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await press(tester, 'Masuk');
    expect(find.text('Halo, Aulia'), findsOneWidget);
    expect(app.backend.requests, contains('GET /workshops'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('NIM dicek strukturnya (Pasal 10) & lupa kata sandi mengirim permintaan',
      (tester) async {
    final app = await startApp(tester);
    await tester.enterText(find.byType(TextFormField).at(0), '2119922001');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await press(tester, 'Masuk');
    expect(find.text('Digit ke-4–5 NIM (kode fakultas) harus 01–15.'),
        findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '2211521007');
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    // NIM dari form login sudah terisi di dialog
    await tester.tap(find.text('Kirim permintaan'));
    await tester.pumpAndSettle();
    expect(app.backend.resetRequests, ['2211521007']);
    expect(find.text('Permintaan terkirim'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('katalog dari server: filter, cari, lalu daftar kegiatan',
      (tester) async {
    final app = await startApp(tester, signIn: true);
    final chip = find.widgetWithText(ChoiceChip, 'Seminar');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('1 kegiatan'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'tidak ada kegiatan ini');
    await tester.pumpAndSettle();
    expect(find.text('Kegiatan tidak ditemukan'), findsOneWidget);
    await press(tester, 'Atur Ulang Filter');
    await press(tester, 'Lihat Detail');
    expect(find.text('Detail Kegiatan'), findsOneWidget);
    expect(find.text('Workshop Data Science dan Artificial Intelligence'),
        findsOneWidget);
    await press(tester, 'Daftar Kegiatan');
    await press(tester, 'Batal');
    expect(app.state.registrationFor('data-science'), isNull);
    await press(tester, 'Daftar Kegiatan');
    await press(tester, 'Ya, Daftar');
    expect(find.text('Selamat, Kamu Terdaftar!'), findsOneWidget);
    expect(app.backend.registrations['data-science']?['status'], 'registered');
    expect(app.state.registrationFor('data-science'), isNotNull);
    await press(tester, 'Lihat Kegiatan Saya');
    // Kartu kegiatan berada di bawah kartu ringkasan status
    await tester.scrollUntilVisible(
        find.text('Workshop Data Science dan Artificial Intelligence'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Workshop Data Science dan Artificial Intelligence'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('beranda: rekomendasi tampil & filter mode/kuota menyaring katalog',
      (tester) async {
    final app = await startApp(tester, signIn: true);
    expect(app.backend.requests, contains('GET /workshops/rekomendasi'));
    final heading = find.text('Rekomendasi untuk Anda');
    await tester.scrollUntilVisible(heading, 200, scrollable: find.byType(Scrollable).first);
    expect(heading, findsOneWidget);
    expect(find.text('Sesuai untuk Mahasiswa'), findsWidgets);

    // Filter: hanya kegiatan online → rekomendasi disembunyikan, jumlah menyusut
    final tombol = find.widgetWithText(OutlinedButton, 'Filter');
    await tester.scrollUntilVisible(tombol, -200, scrollable: find.byType(Scrollable).first);
    await tester.tap(tombol);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Online (daring)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Terapkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terapkan'));
    await tester.pumpAndSettle();
    expect(find.text('Filter kegiatan'), findsNothing, reason: 'lembar filter tertutup');
    expect(find.text('Filter (1)'), findsOneWidget);
    expect(find.text('Rekomendasi untuk Anda'), findsNothing);
    final online = app.state.workshops.where((w) => w.isOnline).length;
    expect(find.text('$online kegiatan'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus filter'));
    await tester.pumpAndSettle();
    expect(find.text('Filter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pendaftaran dapat dibatalkan dari Kegiatan Saya', (tester) async {
    final app = await startApp(tester, signIn: true);
    await tester.runAsync(() => app.store.registerWorkshop('data-science'));
    await tester.pumpAndSettle();
    appRouter.go('/registrations');
    await tester.pumpAndSettle();
    // Batal ada di menu ⋮ kartu kegiatan yang baru didaftarkan
    await tester.scrollUntilVisible(
        find.text('Workshop Data Science dan Artificial Intelligence'), 200,
        scrollable: find.byType(Scrollable).first);
    final kartu = find.ancestor(
        of: find.text('Workshop Data Science dan Artificial Intelligence'),
        matching: find.byType(Glass));
    final menu = find.descendant(of: kartu.first, matching: find.byTooltip('Opsi lainnya'));
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await press(tester, 'Batalkan Pendaftaran');
    await press(tester, 'Ya, Batalkan');
    expect(app.backend.registrations['data-science']?['status'], 'cancelled');
    expect(app.state.registrationFor('data-science'), isNull);
    expect(find.text('Pendaftaran dibatalkan.'), findsOneWidget);
  });

  testWidgets('ulasan opsional untuk kegiatan selesai yang dihadiri', (tester) async {
    final app = await startApp(tester, signIn: true);
    appRouter.go('/registrations');
    await tester.pumpAndSettle();
    await press(tester, 'Selesai');
    await press(tester, 'Beri Ulasan');
    // Tanpa bintang → ditolak di aplikasi
    await press(tester, 'Kirim Ulasan');
    expect(find.text('Pilih penilaian bintang untuk kegiatan ini.'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('4 bintang untuk kegiatan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Materinya jelas');
    await press(tester, 'Kirim Ulasan');
    expect(app.backend.requests, contains('PUT /feedback/reviews/karya-ilmiah'));
    expect(app.backend.reviews['karya-ilmiah']?['rating'], 4);
    expect(find.text('Ulasan Anda · 4★'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fake GPS terdeteksi: presensi ditolak dan peserta diberi tahu',
      (tester) async {
    final app = await startApp(tester,
        signIn: true,
        siapkan: _geofence,
        posisi: DevicePosition(-0.9145, 100.4602,
            accuracy: 5, mocked: true, timestamp: DateTime.now()));
    appRouter.push('/attendance?workshop=kuliah-umum-ai');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'abc123');
    await press(tester, 'Kirim Presensi');
    expect(find.text('Lokasi palsu terdeteksi'), findsOneWidget);
    expect(app.backend.lastFakeGps?['mock'], true);
    expect(app.backend.lastFakeGps?['sumber'], isNotNull);
    expect(app.state.registrationFor('kuliah-umum-ai')!.attendance,
        AttendanceStatus.pending);
    expect(tester.takeException(), isNull);
  });

  testWidgets('presensi asli mengirim akurasi & waktu posisi ke server',
      (tester) async {
    final waktu = DateTime.now();
    final app = await startApp(tester,
        signIn: true,
        siapkan: _geofence,
        posisi: DevicePosition(-0.9145, 100.4602, accuracy: 9.5, timestamp: waktu));
    appRouter.push('/attendance?workshop=kuliah-umum-ai');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'abc123');
    await press(tester, 'Kirim Presensi');
    expect(find.text('Presensi berhasil'), findsOneWidget);
    final body = app.backend.lastCheckIn!;
    expect(body['mock'], false);
    expect(body['accuracy'], 9.5);
    expect(body['posisiAt'], waktu.millisecondsSinceEpoch);
    expect(body['dikirimAt'], isA<int>());
  });

  testWidgets('presensi offline memakai kode panitia dan menolak kode salah',
      (tester) async {
    final app = await startApp(tester, signIn: true);
    appRouter.push('/attendance?workshop=kuliah-umum-ai');
    await tester.pumpAndSettle();
    expect(find.text('Presensi aktif'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'ZZZZZZ');
    await press(tester, 'Kirim Presensi');
    expect(find.text('Kode presensi tidak valid'), findsOneWidget);
    expect(app.state.registrationFor('kuliah-umum-ai')!.attendance,
        AttendanceStatus.pending);
    await press(tester, 'Coba Lagi');
    await tester.enterText(find.byType(TextField).first, 'abc123');
    await press(tester, 'Kirim Presensi');
    expect(find.text('Presensi berhasil'), findsOneWidget);
    expect(app.state.registrationFor('kuliah-umum-ai')!.attendance,
        AttendanceStatus.present);
    expect(tester.takeException(), isNull);
  });

  testWidgets('presensi online per hari mengunggah screenshot ke server',
      (tester) async {
    final bytes = File('assets/images/unand-logo.png').readAsBytesSync();
    var picks = 0;
    final app = await startApp(tester, signIn: true, picker: () async {
      picks++;
      if (picks == 1) return null;
      if (picks == 2) {
        throw const FormatException('Pilih screenshot berformat PNG atau JPG.');
      }
      return ScreenshotEvidence(name: 'pertemuan.png', bytes: bytes);
    });
    appRouter.go('/attendance?workshop=bootcamp-digital');
    await tester.pumpAndSettle();
    expect(find.text('Presensi Harian'), findsOneWidget);
    expect(find.text('Pindai QR'), findsNothing);
    // Hanya hari sesi aktif (2026-06-18) yang dapat diisi
    await tester.scrollUntilVisible(find.text('Unggah Screenshot'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Unggah Screenshot'), findsOneWidget);

    appRouter.go('/attendance?workshop=bootcamp-digital&day=2026-06-18');
    await tester.pumpAndSettle();
    expect(find.text('Isi Absensi'), findsOneWidget);
    expect(find.text('Kode dari Panitia'), findsNothing);
    final submit = find.widgetWithText(FilledButton, 'Kirim Absensi');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await press(tester, 'Pilih Screenshot');
    expect(find.text('Belum ada screenshot'), findsOneWidget);
    await press(tester, 'Pilih Screenshot');
    expect(find.text('Pilih screenshot berformat PNG atau JPG.'), findsOneWidget);
    await press(tester, 'Pilih Screenshot');
    expect(find.text('pertemuan.png'), findsOneWidget);
    await press(tester, 'Kirim Absensi');
    expect(find.textContaining('sudah tercatat'), findsOneWidget);
    final registration = app.state.registrationFor('bootcamp-digital')!;
    expect(registration.dailyAttendance['2026-06-18']!.status,
        AttendanceStatus.present);
    expect(registration.dailyAttendance['2026-06-17'], isNull);
    expect(find.text('Kirim Absensi'), findsNothing);

    appRouter.go('/attendance?workshop=bootcamp-digital&day=2026-06-19');
    await tester.pumpAndSettle();
    expect(find.textContaining('Absensi online dibuka setelah kegiatan dinyatakan selesai'),
        findsOneWidget);
    expect(find.text('Pilih Screenshot'), findsNothing);
    appRouter.go('/attendance?workshop=bootcamp-digital&day=1999-01-01');
    await tester.pumpAndSettle();
    expect(find.text('Jadwal tidak ditemukan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sertifikat: unduh PDF resmi',
      (tester) async {
    final app = await startApp(tester, signIn: true);
    appRouter.go('/certificates');
    await tester.pumpAndSettle();
    expect(find.text('Workshop Penulisan Karya Ilmiah'), findsOneWidget);
    appRouter.go('/certificates/karya-ilmiah');
    await tester.pumpAndSettle();
    expect(find.text('No. UNAND/SERT/1004/2026'), findsOneWidget);
    await press(tester, 'Unduh Sertifikat PDF');
    expect(app.savedFiles.keys, contains('Sertifikat-UNAND-SERT-1004-2026.pdf'));
    expect(find.text('Sertifikat berhasil diunduh.'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('verifikasi sertifikat publik', (tester) async {
    await startApp(tester, signIn: true);
    appRouter.go('/certificates/verify');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'SALAH/0000');
    await press(tester, 'Verifikasi');
    expect(find.text('Nomor sertifikat tidak terdaftar'), findsOneWidget);
    await tester.enterText(
        find.byType(TextFormField).first, 'UNAND/SERT/1004/2026');
    await press(tester, 'Verifikasi');
    expect(find.text('Sertifikat Sah'), findsOneWidget);
    expect(find.text('Aulia Rahman'), findsOneWidget);
  });

  testWidgets('notifikasi, foto profil, dan logout tersimpan di server',
      (tester) async {
    final app = await startApp(tester, signIn: true);
    expect(app.state.unread, 1);
    await tester.tap(find.byTooltip('Buka notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Kursi Anda sudah tercatat.'), findsOneWidget);
    await tester.tap(find.byTooltip('Tandai semua dibaca'));
    await tester.pumpAndSettle();
    expect(app.state.unread, 0);
    expect(app.backend.notifications.every((n) => n['belumDibaca'] == false),
        isTrue);

    appRouter.go('/profile');
    await tester.pumpAndSettle();
    expect(find.text('2211521007'), findsOneWidget);
    // Data peserta dikunci: tidak ada lagi tombol edit profil
    expect(find.text('Edit Profil'), findsNothing);
    expect(find.text('Terkunci'), findsOneWidget);
    // Ganti foto profil → tersimpan di server
    await press(tester, 'Unggah foto');
    expect(app.backend.requests, contains('PUT /auth/me/photo'));
    expect(app.state.profile!.photoUrl, contains('/uploads/avatars/'));
    expect(find.text('Foto profil berhasil diperbarui.'), findsOneWidget);
    // Hapus foto → kembali ke inisial
    await press(tester, 'Ganti foto');
    await press(tester, 'Hapus foto');
    expect(app.backend.requests, contains('DELETE /auth/me/photo'));
    expect(app.state.profile!.photoUrl, isNull);

    // tunggu snackbar "Foto profil dihapus." hilang agar tidak menutupi tombol Keluar
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await press(tester, 'Keluar');
    await press(tester, 'Ya, Keluar');
    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(app.state.profile, isNull);
    expect(app.backend.requests, contains('POST /auth/logout'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('token ditolak server (401) mengembalikan peserta ke login',
      (tester) async {
    final app = await startApp(tester, signIn: true);
    app.backend.tokenExpired = true;
    await tester.runAsync(app.store.refresh);
    await tester.pumpAndSettle();
    expect(signedIn.value, isFalse);
    expect(app.state.profile, isNull);
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('rute terlindungi diarahkan ke login saat belum masuk',
      (tester) async {
    await startApp(tester);
    appRouter.go('/registrations');
    await tester.pumpAndSettle();
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('layar utama muat di perangkat kecil dan teks diperbesar',
      (tester) async {
    await startApp(tester, size: const Size(320, 740), signIn: true);
    for (final route in [
      '/workshops',
      '/registrations',
      '/certificates',
      '/profile',
      '/notifications',
      '/workshops/public-speaking',
      '/workshops/missing',
      '/attendance/status/bootcamp-digital',
    ]) {
      appRouter.go(route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
    }
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    appRouter.go('/workshops');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('validasi screenshot menolak ukuran, tipe, dan data rusak',
      (tester) async {
    // PNG 1x1 yang valid (aset logo melebihi batas 2 MB, jadi tidak dipakai di sini)
    final imageBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    await tester.runAsync(() async {
      expect(
          (await readScreenshot(XFile.fromData(imageBytes, path: 'screen.PNG')))
              .bytes,
          orderedEquals(imageBytes));
      await expectLater(
          readScreenshot(XFile.fromData(imageBytes, path: 'document.pdf')),
          throwsFormatException);
      await expectLater(
          readScreenshot(XFile.fromData(Uint8List(maxScreenshotSourceBytes + 1),
              path: 'large.png')),
          throwsFormatException);
      await expectLater(
          readScreenshot(XFile.fromData(Uint8List(0), path: 'empty.jpg')),
          throwsFormatException);
      await expectLater(
          readScreenshot(
              XFile.fromData(Uint8List.fromList([1, 2, 3]), path: 'fake.png')),
          throwsFormatException);
    });
  });

  test('screenshot besar diperkecil menjadi JPEG <= 1600 px', () {
    // Gambar 1080x2400 bermotif acak agar tidak mudah dikompres (mirip foto)
    final src = img.Image(width: 1080, height: 2400);
    var seed = 7;
    for (final p in src) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      p
        ..r = seed & 255
        ..g = (seed >> 8) & 255
        ..b = (seed >> 16) & 255;
    }
    final png = img.encodePng(src);
    expect(png.length, greaterThan(screenshotKeepBytes));
    final out = kompresScreenshot(png)!;
    final hasil = img.decodeJpg(out)!;
    expect(hasil.height, screenshotMaxSide);
    expect(hasil.width, 720);
    expect(out.length, lessThan(maxScreenshotBytes));
    expect(out.length, lessThan(png.length));
  });
}
