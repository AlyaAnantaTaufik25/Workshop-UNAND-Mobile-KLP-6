import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../reviews/review_feature.dart';
import '../../../core/theme/glass.dart';
import '../../../core/utils/id_date.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../workshops/widgets/workshop_card.dart';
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

    final kartu = [
      (null, 'Semua Kegiatan', semua.length, Icons.view_list_rounded, KartuTone.biru),
      (_Kategori.terdaftar, 'Terdaftar', jumlah(_Kategori.terdaftar), Icons.schedule_rounded, KartuTone.kuning),
      (_Kategori.selesai, 'Selesai', jumlah(_Kategori.selesai), Icons.check_circle_outline_rounded, KartuTone.hijau),
      (_Kategori.batal, 'Dibatalkan', jumlah(_Kategori.batal), Icons.highlight_off_rounded, KartuTone.merah),
    ];
    final labelFilter = kartu.firstWhere((k) => k.$1 == _filter).$2;

    var urutan = 0;
    return Scaffold(
        appBar: AppBar(title: const PageTitle('Kegiatan Saya')),
        body: RefreshIndicator(
            onRefresh: store.refresh,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: padTengah(context, const EdgeInsets.fromLTRB(20, 12, 20, 28), maks: lebarDaftar),
                children: [
                  if (state.error != null)
                    LoadErrorBanner(state.error!, onRetry: store.refresh),
                  GridKartuFilter(children: [
                    for (final (k, label, n, ikon, tone) in kartu)
                      KartuFilter(
                          label: label,
                          nilai: n,
                          ikon: ikon,
                          tone: tone,
                          aktif: _filter == k,
                          onTap: () => setState(
                              () => _filter = k != null && _filter == k ? null : k)),
                  ]),
                  const SizedBox(height: 14),
                  SegmenPilihan<WorkshopDelivery?>(
                      pilihan: const [
                        (null, 'Semua mode'),
                        (WorkshopDelivery.online, 'Online'),
                        (WorkshopDelivery.offline, 'Offline'),
                      ],
                      nilai: _mode,
                      onChanged: (v) => setState(() => _mode = v)),
                  const SizedBox(height: 10),
                  Text.rich(
                      TextSpan(text: 'Menampilkan ', children: [
                        TextSpan(
                            text: '${tampil.length}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.heading)),
                        TextSpan(
                            text: ' kegiatan${_filter != null ? ' · $labelFilter' : ''}'),
                      ]),
                      style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const SizedBox(height: 16),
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
    return SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  _dateBox(w),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                        Wrap(
                            spacing: 8,
                            runSpacing: 5,
                            children: [
                              StatusBadge(w.kind),
                              WorkshopVenueBadge(w),
                            ]),
                        const SizedBox(height: 7),
                        Text(w.title,
                            style: const TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                fontWeight:
                                    FontWeight.w700)),
                        const SizedBox(height: 7),
                        Text(w.shortDate,
                            style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted)),
                        if (w.delivery ==
                            WorkshopDelivery.online) ...[
                          const SizedBox(height: 4),
                          const Text('Tautan tersedia H-1',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted)),
                        ],
                      ]))
                ]),
            const SizedBox(height: 13),
            const Divider(),
            const SizedBox(height: 11),
            Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                      child: Text('Status Pendaftaran',
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.muted))),
                  const SizedBox(width: 8),
                  StatusBadge(r.statusLabel,
                      tone: r.isWaiting
                          ? BadgeTone.amber
                          : BadgeTone.green)
                ]),
            const SizedBox(height: 8),
            Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                      child: Text('Status Kehadiran',
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.muted))),
                  const SizedBox(width: 8),
                  StatusBadge(r.attendanceLabel,
                      tone: r.isWaiting ||
                              r.attendance ==
                                  AttendanceStatus
                                      .pending ||
                              r.attendance ==
                                  AttendanceStatus.submitted
                          ? BadgeTone.amber
                          : r.attendance ==
                                      AttendanceStatus
                                          .absent ||
                                  r.attendance ==
                                      AttendanceStatus
                                          .rejected
                              ? BadgeTone.red
                              : BadgeTone.green)
                ]),
            if (r.formIncomplete) ...[
              const SizedBox(height: 8),
              const Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                        child: Text('Formulir Pendaftaran',
                            style: TextStyle(
                                fontSize: 11,
                                color: AppColors.muted))),
                    SizedBox(width: 8),
                    StatusBadge('Belum lengkap',
                        tone: BadgeTone.amber),
                  ]),
            ],
            const SizedBox(height: 11),
            const Divider(),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: AppButton('Lihat Detail',
                      secondary: true,
                      compact: true,
                      onPressed: () => context
                          .push('/workshops/${w.id}'))),
              if (r.canCheckIn) ...[
                const SizedBox(width: 8),
                Expanded(
                    child: AppButton(
                        w.delivery == WorkshopDelivery.online
                            ? 'Isi Absensi'
                            : 'Presensi Sekarang',
                        compact: true,
                        icon: w.delivery ==
                                WorkshopDelivery.online
                            ? Icons.upload_file_outlined
                            : Icons.qr_code_scanner,
                        onPressed: () => context.push(
                            '/attendance?workshop=${w.id}')))
              ]
            ]),
            TextButton(
                onPressed: () => context
                    .push('/attendance/status/${w.id}'),
                child: Text(
                    w.days.length > 1
                        ? 'Lihat Presensi Harian'
                        : 'Lihat Status Kehadiran',
                    style: const TextStyle(fontSize: 11))),
            ReviewButton(
                workshopId: w.id,
                title: w.title,
                speaker: w.speaker),
            if (r.canCancel)
              TextButton(
                  onPressed: () => _cancel(context, r),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.red),
                  child: const Text('Batalkan Pendaftaran',
                      style: TextStyle(fontSize: 11))),
          ]));
  }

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
