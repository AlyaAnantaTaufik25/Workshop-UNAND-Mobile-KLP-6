class PresensiQr {
  const PresensiQr({required this.code, this.workshop = ''});
  final String code;

  final String workshop;

  factory PresensiQr.parse(String text) {
    final raw = text.trim();
    final uri = Uri.tryParse(raw);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return PresensiQr(
        code: (uri.queryParameters['kode'] ?? '').trim().toUpperCase(),
        workshop: uri.queryParameters['presensi'] ?? '',
      );
    }
    final code = raw.length > 128 ? raw.substring(0, 128) : raw;
    return PresensiQr(code: code.toUpperCase());
  }
}
