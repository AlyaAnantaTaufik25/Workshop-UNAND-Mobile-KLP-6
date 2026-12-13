import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/data/participant_models.dart';
import 'package:workshop_peserta/modules/profile/providers/profile_photo_provider.dart';

Future<Uint8List> _png(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFF14532D));
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets('foto profil dipotong persegi & diperkecil ke 512×512', (tester) async {
    await tester.runAsync(() async {
      final dataUrl = await prepareProfilePhoto(await _png(900, 600));
      expect(dataUrl, startsWith('data:image/jpeg;base64,'));
      final bytes = base64Decode(dataUrl.split(',').last);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 512);
      expect(frame.image.height, 512);
    });
  });

  testWidgets('berkas bukan gambar atau terlalu kecil ditolak', (tester) async {
    await tester.runAsync(() async {
      await expectLater(prepareProfilePhoto(Uint8List.fromList(utf8.encode('bukan gambar'))),
          throwsA(isA<FormatException>()));
      await expectLater(prepareProfilePhoto(await _png(20, 20)), throwsA(isA<FormatException>()));
    });
  });

  test('URL foto profil dibaca dari respons server', () {
    final p = ParticipantProfile.fromJson({
      'nama': 'Aulia', 'email': 'a@b.c', 'fotoProfil': 'https://cdn.test/uploads/avatars/a.jpg'});
    expect(p.photoUrl, 'https://cdn.test/uploads/avatars/a.jpg');
    expect(p.withPasswordChanged().photoUrl, p.photoUrl);
    expect(ParticipantProfile.fromJson({'nama': 'A', 'email': 'x'}).photoUrl, isNull);
  });
}
