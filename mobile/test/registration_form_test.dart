import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/data/participant_models.dart';
import 'package:workshop_peserta/modules/registrations/views/registration_form_sheet.dart';

void main() {
  final form = [
    for (final q in [
      {
        'id': 'laptop',
        'label': 'Bawa laptop?',
        'tipe': 'ya-tidak',
        'wajib': true
      },
      {
        'id': 'level',
        'label': 'Tingkat',
        'tipe': 'pilihan',
        'wajib': true,
        'opsi': ['Pemula', 'Mahir']
      },
      {
        'id': 'topik',
        'label': 'Topik',
        'tipe': 'centang',
        'opsi': ['AI', 'Web']
      },
      {'id': 'umur', 'label': 'Umur', 'tipe': 'angka'},
      {
        'id': 'ktm',
        'label': 'KTM',
        'tipe': 'berkas',
        'wajib': true,
        'terima': ['pdf']
      },
    ])
      RegistrationQuestion.fromJson(q)
  ];

  test('parse definisi form dari backend', () {
    expect(form.map((q) => q.type),
        ['ya-tidak', 'pilihan', 'centang', 'angka', 'berkas']);
    expect(form[1].options, ['Pemula', 'Mahir']);
    expect(form[4].accept, ['pdf']);
    expect(form[0].required, isTrue);
    expect(form[2].required, isFalse);
  });

  test(
      'validasi: wajib, angka, jenis berkas; berkas tersimpan tidak perlu diunggah ulang',
      () {
    expect(validateAnswers(form, {}).keys,
        containsAll(['laptop', 'level', 'ktm']));
    final png =
        AnswerFile(name: 'ktm.png', bytes: Uint8List.fromList([1, 2, 3]));
    final errors = validateAnswers(form,
        {'laptop': 'ya', 'level': 'Mahir', 'umur': 'dua puluh', 'ktm': png});
    expect(errors['umur'], 'Harus berupa angka');
    expect(errors['ktm'], contains('PDF'));
    expect(
        validateAnswers(form, {'laptop': 'ya', 'level': 'Mahir'},
            savedFiles: {'ktm'}),
        isEmpty);
  });

  test('encode: berkas menjadi data URL, nilai kosong dibuang', () {
    final pdf = AnswerFile(
        name: 'ktm.pdf', bytes: Uint8List.fromList(utf8.encode('%PDF')));
    final out = encodeAnswers(form, {
      'laptop': 'ya',
      'level': 'Mahir',
      'topik': <String>[],
      'umur': ' ',
      'ktm': pdf
    });
    expect(out.keys, ['laptop', 'level', 'ktm']);
    expect((out['ktm'] as Map)['dataUrl'],
        startsWith('data:application/pdf;base64,'));
    expect((out['ktm'] as Map)['nama'], 'ktm.pdf');
  });

  test('nilai awal dari jawaban tersimpan', () {
    final values = initialValues(form, const [
      RegistrationAnswer('laptop', value: 'Ya'),
      RegistrationAnswer('topik', value: 'AI, Web'),
      RegistrationAnswer('ktm', fileName: 'ktm.pdf'),
    ]);
    expect(values['laptop'], 'ya');
    expect(values['topik'], ['AI', 'Web']);
    expect(values.containsKey('ktm'), isFalse);
  });
}
