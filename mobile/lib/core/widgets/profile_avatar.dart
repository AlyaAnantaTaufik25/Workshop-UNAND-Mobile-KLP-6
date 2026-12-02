import 'package:flutter/material.dart';

import '../data/participant_models.dart';
import '../theme/app_theme.dart';

/// Inisial dua huruf dari nama
String initialsOf(String name) => name
    .split(' ')
    .where((s) => s.isNotEmpty)
    .take(2)
    .map((s) => s[0].toUpperCase())
    .join();

/// Avatar pengguna: foto profil dari server bila ada, selain itu inisial nama
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.profile, this.size = 40, this.fontSize});
  final ParticipantProfile? profile;
  final double size;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final initials = Center(
        child: Text(initialsOf(profile?.name ?? ''),
            style: TextStyle(
                fontSize: fontSize ?? size * .32,
                fontWeight: FontWeight.w700,
                color: AppColors.primary)));
    final url = profile?.photoUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.paleGreen),
      child: url == null || url.isEmpty
          ? initials
          : Image.network(url,
              key: ValueKey(url),
              fit: BoxFit.cover,
              width: size,
              height: size,
              semanticLabel: 'Foto profil',
              errorBuilder: (_, __, ___) => initials),
    );
  }
}
