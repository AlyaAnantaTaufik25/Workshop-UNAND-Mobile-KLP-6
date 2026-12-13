import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import '../../../core/network/network_providers.dart';
import '../views/photo_editor.dart';

const maxProfilePhotoSourceBytes = 10 * 1024 * 1024;

const profilePhotoSide = 512;

final profilePhotoPickerProvider = Provider<Future<Uint8List?> Function()>((ref) {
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
    return file.readAsBytes();
  };
});

final profilePhotoDownloaderProvider = Provider<Future<Uint8List> Function(String url)>((ref) {
  return (url) async {
    try {
      final res = await ref.read(dioClientProvider).dio.get<List<int>>(url,
          options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(res.data ?? const []);
    } catch (_) {
      throw const FormatException('Foto lama tidak dapat dimuat. Silakan pilih foto baru.');
    }
  };
});

final profilePhotoEditorProvider = Provider<
    Future<String?> Function(BuildContext context, Uint8List bytes, {bool baru})>((ref) {
  return (context, bytes, {bool baru = true}) async {
    final source = await decodeProfilePhoto(bytes);
    if (!context.mounted) return null;
    final picker = ref.read(profilePhotoPickerProvider);
    final hasil = await Navigator.of(context, rootNavigator: true).push<HasilEditorFoto>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PhotoEditorScreen(
              image: source,
              baru: baru,
              pilihLain: () async {
                final b = await picker();
                return b == null ? null : decodeProfilePhoto(b);
              },
            )));
    if (hasil == null) return null;
    return cropProfilePhoto(hasil.image, hasil.posisi);
  };
});

@immutable
class PosisiFoto {
  const PosisiFoto({this.zoom = 1, this.x = 0, this.y = 0, this.putar = 0, this.cermin = false});
  final double zoom, x, y;
  final int putar;
  final bool cermin;

  static const zoomMin = 0.5, zoomMaks = 4.0;

  bool get awal => zoom == 1 && x == 0 && y == 0 && putar == 0 && !cermin;

  PosisiFoto copyWith({double? zoom, double? x, double? y, int? putar, bool? cermin}) => PosisiFoto(
      zoom: zoom ?? this.zoom,
      x: x ?? this.x,
      y: y ?? this.y,
      putar: putar ?? this.putar,
      cermin: cermin ?? this.cermin);

  @override
  bool operator ==(Object other) =>
      other is PosisiFoto &&
      other.zoom == zoom &&
      other.x == x &&
      other.y == y &&
      other.putar == putar &&
      other.cermin == cermin;
  @override
  int get hashCode => Object.hash(zoom, x, y, putar, cermin);
}

Size ukuranTerputar(ui.Image image, int putar) => putar % 180 == 0
    ? Size(image.width.toDouble(), image.height.toDouble())
    : Size(image.height.toDouble(), image.width.toDouble());

double skalaTampil(Size ukuran, double view, double zoom) =>
    view / math.min(ukuran.width, ukuran.height) * zoom;

PosisiFoto batasiGeser(ui.Image image, double view, PosisiFoto p) {
  final u = ukuranTerputar(image, p.putar);
  final s = skalaTampil(u, view, p.zoom);
  final bebas = view / 4;
  final mx = math.max(bebas, (u.width * s - view).abs() / 2);
  final my = math.max(bebas, (u.height * s - view).abs() / 2);
  return p.copyWith(x: p.x.clamp(-mx, mx), y: p.y.clamp(-my, my));
}

void lukisFoto(Canvas canvas, ui.Image image, PosisiFoto p, double view) {
  final s = skalaTampil(ukuranTerputar(image, p.putar), view, p.zoom);
  canvas
    ..save()
    ..translate(view / 2 + p.x, view / 2 + p.y)
    ..rotate(p.putar * math.pi / 180);
  if (p.cermin) canvas.scale(-1, 1);
  canvas
    ..scale(s)
    ..drawImage(image, Offset(-image.width / 2, -image.height / 2),
        Paint()..filterQuality = FilterQuality.high)
    ..restore();
}

const editorView = 260.0;

Future<ui.Image> decodeProfilePhoto(Uint8List bytes) async {
  if (bytes.isEmpty) throw const FormatException('Berkas foto kosong.');
  if (bytes.length > maxProfilePhotoSourceBytes) {
    throw const FormatException('Ukuran foto maksimal 10 MB.');
  }
  final ui.Image image;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    image = (await codec.getNextFrame()).image;
    codec.dispose();
  } catch (_) {
    throw const FormatException('Berkas bukan gambar yang valid.');
  }
  if (math.min(image.width, image.height) < 64) {
    image.dispose();
    throw const FormatException('Foto terlalu kecil (minimal 64×64 piksel).');
  }
  return image;
}

Future<String> cropProfilePhoto(ui.Image image, PosisiFoto posisi) async {
  const sisi = profilePhotoSide;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, 512, 512), Paint()..color = const Color(0xFFFFFFFF))
    ..scale(sisi / editorView);
  lukisFoto(canvas, image, posisi, editorView);
  final picture = recorder.endRecording();
  final out = await picture.toImage(sisi, sisi);
  picture.dispose();
  final rgba = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
  out.dispose();
  if (rgba == null) throw const FormatException('Foto gagal diproses.');
  final jpg = await compute(_encodeJpeg, rgba.buffer.asUint8List());
  return 'data:image/jpeg;base64,${base64Encode(jpg)}';
}

Uint8List _encodeJpeg(Uint8List rgba) => img.encodeJpg(
    img.Image.fromBytes(
        width: profilePhotoSide,
        height: profilePhotoSide,
        bytes: rgba.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba),
    quality: 88);

Future<String> prepareProfilePhoto(Uint8List bytes) async {
  final image = await decodeProfilePhoto(bytes);
  try {
    return await cropProfilePhoto(image, const PosisiFoto());
  } finally {
    image.dispose();
  }
}
