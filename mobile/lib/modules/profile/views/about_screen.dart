import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_info.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/tur_aplikasi.dart';
import '../../../core/widgets/workshop_widgets.dart';

/// Tentang Aplikasi — selaras dengan panel "Tentang SERTA" di portal web
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const PageTitle('Tentang Aplikasi')),
      body: ListView(
        padding: padTengah(context, const EdgeInsets.fromLTRB(20, 18, 20, 32)),
        children: [
          const Center(child: SertaLogo(size: 84)),
          const SizedBox(height: 14),
          const Text('SERTA',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 24, letterSpacing: 2, fontWeight: FontWeight.w800, color: AppColors.primary)),
          const SizedBox(height: 4),
          const Text('Sistem E-Registrasi & Tanda tangan Andalas',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text)),
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: AppColors.paleGreen, borderRadius: BorderRadius.circular(99)),
              child: const Text('Versi ${AppInfo.versi} (build ${AppInfo.build})',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
            ),
          ),
          const SizedBox(height: 18),
          const Text('“Ikut serta, hadir, tersertifikasi.”',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: AppColors.heading)),
          const SizedBox(height: 8),
          const Text(
              'Satu sistem untuk pendaftaran kegiatan, presensi QR & lokasi, dan sertifikat elektronik bertanda tangan digital Universitas Andalas.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.55, color: AppColors.muted)),
          const SizedBox(height: 22),
          SurfaceCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Text('Fitur untuk peserta',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.heading)),
              SizedBox(height: 14),
              _Fitur(Icons.event_available_outlined, 'Daftar kegiatan',
                  'Seminar, workshop, dan pelatihan UNAND beserta rekomendasi untuk Anda.'),
              _Fitur(Icons.qr_code_scanner, 'Presensi',
                  'Pindai QR panitia di lokasi (offline) atau unggah bukti kehadiran (online).'),
              _Fitur(Icons.workspace_premium_outlined, 'Sertifikat elektronik',
                  'Unduh PDF bertanda tangan digital dengan QR untuk cek keaslian.'),
              _Fitur(Icons.notifications_active_outlined, 'Notifikasi',
                  'Kabar pendaftaran, jadwal, presensi, dan sertifikat langsung ke HP.'),
              _Fitur(Icons.campaign_outlined, 'Lapor ke Humas',
                  'Sampaikan data yang keliru atau kendala lain dan pantau tanggapannya.', akhir: true),
            ]),
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(children: const [
              DetailRow(icon: Icons.apartment_outlined, label: 'Pengelola', value: 'Humas Universitas Andalas'),
              SizedBox(height: 14),
              DetailRow(icon: Icons.smartphone_outlined, label: 'Aplikasi', value: 'SERTA UNAND · Portal Peserta'),
            ]),
          ),
          const SizedBox(height: 16),
          AppButton('Ulangi Tur Aplikasi',
              secondary: true,
              icon: Icons.tour_outlined,
              onPressed: () {
                final id = ref.read(participantStoreProvider).profile?.id;
                context.go('/workshops');
                ref.read(turProvider.notifier).mulai(userId: id);
              }),
          const SizedBox(height: 22),
          Text('© ${DateTime.now().year} Universitas Andalas',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _Fitur extends StatelessWidget {
  const _Fitur(this.ikon, this.judul, this.isi, {this.akhir = false});
  final IconData ikon;
  final String judul, isi;
  final bool akhir;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: akhir ? 0 : 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: AppColors.paleGreen, borderRadius: BorderRadius.circular(10)),
            child: Icon(ikon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(judul, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.text)),
              const SizedBox(height: 2),
              Text(isi, style: const TextStyle(fontSize: 11.5, height: 1.45, color: AppColors.muted)),
            ]),
          ),
        ]),
      );
}
