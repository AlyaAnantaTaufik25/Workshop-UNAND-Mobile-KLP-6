import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/glass.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../../core/theme/motion.dart';
import '../../../core/storage/offline_cache.dart';
import '../../../core/widgets/konfeti.dart';
import '../widgets/certificate_pdf_preview.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

class CertificateListScreen extends ConsumerStatefulWidget {
  const CertificateListScreen({super.key});
  @override
  ConsumerState<CertificateListScreen> createState() =>
      _CertificateListScreenState();
}

/// Daftar sertifikat bergaya "laci arsip": penanda tahun di atas laci,
/// tiap sertifikat berupa map berkas dengan lembar sertifikat yang menyembul.
class _CertificateListScreenState extends ConsumerState<CertificateListScreen> {
  final _cari = TextEditingController();
  String _kata = '';
  String? _penerbit;
  String? _tahun;
  bool _terlama = false;
  String? _mengunduh;

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  static String? _tahunDari(Certificate c, Workshop? w) {
    final m = RegExp(r'(\d{4})').allMatches(c.issued);
    if (m.isNotEmpty) return m.last.group(1);
    return w?.startDate?.year.toString();
  }

  Future<void> _unduh(Certificate c) async {
    setState(() => _mengunduh = c.code);
    try {
      await ref.read(participantStoreProvider.notifier).downloadCertificate(c);
      if (mounted) showMessage(context, 'Sertifikat berhasil diunduh.');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _mengunduh = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(participantStoreProvider);
    final store = ref.read(participantStoreProvider.notifier);
    final available = state.certificates;
    // Kegiatan yang diikuti namun sertifikatnya belum terbit
    final waiting = state.registrations.values
        .where((r) =>
            !r.isWaiting &&
            r.workshop.phase != WorkshopPhase.upcoming &&
            !r.workshop.cancelled &&
            state.certificateFor(r.workshopId) == null)
        .toList();

    final penerbitList = {for (final c in available) c.issuer}.toList()..sort();
    final tahunList = {
      for (final c in available) _tahunDari(c, state.workshopById(c.workshopId))
    }.whereType<String>().toList()
      ..sort((a, b) => b.compareTo(a));
    final kata = _kata.trim().toLowerCase();
    final tampil = available.where((c) {
      final w = state.workshopById(c.workshopId);
      final judul = (w?.title ?? c.number).toLowerCase();
      return (kata.isEmpty ||
              judul.contains(kata) ||
              c.number.toLowerCase().contains(kata) ||
              c.issuer.toLowerCase().contains(kata)) &&
          (_penerbit == null || c.issuer == _penerbit) &&
          (_tahun == null || _tahunDari(c, w) == _tahun);
    }).toList()
      ..sort((a, b) {
        final da = state.workshopById(a.workshopId)?.startDate ?? DateTime(0);
        final db = state.workshopById(b.workshopId)?.startDate ?? DateTime(0);
        return _terlama ? da.compareTo(db) : db.compareTo(da);
      });

    return RayakanSekali(
        namespace: 'sertifikat',
        kunci: [for (final c in available) c.code],
        aktif: state.loaded,
        child: Scaffold(
            appBar: AppBar(title: const PageTitle('Sertifikat Anda'), actions: [
              IconButton(
                  tooltip: 'Verifikasi sertifikat',
                  onPressed: () => context.push('/certificates/verify'),
                  icon: const Icon(Icons.verified_outlined))
            ]),
            body: RefreshIndicator(
                onRefresh: store.refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: padTengah(context, const EdgeInsets.fromLTRB(20, 12, 20, 28), maks: lebarDaftar),
                    children: [
                      if (state.error != null)
                        LoadErrorBanner(state.error!, onRetry: store.refresh),
                      // ── Pencarian & penyaring ──
                      TextField(
                          controller: _cari,
                          onChanged: (v) => setState(() => _kata = v),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                              hintText: 'Cari judul kegiatan atau nomor...',
                              prefixIcon: const Icon(Icons.search, size: 20),
                              suffixIcon: _kata.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Hapus pencarian',
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () => setState(() {
                                            _cari.clear();
                                            _kata = '';
                                          })))),
                      const SizedBox(height: 10),
                      SizedBox(
                          height: 36,
                          child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _Pil(
                                    label: _terlama ? 'Terlama' : 'Terbaru',
                                    ikon: Icons.swap_vert_rounded,
                                    aktif: false,
                                    onTap: () =>
                                        setState(() => _terlama = !_terlama)),
                                const SizedBox(width: 8),
                                _Pil(
                                    label: 'Semua penerbit',
                                    aktif: _penerbit == null,
                                    onTap: () =>
                                        setState(() => _penerbit = null)),
                                for (final p in penerbitList) ...[
                                  const SizedBox(width: 8),
                                  _Pil(
                                      label: p,
                                      ikon: p == 'UNAND'
                                          ? Icons.account_balance_outlined
                                          : Icons.apartment_rounded,
                                      aktif: _penerbit == p,
                                      onTap: () => setState(() => _penerbit =
                                          _penerbit == p ? null : p)),
                                ],
                              ])),
                      const SizedBox(height: 18),
                      if (state.loading && !state.loaded)
                        const GlassSkeleton(count: 2, withImage: false)
                      else
                        _Laci(
                            tahunList: tahunList,
                            tahun: _tahun,
                            jumlah: tampil.length,
                            onTahun: (t) => setState(() => _tahun = t),
                            child: tampil.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 26, horizontal: 12),
                                    child: Column(children: [
                                      const Icon(Icons.folder_off_outlined,
                                          size: 34, color: AppColors.muted),
                                      const SizedBox(height: 8),
                                      Text(
                                          available.isEmpty
                                              ? 'Laci masih kosong. Sertifikat akan tersimpan di sini setelah terbit.'
                                              : 'Tidak ada berkas yang cocok.',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.muted)),
                                    ]))
                                : Column(children: [
                                    for (final (i, c) in tampil.indexed)
                                      FadeSlideIn(
                                          index: i,
                                          child: _MapBerkas(
                                              certificate: c,
                                              workshop: state
                                                  .workshopById(c.workshopId),
                                              mengunduh: _mengunduh == c.code,
                                              onLihat: () => context.push(
                                                  '/certificates/${c.workshopId}'),
                                              onUnduh: _mengunduh == null
                                                  ? () => _unduh(c)
                                                  : null)),
                                  ])),
                      if (waiting.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        SectionHeading('Sedang diproses',
                            caption: '${waiting.length}'),
                        const Text(
                            'Sertifikat terbit setelah kehadiran Anda sah dan penandatanganan selesai.',
                            style: TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                        const SizedBox(height: 12),
                        GridResponsif(jarak: 10, children: [
                          for (final r in waiting)
                            _MapProses(
                                workshop: r.workshop,
                                onTap: () => context
                                    .push('/certificates/${r.workshopId}')),
                        ]),
                      ],
                    ]))));
  }
}

/// Pil penyaring kecil
class _Pil extends StatelessWidget {
  const _Pil(
      {required this.label,
      required this.aktif,
      required this.onTap,
      this.ikon});
  final String label;
  final bool aktif;
  final VoidCallback onTap;
  final IconData? ikon;
  @override
  Widget build(BuildContext context) => Material(
      color: aktif ? AppColors.primary : Colors.white,
      shape: StadiumBorder(
          side:
              BorderSide(color: aktif ? AppColors.primary : AppColors.border)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (ikon != null) ...[
                  Icon(ikon,
                      size: 15, color: aktif ? Colors.white : AppColors.muted),
                  const SizedBox(width: 5),
                ],
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: aktif ? Colors.white : AppColors.text)),
              ]))));
}

/// Laci arsip: penanda tahun di bagian atas, isi map berkas di dalamnya
class _Laci extends StatelessWidget {
  const _Laci(
      {required this.tahunList,
      required this.tahun,
      required this.jumlah,
      required this.onTahun,
      required this.child});
  final List<String> tahunList;
  final String? tahun;
  final int jumlah;
  final ValueChanged<String?> onTahun;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final penanda = <(String?, String)>[
      (null, 'Semua'),
      for (final t in tahunList) (t, t),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (t, label) in penanda)
              Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: GestureDetector(
                      onTap: () => onTahun(t),
                      child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: EdgeInsets.fromLTRB(
                              14, tahun == t ? 9 : 7, 14, tahun == t ? 9 : 7),
                          decoration: BoxDecoration(
                              color: tahun == t
                                  ? const Color(0xFF1E5A38)
                                  : const Color(0xFFD9E6DD),
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(10))),
                          child: Text(label,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: tahun == t
                                      ? Colors.white
                                      : const Color(0xFF3F5A49)))))),
          ])),
      Container(
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1E5A38), Color(0xFF164A2D)]),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x2A10291B),
                    blurRadius: 18,
                    offset: Offset(0, 8))
              ]),
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Row(children: [
                  const Icon(Icons.inventory_2_outlined,
                      size: 16, color: Color(0xFFCDE8D6)),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(
                          tahun == null
                              ? 'Semua berkas'
                              : 'Berkas tahun $tahun',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE6F4EA)))),
                  Text('$jumlah berkas',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFFB7D4C1))),
                ])),
            // Bagian dalam laci
            Container(
                decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F2),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: const Color(0xFF0F3B23), width: 1)),
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
                child: child),
          ])),
    ]);
  }
}

/// Map berkas: tab penerbit, lembar sertifikat menyembul, sampul depan berisi info & aksi
class _MapBerkas extends StatelessWidget {
  const _MapBerkas(
      {required this.certificate,
      required this.workshop,
      required this.mengunduh,
      required this.onLihat,
      required this.onUnduh});
  final Certificate certificate;
  final Workshop? workshop;
  final bool mengunduh;
  final VoidCallback onLihat;
  final VoidCallback? onUnduh;

  @override
  Widget build(BuildContext context) {
    final c = certificate;
    final unand = c.issuer == 'UNAND';
    final warnaTab = unand ? const Color(0xFFE3F0E7) : const Color(0xFFE6EEF9);
    final warnaTeksTab = unand ? AppColors.primary : const Color(0xFF1D4ED8);
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Tab map (penerbit)
          Container(
              margin: const EdgeInsets.only(left: 12, right: 40),
              padding: const EdgeInsets.fromLTRB(11, 5, 12, 6),
              decoration: BoxDecoration(
                  color: warnaTab,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(9))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(
                    unand
                        ? Icons.account_balance_outlined
                        : Icons.apartment_rounded,
                    size: 12,
                    color: warnaTeksTab),
                const SizedBox(width: 5),
                Flexible(
                    child: Text(unand ? 'Universitas Andalas' : c.issuer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: warnaTeksTab))),
              ])),
          Stack(clipBehavior: Clip.none, children: [
            // Lembar sertifikat yang menyembul dari map
            Positioned(
                left: 18,
                right: 18,
                top: -4,
                height: 40,
                child: Container(
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFCFE0D5)),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x1410291B),
                              blurRadius: 6,
                              offset: Offset(0, 2))
                        ]),
                    padding: const EdgeInsets.all(3),
                    child: Container(
                        decoration: BoxDecoration(
                            border: Border.all(
                                color: AppColors.primary.withAlpha(90))),
                        alignment: Alignment.topCenter,
                        padding: const EdgeInsets.only(top: 3),
                        child: const Text('SERTIFIKAT',
                            style: TextStyle(
                                fontSize: 7,
                                letterSpacing: 2,
                                fontFamily: 'serif',
                                color: AppColors.primary))))),
            // Sampul depan
            Container(
                margin: const EdgeInsets.only(top: 14),
                decoration: BoxDecoration(
                    color: warnaTab,
                    borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                        bottomRight: Radius.circular(12),
                        topLeft: Radius.circular(4)),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x1A10291B),
                          blurRadius: 10,
                          offset: Offset(0, 4))
                    ]),
                child: Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                    decoration: BoxDecoration(
                        color: Colors.white.withAlpha(235),
                        borderRadius: BorderRadius.circular(11)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(spacing: 6, runSpacing: 5, children: [
                            if (c.kind.isNotEmpty)
                              StatusBadge(c.kind, tone: BadgeTone.gray),
                            const StatusBadge('Terbit'),
                          ]),
                          const SizedBox(height: 7),
                          Text(workshop?.title ?? c.number,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.heading)),
                          const SizedBox(height: 6),
                          Row(children: [
                            const Icon(Icons.event_outlined,
                                size: 13, color: AppColors.muted),
                            const SizedBox(width: 4),
                            Expanded(
                                child: Text(
                                    workshop?.shortDate ?? 'Terbit ${c.issued}',
                                    style: const TextStyle(
                                        fontSize: 11, color: AppColors.muted))),
                          ]),
                          const SizedBox(height: 3),
                          Row(children: [
                            const Icon(Icons.tag_rounded,
                                size: 13, color: AppColors.muted),
                            const SizedBox(width: 4),
                            Expanded(
                                child: Text(c.number,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                        color: AppColors.muted))),
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(
                                child: AppButton('Lihat',
                                    secondary: true,
                                    compact: true,
                                    icon: Icons.visibility_outlined,
                                    onPressed: onLihat)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: AppButton(
                                    mengunduh ? 'Mengunduh...' : 'Unduh',
                                    compact: true,
                                    icon: Icons.download_outlined,
                                    onPressed: onUnduh)),
                          ]),
                        ]))),
          ]),
        ]));
  }
}

/// Map yang belum berisi sertifikat (masih diproses)
class _MapProses extends StatelessWidget {
  const _MapProses({required this.workshop, required this.onTap});
  final Workshop workshop;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SurfaceCard(
      padding: const EdgeInsets.all(13),
      child: InkWell(
          onTap: onTap,
          child: Row(children: [
            Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: AppColors.amberBg,
                    borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.hourglass_top_rounded,
                    size: 19, color: AppColors.amber)),
            const SizedBox(width: 11),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(workshop.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: AppColors.heading)),
                  const SizedBox(height: 3),
                  Text('${workshop.shortDate} · Menunggu penerbitan',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.amber)),
                ])),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ])));
}

class CertificateDetailScreen extends ConsumerStatefulWidget {
  const CertificateDetailScreen({super.key, required this.workshopId});
  final String workshopId;
  @override
  ConsumerState<CertificateDetailScreen> createState() =>
      _CertificateDetailScreenState();
}

class _CertificateDetailScreenState
    extends ConsumerState<CertificateDetailScreen> {
  bool _downloading = false;

  Future<void> _download(Certificate certificate) async {
    setState(() => _downloading = true);
    try {
      await ref
          .read(participantStoreProvider.notifier)
          .downloadCertificate(certificate);
      if (mounted) showMessage(context, 'Sertifikat berhasil diunduh.');
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(participantStoreProvider);
    final w = state.workshopById(widget.workshopId);
    final certificate = state.certificateFor(widget.workshopId);
    final registration = state.registrationFor(widget.workshopId);
    final available = certificate != null;
    if (w == null && certificate == null) {
      return Scaffold(
          appBar: AppBar(title: const Text('Detail Sertifikat')),
          body: state.loading
              ? const Center(child: CircularProgressIndicator())
              : const AppEmptyState(
                  icon: Icons.workspace_premium_outlined,
                  title: 'Sertifikat tidak ditemukan',
                  message: 'Silakan kembali ke daftar sertifikat.'));
    }
    final title = w?.title ?? certificate!.number;
    final recipient =
        certificate?.recipient ?? state.profile?.name ?? 'Peserta';
    final issuer = certificate?.issuer ?? 'UNAND';
    // Gambar sertifikat sederhana: dipakai saat sertifikat belum terbit atau PDF resmi tidak dapat dimuat
    final Widget tiruan = Container(
        width: double.infinity,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.primary, width: 2.5)),
        child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary, width: 1.2)),
            child: Column(children: [
              const UnandLogo(size: 48),
              const SizedBox(height: 6),
              Text(
                  issuer == 'UNAND'
                      ? 'UNIVERSITAS ANDALAS'
                      : issuer.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 8,
                      letterSpacing: 1.8,
                      color: AppColors.primary)),
              const SizedBox(height: 5),
              const Text('SERTIFIKAT',
                  style: TextStyle(
                      fontSize: 25,
                      letterSpacing: 2,
                      fontFamily: 'serif',
                      color: AppColors.primary)),
              const SizedBox(height: 12),
              const Text('Diberikan kepada',
                  style: TextStyle(fontSize: 8, color: AppColors.muted)),
              const SizedBox(height: 4),
              Text(
                  certificate != null && certificate.degree.isNotEmpty
                      ? '$recipient, ${certificate.degree}'
                      : recipient,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 19,
                      fontFamily: 'serif',
                      color: AppColors.primary)),
              const SizedBox(height: 8),
              const Text('Atas partisipasinya sebagai peserta dalam kegiatan',
                  style: TextStyle(fontSize: 8, color: AppColors.muted),
                  textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(title,
                  style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center),
              const SizedBox(height: 22),
              Text(
                  certificate != null
                      ? 'No. ${certificate.number}'
                      : 'BELUM DITERBITKAN',
                  style: const TextStyle(
                      fontSize: 8, letterSpacing: 1, color: AppColors.muted)),
            ])));
    return Scaffold(
        appBar: AppBar(title: const Text('Detail Sertifikat')),
        body: SingleChildScrollView(
            padding: padTengah(context, const EdgeInsets.all(20)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              StatusBadge(available ? 'Tersedia' : 'Belum Tersedia',
                  tone: available ? BadgeTone.green : BadgeTone.amber),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      letterSpacing: -.5)),
              const SizedBox(height: 6),
              Text(w?.shortDate ?? 'Terbit ${certificate?.issued ?? '-'}',
                  style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              const SizedBox(height: 20),
              Stack(children: [
                if (certificate != null && !kIsWeb)
                  CertificatePdfPreview(
                      cacheKey: certificate.code,
                      load: () => ref
                          .read(participantStoreProvider.notifier)
                          .certificatePdfBytes(certificate),
                      fallback: tiruan)
                else
                  tiruan,
                if (!available)
                  Positioned.fill(
                      child: Container(
                          color: const Color(0xEEF8FAFC),
                          child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.lock_outline,
                                    color: AppColors.muted, size: 28),
                                SizedBox(height: 8),
                                Text('Sertifikat belum tersedia',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.muted,
                                        fontWeight: FontWeight.w700))
                              ]))),
              ]),
              const SizedBox(height: 18),
              InfoNote(
                  available
                      ? 'Dokumen resmi berformat PDF dilengkapi QR verifikasi keaslian.'
                      : registration == null
                          ? 'Anda tidak terdaftar pada kegiatan ini.'
                          : 'Sertifikat terbit setelah kehadiran Anda sah dan penandatanganan selesai.',
                  icon: Icons.verified_outlined),
              if (certificate != null)
                ValueListenableBuilder<Set<String>>(
                    valueListenable: OfflineCache.pdfTersimpan,
                    builder: (_, tersimpan, __) =>
                        tersimpan.contains(certificate.code)
                            ? const Padding(
                                padding: EdgeInsets.only(top: 10),
                                child: Row(children: [
                                  Icon(Icons.offline_pin_rounded,
                                      size: 16, color: AppColors.green),
                                  SizedBox(width: 6),
                                  Expanded(
                                      child: Text(
                                          'Tersimpan di perangkat — tetap bisa dibuka tanpa internet',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.muted))),
                                ]))
                            : const SizedBox.shrink()),
              const SizedBox(height: 12),
              AppButton(_downloading ? 'Mengunduh...' : 'Unduh Sertifikat PDF',
                  icon: Icons.download_outlined,
                  onPressed: certificate == null || _downloading
                      ? null
                      : () => _download(certificate)),
            ])));
  }
}
