import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

/// Ubah kata sandi. Mode [forced]: akun baru direset Humas ke kata sandi
/// bawaan, sehingga peserta wajib membuat kata sandi baru sebelum lanjut.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key, this.forced = false});
  final bool forced;

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(participantStoreProvider.notifier)
          .changePassword(_old.text, _new.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kata sandi berhasil diperbarui.')));
      if (!widget.forced && context.canPop()) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _eye() => IconButton(
      tooltip: _show ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
      onPressed: () => setState(() => _show = !_show),
      icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 18));

  @override
  Widget build(BuildContext context) {
    final forced = widget.forced;
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: !forced,
          title: const PageTitle('Ubah Kata Sandi'),
          actions: [
            if (forced)
              TextButton(
                  onPressed: () =>
                      ref.read(participantStoreProvider.notifier).signOut(),
                  child: const Text('Keluar')),
          ]),
      body: SingleChildScrollView(
        padding: padTengah(context, const EdgeInsets.all(20)),
        child: Form(
          key: _form,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InfoNote(
                forced
                    ? 'Akun Anda masih memakai kata sandi bawaan dari Humas UNAND (akun baru atau kata sandi baru direset). Demi keamanan, buat kata sandi baru sebelum melanjutkan.'
                    : 'Gunakan minimal 8 karakter dan jangan memakai kata sandi bawaan.',
                icon: Icons.lock_reset_outlined,
                warning: forced),
            const SizedBox(height: 20),
            if (_error != null) ...[
              InfoNote(_error!, warning: true),
              const SizedBox(height: 16),
            ],
            SurfaceCard(
                child: Column(children: [
              LabeledField(
                  label: forced ? 'Kata Sandi Bawaan' : 'Kata Sandi Lama',
                  controller: _old,
                  hint: forced ? 'Kata sandi dari Humas' : 'Kata sandi saat ini',
                  icon: Icons.lock_outline_rounded,
                  obscure: !_show,
                  suffix: _eye(),
                  validator: (v) =>
                      (v ?? '').isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 16),
              LabeledField(
                  label: 'Kata Sandi Baru',
                  controller: _new,
                  hint: 'Minimal 8 karakter',
                  icon: Icons.key_outlined,
                  obscure: !_show,
                  validator: (v) {
                    final value = v ?? '';
                    if (value.length < 8) return 'Minimal 8 karakter';
                    if (value == 'password123') {
                      return 'Jangan memakai kata sandi bawaan';
                    }
                    if (value == _old.text) {
                      return 'Harus berbeda dari kata sandi lama';
                    }
                    return null;
                  }),
              const SizedBox(height: 16),
              LabeledField(
                  label: 'Ulangi Kata Sandi Baru',
                  controller: _confirm,
                  hint: 'Ketik ulang kata sandi baru',
                  icon: Icons.key_outlined,
                  obscure: !_show,
                  onSubmitted: (_) => _save(),
                  validator: (v) =>
                      v != _new.text ? 'Kata sandi tidak sama' : null),
            ])),
            const SizedBox(height: 20),
            AppButton(_busy ? 'Menyimpan...' : 'Simpan Kata Sandi',
                icon: Icons.check_rounded, onPressed: _busy ? null : _save),
            const SizedBox(height: 12),
            const Text(
                'Setelah disimpan, gunakan kata sandi baru setiap kali masuk.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
        ),
      ),
    );
  }
}
