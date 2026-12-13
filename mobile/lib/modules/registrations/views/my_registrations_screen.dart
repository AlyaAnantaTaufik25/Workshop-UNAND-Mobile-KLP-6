import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../reviews/review_feature.dart';
import '../../../core/theme/glass.dart';
import '../../../core/utils/id_date.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../../core/theme/motion.dart';
import '../../../core/widgets/filter_kartu.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

/// Kategori status di halaman Kegiatan Saya (selaras dengan web)
enum _Kategori { terdaftar, selesai, batal }

_Kategori _kategori(Registration r) {
  if (r.status == RegistrationStatus.cancelled || r.workshop.cancelled) {
    return _Kategori.batal;
  }
  if (r.status == RegistrationStatus.completed ||
      r.workshop.phase == WorkshopPhase.finished) {
    return _Kategori.selesai;
  }
  return _Kategori.terdaftar;
}

bool _perluTindakan(Registration r) =>
    _kategori(r) != _Kategori.batal && (r.canCheckIn || r.formIncomplete);

class MyRegistrationsScreen extends ConsumerStatefulWidget {
  const MyRegistrationsScreen({super.key});
  @override
  ConsumerState<MyRegistrationsScreen> createState() =>
      _MyRegistrationsScreenState();
}

class _MyRegistrationsScreenState extends ConsumerState<MyRegistrationsScreen> {
  _Kategori? _filter;
  WorkshopDelivery? _mode;

  int _tanggal(Registration a, Registration b) =>
      (a.workshop.startDate ?? DateTime(0))
          .compareTo(b.workshop.startDate ?? DateTime(0));

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(participantStoreProvider);
    final store = ref.read(participantStoreProvider.notifier);
    final semua = state.registrations.values.toList();
    int jumlah(_Kategori k) => semua.where((r) => _kategori(r) == k).length;
    final tampil = semua
        .where((r) => _filter == null || _kategori(r) == _filter)
        .where((r) => _mode == null || r.workshop.delivery == _mode)
        .toList();

    // Pengelompokan: perlu tindakan → akan datang → selesai → dibatalkan
    final grup = <(String, String, List<Registration>)>[];
    void tambah(String judul, String ket, Iterable<Registration> items,
        {bool terbaru = false}) {
      final list = items.toList()..sort(_tanggal);
      if (terbaru) list.setAll(0, list.reversed.toList());
      if (list.isNotEmpty) grup.add((judul, ket, list));
    }

    final aksi = tampil.where(_perluTindakan).toSet();
    tambah('Perlu tindakan', 'Presensi atau formulir yang menunggu Anda.', aksi);
    tambah('Akan datang', 'Kegiatan terdaftar yang belum berlangsung atau sedang berjalan.',
        tampil.where((r) => _kategori(r) == _Kategori.terdaftar && !aksi.contains(r)));
    tambah('Selesai', 'Riwayat kegiatan yang sudah berakhir.',
        tampil.where((r) => _kategori(r) == _Kategori.selesai && !aksi.contains(r)),
        terbaru: true);
    tambah('Dibatalkan', 'Kegiatan yang dibatalkan penyelenggara.',
        tampil.where((r) => _kategori(r) == _Kategori.batal),
        terbaru: true);

    final filterStatus = [
      (null, 'Semua', semua.length, KartuTone.biru),
      (_Kategori.terdaftar, 'Terdaftar', jumlah(_Kategori.terdaftar), KartuTone.kuning),
      (_Kategori.selesai, 'Selesai', jumlah(_Kategori.selesai), KartuTone.hijau),
      (_Kategori.batal, 'Dibatalkan', jumlah(_Kategori.batal), KartuTone.merah),
    ];
    final perluAksi = semua.where(_perluTindakan).length;

    var urutan = 0;
    return Scaffold(
        appBar: AppBar(title: const PageTitle('Kegiatan Saya'), actions: [
          PopupMenuButton<WorkshopDelivery?>(
              tooltip: 'Filter mode kegiatan',
              initialValue: _mode,
              onSelected: (v) => setState(() => _mode = v),
              itemBuilder: (_) => [
                    for (final (v, label) in const [
                      (null, 'Semua mode'),
                      (WorkshopDelivery.online, 'Online'),
                      (WorkshopDelivery.offline, 'Offline'),
                    ])
                      CheckedPopupMenuItem(value: v, checked: _mode == v, child: Text(label)),
                  ],
              icon: Badge(
                  isLabelVisible: _mode != null,
                  smallSize: 8,
                  backgroundColor: AppColors.green,
                  child: const Icon(Icons.tune_rounded))),
          const SizedBox(width: 6),
        ]),
        body: RefreshIndicator(
            onRefresh: store.refresh,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: padTengah(context, const EdgeInsets.fromLTRB(20, 6, 20, 28), maks: lebarDaftar),
                children: [
                  if (state.error != null)
                    LoadErrorBanner(state.error!, onRetry: store.refresh),
                  if (semua.isNotEmpty) ...[
                    _Ringkasan(total: semua.length, aktif: jumlah(_Kategori.terdaftar), perluAksi: perluAksi),
                    const SizedBox(height: 12),
                  ],
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (k, label, n, tone) in filterStatus)
                      _ChipFilter(
                          label: label,
                          jumlah: n,
                          tone: tone,
                          aktif: _filter == k,
                          onTap: () => setState(() => _filter = k)),
                  ]),
                  if (_mode != null) ...[
                    const SizedBox(height: 10),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: InputChip(
                            label: Text(_mode == WorkshopDelivery.online ? 'Mode: Online' : 'Mode: Offline',
                                style: const TextStyle(fontSize: 12)),
                            onDeleted: () => setState(() => _mode = null),
                            deleteButtonTooltipMessage: 'Hapus filter mode')),
                  ],
                  const SizedBox(height: 18),
                  if (state.loading && !state.loaded)
                    const GlassSkeleton(count: 3)
                  else if (tampil.isEmpty)
                    AppEmptyState(
                        icon: Icons.calendar_month_outlined,
                        title: semua.isEmpty
                            ? 'Belum ada kegiatan'
                            : 'Tidak ada kegiatan yang cocok',
                        message: semua.isEmpty
                            ? 'Temukan kegiatan menarik untuk diikuti.'
                            : 'Coba ubah filter status atau mode.',
                        action: semua.isEmpty
                            ? AppButton('Cari Kegiatan',
                                onPressed: () => context.go('/workshops'))
                            : AppButton('Tampilkan Semua',
                                secondary: true,
                                onPressed: () => setState(() {
                                      _filter = null;
                                      _mode = null;
                                    })))
                  else
                    for (final (judul, ket, items) in grup) ...[
                      _GrupHead(judul: judul, ket: ket, jumlah: items.length),
                      GridResponsif(children: [
                        for (final r in items)
                          FadeSlideIn(index: urutan++, child: _kartu(context, r)),
                      ]),
                      const SizedBox(height: 22),
                    ],
                ])));
  }

  Widget _kartu(BuildContext context, Registration r) {
    final w = r.workshop;
    final online = w.delivery == WorkshopDelivery.online;
    final harian = w.days.length > 1;
    final kehadiranTone = r.isWaiting ||
            r.attendance == AttendanceStatus.pending ||
            r.attendance == AttendanceStatus.submitted
        ? BadgeTone.amber
        : r.attendance == AttendanceStatus.absent || r.attendance == AttendanceStatus.rejected
            ? BadgeTone.red
            : BadgeTone.green;
    final waktu = w.time.trim().isEmpty || w.time.trim() == '-' ? '' : ' · ${w.time}';
    final tempat = online ? 'Online' : [w.location, w.room].where((t) => t.trim().isNotEmpty).join(' · ');
    return Glass(
        onTap: () => context.push('/workshops/${w.id}'),
        child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _dateBox(w),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${w.kind.toUpperCase()} · ${online ? 'ONLINE' : 'OFFLINE'}',
                      style: const TextStyle(
                          fontSize: 10, letterSpacing: .3, fontWeight: FontWeight.w700, color: AppColors.green)),
                  const SizedBox(height: 4),
                  Text(w.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, height: 1.35, fontWeight: FontWeight.w800, color: AppColors.heading)),
                  const SizedBox(height: 6),
                  _Meta(Icons.event_outlined, '${w.shortDate}$waktu'),
                  if (tempat.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    _Meta(online ? Icons.videocam_outlined : Icons.place_outlined, tempat),
                  ],
                ])),
                _menu(context, r, harian),
              ]),
              const SizedBox(height: 12),
              Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    _Pil(r.isWaiting ? Icons.hourglass_top_rounded : Icons.how_to_reg_outlined, r.statusLabel,
                        r.isWaiting ? BadgeTone.amber : BadgeTone.green),
                    _Pil(Icons.fact_check_outlined, r.attendanceLabel, kehadiranTone),
                    if (r.formIncomplete)
                      const _Pil(Icons.assignment_late_outlined, 'Formulir belum lengkap', BadgeTone.amber),
                  ])),
              if (r.canCheckIn) ...[
                const SizedBox(height: 12),
                Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppButton(online ? 'Isi Absensi' : 'Presensi Sekarang',
                        compact: true,
                        icon: online ? Icons.upload_file_outlined : Icons.qr_code_scanner,
                        onPressed: () => context.push('/attendance?workshop=${w.id}'))),
              ],
              Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ReviewButton(workshopId: w.id, title: w.title, speaker: w.speaker)),
              const SizedBox(height: 2),
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                TextButton.icon(
                    onPressed: () => context.push('/attendance/status/${w.id}'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                    icon: const Icon(Icons.history_rounded, size: 16),
                    label: Text(harian ? 'Presensi Harian' : 'Status Kehadiran',
                        style: const TextStyle(fontSize: 11.5))),
                TextButton(
                    onPressed: () => context.push('/workshops/${w.id}'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Lihat Detail', style: TextStyle(fontSize: 11.5)),
                      Icon(Icons.chevron_right_rounded, size: 16),
                    ])),
              ]),
            ])));
  }

  /// Menu ⋮: aksi tambahan agar kartu tetap ringkas
  Widget _menu(BuildContext context, Registration r, bool harian) => PopupMenuButton<String>(
      tooltip: 'Opsi lainnya',
      icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppColors.muted),
      onSelected: (v) => switch (v) {
            'detail' => context.push('/workshops/${r.workshop.id}'),
            'status' => context.push('/attendance/status/${r.workshop.id}'),
            'batal' => _cancel(context, r),
            _ => null,
          },
      itemBuilder: (_) => [
            const PopupMenuItem(
                value: 'detail',
                child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.info_outline_rounded),
                    title: Text('Lihat Detail'))),
            PopupMenuItem(
                value: 'status',
                child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_rounded),
                    title: Text(harian ? 'Presensi Harian' : 'Status Kehadiran'))),
            if (r.canCancel)
              const PopupMenuItem(
                  value: 'batal',
                  child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.event_busy_outlined, color: AppColors.red),
                      title: Text('Batalkan Pendaftaran', style: TextStyle(color: AppColors.red)))),
          ]);

  /// `.peserta-datebox`: tanggal mulai kegiatan
  Widget _dateBox(Workshop w) {
    final start = IdDate.parse(w.days.first.id) ?? DateTime.now();
    return DateBox(
        day: '${start.day}',
        month: IdDate.shortMonth(start),
        muted: w.phase == WorkshopPhase.finished);
  }

  Future<void> _cancel(BuildContext context, Registration registration) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
                title: const Text('Batalkan pendaftaran?',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                content: Text(
                    'Kursi Anda pada "${registration.workshop.title}" akan diberikan ke peserta berikutnya.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Tidak')),
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Ya, Batalkan',
                          style: TextStyle(color: AppColors.red))),
                ]));
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(participantStoreProvider.notifier)
          .cancelRegistration(registration.workshopId);
      if (context.mounted) showMessage(context, 'Pendaftaran dibatalkan.');
    } catch (e) {
      if (context.mounted) showMessage(context, errorMessage(e), error: true);
    }
  }
}

class _GrupHead extends StatelessWidget {
  const _GrupHead({required this.judul, required this.ket, required this.jumlah});
  final String judul, ket;
  final int jumlah;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (judul == 'Perlu tindakan') ...[
            const Icon(Icons.bolt_rounded, size: 18, color: AppColors.amber),
            const SizedBox(width: 4),
          ],
          Text(judul,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.heading)),
          const SizedBox(width: 8),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                  color: AppColors.paleGreen,
                  borderRadius: BorderRadius.circular(99)),
              child: Text('$jumlah',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary))),
        ]),
        const SizedBox(height: 3),
        Text(ket, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
      ]));
}


/// Ringkasan singkat di atas daftar
class _Ringkasan extends StatelessWidget {
  const _Ringkasan({required this.total, required this.aktif, required this.perluAksi});
  final int total, aktif, perluAksi;
  @override
  Widget build(BuildContext context) => Glass(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: Row(children: [
        _Angka('$total', 'Total diikuti', AppColors.heading),
        _garis(),
        _Angka('$aktif', 'Masih berjalan', AppColors.primary),
        _garis(),
        _Angka('$perluAksi', 'Perlu tindakan', perluAksi > 0 ? AppColors.amber : AppColors.muted),
      ]));

  static Widget _garis() => Container(width: 1, height: 30, color: AppColors.border);
}

class _Angka extends StatelessWidget {
  const _Angka(this.nilai, this.label, this.warna);
  final String nilai, label;
  final Color warna;
  @override
  Widget build(BuildContext context) => Expanded(
      child: Column(children: [
        Text(nilai, style: TextStyle(fontSize: 20, height: 1.1, fontWeight: FontWeight.w800, color: warna)),
        const SizedBox(height: 3),
        Text(label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
      ]));
}

/// Chip filter status dengan jumlah
class _ChipFilter extends StatelessWidget {
  const _ChipFilter(
      {required this.label, required this.jumlah, required this.tone, required this.aktif, required this.onTap});
  final String label;
  final int jumlah;
  final KartuTone tone;
  final bool aktif;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
      selected: aktif,
      button: true,
      child: Material(
          color: aktif ? AppColors.primary : const Color(0xB3FFFFFF),
          shape: StadiumBorder(side: BorderSide(color: aktif ? AppColors.primary : AppColors.border)),
          child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 7, 7, 7),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(label,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: aktif ? Colors.white : AppColors.text)),
                    const SizedBox(width: 7),
                    Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                            color: aktif ? Colors.white.withAlpha(46) : tone.bg,
                            borderRadius: BorderRadius.circular(99)),
                        child: Text('$jumlah',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: aktif ? Colors.white : tone.fg))),
                  ])))));
}

class _Meta extends StatelessWidget {
  const _Meta(this.ikon, this.teks);
  final IconData ikon;
  final String teks;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(ikon, size: 13, color: AppColors.muted)),
        const SizedBox(width: 5),
        Expanded(
            child: Text(teks,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted))),
      ]);
}

/// Pil status berikon (pendaftaran, kehadiran, formulir)
class _Pil extends StatelessWidget {
  const _Pil(this.ikon, this.teks, this.tone);
  final IconData ikon;
  final String teks;
  final BadgeTone tone;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      BadgeTone.amber => (AppColors.amber, AppColors.amberBg),
      BadgeTone.red => (AppColors.red, AppColors.redBg),
      BadgeTone.blue => (AppColors.blue, AppColors.blueBg),
      BadgeTone.gray => (AppColors.gray, AppColors.grayBg),
      _ => (AppColors.statusGreen, AppColors.paleGreen),
    };
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ikon, size: 13, color: fg),
          const SizedBox(width: 5),
          Flexible(child: Text(teks, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg))),
        ]));
  }
}
