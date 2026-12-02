import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Batas berkas sumber sebelum diperkecil
const maxProfilePhotoSourceBytes = 10 * 1024 * 1024;

/// Sisi foto profil hasil olahan (persegi), sama dengan versi web
const profilePhotoSide = 512;

/// Pilih foto dari perangkat → data URL PNG persegi 512 px (null bila batal).
/// Dibuat sebagai provider agar bisa diganti saat pengujian.
final profilePhotoPickerProvider = Provider<Future<String?> Function()>((ref) {
  return () async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'Foto (PNG/JPG/WebP)',
          extensions: ['png', 'jpg', 'jpeg', 'webp'],
          mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
          uniformTypeIdentifiers: ['public.png', 'public.jpeg', 'org.webmproject.webp']),
    ]);
    if (file == null) return null;
    if (await file.length() > maxProfilePhotoSourceBytes) {
      throw const FormatException('Ukuran foto maksimal 10 MB.');
    }
    return prepareProfilePhoto(await file.readAsBytes());
  };
});

/// Potong persegi di tengah & perkecil ke 512×512, lalu ubah ke data URL PNG.
Future<String> prepareProfilePhoto(Uint8List bytes) async {
  if (bytes.isEmpty) throw const FormatException('Berkas foto kosong.');
  final ui.Image source;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    source = (await codec.getNextFrame()).image;
    codec.dispose();
  } catch (_) {
    throw const FormatException('Berkas bukan gambar yang valid.');
  }
  try {
    final side = source.width < source.height ? source.width : source.height;
    if (side < 64) throw const FormatException('Foto terlalu kecil (minimal 64×64 piksel).');
    final src = Rect.fromLTWH((source.width - side) / 2, (source.height - side) / 2,
        side.toDouble(), side.toDouble());
    const dst = Rect.fromLTWH(0, 0, 512, 512);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder, dst)
      ..drawRect(dst, Paint()..color = const Color(0xFFFFFFFF))
      ..drawImageRect(source, src, dst, Paint()..filterQuality = FilterQuality.high);
    final picture = recorder.endRecording();
    final out = await picture.toImage(profilePhotoSide, profilePhotoSide);
    picture.dispose();
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    if (png == null) throw const FormatException('Foto gagal diproses.');
    return 'data:image/png;base64,${base64Encode(png.buffer.asUint8List())}';
  } finally {
    source.dispose();
  }
}
