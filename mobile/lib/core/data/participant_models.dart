import 'dart:typed_data';

import '../config/env.dart';
import '../network/api_call.dart';
import '../utils/id_date.dart';

/// Model data peserta yang dipetakan dari respons backend
/// (lihat `workshops.serializer.js`, `auth.service.js`,
/// `certificates.serializer.js` pada backend).

enum WorkshopPhase { upcoming, ongoing, finished }

enum WorkshopStatus { open, full, notOpen, closed }

enum AttendanceStatus {
  pending('Belum Presensi'),
  submitted('Menunggu Verifikasi'),
  present('Hadir'),
  rejected('Bukti Ditolak'),
  absent('Tidak Hadir');

  const AttendanceStatus(this.label);
  final String label;

  /// Status presensi dari backend: pending | present | rejected | absent
  static AttendanceStatus fromApi(String? value) => switch (value) {
        'pending' => AttendanceStatus.submitted,
        'present' => AttendanceStatus.present,
        'rejected' => AttendanceStatus.rejected,
        'absent' => AttendanceStatus.absent,
        _ => AttendanceStatus.pending,
      };

  /// Peserta masih boleh mengirim presensi (belum ada / bukti ditolak)
  bool get canSubmit =>
      this == AttendanceStatus.pending || this == AttendanceStatus.rejected;
}

enum AttendanceWindow { notOpen, open, closed }

class WorkshopDay {
  const WorkshopDay(
      {required this.id,
      required this.date,
      required this.time,
      this.window = AttendanceWindow.notOpen});

  /// Tanggal ISO `YYYY-MM-DD` (sama dengan `tanggal` presensi di backend)
  final String id;
  final String date, time;
  final AttendanceWindow window;
}

class ScreenshotEvidence {
  ScreenshotEvidence({required this.name, required Uint8List bytes})
      : bytes = bytes.asUnmodifiableView();
  final String name;
  final Uint8List bytes;

  String get mimeType =>
      name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
}

class DayAttendance {
  const DayAttendance(this.status,
      {this.evidenceName, this.evidenceUrl, this.reason});
  final AttendanceStatus status;
  final String? evidenceName, evidenceUrl, reason;

  factory DayAttendance.fromJson(Map<String, dynamic> json) => DayAttendance(
        AttendanceStatus.fromApi(jsonStringOrNull(json['status'])),
        evidenceName: jsonStringOrNull(json['fileName']),
        evidenceUrl: Env.resolveMediaUrl(jsonStringOrNull(json['fileUrl'])),
        reason: jsonStringOrNull(json['reason']),
      );
}

enum WorkshopDelivery {
  online('Online'),
  offline('Offline');

  const WorkshopDelivery(this.label);
  final String label;
}

class Workshop {
  const Workshop(
      {required this.id,
      this.dbId,
      required this.kind,
      required this.delivery,
      required this.title,
      required this.theme,
      required this.description,
      required this.speaker,
      required this.organizer,
      required this.date,
      required this.shortDate,
      required this.time,
      required this.location,
      required this.room,
      required this.target,
      required this.benefits,
      required this.registrationPeriod,
      required this.image,
      this.capacity,
      this.remaining,
      this.status = WorkshopStatus.open,
      this.phase = WorkshopPhase.upcoming,
      this.cancelled = false,
      this.meetingUrl,
      this.meetingAvailableFrom,
      this.latitude,
      this.longitude,
      this.proofAfterEvent = false,
      this.proofDeadline,
      this.attendanceClosesAt,
      this.startDate,
      this.endDate,
      this.sessions = const [],
      this.registrationForm = const [],
      this.allowGroup = true,
      this.ignoreLocation = false,
      required this.days});

  /// Pertanyaan tambahan form pendaftaran (dibuat Humas/Mitra per kegiatan)
  final List<RegistrationQuestion> registrationForm;

  /// Kegiatan menerima pendaftaran rombongan
  final bool allowGroup;

  /// Mode uji (diatur Humas): presensi tidak memeriksa radius lokasi
  final bool ignoreLocation;

  /// Jadwal per sesi (1 sesi per hari) — jam & judul dapat berbeda tiap sesi
  final List<WorkshopSession> sessions;

  bool get isMultiSession => sessions.length > 1;

  /// Slug kegiatan — dipakai sebagai id di aplikasi dan diterima backend
  /// pada seluruh endpoint (`:id` boleh berupa id angka atau slug).
  final String id;
  final int? dbId;
  final String kind,
      title,
      theme,
      description,
      speaker,
      organizer,
      date,
      shortDate,
      time,
      location,
      room,
      target,
      registrationPeriod,
      image;
  final List<String> benefits;
  final int? capacity, remaining;
  final WorkshopStatus status;
  final WorkshopPhase phase;
  final WorkshopDelivery delivery;
  final bool cancelled;
  final String? meetingUrl;

  /// Tanggal (H-1) tautan rapat mulai dibagikan ke peserta terdaftar
  final DateTime? meetingAvailableFrom;
  final double? latitude, longitude;
  final List<WorkshopDay> days;

  /// Kegiatan online sudah selesai, tetapi peserta masih bisa mengisi absensi
  /// dengan mengunggah bukti kehadiran (backend: `buktiOnline.dibuka`).
  final bool proofAfterEvent;

  /// Batas akhir pengiriman bukti setelah kegiatan selesai
  final DateTime? proofDeadline;

  /// Kegiatan online: absensi tutup otomatis tepat pada jam selesai kegiatan
  /// (backend: `buktiOnline.batas` saat absensi dibuka).
  final DateTime? attendanceClosesAt;

  /// Tanggal mulai & selesai kegiatan (untuk filter tanggal di katalog)
  final DateTime? startDate, endDate;

  bool get isOnline => delivery == WorkshopDelivery.online;

  /// Kuota masih tersisa (atau tidak terbatas)
  bool get hasSeats => capacity == null || (remaining ?? 0) > 0;

  bool get attendanceOpen =>
      days.any((day) => day.window == AttendanceWindow.open);
  bool get canRegister => status == WorkshopStatus.open;
  bool get hasGeofence =>
      latitude != null && longitude != null && !ignoreLocation;

  String get registrationLabel => switch (status) {
        WorkshopStatus.open => 'Pendaftaran Terbuka',
        WorkshopStatus.full => 'Kuota Penuh',
        WorkshopStatus.notOpen => 'Pendaftaran Belum Dibuka',
        WorkshopStatus.closed =>
          cancelled ? 'Kegiatan Dibatalkan' : 'Pendaftaran Ditutup',
      };

  static const onlineLinkNotice =
      'Tautan pertemuan dibagikan kepada peserta terdaftar mulai H-1 kegiatan.';

  /// Keterangan kapan tautan rapat tersedia (dipakai sebelum H-1)
  String get meetingNotice => meetingAvailableFrom == null
      ? onlineLinkNotice
      : 'Tautan pertemuan tersedia untuk peserta terdaftar mulai ${IdDate.long(meetingAvailableFrom!)}.';

  factory Workshop.fromJson(Map<String, dynamic> json) {
    final start =
        IdDate.parse(jsonStringOrNull(json['tanggalMulai'])) ?? DateTime.now();
    var end = IdDate.parse(jsonStringOrNull(json['tanggalSelesai'])) ?? start;
    if (end.isBefore(start)) end = start;

    final apiStatus = jsonString(json['status']);
    final cancelled = apiStatus == 'dibatalkan' || json['cancelled'] == true;
    final completed = apiStatus == 'selesai' || json['completed'] == true;
    final registrationState = jsonString(json['registrationState'], 'open');
    final capacity = jsonInt(json['kuota']);
    final remaining = capacity == null ? null : jsonInt(json['remaining']);

    final WorkshopStatus status;
    if (cancelled || completed || registrationState == 'closed') {
      status = WorkshopStatus.closed;
    } else if (registrationState == 'not-open') {
      status = WorkshopStatus.notOpen;
    } else if (capacity != null && (remaining ?? 0) <= 0) {
      status = WorkshopStatus.full;
    } else {
      status = WorkshopStatus.open;
    }

    final phase = cancelled || completed
        ? WorkshopPhase.finished
        : apiStatus == 'berlangsung'
            ? WorkshopPhase.ongoing
            : WorkshopPhase.upcoming;

    final startTime = jsonStringOrNull(json['waktuMulai']);
    final endTime = jsonStringOrNull(json['waktuSelesai']);
    final time = startTime != null
        ? '${startTime.replaceAll(':', '.')}–${(endTime ?? '').replaceAll(':', '.')} WIB'
        : jsonString(json['time'], '-');

    // Jendela presensi per hari: backend hanya menerima presensi untuk
    // `attendanceDate` (hari ini bila dalam rentang kegiatan) saat sesi dibuka.
    final attendanceState = jsonString(json['attendanceState'], 'not-open');
    final attendanceDate =
        jsonStringOrNull(json['attendanceDate']) ?? IdDate.iso(start);
    // Kegiatan online selesai: absensi dengan unggah bukti dibuka untuk hari terakhir
    final bukti = json['buktiOnline'];
    final proofAfterEvent = jsonString(json['mode']) == 'online' &&
        !cancelled &&
        attendanceState != 'open' &&
        bukti is Map &&
        bukti['dibuka'] == true;
    final proofDay =
        proofAfterEvent ? jsonStringOrNull(bukti['tanggal']) : null;
    final proofDeadline = proofAfterEvent
        ? DateTime.tryParse(jsonString(bukti['batas']))?.toLocal()
        : null;
    final attendanceClosesAt = jsonString(json['mode']) == 'online' &&
            bukti is Map &&
            bukti['dibuka'] == true
        ? DateTime.tryParse(jsonString(bukti['batas']))?.toLocal()
        : null;
    AttendanceWindow windowFor(String iso) {
      if (cancelled) return AttendanceWindow.closed;
      if (proofDay != null && iso == proofDay) return AttendanceWindow.open;
      if (attendanceState == 'closed') return AttendanceWindow.closed;
      if (attendanceState != 'open') return AttendanceWindow.notOpen;
      final compare = iso.compareTo(attendanceDate);
      if (compare == 0) return AttendanceWindow.open;
      return compare < 0 ? AttendanceWindow.closed : AttendanceWindow.notOpen;
    }

    final days = IdDate.daysBetween(start, end).map((d) {
      final iso = IdDate.iso(d);
      return WorkshopDay(
          id: iso, date: IdDate.long(d), time: time, window: windowFor(iso));
    }).toList();

    final online = jsonString(json['mode']) == 'online';
    final building = jsonString(json['gedung']);
    final description = jsonString(json['deskripsi']).isNotEmpty
        ? jsonString(json['deskripsi'])
        : jsonString(json['description']);

    return Workshop(
      id: jsonString(json['slug']).isNotEmpty
          ? jsonString(json['slug'])
          : jsonString(json['id']),
      dbId: jsonInt(json['id']),
      kind: jsonString(json['jenis'], 'Kegiatan'),
      delivery: online ? WorkshopDelivery.online : WorkshopDelivery.offline,
      title: jsonString(json['nama'], jsonString(json['title'])),
      theme: jsonString(json['tema']),
      description: description,
      speaker: jsonString(json['pemateri']).isNotEmpty
          ? jsonString(json['pemateri'])
          : '-',
      organizer: jsonString(json['penyelenggara'], 'Universitas Andalas'),
      date: days.length > 1
          ? '${IdDate.long(start)} – ${IdDate.long(end)}'
          : IdDate.long(start),
      shortDate: IdDate.shortRange(start, end),
      time: time,
      location: online
          ? 'Online'
          : building.isNotEmpty
              ? building
              : jsonString(json['place'], '-'),
      room: online ? '' : jsonString(json['ruangan']),
      target: jsonString(json['targetPeserta']).isNotEmpty
          ? jsonString(json['targetPeserta'])
          : 'Umum',
      benefits: jsonString(json['manfaat'])
          .split(RegExp(r'[\n;]+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(),
      registrationPeriod: jsonString(json['periodePendaftaran'], '-'),
      image: Env.resolveMediaUrl(jsonStringOrNull(json['image'])) ?? '',
      capacity: capacity,
      remaining: remaining,
      status: status,
      phase: phase,
      cancelled: cancelled,
      meetingUrl: jsonStringOrNull(json['meetingUrl']),
      meetingAvailableFrom:
          IdDate.parse(jsonStringOrNull(json['meetingUrlTersediaMulai'])),
      latitude: jsonDouble(json['latitude']),
      longitude: jsonDouble(json['longitude']),
      proofAfterEvent: proofAfterEvent,
      proofDeadline: proofDeadline,
      attendanceClosesAt: attendanceClosesAt,
      startDate: start,
      endDate: end,
      sessions: [
        for (final s in jsonList(json['jadwalSesi']))
          WorkshopSession.fromJson(jsonMap(s))
      ],
      registrationForm: [
        for (final q in jsonList(json['formPendaftaran']))
          RegistrationQuestion.fromJson(jsonMap(q))
      ].where((q) => q.id.isNotEmpty).toList(growable: false),
      allowGroup: json['izinkanRombongan'] != false,
      ignoreLocation: json['abaikanLokasi'] == true,
      days: days,
    );
  }
}

/// Pertanyaan form pendaftaran kustom (`formPendaftaran[]` dari backend)
class RegistrationQuestion {
  const RegistrationQuestion(
      {required this.id,
      required this.label,
      required this.type,
      this.required = false,
      this.hint,
      this.options = const [],
      this.accept = const ['pdf', 'jpg', 'png']});

  final String id, label;

  /// teks | paragraf | pilihan | centang | ya-tidak | angka | berkas
  final String type;
  final bool required;
  final String? hint;
  final List<String> options;

  /// Jenis berkas diterima (pdf/jpg/png) untuk tipe `berkas`
  final List<String> accept;

  bool get isFile => type == 'berkas';

  factory RegistrationQuestion.fromJson(Map<String, dynamic> json) =>
      RegistrationQuestion(
        id: jsonString(json['id']),
        label: jsonString(json['label']),
        type: jsonString(json['tipe'], 'teks'),
        required: json['wajib'] == true,
        hint: jsonStringOrNull(json['petunjuk']),
        options: [for (final o in jsonList(json['opsi'])) o.toString()],
        accept: jsonList(json['terima']).isEmpty
            ? const ['pdf', 'jpg', 'png']
            : [for (final t in jsonList(json['terima'])) t.toString()],
      );
}

/// Jawaban tersimpan (`jawaban[]` pada pendaftaran saya)
class RegistrationAnswer {
  const RegistrationAnswer(this.questionId, {this.value, this.fileName});
  final String questionId;
  final String? value, fileName;

  factory RegistrationAnswer.fromJson(Map<String, dynamic> json) =>
      RegistrationAnswer(jsonString(json['questionId']),
          value: jsonStringOrNull(json['jawaban']),
          fileName: jsonStringOrNull(jsonMap(json['berkas'])['nama']));
}

/// Berkas yang dipilih peserta untuk pertanyaan bertipe `berkas`
class AnswerFile {
  AnswerFile({required this.name, required Uint8List bytes})
      : bytes = bytes.asUnmodifiableView();
  final String name;
  final Uint8List bytes;

  String get mimeType {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    return 'image/jpeg';
  }
}

/// Satu sesi kegiatan (`jadwalSesi[]` dari backend)

class WorkshopSession {
  const WorkshopSession(
      {required this.number,
      required this.date,
      this.start,
      this.end,
      this.title = ''});
  final int number;
  final String date;
  final String? start, end;
  final String title;

  factory WorkshopSession.fromJson(Map<String, dynamic> json) =>
      WorkshopSession(
          number: jsonInt(json['ke']) ?? 1,
          date: jsonString(json['tanggal']),
          start: jsonStringOrNull(json['mulai']),
          end: jsonStringOrNull(json['selesai']),
          title: jsonString(json['judul']));

  String get timeLabel => '${start ?? '—'}–${end ?? '—'} WIB';

  /// `Senin, 18 Mei 2026`
  String get dateLabel {
    final d = IdDate.parse(date);
    return d == null ? date : IdDate.long(d);
  }
}

/// Progres kehadiran menuju syarat sertifikat (`kehadiran` dari backend)

class AttendanceProgress {
  const AttendanceProgress(
      {required this.totalSessions,
      required this.attendedSessions,
      required this.minSessions,
      required this.eligible});
  final int totalSessions, attendedSessions, minSessions;
  final bool eligible;

  int get missing => (minSessions - attendedSessions).clamp(0, totalSessions);

  /// Hanya relevan untuk kegiatan multi-sesi
  bool get relevant => totalSessions > 1;

  static AttendanceProgress? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = jsonMap(raw);
    return AttendanceProgress(
        totalSessions: jsonInt(json['totalSesi']) ?? 1,
        attendedSessions: jsonInt(json['hadirSesi']) ?? 0,
        minSessions: jsonInt(json['minSesi']) ?? 1,
        eligible: json['memenuhi'] == true);
  }
}

enum RegistrationStatus { registered, waiting, cancelled, completed }

/// Pendaftaran peserta pada satu kegiatan (`myRegistration` dari backend)
class Registration {
  const Registration(
      {required this.workshop,
      required this.id,
      this.status = RegistrationStatus.registered,
      this.queue,
      this.progress,
      this.formIncomplete = false,
      this.answers = const [],
      this.groupName,
      this.groupLeader,
      this.isGroupLeader = false,
      this.dailyAttendance = const {}});

  /// Ada pertanyaan wajib form pendaftaran yang belum dijawab
  /// (mis. anggota yang didaftarkan ketua rombongan)
  final bool formIncomplete;
  final List<RegistrationAnswer> answers;

  /// Rombongan (pendaftaran kelompok) — null bila mendaftar sendiri
  final String? groupName, groupLeader;
  final bool isGroupLeader;

  /// Kehadiran x/y sesi & syarat sertifikat
  final AttendanceProgress? progress;

  final Workshop workshop;
  final int id;
  final RegistrationStatus status;
  final int? queue;

  /// Presensi per hari, kunci = tanggal ISO (= [WorkshopDay.id])
  final Map<String, DayAttendance> dailyAttendance;

  String get workshopId => workshop.id;
  bool get isActive => status != RegistrationStatus.cancelled;
  bool get isWaiting => status == RegistrationStatus.waiting;

  factory Registration.fromJson(Map<String, dynamic> json, Workshop workshop) {
    final daily = <String, DayAttendance>{};
    for (final item in jsonList(json['attendanceDays'])) {
      final map = jsonMap(item);
      final date = jsonStringOrNull(map['date']);
      if (date != null) daily[date] = DayAttendance.fromJson(map);
    }
    return Registration(
      workshop: workshop,
      id: jsonInt(json['registrationId']) ?? 0,
      status: switch (jsonString(json['status'])) {
        'waiting' => RegistrationStatus.waiting,
        'cancelled' => RegistrationStatus.cancelled,
        'completed' => RegistrationStatus.completed,
        _ => RegistrationStatus.registered,
      },
      queue: jsonInt(json['queue']),
      progress: AttendanceProgress.fromJson(json['kehadiran']),
      formIncomplete: json['formBelumLengkap'] == true,
      answers: [
        for (final a in jsonList(json['jawaban']))
          RegistrationAnswer.fromJson(jsonMap(a))
      ],
      groupName: jsonStringOrNull(jsonMap(json['rombongan'])['nama']),
      groupLeader: jsonStringOrNull(jsonMap(json['rombongan'])['ketua']),
      isGroupLeader: jsonMap(json['rombongan'])['sayaKetua'] == true,
      dailyAttendance: Map.unmodifiable(daily),
    );
  }

  String get statusLabel => switch (status) {
        RegistrationStatus.registered ||
        RegistrationStatus.completed =>
          'Terdaftar',
        RegistrationStatus.waiting =>
          queue != null ? 'Waiting List #$queue' : 'Waiting List',
        RegistrationStatus.cancelled => 'Dibatalkan',
      };

  DayAttendance attendanceFor(WorkshopDay day) =>
      dailyAttendance[day.id] ??
      DayAttendance(day.window == AttendanceWindow.closed
          ? AttendanceStatus.absent
          : AttendanceStatus.pending);

  AttendanceStatus get attendance {
    final statuses =
        workshop.days.map((day) => attendanceFor(day).status).toList();
    if (statuses.every((s) => s == AttendanceStatus.present)) {
      return AttendanceStatus.present;
    }
    if (statuses.contains(AttendanceStatus.rejected)) {
      return AttendanceStatus.rejected;
    }
    if (statuses.contains(AttendanceStatus.pending)) {
      return AttendanceStatus.pending;
    }
    if (statuses.contains(AttendanceStatus.submitted)) {
      return AttendanceStatus.submitted;
    }
    if (statuses.contains(AttendanceStatus.present)) {
      return AttendanceStatus.present;
    }
    return AttendanceStatus.absent;
  }

  int get recordedDays => dailyAttendance.values
      .where((a) =>
          a.status == AttendanceStatus.present ||
          a.status == AttendanceStatus.submitted)
      .length;

  String get attendanceLabel {
    if (isWaiting) return 'Menunggu Kursi';
    final days = workshop.days;
    return days.length > 1
        ? '$recordedDays/${days.length} hari tercatat'
        : attendance.label;
  }

  /// Peserta terdaftar dan ada hari yang sedang dibuka
  /// yang belum memiliki presensi sah/menunggu.
  bool get canCheckIn =>
      (status == RegistrationStatus.registered ||
          (status == RegistrationStatus.completed &&
              workshop.proofAfterEvent)) &&
      workshop.days.any((day) =>
          day.window == AttendanceWindow.open &&
          attendanceFor(day).status.canSubmit);

  bool get canCancel =>
      status == RegistrationStatus.registered &&
      workshop.phase == WorkshopPhase.upcoming;
}

class ParticipantProfile {
  const ParticipantProfile(
      {this.id,
      required this.name,
      required this.email,
      required this.phone,
      required this.type,
      this.role = 'peserta',
      this.nim,
      this.photoUrl,
      this.mustChangePassword = false});
  final int? id;
  final String name, email, phone, type, role;
  final String? nim;

  /// URL foto profil (null = tampilkan inisial)
  final String? photoUrl;

  /// Akun baru direset Humas ke kata sandi bawaan → wajib membuat sandi baru
  final bool mustChangePassword;

  ParticipantProfile withPasswordChanged() => ParticipantProfile(
      id: id,
      name: name,
      email: email,
      phone: phone,
      type: type,
      role: role,
      nim: nim,
      photoUrl: photoUrl);

  bool get isStudent => type == 'Mahasiswa UNAND';

  factory ParticipantProfile.fromJson(Map<String, dynamic> json) {
    final jenis = jsonString(json['jenis']);
    return ParticipantProfile(
      id: jsonInt(json['id']),
      name: jsonString(json['nama'], 'Peserta'),
      email: jsonString(json['email']),
      phone: jsonString(json['telepon']).isNotEmpty
          ? jsonString(json['telepon'])
          : '-',
      type: switch (jenis) {
        'Mahasiswa' || 'Mahasiswa UNAND' => 'Mahasiswa UNAND',
        '' || 'Umum' => 'Peserta Umum',
        _ => jenis,
      },
      role: jsonString(json['role'], 'peserta'),
      nim: jsonStringOrNull(json['nim']),
      photoUrl: Env.resolveMediaUrl(jsonStringOrNull(json['fotoProfil'])),
      mustChangePassword: json['wajibGantiSandi'] == true,
    );
  }
}

class AppNotification {
  const AppNotification(
      {required this.id,
      required this.title,
      required this.message,
      required this.time,
      this.link,
      this.read = false});
  final int id;
  final String title, message, time;
  final String? link;
  final bool read;

  bool get certificate =>
      (link ?? '').contains('sertifikat') ||
      title.toLowerCase().contains('sertifikat');

  /// Rute aplikasi mobile untuk tautan notifikasi (tautan backend berbentuk
  /// rute portal web, mis. `/peserta/workshop-saya`).
  String get route => routeFor(link);

  /// Rute aplikasi untuk tautan notifikasi web (dipakai juga saat push notification diketuk)
  static String routeFor(String? link) {
    final value = link ?? '';
    // Sertifikat tertentu (`/peserta/sertifikat/cert-<workshopId>-<userId>`) → detail sertifikat itu
    final sert = RegExp(r'/peserta/sertifikat/cert-(\d+)-').firstMatch(value);
    if (sert != null) return '/certificates/${sert.group(1)}';
    if (value.contains('sertifikat')) return '/certificates';
    // "Absensi sudah dibuka" / "Isi absensi kegiatan": langsung ke layar presensi kegiatan itu
    final presensi =
        RegExp(r'[?&]presensi=([^&#]+)').firstMatch(value)?.group(1);
    if (presensi != null && presensi.isNotEmpty) {
      return '/attendance?workshop=${Uri.decodeComponent(presensi)}';
    }
    if (value.contains('workshop-saya')) return '/registrations';
    // Pengumuman panitia: buka detail kegiatan terkait
    final m = RegExp(r'/peserta/workshop/([^/?#]+)').firstMatch(value);
    if (m != null) return '/workshops/${m.group(1)}';
    return '/workshops';
  }

  AppNotification markRead() => AppNotification(
      id: id,
      title: title,
      message: message,
      time: time,
      link: link,
      read: true);

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: jsonInt(json['id']) ?? 0,
        title: jsonString(json['judul']),
        message: jsonString(json['deskripsi']),
        time: jsonString(json['waktu']).replaceAll(' · belum dibaca', ''),
        link: jsonStringOrNull(json['link']),
        read: json['belumDibaca'] != true,
      );
}

class Certificate {
  const Certificate(
      {required this.code,
      required this.workshopId,
      required this.number,
      required this.issued,
      required this.recipient,
      required this.issuer,
      required this.kind,
      this.degree = ''});

  /// Kode sertifikat (dipakai untuk unduh PDF & verifikasi)
  final String code;
  final String workshopId, number, issued, recipient, issuer, kind, degree;

  factory Certificate.fromJson(Map<String, dynamic> json) => Certificate(
        code: jsonString(json['id']),
        workshopId: jsonString(json['workshopId']),
        number: jsonString(json['number']),
        issued: jsonString(json['issued']),
        recipient: jsonString(json['recipient']),
        issuer: jsonString(json['issuer']),
        kind: jsonString(json['kind']),
        degree: jsonString(json['degree']),
      );
}

class CertificateVerification {
  const CertificateVerification(
      {required this.number,
      required this.recipient,
      required this.activity,
      required this.activityDate,
      required this.issuer,
      required this.authenticityCode,
      this.signers = const []});
  final String number, recipient, activity, activityDate, issuer;
  final String authenticityCode;
  final List<String> signers;

  factory CertificateVerification.fromJson(Map<String, dynamic> json) =>
      CertificateVerification(
        number: jsonString(json['number']),
        recipient: jsonString(json['recipient']),
        activity: jsonString(json['namaKegiatan']),
        activityDate: jsonString(json['tanggalKegiatan']),
        issuer: jsonString(json['issuer']),
        authenticityCode: jsonString(json['kodeKeaslian']),
        signers: jsonList(json['penandatangan'])
            .map(jsonMap)
            .map((s) => [
                  '${jsonString(s['nama'])} — ${jsonString(s['peran'])}',
                  // TTD Rektor yang dibubuhkan Sekretariat atas mandat Rektor
                  if (jsonString(s['diwakilkan']).isNotEmpty)
                    '(${jsonString(s['diwakilkan'])})',
                ].join(' '))
            .toList(),
      );
}
