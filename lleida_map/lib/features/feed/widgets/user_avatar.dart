import 'package:flutter/material.dart';

import '../models/user_profile.dart';

/// Avatar amb inicials i un color estable per usuari.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 20});

  final UserSummary user;
  final double radius;

  static const _palette = [
    Color(0xFF5E8570),
    Color(0xFF5B7296),
    Color(0xFF8A6F99),
    Color(0xFFB5654F),
    Color(0xFFC98A5E),
    Color(0xFF5E8C94),
    Color(0xFFA66B7A),
    Color(0xFF6E5A4E),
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
