class ApiEndpoints {
  ApiEndpoints._();

  static const String authLogin = '/auth/login';
  static const String authMe = '/auth/me';
  static const String authLogout = '/auth/logout';
  static const String authPassword = '/auth/me/password';
  static const String authPhoto = '/auth/me/photo';
  static const String authPasswordResetRequest = '/auth/password-reset-request';

  static const String workshops = '/workshops';
  static const String workshopRecommendations = '/workshops/rekomendasi';
  static String workshopDetail(String idOrSlug) =>
      '/workshops/${Uri.encodeComponent(idOrSlug)}';

  static const String registrations = '/registrations';
  static const String myRegistrations = '/registrations/my';
  static String cancelRegistration(int registrationId) =>
      '/registrations/$registrationId/cancel';
  static String registrationAnswers(int registrationId) =>
      '/registrations/$registrationId/jawaban';

  static const String attendanceCheckIn = '/attendance/check-in';

  static const String attendanceUpload = '/attendance/upload';

  static const String myCertificates = '/certificates/my';
  static String verifyCertificate(String serialNumber) =>
      '/certificates/verify/${Uri.encodeComponent(serialNumber)}';
  static String downloadCertificate(String code) =>
      '/certificates/issued/${Uri.encodeComponent(code)}/pdf';

  static const String notifications = '/notifications';
  static const String notificationsRead = '/notifications/read';

  static const String notificationDevices = '/notifications/devices';

  static const String keluhan = '/keluhan';
  static const String keluhanSaya = '/keluhan/saya';
}
