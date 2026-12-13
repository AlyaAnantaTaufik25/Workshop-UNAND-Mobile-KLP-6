import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/server_config.dart';
import 'core/data/participant_models.dart';
import 'core/monitoring/monitoring.dart';
import 'core/push/push_service.dart';
import 'core/storage/offline_cache.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/glass.dart';
import 'core/widgets/splash_screen.dart';
import 'routing/app_router.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await OfflineCache.init();
  await ServerConfig.muat();
  await PushService.init();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    PushService.dengarkanKetukan((link) {
      final route = AppNotification.routeFor(link);
      if (route.startsWith('/attendance')) {
        appRouter.push(route);
      } else {
        appRouter.go(route);
      }
    });
  });
  await Monitoring.jalankan(() async => runApp(
        const ProviderScope(
          child: WorkshopPesertaApp(),
        ),
      ));
}

class WorkshopPesertaApp extends StatelessWidget {
  const WorkshopPesertaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'SERTA UNAND (Peserta)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
      builder: (context, child) => SplashGate(
        child: GlassBackground(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: lebarAplikasiMaks),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
