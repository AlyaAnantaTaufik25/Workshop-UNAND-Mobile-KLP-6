
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../../core/data/participant_models.dart';

/// Batas yang dikirim ke server (attendance.service.js: MAX_UPLOAD 2 MB)
const maxScreenshotBytes = 2 * 1024 * 1024;

/// Batas berkas asli yang boleh dipilih; akan diperkecil sebelum diunggah
const maxScreenshotSourceBytes = 15 * 1024 * 1024;

/// Sisi terpanjang hasil kompresi (teks screenshot tetap terbaca)
const screenshotMaxSide = 1600;

/// Berkas asli yang sudah kecil dikirim apa adanya (tidak dikompres ulang)
const screenshotKeepBytes = 400 * 1024;

final screenshotPickerProvider =
    Provider<Future<ScreenshotEvidence?> Function()>((ref) {
  return () async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Screenshot (PNG/JPG)',
          extensions: ['png', 'jpg', 'jpeg'],
          mimeTypes: ['image/png', 'image/jpeg'],
          uniformTypeIdentifiers: ['public.png', 'public.jpeg']),
    ]);
    return file == null ? null : readScreenshot(file);
  };
});

Future<ScreenshotEvidence> readScreenshot(XFile file) async {
  final extension = file.name.split('.').last.toLowerCase();
  if (!['png', 'jpg', 'jpeg'].contains(extension)) {
    throw const FormatException('Pilih screenshot berformat PNG atau JPG.');
  }
  if (await file.length() > maxScreenshotSourceBytes) {
    throw const FormatException('Ukuran gambar maksimal 15 MB.');
  }
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) {
    throw const FormatException('Berkas screenshot kosong.');
  }
  final png = bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0d &&
      bytes[5] == 0x0a &&
      bytes[6] == 0x1a &&
      bytes[7] == 0x0a;
  final jpeg = bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;
  if ((extension == 'png' && !png) || (extension != 'png' && !jpeg)) {
    throw const FormatException('Isi file harus berupa gambar PNG atau JPG.');
  }
  final Uint8List? hasil;
  try {
    hasil = await compute(kompresScreenshot, bytes);
  } catch (_) {
    throw const FormatException(
        'Gambar tidak dapat dibaca. Pilih screenshot lain.');
  }
  if (hasil == null) return ScreenshotEvidence(name: file.name, bytes: bytes);
  if (hasil.length > maxScreenshotBytes) {
    throw const FormatException(
        'Gambar terlalu besar walau sudah diperkecil. Pilih screenshot lain.');
  }
  final dot = file.name.lastIndexOf('.');
  final base = dot > 0 ? file.name.substring(0, dot) : file.name;
  return ScreenshotEvidence(name: '$base.jpg', bytes: hasil);
}

/// Perkecil gambar: sisi terpanjang <= [screenshotMaxSide], simpan sebagai JPEG.
/// Mengembalikan null bila berkas asli sudah cukup kecil (dikirim apa adanya).
/// Berjalan di isolate terpisah (lewat `compute`) agar UI tidak tersendat.
Uint8List? kompresScreenshot(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null || decoded.width < 1 || decoded.height < 1) {
    throw const FormatException('Gambar tidak valid');
  }
  final sisi = decoded.width > decoded.height ? decoded.width : decoded.height;
  if (bytes.length <= screenshotKeepBytes && sisi <= screenshotMaxSide) {
    return null;
  }
  var gambar = decoded;
  if (sisi > screenshotMaxSide) {
    gambar = decoded.width >= decoded.height
        ? img.copyResize(decoded,
            width: screenshotMaxSide, interpolation: img.Interpolation.average)
        : img.copyResize(decoded,
            height: screenshotMaxSide, interpolation: img.Interpolation.average);
  }
  // Latar putih untuk PNG transparan (JPEG tidak punya kanal alfa)
  if (gambar.hasAlpha) {
    final latar = img.Image(width: gambar.width, height: gambar.height)
      ..clear(img.ColorRgb8(255, 255, 255));
    gambar = img.compositeImage(latar, gambar);
  }
  var out = img.encodeJpg(gambar, quality: 80);
  if (out.length > maxScreenshotBytes) out = img.encodeJpg(gambar, quality: 60);
  return out;
}
