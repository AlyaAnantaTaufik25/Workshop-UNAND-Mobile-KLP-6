import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../providers/profile_photo_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/glass.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../../core/storage/notification_sound.dart';
import '../../../core/widgets/tur_aplikasi.dart';
import '../../../core/config/app_info.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(participantStoreProvider).profile;
    if (p == null) {
      return const Scaffold(
          body: SafeArea(
              child: SingleChildScrollView(
                  padding: EdgeInsets.all(20), child: GlassSkeleton(count: 2, withImage: false))));
    }
    return Scaffold(
        appBar: AppBar(title: const PageTitle('Profil')),
        body: SingleChildScrollView(
            padding: padTengah(context, const EdgeInsets.fromLTRB(20, 16, 20, 28)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _PhotoHeader(profile: p),
              const SizedBox(height: 22),
              _Bagian(
                  judul: 'Data Peserta',
                  aksi: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                          color: AppColors.amberBg, borderRadius: BorderRadius.circular(99)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.lock_outline, size: 12, color: AppColors.amber),
                        SizedBox(width: 4),
                        Text('Terkunci',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.amber)),
                      ])),
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Data resmi yang tercetak pada sertifikat Anda.',
                            style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                        const SizedBox(height: 14),
                        DetailRow(icon: Icons.person_outline, label: 'Nama Lengkap', value: p.name),
                        if (p.nim != null) ...[
                          const SizedBox(height: 14),
                          DetailRow(
                              icon: Icons.badge_outlined, label: 'Nomor Induk Mahasiswa', value: p.nim!),
                        ],
                        if (p.email.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          DetailRow(icon: Icons.mail_outline, label: 'Email', value: p.email),
                        ],
                        const SizedBox(height: 14),
                        DetailRow(icon: Icons.phone_outlined, label: 'Nomor Telepon', value: p.phone),
                        const SizedBox(height: 14),
                        const InfoNote(
                            'Ada data yang keliru? Laporkan lewat menu "Lapor ke Humas" di bawah agar diperbaiki dan sertifikat Anda tetap sah.',
                            icon: Icons.support_agent_outlined),
                      ]))),
              const SizedBox(height: 18),
              _Bagian(
                  judul: 'Akun',
                  child: _Item(
                      ikon: Icons.lock_reset_outlined,
                      judul: 'Ubah Kata Sandi',
                      keterangan: 'Perbarui kata sandi untuk masuk',
                      onTap: () => context.push('/profile/password'))),
              const SizedBox(height: 18),
              const _Bagian(judul: 'Preferensi', child: _NotificationSoundTile()),
              const SizedBox(height: 18),
              _Bagian(
                  judul: 'Bantuan',
                  child: Column(children: [
                    _Item(
                        ikon: Icons.campaign_outlined,
                        judul: 'Lapor ke Humas',
                        keterangan: 'Data keliru atau kendala lain & tanggapannya',
                        onTap: () => context.push('/profile/keluhan')),
                    const _Garis(),
                    _Item(
                        ikon: Icons.tour_outlined,
                        judul: 'Tur Aplikasi',
                        keterangan: 'Kenali lagi bagian-bagian penting aplikasi',
                        onTap: () {
                          // Tur dimulai dari Beranda agar lonceng notifikasi ikut tersorot
                          context.go('/workshops');
                          ref.read(turProvider.notifier).mulai(userId: p.id);
                        }),
                    const _Garis(),
                    _Item(
                        ikon: Icons.info_outline_rounded,
                        judul: 'Tentang Aplikasi',
                        keterangan: 'SERTA UNAND · Versi ${AppInfo.versi}',
                        onTap: () => context.push('/profile/tentang')),
                  ])),
              const SizedBox(height: 24),
              SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          foregroundColor: AppColors.red,
                          backgroundColor: const Color(0x8CFFFFFF),
                          side: const BorderSide(color: Color(0x99F3A5A5))),
                      onPressed: () => _keluar(context, ref),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Keluar'))),
            ])));
  }

  Future<void> _keluar(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
                title: const Text('Keluar dari akun?',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                content: const Text('Anda perlu masuk kembali untuk mengakses kegiatan dan sertifikat.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Ya, Keluar', style: TextStyle(color: AppColors.red)))
                ]));
    if (confirmed == true && context.mounted) {
      await ref.read(participantStoreProvider.notifier).signOut();
      if (context.mounted) context.go('/login');
    }
  }
}

/// Kelompok menu: judul kecil + kartu kaca berisi item
class _Bagian extends StatelessWidget {
  const _Bagian({required this.judul, required this.child, this.aksi});
  final String judul;
  final Widget child;
  final Widget? aksi;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Row(children: [
              Expanded(
                  child: Text(judul.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 11,
                          letterSpacing: .6,
                          fontWeight: FontWeight.w800,
                          color: AppColors.muted))),
              if (aksi != null) aksi!,
            ])),
        Glass(child: child),
      ]);
}

class _Garis extends StatelessWidget {
  const _Garis();
  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, indent: 62, color: Color(0x14000000));
}

/// Baris menu: ikon bertint, judul, keterangan, dan panah / kontrol di kanan
class _Item extends StatelessWidget {
  const _Item(
      {required this.ikon, required this.judul, this.keterangan, this.onTap, this.trailing});
  final IconData ikon;
  final String judul;
  final String? keterangan;
  final VoidCallback? onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(children: [
            Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: AppColors.paleGreen, borderRadius: BorderRadius.circular(11)),
                child: Icon(ikon, size: 19, color: AppColors.primary)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(judul,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text)),
              if (keterangan != null) ...[
                const SizedBox(height: 2),
                Text(keterangan!, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ],
            ])),
            const SizedBox(width: 8),
            trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ])));
}

/// Kepala profil: foto (ketuk untuk ganti/hapus), nama, dan jenis peserta
class _PhotoHeader extends ConsumerStatefulWidget {
  const _PhotoHeader({required this.profile});
  final ParticipantProfile profile;
  @override
  ConsumerState<_PhotoHeader> createState() => _PhotoHeaderState();
}

class _PhotoHeaderState extends ConsumerState<_PhotoHeader> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() task, String done) async {
    setState(() => _busy = true);
    try {
      await task();
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Pilih berkas → editor (geser/zoom/putar/cermin) → unggah
  Future<void> _change() => _edit(() => ref.read(profilePhotoPickerProvider)(), baru: true);

  /// Atur ulang posisi foto yang sudah tersimpan
  Future<void> _adjust() => _edit(
      () => ref.read(profilePhotoDownloaderProvider)(widget.profile.photoUrl!),
      baru: false);

  Future<void> _edit(Future<Uint8List?> Function() source, {required bool baru}) async {
    String? dataUrl;
    try {
      final bytes = await source();
      if (bytes == null || !mounted) return;
      dataUrl = await ref.read(profilePhotoEditorProvider)(context, bytes, baru: baru);
    } on FormatException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
      return;
    }
    if (dataUrl == null) return;
    final photo = dataUrl;
    await _run(
        () => ref.read(participantStoreProvider.notifier).updatePhoto(photo),
        'Foto profil berhasil diperbarui.');
  }

  Future<void> _options() async {
    if (_busy) return;
    if (widget.profile.photoUrl == null) return _change();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: const Color(0xF2FFFFFF),
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
        builder: (sheet) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Foto profil',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  ListTile(
                      leading: const Icon(Icons.photo_library_outlined,
                          color: AppColors.primary),
                      title: const Text('Pilih foto baru'),
                      onTap: () => Navigator.pop(sheet, 'ganti')),
                  ListTile(
                      leading: const Icon(Icons.open_with_rounded,
                          color: AppColors.primary),
                      title: const Text('Atur posisi foto'),
                      subtitle: const Text('Geser, perbesar, putar, atau cerminkan'),
                      onTap: () => Navigator.pop(sheet, 'atur')),
                  ListTile(
                      leading: const Icon(Icons.delete_outline, color: AppColors.red),
                      title: const Text('Hapus foto',
                          style: TextStyle(color: AppColors.red)),
                      onTap: () => Navigator.pop(sheet, 'hapus')),
                ]))));
    if (!mounted) return;
    if (choice == 'ganti') await _change();
    if (choice == 'atur') await _adjust();
    if (choice == 'hapus') {
      await _run(() => ref.read(participantStoreProvider.notifier).removePhoto(),
          'Foto profil dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Column(children: [
      Semantics(
          button: true,
          label: p.photoUrl == null ? 'Unggah foto profil' : 'Ubah foto profil',
          excludeSemantics: true,
          child: GestureDetector(
              onTap: _options,
              child: Stack(clipBehavior: Clip.none, children: [
                Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                              color: Color(0x4010291B),
                              blurRadius: 22,
                              offset: Offset(0, 10),
                              spreadRadius: -8)
                        ]),
                    child: ProfileAvatar(profile: p, size: 104, fontSize: 32)),
                Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                            border: Border.all(color: Colors.white, width: 2.5)),
                        child: _busy
                            ? const Padding(
                                padding: EdgeInsets.all(8),
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.photo_camera_outlined,
                                size: 17, color: Colors.white))),
              ]))),
      const SizedBox(height: 8),
      TextButton.icon(
          onPressed: _busy ? null : _options,
          icon: const Icon(Icons.add_a_photo_outlined, size: 16),
          label: Text(p.photoUrl == null ? 'Unggah foto' : 'Ganti foto')),
      Text(p.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 18, color: AppColors.heading, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      StatusBadge(p.type),
    ]);
  }
}

/// Pengaturan bunyi & getar saat notifikasi baru masuk
class _NotificationSoundTile extends ConsumerWidget {
  const _NotificationSoundTile();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(notificationSoundProvider);
    void ubah(bool v) => ref.read(notificationSoundProvider.notifier).set(v);
    return Semantics(
      toggled: enabled,
      label: 'Bunyi notifikasi',
      excludeSemantics: true,
      child: _Item(
        ikon: enabled ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
        judul: 'Bunyi notifikasi',
        keterangan: enabled ? 'Bunyi & getar saat notifikasi masuk' : 'Notifikasi masuk tanpa bunyi',
        onTap: () => ubah(!enabled),
        trailing: Switch(value: enabled, onChanged: ubah, activeThumbColor: AppColors.primary),
      ),
    );
  }
}
