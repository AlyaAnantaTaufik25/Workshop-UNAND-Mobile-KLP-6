import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/env.dart';
import '../../../core/config/server_config.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../../../routing/app_router.dart';
import '../providers/auth_provider.dart';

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
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: UnandBrand(onDark: true))),
                    IconButton(
                        tooltip: 'Alamat server',
                        color: Colors.white,
                        icon: const Icon(Icons.dns_outlined, size: 20),
                        onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) => const _ServerDialog())),
                  ]),
                  const SizedBox(height: 34),
                  const Text('Selamat Datang',
                      style: TextStyle(
                          fontSize: 30,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6,
                          color: Colors.white)),
                  const SizedBox(height: 6),
                  const Text('Belajar, berkembang, bersertifikat.',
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
                                onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (_) => _LupaSandiDialog(
                                        nimAwal: _email.text,
                                        kirim: (nim) => ref
                                            .read(authApiServiceProvider)
                                            .requestPasswordReset(nim))),
                                child: const Text('Lupa kata sandi?'))),
                        const SizedBox(height: 4),
                        AppButton(_busy ? 'Memproses...' : 'Masuk',
                            onPressed: _busy || _restoring ? null : _signIn),
                      ])),
                ]),
              )),
          SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: ValueListenableBuilder<String?>(
                      valueListenable: ServerConfig.override,
                      builder: (_, server, __) => Column(children: [
                            const Text('© Universitas Andalas',
                                style: TextStyle(
                                    color: AppColors.muted, fontSize: 11)),
                            if (server != null)
                              Text('Server: ${Uri.parse(server).host}',
                                  style: const TextStyle(
                                      color: AppColors.muted, fontSize: 10)),
                          ])))),
        ])),
      );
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

/// Pengaturan alamat server: link tunnel/hosting baru cukup dimasukkan di sini,
/// APK tidak perlu di-build ulang. Alamat diuji lewat `/health` sebelum disimpan.
class _ServerDialog extends StatefulWidget {
  const _ServerDialog();
  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _url = TextEditingController(
      text: ServerConfig.override.value ?? Env.defaultApiBaseUrl);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final base = ServerConfig.normalisasi(_url.text);
    if (base == null) {
      setState(() => _error = 'Alamat tidak valid. Contoh: https://contoh.trycloudflare.com');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10)))
          .get('$base${ApiEndpoints.health}');
      await ServerConfig.simpan(base == Env.defaultApiBaseUrl ? null : base);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
            SnackBar(content: Text('Server diatur: ${Uri.parse(base).host}')));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Server tidak dapat dihubungi. Periksa alamat & koneksi internet.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bawaan() async {
    await ServerConfig.simpan(null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: const Icon(Icons.dns_outlined, color: AppColors.primary, size: 30),
        title: const Text('Alamat server',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'Isi alamat server SERTA dari panitia (mis. link tunnel atau domain hosting).',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.5)),
          const SizedBox(height: 16),
          if (_error != null) ...[
            InfoNote(_error!, warning: true),
            const SizedBox(height: 12),
          ],
          LabeledField(
              label: 'Alamat server',
              controller: _url,
              hint: 'https://contoh.trycloudflare.com',
              icon: Icons.link_rounded,
              keyboardType: TextInputType.url,
              onSubmitted: (_) => _simpan()),
          const SizedBox(height: 6),
          const Text('Bawaan: ${Env.defaultApiBaseUrl}',
              style: TextStyle(fontSize: 11, color: AppColors.muted)),
        ]),
        actions: [
          if (ServerConfig.override.value != null)
            TextButton(
                onPressed: _busy ? null : _bawaan,
                child: const Text('Pakai bawaan')),
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('Batal')),
          FilledButton(
              onPressed: _busy ? null : _simpan,
              child: Text(_busy ? 'Menguji...' : 'Simpan')),
        ],
      );
}
