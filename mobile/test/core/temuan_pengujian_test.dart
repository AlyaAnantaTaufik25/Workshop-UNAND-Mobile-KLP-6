import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/data/participant_models.dart';
import 'package:workshop_peserta/routing/app_router.dart';

void main() {
  group('AUT-017: kembali ke halaman semula setelah sesi pulih', () {
    test('rute internal diterima', () {
      expect(safeReturnPath('/registrations'), '/registrations');
      expect(safeReturnPath('/workshops/data-science'), '/workshops/data-science');
    });
    test('alamat tidak aman atau halaman login ditolak', () {
      expect(safeReturnPath(null), isNull);
      expect(safeReturnPath('https://contoh.com'), isNull);
      expect(safeReturnPath('//contoh.com'), isNull);
      expect(safeReturnPath('/login'), isNull);
      expect(safeReturnPath('/login?from=/profile'), isNull);
    });
  });

  group('REG-021: tanggal tautan rapat (H-1) dari server', () {
    Map<String, dynamic> json(Map<String, dynamic> extra) => {
          'id': 1,
          'slug': 'bootcamp',
          'nama': 'Bootcamp',
          'mode': 'online',
          'tanggalMulai': '2026-12-10',
          'tanggalSelesai': '2026-12-10',
          ...extra,
        };

    test('sebelum H-1: tanpa tautan, keterangan menyebut tanggal tersedia', () {
      final w = Workshop.fromJson(
          json({'meetingUrl': null, 'meetingUrlTersediaMulai': '2026-12-09'}));
      expect(w.meetingUrl, isNull);
      expect(w.meetingAvailableFrom, DateTime(2026, 12, 9));
      expect(w.meetingNotice, contains('9 Desember 2026'));
    });

    test('tanpa tanggal dari server: keterangan umum H-1', () {
      final w = Workshop.fromJson(json({}));
      expect(w.meetingNotice, Workshop.onlineLinkNotice);
    });
  });
}
