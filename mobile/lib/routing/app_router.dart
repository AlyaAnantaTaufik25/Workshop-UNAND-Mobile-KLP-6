import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../modules/attendance/views/attendance_screen.dart';
import '../modules/auth/views/login_screen.dart';
import '../modules/certificates/views/certificate_list_screen.dart';
import '../modules/certificates/views/certificate_verify_screen.dart';
import '../modules/keluhan/keluhan_feature.dart';
import '../modules/notifications/views/notifications_screen.dart';
import '../modules/profile/views/about_screen.dart';
import '../modules/profile/views/change_password_screen.dart';
import '../modules/profile/views/profile_screen.dart';
import '../modules/registrations/views/my_registrations_screen.dart';
import '../modules/workshops/views/workshop_detail_screen.dart';
import '../modules/workshops/views/workshop_list_screen.dart';
import '../core/network/network_providers.dart';
import '../core/widgets/workshop_widgets.dart';
import 'scaffold_with_nav_bar.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Alamat kembali yang aman: rute internal saja, bukan halaman login
String? safeReturnPath(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) return null;
  if (from == '/login' || from.startsWith('/login?')) return null;
  return from;
}

/// Halaman yang boleh dibuka tanpa login
const _publicPaths = {'/login', '/certificates/verify'};

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/login',
  refreshListenable: signedIn,
  redirect: (context, state) {
    final path = state.matchedLocation;
    if (!signedIn.value && !_publicPaths.contains(path)) {
      // Simpan halaman tujuan agar setelah sesi pulih (mis. refresh) kembali ke sana
      final from = state.uri.toString();
      return from == '/' ? '/login' : '/login?from=${Uri.encodeComponent(from)}';
    }
    if (signedIn.value && path == '/login') {
      return safeReturnPath(state.uri.queryParameters['from']) ?? '/workshops';
    }
    return null;
  },
  errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Halaman tidak ditemukan')),
      body: AppEmptyState(
          icon: Icons.explore_off_outlined,
          title: 'Halaman tidak ditemukan',
          message: 'Silakan kembali untuk menjelajahi kegiatan UNAND.',
          action: AppButton('Kembali ke Beranda',
              onPressed: () => context.go('/workshops')))),
  routes: [
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen()),
    GoRoute(
        path: '/attendance',
        builder: (_, state) => AttendanceScreen(
            workshopId: state.uri.queryParameters['workshop'] ?? '',
            dayId: state.uri.queryParameters['day'])),
    GoRoute(
        path: '/attendance/status/:id',
        builder: (_, state) =>
            AttendanceStatusScreen(workshopId: state.pathParameters['id']!)),
    StatefulShellRoute.indexedStack(
      builder: (_, __, navigationShell) =>
          ScaffoldWithNavBar(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/workshops',
              builder: (_, __) => const WorkshopListScreen(),
              routes: [
                GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => WorkshopDetailScreen(
                        workshopId: state.pathParameters['id']!)),
              ])
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/registrations',
              builder: (_, __) => const MyRegistrationsScreen())
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/certificates',
              builder: (_, __) => const CertificateListScreen(),
              routes: [
                GoRoute(
                    path: 'verify',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, __) => const CertificateVerifyScreen()),
                GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => CertificateDetailScreen(
                        workshopId: state.pathParameters['id']!)),
              ])
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/profile',
              builder: (_, __) => const ProfileScreen(),
              routes: [
                GoRoute(
                    path: 'password',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, __) => const ChangePasswordScreen()),
                GoRoute(
                    path: 'tentang',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, __) => const AboutScreen()),
                GoRoute(
                    path: 'keluhan',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => KeluhanScreen(
                        fokusId: int.tryParse(state.uri.queryParameters['id'] ?? ''))),
              ])
        ]),
      ],
    ),
  ],
);
