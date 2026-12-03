import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/participant_store.dart';
import '../../../core/utils/id_date.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../providers/screenshot_provider.dart';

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
  final _code = TextEditingController();
  String? _codeError;
  bool _codeSending = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Presensi dengan kode yang ditampilkan panitia di ruang pertemuan (langsung hadir)
  Future<void> _submitCode() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length < 4 || _codeSending) {
      setState(() => _codeError = 'Masukkan kode presensi dari panitia.');
      return;
    }
    setState(() {
      _codeSending = true;
      _codeError = null;
    });
    try {
      await ref
          .read(participantStoreProvider.notifier)
          .checkIn(widget.workshop.id, code: code);
      if (mounted) _code.clear();
    } catch (e) {
      if (mounted) setState(() => _codeError = errorMessage(e));
    } finally {
      if (mounted) setState(() => _codeSending = false);
    }
  }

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
    // Kegiatan sudah selesai → absensi hanya dengan unggah bukti kehadiran
    final afterEvent = w.proofAfterEvent && day.window == AttendanceWindow.open;
    final deadline = w.proofDeadline;
    final deadlineText = deadline == null
        ? ''
        : ' Batas pengiriman: ${IdDate.long(deadline)} pukul ${deadline.hour.toString().padLeft(2, '0')}.${deadline.minute.toString().padLeft(2, '0')}.';
    // Absensi online tutup otomatis tepat pada jam selesai kegiatan
    final closesAt = w.attendanceClosesAt;
    final closesText = closesAt == null
        ? ''
        : ' Absensi ditutup otomatis pukul ${closesAt.hour.toString().padLeft(2, '0')}.${closesAt.minute.toString().padLeft(2, '0')}.';
    return Scaffold(
      appBar:
          AppBar(title: Text(afterEvent ? 'Isi Absensi' : 'Presensi Online')),
      body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            StatusBadge(afterEvent
                ? 'Online • Kegiatan Selesai'
                : 'Online • Kode Panitia / Screenshot'),
            const SizedBox(height: 14),
            Text(w.title,
                style:
                    const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            SurfaceCard(
                child: Column(children: [
              DetailRow(
                  icon: Icons.calendar_month_outlined,
                  label: 'Hari ke-$dayNumber dari ${w.days.length}',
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
                      ? 'Screenshot untuk hari ke-$dayNumber berhasil disimpan. Menunggu verifikasi panitia.'
                      : 'Kehadiran hari ke-$dayNumber sudah tercatat.',
                  icon: Icons.check_circle_outline),
            ] else if (!canSubmit) ...[
              InfoNote(
                  registration == null
                      ? 'Daftar kegiatan terlebih dahulu untuk melakukan presensi.'
                      : registration.isWaiting
                          ? 'Anda masih dalam waiting list. Presensi dapat dilakukan setelah mendapat kursi.'
                          : day.window == AttendanceWindow.notOpen
                              ? 'Presensi hari ini belum dibuka oleh panitia.'
                              : 'Presensi hari ini telah ditutup oleh panitia.',
                  warning: true),
            ] else ...[
              if (record?.status == AttendanceStatus.rejected) ...[
                InfoNote(
                    'Bukti sebelumnya ditolak panitia${record?.reason != null ? ': ${record!.reason}' : '.'} Silakan unggah ulang.',
                    warning: true),
                const SizedBox(height: 10),
              ],
              if (afterEvent)
                InfoNote(
                    'Kegiatan sudah selesai. Isi absensi dengan mengunggah bukti kehadiran, mis. screenshot Zoom/Meet dengan nama Anda terlihat. Bukti diperiksa Humas & Mitra penyelenggara.$deadlineText',
                    icon: Icons.event_available_outlined)
              else ...[
                InfoNote(
                    'Masukkan kode presensi yang sedang ditampilkan panitia di ruang pertemuan (Zoom) — kode berganti setiap 30 detik. Bila tidak bisa, unggah screenshot sebagai bukti.$closesText'),
                const SizedBox(height: 18),
                const SectionHeading('Kode dari Panitia'),
                SurfaceCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      TextField(
                          controller: _code,
                          textCapitalization: TextCapitalization.characters,
                          textAlign: TextAlign.center,
                          maxLength: 12,
                          onSubmitted: (_) => _submitCode(),
                          style: const TextStyle(
                              fontSize: 22,
                              letterSpacing: 6,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary),
                          decoration: const InputDecoration(
                              counterText: '',
                              hintText: 'KODE',
                              hintStyle: TextStyle(
                                  fontSize: 20,
                                  letterSpacing: 6,
                                  color: Color(0xFFB7C2BC)))),
                      if (_codeError != null) ...[
                        const SizedBox(height: 10),
                        InfoNote(_codeError!, warning: true),
                      ],
                      const SizedBox(height: 12),
                      AppButton(_codeSending ? 'Memeriksa...' : 'Kirim Kode',
                          icon: Icons.verified_outlined,
                          onPressed: _codeSending ? null : _submitCode),
                    ])),
              ],
            ],
            const SizedBox(height: 22),
            SectionHeading(canSubmit && !afterEvent
                ? 'Atau Unggah Screenshot'
                : 'Bukti Kehadiran'),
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
                  Text('PNG atau JPG, maksimal 2 MB',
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
                  _sending
                      ? 'Mengirim...'
                      : afterEvent
                          ? 'Kirim Absensi'
                          : 'Kirim Presensi',
                  icon: Icons.send_outlined,
                  onPressed: _evidence == null || _picking || _sending
                      ? null
                      : _submit),
            ],
            const SizedBox(height: 12),
            const Text(
                'Screenshot dikirim ke panitia untuk diverifikasi. Status diperbarui di halaman Presensi Harian.',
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
          .uploadEvidence(widget.workshop.id, evidence);
      if (mounted) setState(() => _evidence = null);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
