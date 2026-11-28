import 'package:flutter/material.dart';

import '../models/user_profile.dart';

/// Avatar amb inicials i un color estable per usuari.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 20});

  final UserSummary user;
  final double radius;

  static const _palette = [
    Color(0xFF2E7D32),
    Color(0xFF1565C0),
    Color(0xFF6A1B9A),
    Color(0xFFC62828),
    Color(0xFFEF6C00),
    Color(0xFF00838F),
    Color(0xFFAD1457),
    Color(0xFF4E342E),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _palette[user.id.hashCode.abs() % _palette.length];
    if (user.avatarUrl != null) {
      return CircleAvatar(radius: radius, backgroundImage: NetworkImage(user.avatarUrl!));
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Text(
        user.initials,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.75),
      ),
    );
  }
}
