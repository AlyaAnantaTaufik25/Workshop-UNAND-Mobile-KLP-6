import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../../routing/app_router.dart';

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
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: SingleChildScrollView(
            child: Column(children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
                24, MediaQuery.paddingOf(context).top + 26, 24, 46),
            // Sama dengan panel kiri login web: foto + gradasi hijau
            decoration: const BoxDecoration(
              color: Color(0xFF14532D),
              image: DecorationImage(
                  image: AssetImage('assets/images/rektorat-unand.jpg'),
                  fit: BoxFit.cover,
                  colorFilter:
                      ColorFilter.mode(Color(0xB30A2E1A), BlendMode.srcOver)),
            ),
            child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UnandBrand(onDark: true),
                  SizedBox(height: 34),
                  Text('Selamat Datang',
                      style: TextStyle(
                          fontSize: 30,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6,
                          color: Colors.white)),
                  SizedBox(height: 6),
                  Text('Belajar, berkembang, bersertifikat.',
                      style: TextStyle(fontSize: 15, color: Color(0xFFDCF1E3))),
                ]),
          ),
          Transform.translate(
              offset: const Offset(0, -18),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 26),
                decoration: BoxDecoration(
                    color: const Color(0xD9FFFFFF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xC7FFFFFF)),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x140F172A),
                          offset: Offset(0, 12),
                          blurRadius: 30)
                    ]),
                child: Column(children: [
                  const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Masuk ke akun',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.heading))),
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
                            label: 'Email',
                            controller: _email,
                            hint: 'nama@email.com',
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            validator: validateEmail),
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
                                tooltip: _visible
                                    ? 'Sembunyikan kata sandi'
                                    : 'Tampilkan kata sandi',
                                onPressed: () =>
                                    setState(() => _visible = !_visible),
                                icon: Icon(
                                    _visible
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 18))),
                        Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                                onPressed: () => _forgotPassword(context),
                                child: const Text('Lupa kata sandi?'))),
                        const SizedBox(height: 4),
                        AppButton(_busy ? 'Memproses...' : 'Masuk',
                            onPressed: _busy || _restoring ? null : _signIn),
                      ])),
                ]),
              )),
          const SafeArea(
              top: false,
              child: Padding(
                  padding: EdgeInsets.only(bottom: 20),
                  child: Text('© Universitas Andalas',
                      style:
                          TextStyle(color: AppColors.muted, fontSize: 11)))),
        ])),
      );
}

/// Kontak Humas untuk reset kata sandi
const _humasEmail = 'humas@unand.ac.id';
const _humasPhone = '0751 71181';

Future<void> _forgotPassword(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.support_agent_outlined,
              color: AppColors.primary, size: 30),
          title: const Text('Lupa kata sandi?',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: const Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
                'Hubungi Humas UNAND untuk mereset kata sandi. Setelah direset, masuk dengan kata sandi bawaan dari Humas lalu buat kata sandi baru.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.5)),
            SizedBox(height: 16),
            _ContactRow(icon: Icons.mail_outline_rounded, value: _humasEmail),
            SizedBox(height: 8),
            _ContactRow(icon: Icons.phone_outlined, value: _humasPhone),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          ],
        ));

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.icon, required this.value});
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
          color: AppColors.paleGreen,
          borderRadius: BorderRadius.circular(AppTheme.radius)),
      child: Row(children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary))),
        IconButton(
            tooltip: 'Salin',
            icon: const Icon(Icons.copy_rounded, size: 17),
            color: AppColors.primary,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('$value disalin')));
            }),
      ]));
}
