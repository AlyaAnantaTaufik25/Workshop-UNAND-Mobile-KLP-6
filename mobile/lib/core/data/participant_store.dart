import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../modules/attendance/data/attendance_api_service.dart';
import '../../modules/attendance/providers/attendance_provider.dart';
import '../../modules/auth/data/auth_repository.dart';
import '../../modules/auth/providers/auth_provider.dart';
import '../../modules/certificates/data/certificate_api_service.dart';
import '../../modules/certificates/providers/certificate_provider.dart';
import '../../modules/notifications/data/notification_api_service.dart';
import '../../modules/notifications/providers/notification_provider.dart';
import '../../modules/registrations/data/registration_api_service.dart';
import '../../modules/registrations/providers/registration_provider.dart';
import '../../modules/workshops/data/workshop_api_service.dart';
import '../../modules/workshops/providers/workshop_provider.dart';
import '../network/api_call.dart';
import '../network/api_exceptions.dart';
import '../network/network_providers.dart';
import '../push/push_service.dart';
import '../storage/offline_cache.dart';
import '../monitoring/monitoring.dart';
import 'participant_models.dart';

export 'participant_models.dart';

/// Seluruh data peserta yang sedang login, dimuat dari backend.
class ParticipantState {
  const ParticipantState({
    this.profile,
    this.workshops = const [],
    this.registrations = const {},
    this.notifications = const [],
    this.certificates = const [],
    this.recommendations = const [],
    this.loading = false,
    this.loaded = false,
    this.error,
  });

  final ParticipantProfile? profile;
  final List<Workshop> workshops;

  /// Pendaftaran aktif (bukan dibatalkan), kunci = slug kegiatan
  final Map<String, Registration> registrations;
  final List<AppNotification> notifications;
  final List<Certificate> certificates;

  /// Rekomendasi kegiatan (kategori yang pernah diikuti & jenis peserta)
  final List<WorkshopRecommendation> recommendations;
  final bool loading, loaded;
  final String? error;

  int get unread => notifications.where((n) => !n.read).length;

  Workshop? workshopById(String id) {
    for (final workshop in workshops) {
      if (workshop.id == id) return workshop;
    }
    return null;
  }

  Registration? registrationFor(String id) => registrations[id];

  Certificate? certificateFor(String workshopId) {
    for (final certificate in certificates) {
      if (certificate.workshopId == workshopId) return certificate;
    }
    return null;
  }

  ParticipantState copyWith({
    ParticipantProfile? profile,
    List<Workshop>? workshops,
    Map<String, Registration>? registrations,
    List<AppNotification>? notifications,
    List<Certificate>? certificates,
    List<WorkshopRecommendation>? recommendations,
    bool? loading,
    bool? loaded,
    String? error,
    bool clearError = false,
  }) =>
      ParticipantState(
        profile: profile ?? this.profile,
        workshops: workshops ?? this.workshops,
        registrations: registrations ?? this.registrations,
        notifications: notifications ?? this.notifications,
        certificates: certificates ?? this.certificates,
        recommendations: recommendations ?? this.recommendations,
        loading: loading ?? this.loading,
        loaded: loaded ?? this.loaded,
        error: clearError ? null : error ?? this.error,
      );
}

/// Notifikasi real-time terakhir (ditampilkan sebagai banner + suara oleh shell)
class RealtimeAlert {
  const RealtimeAlert(this.title, this.message, this.at);
  final String title, message;
  final DateTime at;
}

final realtimeAlertProvider = StateProvider<RealtimeAlert?>((_) => null);

/// Real-time dapat dimatikan (mis. di widget test tanpa server)
final realtimeEnabledProvider = Provider<bool>((_) => true);

/// Pengelola data peserta: autentikasi, katalog, pendaftaran, presensi,
/// sertifikat, dan notifikasi — semuanya melalui backend REST API.
class ParticipantStore extends StateNotifier<ParticipantState> {
  ParticipantStore(this._ref) : super(const ParticipantState()) {
    signedIn.addListener(_onSignedInChanged);
  }

  final Ref _ref;

  AuthRepository get _auth => _ref.read(authRepositoryProvider);
  WorkshopApiService get _workshops => _ref.read(workshopApiServiceProvider);
  RegistrationApiService get _registrations =>
      _ref.read(registrationApiServiceProvider);
  AttendanceApiService get _attendance =>
      _ref.read(attendanceApiServiceProvider);
  CertificateApiService get _certificates =>
      _ref.read(certificateApiServiceProvider);
  NotificationApiService get _notifications =>
      _ref.read(notificationApiServiceProvider);

  @override
  void dispose() {
    _stopRealtime();
    signedIn.removeListener(_onSignedInChanged);
    super.dispose();
  }

  // ───────────────────────── Real-time (SSE) ─────────────────────────

  StreamSubscription<String>? _rtSub;
  Timer? _rtRetry, _rtPoll, _rtDebounce;
  bool _rtActive = false;

  void _startRealtime() {
    if (_rtActive || !_ref.read(realtimeEnabledProvider)) return;
    _rtActive = true;
    // Di browser, Dio tidak dapat membaca aliran SSE → periksa berkala
    if (kIsWeb) {
      _rtPoll = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
      return;
    }
    _connectRealtime();
  }

  Future<void> _connectRealtime() async {
    if (!_rtActive || !mounted) return;
    try {
      final dio = _ref.read(dioClientProvider).dio;
      final res = await dio.get<ResponseBody>('/notifications/stream',
          options: Options(
              responseType: ResponseType.stream,
              receiveTimeout: const Duration(minutes: 2),
              headers: {'Accept': 'text/event-stream'}));
      var event = 'message';
      _rtSub = res.data!.stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        if (line.startsWith('event:')) {
          event = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          _onRealtime(event, line.substring(5).trim());
        } else if (line.isEmpty) {
          event = 'message';
        }
      },
              onDone: _reconnectRealtime,
              onError: (_) => _reconnectRealtime(),
              cancelOnError: true);
    } catch (_) {
      _reconnectRealtime();
    }
  }

  void _reconnectRealtime() {
    _rtSub = null;
    if (!_rtActive) return;
    _rtRetry?.cancel();
    _rtRetry = Timer(const Duration(seconds: 5), _connectRealtime);
  }

  void _stopRealtime() {
    _rtActive = false;
    _rtSub?.cancel();
    _rtSub = null;
    _rtRetry?.cancel();
    _rtPoll?.cancel();
    _rtDebounce?.cancel();
  }

  void _onRealtime(String event, String data) {
    if (event == 'notification') {
      Map<String, dynamic> payload = const {};
      try {
        payload = jsonMap(jsonDecode(data));
      } catch (_) {}
      if (mounted) {
        _ref.read(realtimeAlertProvider.notifier).state = RealtimeAlert(
            jsonString(payload['judul'], 'Notifikasi baru'),
            jsonString(payload['deskripsi']),
            DateTime.now());
      }
    }
    if (event == 'notification' || event == 'change') {
      // Banyak perubahan beruntun digabung menjadi satu muat ulang
      _rtDebounce?.cancel();
      _rtDebounce = Timer(const Duration(milliseconds: 400), () => refresh());
    }
  }

  /// Token ditolak server (401) → kosongkan data; router kembali ke login.
  void _onSignedInChanged() {
    if (!signedIn.value) _stopRealtime();
    if (!signedIn.value && mounted && state.profile != null) {
      state = const ParticipantState();
    }
  }

  void _update(ParticipantState next) {
    if (mounted) state = next;
  }

  /// Hanya terapkan perubahan bila store masih hidup (mis. belum logout/dispose)
  void _patch(ParticipantState Function(ParticipantState current) change) {
    if (mounted) state = change(state);
  }

  void _startSession(ParticipantProfile profile) {
    _update(ParticipantState(profile: profile));
    signedIn.value = true;
    _startRealtime();
    // Push notification (bila Firebase dikonfigurasi) — tidak memblokir login
    unawaited(PushService.daftarkan(_ref.read(dioClientProvider).dio));
    Monitoring.setPengguna(id: profile.id, role: profile.role);
  }

  // ───────────────────────── Autentikasi ─────────────────────────

  /// Memulihkan sesi tersimpan. `true` bila peserta masih login.
  Future<bool> restoreSession() async {
    final profile = await _auth.restoreSession();
    if (profile == null) return false;
    _startSession(profile);
    await refresh();
    return true;
  }

  Future<void> signIn(String email, String password) async {
    final profile = await _auth.login(email, password);
    _startSession(profile);
    await refresh();
  }

  Future<void> signOut() async {
    _stopRealtime();
    // Lepas perangkat dari push selagi sesi masih berlaku, lalu hapus data offline pribadi
    await PushService.lepas(_ref.read(dioClientProvider).dio);
    await _auth.logout();
    await OfflineCache.bersihkan();
    _update(const ParticipantState());
    signedIn.value = false;
    Monitoring.setPengguna();
  }

  /// Data peserta dikunci (hanya Humas yang dapat mengubah);
  /// peserta hanya dapat mengganti foto profil & kata sandi.
  Future<void> updatePhoto(String dataUrl) async {
    final profile = await _auth.updatePhoto(dataUrl);
    _patch((s) => s.copyWith(profile: profile));
  }

  Future<void> removePhoto() async {
    final profile = await _auth.removePhoto();
    _patch((s) => s.copyWith(profile: profile));
  }

  // ───────────────────────── Data ─────────────────────────

  /// Ganti kata sandi; tanda "wajib ganti sandi" dihapus setelah berhasil.
  Future<void> changePassword(String oldPassword, String newPassword) async {
    await _auth.changePassword(oldPassword, newPassword);
    final profile = state.profile;
    if (profile != null) {
      _patch((s) => s.copyWith(profile: profile.withPasswordChanged()));
    }
  }

  /// Memuat ulang seluruh data peserta dari server.
  Future<void> refresh() async {
    if (!mounted || state.profile == null) return;
    _patch((s) => s.copyWith(loading: true, clearError: true));
    try {
      final results = await Future.wait<Object>([
        _workshops.getWorkshops(),
        _notifications.getNotifications(),
        _certificates.getMyCertificates(),
      ]);
      if (!mounted || state.profile == null) return;
      final items = results[0] as List<WorkshopWithRegistration>;
      _patch((s) => s.copyWith(
            workshops: [for (final item in items) item.workshop],
            registrations: {
              for (final item in items)
                if (item.registration?.isActive ?? false)
                  item.workshop.id: item.registration!,
            },
            notifications: results[1] as List<AppNotification>,
            certificates: results[2] as List<Certificate>,
            loading: false,
            loaded: true,
          ));
      unawaited(_loadRecommendations());
      unawaited(_simpanSertifikatOffline());
    } on ApiException catch (e) {
      _patch((s) => s.copyWith(loading: false, loaded: true, error: e.message));
    }
  }

  /// Rekomendasi bersifat pelengkap: kegagalan tidak mengganggu katalog.
  Future<void> _loadRecommendations() async {
    try {
      final items = await _workshops.getRecommendations();
      _patch((s) => s.copyWith(recommendations: items));
    } on ApiException {
      // abaikan
    }
  }

  /// Simpan PDF sertifikat ke perangkat (sekali per sertifikat) agar bisa dibuka tanpa internet.
  bool _menyimpanPdf = false;
  Future<void> _simpanSertifikatOffline() async {
    if (kIsWeb || _menyimpanPdf || !OfflineCache.siap) return;
    _menyimpanPdf = true;
    try {
      for (final c in state.certificates) {
        if (!mounted || state.profile == null) break;
        if (c.code.isEmpty ||
            OfflineCache.pdfTersimpan.value.contains(c.code)) {
          continue;
        }
        try {
          final bytes = await _certificates.downloadCertificatePdf(c.code,
              prefetch: true);
          await OfflineCache.simpanPdf(c.code, bytes);
        } on ApiException {
          break; // jaringan bermasalah — coba lagi pada muat ulang berikutnya
        }
      }
    } finally {
      _menyimpanPdf = false;
    }
  }

  /// Menerapkan detail satu kegiatan terbaru dari respons server.
  void _apply(WorkshopWithRegistration item) {
    if (!mounted) return;
    final workshops = [...state.workshops];
    final index = workshops.indexWhere((w) => w.id == item.workshop.id);
    if (index >= 0) {
      workshops[index] = item.workshop;
    } else {
      workshops.add(item.workshop);
    }
    final registrations = {...state.registrations};
    final registration = item.registration;
    if (registration != null && registration.isActive) {
      registrations[item.workshop.id] = registration;
    } else {
      registrations.remove(item.workshop.id);
    }
    _update(state.copyWith(
        workshops: workshops, registrations: Map.unmodifiable(registrations)));
  }

  Future<void> _reloadNotifications() async {
    try {
      final notifications = await _notifications.getNotifications();
      _patch((s) => s.copyWith(notifications: notifications));
    } on ApiException {
      // notifikasi bersifat pelengkap; abaikan kegagalan sementara
    }
  }

  // ───────────────────────── Pendaftaran ─────────────────────────

  /// Mendaftar kegiatan. Mengembalikan pendaftaran (ditolak server bila
  /// kuota penuh).
  Future<Registration?> registerWorkshop(String workshopId,
      {Map<String, dynamic>? answers}) async {
    final result =
        await _registrations.registerToWorkshop(workshopId, answers: answers);
    _apply(result);
    unawaited(_reloadNotifications());
    return result.registration;
  }

  /// Melengkapi / mengubah jawaban form pendaftaran kustom.
  Future<void> submitRegistrationForm(
      String workshopId, Map<String, dynamic> answers) async {
    final registration = state.registrationFor(workshopId);
    if (registration == null) {
      throw const ApiException(message: 'Pendaftaran tidak ditemukan.');
    }
    _apply(await _registrations.updateAnswers(registration.id, answers));
  }

  Future<void> cancelRegistration(String workshopId) async {
    final registration = state.registrationFor(workshopId);
    if (registration == null) {
      throw const ApiException(message: 'Pendaftaran tidak ditemukan.');
    }
    _apply(await _registrations.cancelRegistration(registration.id));
  }

  // ───────────────────────── Presensi ─────────────────────────

  /// Presensi offline (kode QR + lokasi). Error membawa `state` dari server.
  Future<void> checkIn(String workshopId,
      {String? code, DevicePosition? position}) async {
    _apply(await _attendance.checkIn(
      workshopId: workshopId,
      code: code,
      latitude: position?.latitude,
      longitude: position?.longitude,
      accuracy: position?.accuracy,
      mocked: position?.mocked ?? false,
      positionTime: position?.timestamp,
    ));
  }

  /// Absensi online (unggah bukti kehadiran untuk sesi [tanggal]).
  Future<void> uploadEvidence(String workshopId, ScreenshotEvidence evidence,
      {String? tanggal}) async {
    _apply(await _attendance.uploadEvidence(
        workshopId: workshopId, evidence: evidence, tanggal: tanggal));
  }

  // ───────────────────────── Notifikasi ─────────────────────────

  /// Tandai satu ([id]) atau semua notifikasi dibaca.
  Future<void> markRead(int? id) async {
    final previous = state.notifications;
    _update(state.copyWith(
        notifications: previous
            .map((n) => id == null || n.id == id ? n.markRead() : n)
            .toList()));
    try {
      await _notifications.markRead(id: id);
    } on ApiException {
      _patch((s) => s.copyWith(notifications: previous));
    }
  }

  // ───────────────────────── Sertifikat ─────────────────────────

  /// Byte PDF resmi sertifikat (salinan di perangkat bila ada, bila tidak diunduh
  /// lalu disimpan) — dipakai untuk pratinjau agar sama persis dengan template.
  Future<Uint8List> certificatePdfBytes(Certificate certificate) async {
    final cached = OfflineCache.pdf(certificate.code);
    if (cached != null) return cached;
    final bytes = await _certificates.downloadCertificatePdf(certificate.code);
    unawaited(OfflineCache.simpanPdf(certificate.code, bytes));
    return bytes;
  }

  /// Mengunduh PDF resmi lalu membukanya. Mengembalikan lokasi berkas.
  /// Tanpa internet, salinan yang tersimpan di perangkat yang dibuka.
  Future<String> downloadCertificate(Certificate certificate) async {
    Uint8List bytes;
    try {
      bytes = await _certificates.downloadCertificatePdf(certificate.code);
      unawaited(OfflineCache.simpanPdf(certificate.code, bytes));
    } on NetworkException {
      final cached = OfflineCache.pdf(certificate.code);
      if (cached == null) rethrow;
      bytes = cached;
    }
    final safe = certificate.number.replaceAll(RegExp(r'[^\w.-]+'), '-');
    return _ref.read(certificateFileSaverProvider)(
        'Sertifikat-$safe.pdf', bytes);
  }

  Future<CertificateVerification> verifyCertificate(String number) =>
      _certificates.verifyCertificate(number);
}

final participantStoreProvider =
    StateNotifierProvider<ParticipantStore, ParticipantState>(
        (ref) => ParticipantStore(ref));
