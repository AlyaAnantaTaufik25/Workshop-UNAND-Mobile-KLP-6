import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../../routing/app_router.dart';
import '../providers/auth_provider.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _visible = false;
  bool _busy = false;
  bool _restoring = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Pulihkan sesi tersimpan; router berpindah otomatis bila masih berlaku
    Future.microtask(() async {
      try {
        await ref.read(participantStoreProvider.notifier).restoreSession();
      } catch (e) {
        if (mounted) setState(() => _error = errorMessage(e));
      } finally {
        if (mounted) setState(() => _restoring = false);
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(participantStoreProvider.notifier)
          .signIn(_email.text, _password.text);
      if (mounted) {
        final from = GoRouterState.of(context).uri.queryParameters['from'];
        context.go(safeReturnPath(from) ?? '/workshops');
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final atas = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      // Isi mengisi tinggi layar penuh: kepala foto di atas, kartu menindih kepala,
      // dan catatan kaki menempel di bawah; bila keyboard muncul, halaman bisa digulir.
      body: CustomScrollView(slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: double.infinity,
                padding: padTengah(context, EdgeInsets.fromLTRB(24, atas + 28, 24, 72), maks: 560),
                // Sama dengan panel kiri login web: foto + gradasi hijau
                decoration: const BoxDecoration(
                  color: Color(0xFF14532D),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                  image: DecorationImage(
                      image: AssetImage('assets/images/rektorat-unand.jpg'),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(Color(0xB30A2E1A), BlendMode.srcOver)),
                ),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UnandBrand(onDark: true),
                  SizedBox(height: 36),
                  Text('Selamat Datang',
                      style: TextStyle(
                          fontSize: 30,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6,
                          color: Colors.white)),
                  SizedBox(height: 8),
                  Text('Masuk untuk mendaftar kegiatan, mengisi presensi, dan mengunduh sertifikat.',
                      style: TextStyle(fontSize: 14, height: 1.45, color: Color(0xFFDCF1E3))),
                ]),
              ),
            ]),
            Transform.translate(
              offset: const Offset(0, -44),
              child: Container(
                margin: padTengah(context, const EdgeInsets.symmetric(horizontal: 16), maks: 520),
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE3EAE6)),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1F0A2E1A), offset: Offset(0, 14), blurRadius: 32, spreadRadius: -8),
                  ],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Masuk ke akun',
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.heading)),
                  const SizedBox(height: 4),
                  const Text('Gunakan NIM dan kata sandi akun peserta Anda.',
                      style: TextStyle(fontSize: 13, color: AppColors.muted)),
                  const SizedBox(height: 20),
                  if (_restoring)
                    const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: LinearProgressIndicator(minHeight: 2)),
                  if (_error != null) ...[
                    InfoNote(_error!, warning: true),
                    const SizedBox(height: 16),
                  ],
                  Form(
                      key: _form,
                      child: Column(children: [
                        LabeledField(
                            label: 'NIM',
                            controller: _email,
                            hint: 'mis. 2311522008',
                            icon: Icons.badge_outlined,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            validator: validateNim),
                        const SizedBox(height: 16),
                        LabeledField(
                            label: 'Kata Sandi',
                            controller: _password,
                            hint: 'Kata sandi akun Anda',
                            icon: Icons.lock_outline_rounded,
                            obscure: !_visible,
                            validator: requiredValue,
                            onSubmitted: (_) => _signIn(),
                            suffix: IconButton(
                                tooltip: _visible ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
                                onPressed: () => setState(() => _visible = !_visible),
                                icon: Icon(
                                    _visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    size: 18))),
                        Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                                onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (_) => _LupaSandiDialog(
                                        nimAwal: _email.text,
                                        kirim: (nim) => ref.read(authApiServiceProvider).requestPasswordReset(nim))),
                                child: const Text('Lupa kata sandi?'))),
                        const SizedBox(height: 4),
                        AppButton(_busy ? 'Memproses...' : 'Masuk',
                            onPressed: _busy || _restoring ? null : _signIn),
                      ])),
                ]),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.verified_user_outlined, size: 18, color: AppColors.primary),
                SizedBox(width: 10),
                Expanded(
                    child: Text('Belum punya akun atau lupa NIM terdaftar? Hubungi Humas UNAND.',
                        style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.muted))),
              ]),
            ),
            const Spacer(),
            const SafeArea(
                top: false,
                child: Padding(
                    padding: EdgeInsets.fromLTRB(0, 24, 0, 18),
                    child: Text('© Universitas Andalas',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 11)))),
          ]),
        ),
      ]),
    );
  }
}

/// Lupa kata sandi: kirim permintaan reset ke Humas (sama seperti di web).
/// Humas mendapat notifikasi, mereset kata sandi, lalu peserta masuk dengan
/// kata sandi bawaan dan diminta membuat kata sandi baru.
class _LupaSandiDialog extends StatefulWidget {
  const _LupaSandiDialog({required this.nimAwal, required this.kirim});
  final String nimAwal;
  final Future<String> Function(String nim) kirim;
  @override
  State<_LupaSandiDialog> createState() => _LupaSandiDialogState();
}

class _LupaSandiDialogState extends State<_LupaSandiDialog> {
  final _form = GlobalKey<FormState>();
  late final _nim = TextEditingController(text: widget.nimAwal);
  bool _busy = false;
  String? _pesan;
  String? _error;

  @override
  void dispose() {
    _nim.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pesan = await widget.kirim(_nim.text);
      if (mounted) setState(() => _pesan = pesan.isEmpty ? 'Permintaan terkirim ke Humas UNAND.' : pesan);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: Icon(
            _pesan == null
                ? Icons.lock_reset_rounded
                : Icons.mark_email_read_outlined,
            color: AppColors.primary,
            size: 30),
        title: Text(_pesan == null ? 'Lupa kata sandi?' : 'Permintaan terkirim',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: _pesan != null
            ? Text(_pesan!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, height: 1.5))
            : Form(
                key: _form,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text(
                      'Masukkan NIM Anda. Permintaan reset dikirim ke Humas UNAND; setelah direset, masuk dengan kata sandi bawaan dari Humas lalu buat kata sandi baru.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, height: 1.5)),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    InfoNote(_error!, warning: true),
                    const SizedBox(height: 12),
                  ],
                  LabeledField(
                      label: 'NIM',
                      controller: _nim,
                      hint: 'mis. 2311522008',
                      icon: Icons.badge_outlined,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      validator: validateNim,
                      onSubmitted: (_) => _kirim()),
                ])),
        actions: _pesan != null
            ? [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Tutup')),
              ]
            : [
                TextButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: const Text('Batal')),
                FilledButton(
                    onPressed: _busy ? null : _kirim,
                    child: Text(_busy ? 'Mengirim...' : 'Kirim permintaan')),
              ],
      );
}
