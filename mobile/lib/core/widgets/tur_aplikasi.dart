import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/participant_store.dart';
import '../theme/app_theme.dart';
import '../theme/glass.dart';

/// Elemen yang disorot tur: 4 tab navigasi bawah + lonceng notifikasi beranda
final turKunciNav = List.generate(4, (i) => GlobalKey(debugLabel: 'tur-nav-$i'));
final turKunciLonceng = GlobalKey(debugLabel: 'tur-lonceng');

class LangkahTur {
  const LangkahTur(this.judul, this.isi, {this.target});
  final String judul, isi;

  /// null = kartu di tengah layar
  final GlobalKey? target;
}

/// Langkah tur peserta — selaras dengan tur pengenalan portal web (langkahTur.js)
List<LangkahTur> langkahTurPeserta(String? nama) {
  final depan = (nama ?? '').trim().split(' ').first;
  return [
    LangkahTur(
      'Selamat datang di SERTA${depan.isEmpty ? '' : ', $depan'}!',
      'Tur singkat ini menunjukkan bagian-bagian penting aplikasi. Hanya butuh kurang dari satu menit.',
    ),
    LangkahTur('Beranda',
        'Temukan seminar, workshop, dan pelatihan beserta rekomendasi untuk Anda. Buka detailnya lalu ketuk Daftar.',
        target: turKunciNav[0]),
    LangkahTur('Notifikasi',
        'Kabar penting muncul di sini: pendaftaran, jadwal berubah, presensi dibuka, hingga sertifikat terbit. Ketuk notifikasi untuk langsung ke halamannya.',
        target: turKunciLonceng),
    LangkahTur('Kegiatan Saya',
        'Kegiatan yang Anda ikuti. Isi presensi di sini saat acara: pindai QR panitia (offline) atau unggah bukti kehadiran (online).',
        target: turKunciNav[1]),
    LangkahTur('Sertifikat',
        'Sertifikat elektronik terbit di sini setelah kegiatan selesai. Unduh PDF-nya — setiap sertifikat punya QR untuk cek keaslian.',
        target: turKunciNav[2]),
    LangkahTur('Profil',
        'Perbarui foto dan kata sandi, atur bunyi notifikasi, dan laporkan data yang keliru ke Humas UNAND. Tur ini juga bisa diulang dari sini.',
        target: turKunciNav[3]),
    const LangkahTur('Siap digunakan!',
        'Pemberitahuan penting juga dikirim ke HP Anda walau aplikasi sedang ditutup. Selamat memakai SERTA.'),
  ];
}

/// Tur otomatis saat pertama kali masuk (dimatikan pada uji widget)
final turOtomatisProvider = Provider<bool>((ref) => true);

/// Langkah tur yang sedang tampil (null = tur tidak aktif)
class TurController extends StateNotifier<int?> {
  TurController([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage(),
        super(null);
  final FlutterSecureStorage _storage;
  final _dicek = <int>{};
  int? _userId;

  static String kunci(int userId) => 'serta_tur_v1_$userId';

  /// Mulai tur bila akun [userId] belum pernah menyelesaikannya di perangkat ini
  Future<void> cekOtomatis(int userId) async {
    if (!_dicek.add(userId)) return;
    _userId = userId;
    try {
      if (await _storage.read(key: kunci(userId)) != null) return;
    } catch (_) {
      return; // penyimpanan tidak tersedia: jangan ganggu pengguna
    }
    if (mounted && state == null) state = 0;
  }

  void mulai({int? userId}) {
    _userId = userId ?? _userId;
    state = 0;
  }

  void ke(int langkah) => state = langkah;

  /// Hentikan tanpa menandai selesai (mis. saat keluar akun)
  void batal() => state = null;

  Future<void> selesai() async {
    state = null;
    final id = _userId;
    if (id == null) return;
    try {
      await _storage.write(key: kunci(id), value: 'selesai');
    } catch (_) {}
  }
}

final turProvider =
    StateNotifierProvider<TurController, int?>((ref) => TurController());

/// Lapisan tur di atas seluruh shell: latar digelapkan dengan "lubang" sorotan
/// pada elemen target dan kartu penjelasan di dekatnya.
class TurAplikasi extends ConsumerStatefulWidget {
  const TurAplikasi({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<TurAplikasi> createState() => _TurAplikasiState();
}

class _TurAplikasiState extends ConsumerState<TurAplikasi> {
  final _stackKey = GlobalKey();
  Rect? _sorot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cekOtomatis());
  }

  void _cekOtomatis() {
    if (!mounted || !ref.read(turOtomatisProvider)) return;
    final id = ref.read(participantStoreProvider).profile?.id;
    if (id != null) ref.read(turProvider.notifier).cekOtomatis(id);
  }

  /// Posisi target relatif terhadap lapisan tur (null bila tidak terlihat)
  Rect? _ukur(GlobalKey? target) {
    final box = target?.currentContext?.findRenderObject();
    final root = _stackKey.currentContext?.findRenderObject();
    if (box is! RenderBox || root is! RenderBox || !box.attached || !box.hasSize) return null;
    final r = box.localToGlobal(Offset.zero, ancestor: root) & box.size;
    final layar = Offset.zero & root.size;
    if (r.isEmpty || !layar.overlaps(r)) return null;
    return r;
  }

  void _perbaruiSorot(GlobalKey? target) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final r = _ukur(target);
      if (r != _sorot) setState(() => _sorot = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(participantStoreProvider.select((s) => s.profile?.id), (_, id) {
      if (id == null) {
        ref.read(turProvider.notifier).batal();
      } else {
        _cekOtomatis();
      }
    });
    final langkah = ref.watch(turProvider);
    final nama = ref.watch(participantStoreProvider.select((s) => s.profile?.name));
    final daftar = langkahTurPeserta(nama);
    final aktif = langkah == null ? null : daftar[langkah.clamp(0, daftar.length - 1)];
    if (aktif != null) _perbaruiSorot(aktif.target);
    return Stack(key: _stackKey, children: [
      widget.child,
      if (aktif != null)
        Positioned.fill(
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) ref.read(turProvider.notifier).selesai();
            },
            child: _Lapisan(
              langkah: langkah!,
              jumlah: daftar.length,
              data: aktif,
              sorot: aktif.target == null ? null : _sorot,
            ),
          ),
        ),
    ]);
  }
}

class _Lapisan extends ConsumerWidget {
  const _Lapisan({required this.langkah, required this.jumlah, required this.data, this.sorot});
  final int langkah, jumlah;
  final LangkahTur data;
  final Rect? sorot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tur = ref.read(turProvider.notifier);
    final terakhir = langkah == jumlah - 1;
    return LayoutBuilder(builder: (context, c) {
      final lebarKartu = (c.maxWidth - 32).clamp(0.0, 360.0);
      final lubang = sorot?.inflate(6);
      // Kartu di atas target bila target berada di separuh bawah layar, selain itu di bawahnya
      double? atas, bawah;
      var kiri = (c.maxWidth - lebarKartu) / 2;
      if (lubang != null) {
        kiri = (lubang.center.dx - lebarKartu / 2).clamp(16.0, c.maxWidth - lebarKartu - 16);
        if (lubang.center.dy > c.maxHeight / 2) {
          bawah = c.maxHeight - lubang.top + 14;
        } else {
          atas = lubang.bottom + 14;
        }
      }
      final kartu = _Kartu(
        langkah: langkah,
        jumlah: jumlah,
        data: data,
        onTutup: tur.selesai,
        onKembali: langkah == 0 ? null : () => tur.ke(langkah - 1),
        onLanjut: terakhir ? tur.selesai : () => tur.ke(langkah + 1),
      );
      return Stack(children: [
        // Latar gelap menahan sentuhan agar aplikasi tidak tersentuh selama tur
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: lubang == null
                ? CustomPaint(painter: _LatarTur(null))
                : TweenAnimationBuilder<Rect?>(
                    tween: RectTween(begin: lubang, end: lubang),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    builder: (_, r, __) => CustomPaint(painter: _LatarTur(r)),
                  ),
          ),
        ),
        if (lubang == null)
          Center(child: SizedBox(width: lebarKartu, child: kartu))
        else
          Positioned(left: kiri, width: lebarKartu, top: atas, bottom: bawah, child: kartu),
      ]);
    });
  }
}

class _LatarTur extends CustomPainter {
  _LatarTur(this.lubang);
  final Rect? lubang;
  @override
  void paint(Canvas canvas, Size size) {
    final latar = Path()..addRect(Offset.zero & size);
    final gelap = Paint()..color = const Color(0xB3101A14);
    if (lubang == null) {
      canvas.drawPath(latar, gelap);
      return;
    }
    final rr = RRect.fromRectAndRadius(lubang!, const Radius.circular(18));
    canvas.drawPath(Path.combine(PathOperation.difference, latar, Path()..addRRect(rr)), gelap);
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xFFBFE6CC));
  }

  @override
  bool shouldRepaint(_LatarTur old) => old.lubang != lubang;
}

class _Kartu extends StatelessWidget {
  const _Kartu({
    required this.langkah,
    required this.jumlah,
    required this.data,
    required this.onTutup,
    required this.onLanjut,
    this.onKembali,
  });
  final int langkah, jumlah;
  final LangkahTur data;
  final VoidCallback onTutup, onLanjut;
  final VoidCallback? onKembali;

  @override
  Widget build(BuildContext context) {
    final terakhir = langkah == jumlah - 1;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'Tur aplikasi',
      child: Material(
        color: Colors.transparent,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Glass(
            key: ValueKey(langkah),
            strong: true,
            radius: 18,
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text('Langkah ${langkah + 1} dari $jumlah',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.green)),
                ),
                IconButton(
                  tooltip: 'Tutup tur',
                  visualDensity: VisualDensity.compact,
                  onPressed: onTutup,
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(data.judul,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.heading)),
                  const SizedBox(height: 6),
                  Text(data.isi,
                      style: const TextStyle(fontSize: 12.5, height: 1.55, color: AppColors.text)),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (var i = 0; i < jumlah; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 5),
                        width: i == langkah ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: i == langkah ? AppColors.primary : AppColors.secondaryBorder,
                            borderRadius: BorderRadius.circular(99)),
                      ),
                    const Spacer(),
                    TextButton(
                      onPressed: onKembali ?? onTutup,
                      child: Text(onKembali == null ? 'Lewati' : 'Kembali',
                          style: const TextStyle(fontSize: 12.5)),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 16)),
                      onPressed: onLanjut,
                      child: Text(terakhir ? 'Selesai' : 'Lanjut',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
