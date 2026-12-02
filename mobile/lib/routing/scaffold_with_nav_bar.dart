import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/data/participant_store.dart';
import '../core/storage/notification_sound.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/glass.dart';
import '../modules/profile/views/change_password_screen.dart';

class ScaffoldWithNavBar extends ConsumerWidget {
  const ScaffoldWithNavBar({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mustChange = ref.watch(participantStoreProvider
        .select((s) => s.profile?.mustChangePassword ?? false));
    ref.listen<RealtimeAlert?>(realtimeAlertProvider, (_, alert) {
      if (alert == null) return;
      if (ref.read(notificationSoundProvider)) {
        SystemSound.play(SystemSoundType.alert);
        SystemSound.play(SystemSoundType.click);
        HapticFeedback.mediumImpact();
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 5),
            content: Row(children: [
              const Icon(Icons.notifications_active_outlined,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(alert.title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (alert.message.isNotEmpty)
                      Text(alert.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12)),
                  ])),
            ]),
            action: SnackBarAction(
                label: 'Lihat',
                textColor: const Color(0xFFBFE6CC),
                onPressed: () => context.push('/notifications'))));
    });
    if (mustChange) return const ChangePasswordScreen(forced: true);
    return _shell();
  }

  Widget _shell() => Scaffold(
        body: navigationShell,
        // Bilah navigasi kaca mengambang (liquid glass)
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Glass(
          radius: 22,
          strong: true,
          child: SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
                  child: Row(children: [
                    _destination(0, 'Beranda', Icons.home_outlined),
                    _destination(
                        1, 'Kegiatan Saya', Icons.calendar_month_outlined),
                    _destination(
                        2, 'Sertifikat', Icons.workspace_premium_outlined),
                    _destination(3, 'Profil', Icons.person_outline_rounded),
                  ]))),
        ),
        ),
      );

  Widget _destination(int index, String label, IconData icon) {
    final selected = navigationShell.currentIndex == index;
    return Expanded(
        child: Semantics(
            selected: selected,
            button: true,
            label: label,
            excludeSemantics: true,
            child: Material(
                color: selected ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => navigationShell.goBranch(index,
                        initialLocation: index == navigationShell.currentIndex),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(icon,
                              size: 21,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF52605A)),
                          const SizedBox(height: 4),
                          Text(label,
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF52605A))),
                        ]))))));
  }
}
