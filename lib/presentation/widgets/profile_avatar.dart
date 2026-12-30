import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/profile_service.dart';

/// Round user photo with a friendly fallback: initials when a name
/// is set, otherwise a person icon. Colours come from the active
/// theme/UI style so it stays readable in every style.
class ProfileAvatar extends StatelessWidget {
  final String name;
  final String? photoPath;
  final double radius;

  const ProfileAvatar({
    super.key,
    required this.name,
    required this.photoPath,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = photoPath;
    final hasPhoto = path != null && path.isNotEmpty && File(path).existsSync();
    final initials = ProfileService.initials(name);
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      // Key by mtime+size so a replaced photo (same filename)
      // reloads instead of showing the cached old image.
      backgroundImage: hasPhoto
          ? FileImage(File(path), scale: 1.0)
          : null,
      key: hasPhoto
          ? ValueKey(
              'profile-photo-${File(path).lastModifiedSync().millisecondsSinceEpoch}-${File(path).lengthSync()}')
          : null,
      child: hasPhoto
          ? null
          : (initials.isNotEmpty
              ? Text(
                  initials,
                  style: TextStyle(
                    fontSize: radius * 0.8,
                    fontWeight: FontWeight.bold,
                    color: scheme.onPrimaryContainer,
                  ),
                )
              : Icon(Icons.person,
                  size: radius * 1.1, color: scheme.onPrimaryContainer)),
    );
  }
}
