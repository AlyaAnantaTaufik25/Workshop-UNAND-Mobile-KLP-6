import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_call.dart';
import '../../core/network/network_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/motion.dart';
import '../../core/widgets/responsive.dart';
import '../../core/widgets/workshop_widgets.dart';

/// Kategori keluhan — sama dengan backend (keluhan.service.js) & web (LaporKeluhan.jsx)
const kategoriKeluhan = <(String, String)>[
  ('data-peserta', 'Data peserta keliru'),
  ('sertifikat', 'Sertifikat'),
  ('presensi', 'Presensi / kehadiran'),
  ('kegiatan', 'Kegiatan / pendaftaran'),
  ('akun', 'Akun & login'),
  ('lainnya', 'Lainnya'),
];

/// Batas panjang isian — sama dengan validasi backend
const judulMin = 5, judulMaks = 150, isiMin = 10, isiMaks = 2000;

class Keluhan {
  const Keluhan({
    required this.id,
    required this.kategoriLabel,
    required this.judul,
    required this.isi,
    required this.status,
    required this.statusLabel,
    this.tanggapan = '',
    this.dibuat,
    this.ditanggapiAt,
  });
  final int id;
  final String kategoriLabel, judul, isi, status, statusLabel, tanggapan;
  final DateTime? dibuat, ditanggapiAt;

  factory Keluhan.fromJson(Map<String, dynamic> json) {
    final status = jsonString(json['status'], 'baru');
    return Keluhan(
      id: jsonInt(json['id']) ?? 0,
      kategoriLabel: jsonString(json['kategoriLabel'], jsonString(json['kategori'])),
      judul: jsonString(json['judul']),
      isi: jsonString(json['isi']),
      status: status,
      statusLabel: jsonString(json['statusLabel'], switch (status) {
        'diproses' => 'Sedang diproses',
        'selesai' => 'Selesai',
        _ => 'Baru',
      }),
      tanggapan: jsonString(json['tanggapan']),
      dibuat: DateTime.tryParse(jsonString(json['dibuat']))?.toLocal(),
      ditanggapiAt: DateTime.tryParse(jsonString(json['ditanggapiAt']))?.toLocal(),
    );
  }
}

/// Service API keluhan pengguna ke Humas UNAND
class KeluhanApiService {
  KeluhanApiService(this._dio);
  final Dio _dio;

  /// GET /keluhan/saya — riwayat laporan milik pengguna
  Future<List<Keluhan>> saya() => apiCall(
        () => _dio.get(ApiEndpoints.keluhanSaya),
        (data) => jsonList(data).map((e) => Keluhan.fromJson(jsonMap(e))).toList(),
      );

  /// POST /keluhan — kirim laporan baru (maks. 5 per 24 jam, dibatasi server)
  Future<Keluhan> kirim(
          {required String kategori, required String judul, required String isi}) =>
      apiCall(
        () => _dio.post(ApiEndpoints.keluhan,
            data: {'kategori': kategori, 'judul': judul, 'isi': isi}),
        (data) => Keluhan.fromJson(jsonMap(data)),
      );
}

final keluhanApiProvider = Provider<KeluhanApiService>(
    (ref) => KeluhanApiService(ref.watch(dioClientProvider).dio));

const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
String _waktu(DateTime? t) => t == null
    ? ''
    : '${t.day} ${_bulan[t.month - 1]} ${t.year}, '
        '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

/// Lapor ke Humas UNAND: formulir keluhan + riwayat laporan & tanggapan Humas.
/// [fokusId] (dari notifikasi tanggapan) langsung membuka & menyorot laporan itu.
class KeluhanScreen extends ConsumerStatefulWidget {
  const KeluhanScreen({super.key, this.fokusId, this.kategoriAwal = 'data-peserta'});
  final int? fokusId;
  final String kategoriAwal;
  @override
  ConsumerState<KeluhanScreen> createState() => _KeluhanScreenState();
}

class _KeluhanScreenState extends ConsumerState<KeluhanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _judul = TextEditingController();
  final _isi = TextEditingController();
  late String _kategori = widget.kategoriAwal;
  late bool _tabRiwayat = widget.fokusId != null;
  bool _busy = false;
  List<Keluhan>? _riwayat;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _judul.addListener(_ubah);
    _isi.addListener(_ubah);
    _muat();
  }

  @override
  void dispose() {
    _judul.dispose();
    _isi.dispose();
    super.dispose();
  }

  void _ubah() => setState(() {});

  Future<void> _muat() async {
    try {
      final data = await ref.read(keluhanApiProvider).saya();
      if (mounted) setState(() { _riwayat = data; _galat = null; });
    } catch (e) {
      if (mounted) setState(() { _riwayat ??= const []; _galat = errorMessage(e); });
    }
  }

  bool get _siap =>
      _judul.text.trim().length >= judulMin && _isi.text.trim().length >= isiMin;

  Future<void> _kirim() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final baru = await ref.read(keluhanApiProvider).kirim(
          kategori: _kategori, judul: _judul.text.trim(), isi: _isi.text.trim());
      if (!mounted) return;
      setState(() {
        _riwayat = [baru, ...?_riwayat];
        _judul.clear();
        _isi.clear();
        _kategori = widget.kategoriAwal;
        _tabRiwayat = true;
      });
      showMessage(context,
          'Laporan terkirim. Humas UNAND akan menindaklanjuti dan Anda mendapat notifikasi.');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jumlah = _riwayat?.length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const PageTitle('Lapor ke Humas')),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padTengah(context, const EdgeInsets.fromLTRB(18, 14, 18, 30)),
          children: [
            const InfoNote(
                'Sampaikan data yang keliru atau kendala lain. Humas UNAND akan menindaklanjuti dan membalas melalui notifikasi.',
                icon: Icons.support_agent_outlined),
            const SizedBox(height: 14),
            _Tab(
              kiri: 'Buat laporan',
              kanan: jumlah > 0 ? 'Laporan saya ($jumlah)' : 'Laporan saya',
              kananAktif: _tabRiwayat,
              onPilih: (kanan) => setState(() => _tabRiwayat = kanan),
            ),
            const SizedBox(height: 14),
            if (_tabRiwayat) ..._daftar() else _formulir(),
          ],
        ),
      ),
    );
  }

  Widget _formulir() => SurfaceCard(
        child: Form(
          key: _formKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Kategori',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 7),
            DropdownButtonFormField<String>(
              initialValue: _kategori,
              isExpanded: true,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.label_outline, size: 18)),
              style: const TextStyle(fontSize: 13, color: AppColors.text),
              items: [
                for (final (value, label) in kategoriKeluhan)
                  DropdownMenuItem(value: value, child: Text(label)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _kategori = v ?? _kategori),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Judul',
              controller: _judul,
              hint: 'Contoh: Nama saya salah ketik',
              icon: Icons.title_rounded,
              enabled: !_busy,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.length < judulMin) return 'Judul minimal $judulMin karakter.';
                if (t.length > judulMaks) return 'Judul maksimal $judulMaks karakter.';
                return null;
              },
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Jelaskan keluhan Anda',
              controller: _isi,
              hint: "Tuliskan data yang benar atau kronologi kendalanya, mis. 'Nama seharusnya Nadia Amelia Putri.'",
              maxLines: 5,
              enabled: !_busy,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.length < isiMin) return 'Jelaskan keluhan minimal $isiMin karakter.';
                if (t.length > isiMaks) return 'Isi keluhan maksimal $isiMaks karakter.';
                return null;
              },
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${_isi.text.length}/$isiMaks'
                '${_isi.text.trim().isNotEmpty && _isi.text.trim().length < isiMin ? ' · minimal $isiMin karakter' : ''}',
                style: TextStyle(
                    fontSize: 11,
                    color: _isi.text.length > isiMaks ? AppColors.red : AppColors.muted),
              ),
            ),
            const SizedBox(height: 14),
            AppButton(_busy ? 'Mengirim…' : 'Kirim Laporan',
                icon: Icons.send_rounded, onPressed: _siap && !_busy ? _kirim : null),
          ]),
        ),
      );

  List<Widget> _daftar() {
    final riwayat = _riwayat;
    if (riwayat == null) return const [GlassSkeleton(count: 2, withImage: false)];
    return [
      if (_galat != null) ...[InfoNote(_galat!, warning: true), const SizedBox(height: 12)],
      if (riwayat.isEmpty)
        AppEmptyState(
          icon: Icons.inbox_outlined,
          title: 'Belum ada laporan',
          message: 'Laporan yang Anda kirim ke Humas UNAND beserta tanggapannya akan muncul di sini.',
          action: AppButton('Buat laporan',
              icon: Icons.edit_note_rounded,
              onPressed: () => setState(() => _tabRiwayat = false)),
        )
      else
        for (final (i, k) in riwayat.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FadeSlideIn(index: i, child: _KartuKeluhan(k, fokus: k.id == widget.fokusId)),
          ),
    ];
  }
}

/// Saklar dua tab berbentuk pil
class _Tab extends StatelessWidget {
  const _Tab({required this.kiri, required this.kanan, required this.kananAktif, required this.onPilih});
  final String kiri, kanan;
  final bool kananAktif;
  final ValueChanged<bool> onPilih;
  @override
  Widget build(BuildContext context) {
    Widget tombol(String label, bool aktif, bool kanan) => Expanded(
          child: Semantics(
            selected: aktif,
            button: true,
            child: Material(
              color: aktif ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onPilih(kanan),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: aktif ? Colors.white : AppColors.muted)),
                ),
              ),
            ),
          ),
        );
    return Glass(
      radius: 13,
      padding: const EdgeInsets.all(4),
      child: Row(children: [tombol(kiri, !kananAktif, false), tombol(kanan, kananAktif, true)]),
    );
  }
}

class _KartuKeluhan extends StatelessWidget {
  const _KartuKeluhan(this.k, {this.fokus = false});
  final Keluhan k;
  final bool fokus;
  @override
  Widget build(BuildContext context) {
    final (tone, ikon) = switch (k.status) {
      'selesai' => (BadgeTone.green, Icons.check_circle_outline),
      'diproses' => (BadgeTone.amber, Icons.autorenew_rounded),
      _ => (BadgeTone.blue, Icons.schedule_rounded),
    };
    final kartu = SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ikon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
              child: Text(k.judul,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.heading))),
          const SizedBox(width: 8),
          StatusBadge(k.statusLabel, tone: tone),
        ]),
        const SizedBox(height: 4),
        Text([k.kategoriLabel, _waktu(k.dibuat)].where((s) => s.isNotEmpty).join(' · '),
            style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        const SizedBox(height: 10),
        Text(k.isi, style: const TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.text)),
        if (k.tanggapan.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: AppColors.paleGreen,
                border: const Border(left: BorderSide(color: AppColors.green, width: 3)),
                borderRadius: BorderRadius.circular(8)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  'Tanggapan Humas${k.ditanggapiAt != null ? ' · ${_waktu(k.ditanggapiAt)}' : ''}',
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.statusGreen)),
              const SizedBox(height: 4),
              Text(k.tanggapan,
                  style: const TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.text)),
            ]),
          ),
        ],
      ]),
    );
    if (!fokus) return kartu;
    return DecoratedBox(
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(GlassStyle.radius + 2),
          border: Border.all(color: AppColors.green, width: 2)),
      child: Padding(padding: const EdgeInsets.all(2), child: kartu),
    );
  }
}
