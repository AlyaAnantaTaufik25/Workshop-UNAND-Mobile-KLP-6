import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/data/participant_models.dart';
import 'package:workshop_peserta/modules/workshops/widgets/catalog_filter.dart';

Workshop _w(
        {String tema = 'Teknologi',
        String mode = 'offline',
        String mulai = '2026-12-10',
        String? selesai,
        int? kuota = 50,
        int remaining = 10}) =>
    Workshop.fromJson({
      'slug': 'w-$tema-$mode-$mulai-$kuota-$remaining',
      'nama': 'Kegiatan',
      'jenis': 'Workshop',
      'mode': mode,
      'tema': tema,
      'tanggalMulai': mulai,
      'tanggalSelesai': selesai ?? mulai,
      'kuota': kuota,
      'remaining': remaining,
      'status': 'publik',
      'registrationState': 'open',
    });

void main() {
  // Jumat, 4 Desember 2026
  final today = DateTime(2026, 12, 4);

  test('tanpa filter: semua kegiatan cocok', () {
    expect(CatalogFilter.none.isActive, isFalse);
    expect(CatalogFilter.none.matches(_w(), today), isTrue);
  });

  test('kategori (tema) & mode', () {
    const f = CatalogFilter(category: 'Teknologi', mode: WorkshopDelivery.online);
    expect(f.activeCount, 2);
    expect(f.matches(_w(mode: 'online'), today), isTrue);
    expect(f.matches(_w(mode: 'offline'), today), isFalse);
    expect(f.matches(_w(tema: 'Seni', mode: 'online'), today), isFalse);
    expect(f.summary, 'Teknologi · Online');
  });

  test('masih ada kuota: kuota penuh disembunyikan, tanpa batas tetap tampil', () {
    const f = CatalogFilter(seatsOnly: true);
    expect(f.matches(_w(remaining: 0), today), isFalse);
    expect(f.matches(_w(remaining: 3), today), isTrue);
    expect(f.matches(_w(kuota: null), today), isTrue);
    final batal = Workshop.fromJson({'slug': 'batal', 'nama': 'Batal', 'jenis': 'Workshop', 'mode': 'offline',
      'tanggalMulai': '2026-12-10', 'tanggalSelesai': '2026-12-10', 'kuota': 50, 'remaining': 40, 'status': 'dibatalkan'});
    expect(f.matches(batal, today), isFalse, reason: 'kegiatan dibatalkan tidak bisa didaftari');
  });

  test('tanggal: minggu ini, bulan ini, bulan depan (rentang beririsan)', () {
    const minggu = CatalogFilter(date: CatalogDate.thisWeek);
    expect(minggu.matches(_w(mulai: '2026-12-06'), today), isTrue, reason: 'Minggu');
    expect(minggu.matches(_w(mulai: '2026-12-07'), today), isFalse, reason: 'Senin depan');
    // Kegiatan 30 Nov – 1 Des beririsan dengan pekan 30 Nov – 6 Des
    expect(minggu.matches(_w(mulai: '2026-11-30', selesai: '2026-12-01'), today), isTrue);

    const bulan = CatalogFilter(date: CatalogDate.thisMonth);
    expect(bulan.matches(_w(mulai: '2026-12-31'), today), isTrue);
    expect(bulan.matches(_w(mulai: '2027-01-01'), today), isFalse);

    const depan = CatalogFilter(date: CatalogDate.nextMonth);
    expect(depan.matches(_w(mulai: '2027-01-15'), today), isTrue, reason: 'melewati pergantian tahun');
    expect(depan.matches(_w(mulai: '2026-12-15'), today), isFalse);
  });
}
