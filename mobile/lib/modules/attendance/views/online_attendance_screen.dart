import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../providers/screenshot_provider.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

class OnlineAttendanceScreen extends ConsumerStatefulWidget {
  const OnlineAttendanceScreen(
      {super.key, required this.workshop, required this.day});
  final Workshop workshop;
  final WorkshopDay day;

  @override
  ConsumerState<OnlineAttendanceScreen> createState() =>
      _OnlineAttendanceScreenState();
}

class _OnlineAttendanceScreenState
    extends ConsumerState<OnlineAttendanceScreen> {
  ScreenshotEvidence? _evidence;
  String? _error;
  bool _picking = false;
  bool _sending = false;

  @override
  Widget build(BuildContext context) {
    final w = widget.workshop;
    final day = widget.day;
    final registration =
        ref.watch(participantStoreProvider).registrationFor(w.id);
    final record = registration?.attendanceFor(day);
    final submitted = record?.status == AttendanceStatus.submitted;
    final recorded = submitted || record?.status == AttendanceStatus.present;
    final canSubmit = registration != null &&
        !registration.isWaiting &&
        day.window == AttendanceWindow.open &&
        !recorded;
    final evidence = recorded ? null : _evidence;
    final serverEvidence = recorded ? record?.evidenceUrl : null;
    final dayNumber = w.days.indexOf(day) + 1;
    return Scaffold(
      appBar:
          AppBar(title: const Text('Isi Absensi')),
      body: SingleChildScrollView(
          padding: padTengah(context, const EdgeInsets.all(20)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const StatusBadge('Online • Form Bukti Kehadiran'),
            const SizedBox(height: 14),
            Text(w.title,
                style:
                    const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            SurfaceCard(
                child: Column(children: [
              DetailRow(
                  icon: Icons.calendar_month_outlined,
                  label: 'Sesi ke-$dayNumber dari ${w.days.length}',
                  value: day.date),
              const SizedBox(height: 14),
              DetailRow(
                  icon: Icons.schedule_outlined,
                  label: 'Waktu',
                  value: day.time),
            ])),
            const SizedBox(height: 16),
            if (recorded) ...[
              InfoNote(
                  submitted
                      ? 'Bukti untuk sesi ke-$dayNumber berhasil disimpan.'
                      : 'Kehadiran sesi ke-$dayNumber sudah tercatat. Terima kasih!',
                  icon: Icons.check_circle_outline),
            ] else if (!canSubmit) ...[
              InfoNote(
                  registration == null
                      ? 'Daftar kegiatan terlebih dahulu untuk melakukan presensi.'
                      : registration.isWaiting
                          ? 'Anda masih dalam waiting list. Presensi dapat dilakukan setelah mendapat kursi.'
                          : day.window == AttendanceWindow.notOpen
                              ? 'Absensi online dibuka setelah kegiatan dinyatakan selesai oleh penyelenggara. Ikuti kegiatan melalui tautan pertemuan terlebih dahulu.'
                              : 'Absensi sesi ini telah ditutup oleh penyelenggara.',
                  warning: true),
            ] else ...[
              if (record?.status == AttendanceStatus.rejected) ...[
                InfoNote(
                    'Bukti sebelumnya ditolak panitia${record?.reason != null ? ': ${record!.reason}' : '.'} Silakan unggah ulang.',
                    warning: true),
                const SizedBox(height: 10),
              ],
              const InfoNote(
                  'Kegiatan sudah selesai. Isi absensi dengan mengunggah bukti kehadiran, mis. screenshot Zoom/Meet dengan nama Anda terlihat. Absensi langsung tercatat hadir; bukti dapat dilihat penyelenggara.',
                  icon: Icons.event_available_outlined),
            ],
            const SizedBox(height: 22),
            const SectionHeading('Bukti Kehadiran'),
            if (serverEvidence != null)
              SurfaceCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(serverEvidence,
                            height: 190,
                            width: double.infinity,
                            fit: BoxFit.contain,
                            cacheWidth: 1000,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(height: 8),
                            semanticLabel:
                                'Screenshot bukti kehadiran hari ke-$dayNumber')),
                    const SizedBox(height: 10),
                    Text(record?.evidenceName ?? 'Bukti kehadiran',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2),
                  ]))
            else if (evidence != null)
              SurfaceCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(evidence.bytes,
                            height: 190,
                            width: double.infinity,
                            fit: BoxFit.contain,
                            cacheWidth: 1000,
                            semanticLabel:
                                'Screenshot bukti kehadiran hari ke-$dayNumber')),
                    const SizedBox(height: 10),
                    Text(evidence.name,
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2),
                  ]))
            else
              const SurfaceCard(
                  child: Padding(
                padding: EdgeInsets.symmetric(vertical: 25),
                child: Column(children: [
                  Icon(Icons.add_photo_alternate_outlined,
                      size: 42, color: AppColors.green),
                  SizedBox(height: 12),
                  Text('Belum ada screenshot', style: TextStyle(fontSize: 13)),
                  SizedBox(height: 6),
                  Text('PNG atau JPG, maks. 15 MB (otomatis diperkecil)',
                      style: TextStyle(fontSize: 11, color: AppColors.muted)),
                ]),
              )),
            if (_error != null) ...[
              const SizedBox(height: 12),
              InfoNote(_error!, warning: true),
            ],
            if (canSubmit) ...[
              const SizedBox(height: 16),
              AppButton(
                  _picking
                      ? 'Membaca Screenshot...'
                      : evidence == null
                          ? 'Pilih Screenshot'
                          : 'Ganti Screenshot',
                  secondary: true,
                  icon: Icons.upload_file_outlined,
                  onPressed: _picking ? null : _pick),
              const SizedBox(height: 12),
              AppButton(
                  _sending ? 'Mengirim...' : 'Kirim Absensi',
                  icon: Icons.send_outlined,
                  onPressed: _evidence == null || _picking || _sending
                      ? null
                      : _submit),
            ],
            const SizedBox(height: 12),
            const Text(
                'Isi satu form untuk setiap sesi yang Anda ikuti. Status tiap sesi terlihat di halaman Presensi Harian.',
                style: TextStyle(fontSize: 11, color: AppColors.muted)),
            const SizedBox(height: 16),
            AppButton('Lihat Presensi Harian',
                secondary: true,
                onPressed: () => context.push('/attendance/status/${w.id}')),
          ])),
    );
  }

  Future<void> _pick() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final evidence = await ref.read(screenshotPickerProvider)();
      if (evidence == null) return;
      if (mounted) setState(() => _evidence = evidence);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
            () => _error = 'Screenshot gagal dibuka. Silakan pilih ulang.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    final evidence = _evidence;
    if (evidence == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(participantStoreProvider.notifier)
          .uploadEvidence(widget.workshop.id, evidence, tanggal: widget.day.id);
      if (mounted) setState(() => _evidence = null);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
